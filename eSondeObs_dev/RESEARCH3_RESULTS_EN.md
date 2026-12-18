# SondeOps LLM Research 3.0 — consolidated results

**Consolidation date: 17 December 2026**  
**Model: user-supplied SmolLM2-135M-Instruct**  
**Checkpoint SHA-256:** `5af571cbf074e6d21a03528d2330792e532ca608f24ac70a143f6b369968ab8c`

## 1. Objective and verdict

This phase deepens two mechanisms without assuming they are already effective:

1. **DDD/PCH multi-view discrimination for exact top-k output-head search.**
2. **Context-dependent neuron selection inside SwiGLU/MLP blocks.**

The deployment objective was not achieved: no measured configuration simultaneously preserved the model's outputs exactly and reduced end-to-end compute or latency. The work does separate mathematically certifiable search from statistical selectors and identifies hidden costs: view projection, ranking, gather, Python orchestration and error propagation through later layers.

**No 50% reduction in full-LLM cost is demonstrated.** MACs are analytical projection counts, not hardware counters or energy measurements.

## 2. Original theory sources examined

The original files retained in `theory_sources/` were reviewed for their actual role in the experiment:

- `DDD_Base_theorie_des_empreintes_complete_order_5.tex`: distinction, fingerprints, indiscernibility fibres and multi-resolution refinement. Instantiated through vocabulary partitions, global/local bases and successive views. DDD does not guarantee sufficiently selective fibres.
- `PCH_route_variationnelle_final_v11.tex` and `PCH_routing_theory_extension.tex`: variational context selection/routing. Explored through view arbitration and context-dependent selection. No robust additional gain from PCH routing was measured in the reported tests.
- `PCM_compositionnelle_NG_0.tex`: contracts, composition, constraints and validation of transformations. Instantiated through admissible-bound contracts, explicit MAC accounting, calibration/test separation and explicit marking of interrupted experiments.
- `LLM_PCH_architecture.tex`, `formalise_model_eLLM_v1.tex`, and `source_th_emp_llm_v02.tex`: eLLM/eGenBrain architectural context. These documents motivate hypotheses; they are not experimental evidence of speedup.

The theories are therefore design and formalization tools, not performance certificates.

## 3. Shared protocol and environment

- Original BF16 checkpoint; output head shares the input embedding matrix.
- Architecture: vocabulary 49,152; hidden width 576; MLP intermediate width 1,536; 30 layers; 9 attention heads; 3 KV heads.
- Calibration: first eight prompts in `CAL_PROMPTS`.
- Held-out evaluation: first four prompts in `TEST_PROMPTS` for the multi-view study; first four held-out prompts for the local predictor metrics; four disjoint prompts for the consolidated end-to-end comparison.
- Ridge regularization is selected using prompt-grouped validation within calibration only, then refit on the full calibration split. Held-out prompts are not used for basis or regularization fitting.
- CPU only: Python 3.13.5, PyTorch 2.10.0+cpu, NumPy 2.3.5, safetensors 0.7.0; one compute thread in reported benchmarks.
- A local PyTorch/safetensors Llama runtime is used. `transformers` was unavailable offline; no official Hugging Face tensor-equivalence test is claimed.

Prompts are short. These measurements do not establish long-context, GPU, physical-Windows or multi-user performance.

## 4. Mechanism A — DDD/PCH multi-view discrimination

### 4.1 Exact problem

For final hidden state `h` and output embedding matrix `E`, token `i` has logit:

\[
s_i(h)=h^\top e_i,\qquad e_i\in\mathbb{R}^{576}.
\]

The search engine must return the same ordered top-k as the dense product without computing every inner product.

### 4.2 Global query-subspace view

Let `Q` be an orthonormal basis learned from calibration hidden states. Decompose:

\[
h=QQ^\top h+h_\perp,\qquad e_i=QQ^\top e_i+e_{i,\perp}.
\]

Then:

\[
s_i=(Q^\top h)^\top(Q^\top e_i)+h_\perp^\top e_{i,\perp}
\]

and an admissible upper bound is:

\[
U_Q(i\mid h)=(Q^\top h)^\top(Q^\top e_i)+\|h_\perp\|_2\,\|e_{i,\perp}\|_2.
\]

The bound follows from Cauchy–Schwarz. Its validity is mathematical; its selectivity depends on how well the query subspace represents real inference states.

### 4.3 Vocabulary-embedding view

An independent orthonormal basis `P` is built from the embedding matrix:

\[
U_P(i\mid h)=(P^\top h)^\top(P^\top e_i)+
\|(I-PP^\top)h\|_2\,\|(I-PP^\top)e_i\|_2.
\]

This view is admissible but need not be discriminative for actual queries.

### 4.4 DDD local fibre view

For a fibre/partition `C`, centroid `μ_C`, local orthonormal basis `R_C`, coordinates `z_i=R_C^T(e_i-μ_C)`, and residual `r_i`:

\[
e_i=\mu_C+R_Cz_i+r_i.
\]

An admissible fibre upper bound is:

\[
U_C(h)=h^\top\mu_C+
\|R_C^\top h\|_2\max_{i\in C}\|z_i\|_2+
\|h\|_2\max_{i\in C}\|r_i\|_2.
\]

It remains valid if the radii cover every element in the fibre with a conservative numerical margin. A token-level bound is obtained by assigning the fibre bound to every token in it.

### 4.5 Fusion and certification

If `U_1`, `U_2`, … are admissible upper bounds on the same logit, then:

\[
U_{\mathrm{fused}}(i\mid h)=\min_j U_j(i\mid h)
\]

is still an admissible upper bound.

The engine chooses proposal seeds and scores them exactly to establish a provisional exact kth threshold `τ_k`. It then scores every not-yet-evaluated token whose upper bound is at least this threshold. Final certification requires:

\[
\max_{i\;\mathrm{unscored}}U_{\mathrm{fused}}(i\mid h)<s_{(k)}.
\]

The inequality is strict to avoid pruning a token tied with the kth threshold. Tests compare the ordered top-40 against the dense computation.

### 4.6 Independent multi-view result

30 held-out positions from four prompts, `Q=32`, local basis rank `16`, and 256 DDD fibres. Results from `reports/multiview_independent.json`:

| Active views | Mean fraction exactly rescored | Estimated output-head MAC saving | Exact ordered top-40 agreement | Median search latency |
|---|---:|---:|---:|---:|
| Hidden-state only | 86.86% | 7.52% | 100% | 57.27 ms |
| Embedding only | 100% | -5.62% | 100% | 58.08 ms |
| Hidden + embedding | 86.86% | 1.90% | 100% | 57.71 ms |
| Hidden + local DDD | 86.86% | -1.33% | 100% | 56.52 ms |
| All three views | 86.86% | -6.95% | 100% | 56.21 ms |

The hidden-state view alone is the best measured configuration. The embedding and local DDD views remove no additional candidates on this sample; their extra cost reduces or cancels the saving. The hidden-only method still performs a full scan on 83.33% of evaluated positions.

The dense `E @ h` baseline has median latency 14.53 ms (P95 16.56 ms), compared with 57.27 ms for hidden-only search (P95 68.01 ms). Index footprint is about 53.45 MB and index construction takes 1.48 s. The MAC estimate charges view projections per query while index construction/storage are reported separately; sorting, comparisons and top-k are not MACs but remain costly CPU operations.

**Conclusion A:** a query-conditioned admissible bound preserves exact top-k and saves a modest amount of output-head MACs in some contexts, but additional views add no selectivity and wall-clock search remains slower than dense matmul. The two-observer hypothesis is not yet confirmed by this instantiation.

## 5. Mechanism B — context-dependent MLP neuron selection

### 5.1 Layer definition

For `x` (post-attention normalized state), gate weights `G`, up weights `U`, and down weights `D`:

\[
a=Gx,\quad b=Ux,\quad f=\operatorname{SiLU}(a)\odot b,\quad y=Df.
\]

The intermediate width is `N=1536`; hidden width is `H=576`.

### 5.2 Contextual activation predictor

An orthonormal activation basis `R∈R^{N×r}` and mean `μ_f` are learned from calibration activations:

\[
f\approx\mu_f+Rz.
\]

A ridge predictor estimates the latent code from normalized input:

\[
\hat z(x)=(x-\mu_x)^\top W+\mu_z,\qquad
\hat f(x)=\mu_f+R\hat z(x).
\]

Neurons are ranked with:

\[
q_j(x)=|\hat f_j(x)|\,\|D_{:,j}\|_2.
\]

The `K` highest-ranked channels are evaluated exactly using the original gate/up/down weights; the other contributions are omitted.

### 5.3 Cost accounting

Dense gate/up/down projection cost is estimated at `3HN` MACs per token and layer. Predictor cost is `Hr+Nr`; exact selected-channel projection cost is `3HK`. Therefore:

\[
\rho_{\mathrm{saved}}=1-\frac{Hr+Nr+3HK}{3HN}.
\]

This count excludes non-MAC top-k, gather, conversion and cache costs. It is not a latency measurement.

**The learned predictor has no deterministic certificate.** Reported errors are empirical held-out measurements.

### 5.4 Local MLP quality

Reports `mlp_predictor_rank16_4prompts.json` and `mlp_predictor_rank64_4prompts.json`: 720 token-layer observations (24 sampled positions over four prompts, 30 layers). The retained fraction is fixed; the predicted ranking is compared with the dense MLP output and with a contribution oracle.

| Code rank | Neurons kept | Estimated MLP MAC saved, predictor included | Mean local relative error | P95 local error | Mean oracle top-neuron recall |
|---:|---:|---:|---:|---:|---:|
| 16 | 50% | 48.73% | 40.38% | 64.68% | 59.12% |
| 16 | 70% | 28.67% | 30.20% | 50.24% | 73.85% |
| 16 | 80% | 18.71% | 24.32% | 40.85% | 82.03% |
| 64 | 50% | 44.91% | 35.93% | 62.41% | 62.71% |
| 64 | 70% | 24.86% | 26.79% | 48.02% | 75.44% |
| 64 | 80% | 14.89% | 21.69% | 40.72% | 82.75% |

Potential local arithmetic savings come with large local output errors. Rank 64 improves local error but raises predictor cost and reduces MAC savings.

### 5.5 Effect inside the full Transformer

The supplied checkpoint is used. Predictors are trained only on the first eight calibration prompts. The following four distinct held-out prompts are evaluated at all input positions:

- `Climate change affects coastal cities through` (7 tokens)
- `To debug a Python program, first inspect` (9 tokens)
- `The history of ancient Rome includes` (7 tokens)
- `A healthy ecosystem depends on interactions between` (8 tokens)

Total: 31 input positions per run. This is a teacher-forced fixed-input comparison: dense and approximate runtimes receive exactly the same token IDs; it is not free-running autoregressive generation where changed tokens are fed back. Vocabulary logits are compared at every supplied position. Agreement rates and mean errors are prompt-position weighted. Results from `reports/mlp_end_to_end_*_4prompts.json`:

| Rank / keep fraction | Estimated saving across all projection MACs* | Exact top-1 agreement | Exact ordered top-5 | Exact ordered top-40 | Relative logit L2 error | Mean KL | Dense median latency | Selector median latency |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 16 / 50% | 28.85% | 32.26% | 0% | 0% | 41.21% | 1.330 | 66.23 ms | 462.45 ms |
| 64 / 80% | 8.82% | 70.97% | 3.23% | 0% | 19.73% | 0.378 | 63.37 ms | 848.82 ms |
| 64 / 90% | 2.88% | 87.10% | 12.90% | 0% | 13.56% | 0.162 | 62.51 ms | 1,030.19 ms |
| 64 / 95% | -0.09% | 90.32% | 9.68% | 0% | 8.08% | 0.074 | 65.01 ms | 1,085.37 ms |

`*` Projection MACs include attention projections, MLP projections and the output head. They exclude attention QK/AV products, nonlinearities, normalization, embedding lookup and memory operations. This is a projection-cost metric, not total inference cost.

On the measured CPU prompts, the selector is approximately 7.0× to 16.7× slower than dense. Each prompt contributes one timed forward; the reported median/P95 are descriptive quantiles across four prompts, without repeated warm-up/steady-state trials, and are not a production latency benchmark. The ordered top-40 never matches. At 95% neuron retention, projection MAC saving disappears while the approximation still differs from dense.

**Conclusion B:** the predictor learns a context-dependent ranking, but local error propagates through 30 layers and significantly changes final logits. Partial MAC savings do not preserve the required output and do not produce speedup.

### 5.6 Rejected deterministic controls

- The oracle ablation ranks neurons using full, already-computed activations. It shows a quality ceiling but still computes gate/up for all neurons; it is not an executable optimization.
- The universal weight/input-norm bound is admissible but too loose: it retains most neurons and leaves large local output errors for tested budgets.
- The activation-subspace bound is mathematically certified on 180 token-layer positions, with zero observed violations. However, Q32/R16 retains 99.989% of neurons and increases MLP MACs by about 5.66%; Q64/R32 retains 99.967% and increases MACs by about 11.31%. The sweep is incomplete (`complete=false`) and is not an exhaustive result.

## 6. Ranking of research directions

Mathematical reliability and optimization potential must be ranked separately.

1. **Hidden-state query view + Branch-and-Bound:** strongest measured correctness property (exact certified top-40); modest estimated output-head MAC saving (7.52%), but worse CPU latency.
2. **Contextual MLP activation predictor:** highest arithmetic-saving potential, but currently uncertified, inaccurate end-to-end and much slower.
3. **Local DDD complementary view:** valid formalism, but eliminates no additional candidates across the 30 independent contexts; adds cost.
4. **Certified MLP activation subspace:** valid bound and zero observed violations, but retains nearly all neurons and adds MACs.
5. **Embedding-only PCA view:** rescored the full vocabulary; no value in the tested configuration.

## 7. Limitations and incomplete experiments

- No GPU, energy, power meter or physical Windows benchmark.
- No runtime equivalence test against an official Hugging Face Transformers version.
- Held-out prompts are short; no long-context claim is supported.
- Latencies come from a custom PyTorch runtime and include selection orchestration; they are not optimized fused-kernel timings.
- Files such as `mlp_dualview_experiment.json`, `mlp_activation_subspace.json`, `joint_local_sweep.json`, and any report explicitly marked `complete=false` are interrupted/incomplete experiments, retained for audit and excluded from positive conclusions.
- Oracle measurements are diagnostic and are never counted as executable savings.

## 8. Final verdict

Certified multi-view search preserves exact top-k, but the additional views do not improve selectivity on SmolLM2. The contextual MLP predictor obtains analytical MAC savings only by accepting large output deviations; at high retention, savings disappear while latency remains unfavorable.

The next scientific advance is not simply to add more views or lower K. It requires either an independent, genuinely selective low-cost view, or a much tighter MLP error bound that enables selection before computation while controlling propagation to final logits.
