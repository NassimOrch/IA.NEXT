# Experimental report — SmolLM2-135M-Instruct + DDD/PCH/Branch-and-Bound

**Verdict: the 50% reduction target was not achieved on this checkpoint.** The hybrid mechanism was applied to the supplied model weights and compared with the dense output head of the same runtime. The result is negative for both compute and latency. Exact dense fallback preserves outputs, but it removes the expected savings.

## 1. Model actually tested

The supplied RAR5 archive was successfully extracted. It contains the local `SmolLM2-135M-Instruct` checkpoint: configuration, `model.safetensors`, BPE tokenizer, generation configuration and training metadata.

| Property | Observed value |
|---|---:|
| Declared architecture | `LlamaForCausalLM` |
| Layers | 30 |
| Hidden size | 576 |
| Vocabulary | 49,152 tokens |
| Q / KV heads | 9 / 3 |
| MLP intermediate size | 1,536 |
| Supplied weight precision | bfloat16 |
| Input/output embeddings | tied (`tie_word_embeddings=true`) |
| `model.safetensors` size | 269,060,552 bytes |
| Weight SHA-256 | `5af571cbf074e6d21a03528d2330792e532ca608f24ac70a143f6b369968ab8c` |

The model weights were not retrained, modified or quantized. The cluster index is an auxiliary artifact built from the supplied embedding matrix.

## 2. Implemented method

The standard output head projects the final hidden state through the tied embedding matrix:

\[
  z = W h, \qquad W \in \mathbb{R}^{49152\times576}.
\]

The hybrid mechanism has four stages:

1. **DDD** computes lexical, semantic, morphological, structural and rhythm context views from recent tokens and their embeddings.
2. **PCH-R** selects some views and ranks vocabulary clusters for priority inspection. These proposals never decide the final token.
3. **Branch-and-Bound** uses coordinate-box upper bounds for each cluster. For cluster `c` and hidden state `h`, the geometric bound is:

   \[
   U_c(h)=\sum_j \max(h_j\,lo_{c,j},\;h_j\,hi_{c,j}) + \epsilon.
   \]

   Bounds are computed in the original 576-dimensional space; the reduced projection is used only to form the partition. The implementation margin is `0.02 * max(1, abs(bound)) + 0.001`.

4. **Exact rescoring** computes visited-token logits using the original bfloat16 rows of `W`. Search stops only when the largest upper bound among all unvisited clusters is strictly below the exact k-th logit. If almost all clusters remain live, the engine switches to the full dense head. This is an exact fallback, not an approximate result.

The index was built by a seeded 12-dimensional random projection followed by Lloyd/k-means clustering. The projection does not participate in the certificate: `lo` and `hi` are measured on the original weights.

## 3. Main results

Evaluation used five English prompts, top-1, top-5 and top-40 (15 cases total). The generation benchmark also compared four greedy tokens with the same runtime and KV cache.

| Metric | Dense baseline | Hybrid |
|---|---:|---:|
| Ordered top-1 / top-5 / top-40 agreement | reference | 15/15 cases identical |
| Maximum difference in returned logits | reference | 0.0 (because dense fallback ran) |
| Dense fallback rate | — | 100% of tested cases |
| Average exactly scored rows, including seed rework | 49,152 | 49,747 |
| Median top-40 head latency | 13.68 ms | 31.85 ms |
| Hybrid / baseline latency ratio | 1.00× | 2.33× |
| Four-token greedy generation | 2,062.7 ms | 2,332.9 ms |

Both generation paths produced the same text: `the city of Paris` (IDs `[260, 2240, 282, 7042]`). This equality comes from dense fallback; it does not show that the search pruned work.

## 4. Compute and resource measurements

One MAC means one multiply-accumulate. These are analytic operation estimates, not hardware counter measurements.

| Per decoded token estimate | Baseline | Hybrid |
|---|---:|---:|
| Dense output head | 28,311,552 MACs | — |
| Hybrid head, including proposer/bounds/rescoring | 28,311,552 MACs | approx. 29,539,008 MACs |
| Estimated backbone projections | 106,168,320 MACs | same |
| Estimated total projections | 134,479,872 MACs | approx. 135,707,328 MACs |
| Net estimated reduction | — | **−0.91%** (slightly more compute) |

The hybrid head estimate counts rescored rows (including initial seed-cluster work), plus DDD/PCH view projections and cluster bounds (`6 × K × D`). Offline index construction is excluded from per-token arithmetic and reported separately.

The dense head is about **21.05%** of the model's estimated projection MACs per decoded token. Even a hypothetical 50% saving on that head alone would mean only about **10.5%** fewer combined projection MACs, before attention and other costs. Replacing only the output head cannot deliver 50% total-model compute reduction by arithmetic alone.

| Observed resource | Value |
|---|---:|
| Environment | Linux x86_64, Intel Xeon Platinum 8573C exposed as 3 logical CPUs |
| Runtime | Python 3.13.5, PyTorch 2.10.0+cpu |
| GPU / CUDA | none |
| PyTorch benchmark threads | 4 |
| RSS after loading and benchmark | approx. 553.3 MiB |
| Process peak RSS (maximum of measured interfaces) | approx. 553.3 MiB |
| Building the 256-cluster index, 12 iterations | approx. 8.29 s (excluding model load) |

These timings are specific to this shared CPU environment and must not be extrapolated to a GPU or a different Windows PC. Head-only baseline/hybrid measurements use the same already-computed hidden states, isolating output-head cost. The generation measurement includes the backbone, KV cache and head.

## 5. Why did the search not save 50%?

The geometric bound remains loose for SmolLM2's embedding geometry. For prompt `The capital of France is` and the exact top-40 threshold (k-th logit about 10):

| Cluster count | Clusters whose bound remains above threshold | Live fraction |
|---:|---:|---:|
| 256 | 256 / 256 | 100% |
| 512 | 512 / 512 | 100% |
| 1,024 | 1,019 / 1,024 | 99.51% |

The spectral diagnostic of `W` also shows that its energy is not concentrated in a very small rank: rank 4 captures only about 53.1% of Frobenius energy, while rank 288 captures about 83.8%. This does not by itself prove top-k ranking quality, but it helps explain why a very-low-rank proposal is not enough to provide tight bounds.

The implementation therefore activates its dense-fallback guard as soon as the seed threshold leaves at least 75% of unvisited clusters admissible. This avoids hundreds of tiny projections that would be slower than the dense head. It protects exactness; it does not improve compute cost.

## 6. Integrity and validation limits

- The RAR5 file was read and extracted to completion with no read error reported by libarchive.
- The `safetensors` file loaded without error and contained 272 tensors.
- The model-weight hash is given above; the index verifies that it matches the same embedding matrix.
- 8 automated tests pass, including full vocabulary partition coverage, upper-bound coverage on a real hidden state, dense/hybrid equivalence, generation, and a synthetic fixture where Branch-and-Bound actually prunes.
- SmolLM2 equivalence tests return the same results because the model triggers dense fallback.

**Important validation limitation:** PyPI and outbound network access were unavailable in the measurement environment. `transformers` could not be installed, so the local Llama runtime written for this project could not be compared tensor-by-tensor with Transformers 4.42.3 here. The runtime implements the Llama architecture specified by `config.json` (RoPE, GQA, RMSNorm, SwiGLU, tied weights), but that cross-validation still needs to be run on a machine that can install Transformers. Both baseline and hybrid results in this report use exactly the same local runtime.

## 7. Conclusion

DDD/PCH + Branch-and-Bound was adapted and executed on the supplied SmolLM2 checkpoint. It preserves results by falling back to the standard calculation when the bounds are too loose. **It does not meet the −50% target: median output-head latency is 2.33× higher and the estimated projection compute rises by about 0.91%.**

The technical conclusion is not that the general idea is impossible, but that this cluster-bound formulation is not sufficiently tight for this checkpoint. A future attempt should start with a bound better matched to the actual embedding geometry or separately measured hardware/quantized acceleration, without conflating MAC, memory-bandwidth and latency savings.

## 8. Exact scope of the word “certified”

The geometric upper bound is computed in FP64 from coordinate intervals of the embedding rows. The implementation adds an engineering margin (`2% × max(1, |bound|) + 0.001`) to account for bfloat16 rounding. This margin is not a formal backend-independent floating-point error proof. In all 15 SmolLM2 cases reported here, this caveat does not affect the observed result: the engine always used the full dense fallback, so the reported top-k values are those of the local dense reference. Before claiming backend-independent numerical certification in a case where clusters are actually pruned, a formal floating-point error bound must be derived and tested for the target backend.
