# Mathematical Formalization — SondeOps LLM Research 2.0

Research version: 2026-12-17  
Model: user-supplied SmolLM2-135M-Instruct  
Status: executable formalisms and synthetic property tests pass; no 50% reduction is demonstrated on the full model.

## 1. Exact study objective

The checkpoint has a 49,152-token vocabulary, hidden size 576, 30 layers, a 1,536-wide SwiGLU MLP and tied input/output embeddings. For final hidden state `h`, token `i` has logit:

\[
s_i=h^\top e_i,\qquad i\in\{1,\ldots,V\},\quad V=49,152.
\]

There is no separate output-head bias in this checkpoint. The search objective is the ordered top-k of these scores, not a different language-generation behavior. The research reference converts the loaded BF16 weights and BF16 hidden state to FP64 before dot products. Thus “exact” means exact relative to that FP64 reference over the actual loaded BF16 values, with conservative numeric margins in bounds. It does not claim bitwise equality with every possible BF16 GEMM implementation.

## 2. Branch-and-Bound certification contract

Partition the vocabulary into fibres/clusters `C`. For each fibre, compute an admissible upper bound:

\[
U(C,h)\geq \max_{i\in C}h^\top e_i.
\]

After exactly scoring seed tokens, let `tau_k` be the current k-th highest exact score. A fibre may be discarded only if:

\[
U(C,h)<\tau_k.
\]

The inequality is strict to handle ties conservatively. Final certification requires every unvisited fibre to have an upper bound strictly below the final k-th exact score. Otherwise search continues or the remainder is rescored. Neither an approximate score nor a PCH route can certify an exclusion.

The associated PCM contract records the reference, bounds, threshold, pruned fibres, rescored tokens, view cost, any dense fallback and certification status. An identical output after a dense fallback is not an optimization success.

## 3. Instantiating the original theories

### 3.1 DDD: fingerprints, fibres and refinement

A DDD view at level `ell` is an observation map:

\[
\Phi_\ell:\mathcal V\to\mathcal F_\ell.
\]

It defines view-relative indistinguishability:

\[
i\sim_\ell j\iff\Phi_\ell(i)=\Phi_\ell(j).
\]

A nested fingerprint appends information at higher levels. The required refinement property is:

\[
\ell_2\geq\ell_1\implies(i\sim_{\ell_2}j\Rightarrow i\sim_{\ell_1}j).
\]

Equivalence classes become search fibres. This equivalence is relative to the fingerprint, not semantic equivalence between tokens. Measurements show that high-dimensional fingerprints create almost all singletons: at dimension 16, 49,139 unique fibres out of 49,152 tokens. That is not useful as a coarse partition. A deliberately coarsened fingerprint (dimension 4, scale 0.5) creates 4,863 fibres, but still requires rescoring 96.38% of the tokens and adds computation.

### 3.2 PCH: variational routing, not proof of exclusion

PCH computes a reduced/proximal value between views or contexts and chooses a route or seeds. In this project, affine variational routing is proposal-only. It may rank fibres and add seeds, but it cannot reduce the certified set without an independent upper bound.

On 71 hidden states, Q32/E16 PCH seeds change the rescored fraction from 86.27% to 86.43% and add about 4.39 ms median routing time. With Q64/E16, the fraction changes from 83.33% to 83.53%. PCH seeding alone does not improve selectivity in this implementation.

### 3.3 PCM: contracts, budgets and traceability

Every transformation is recorded with:

- **preconditions**: index built from the exact checkpoint, declared dimensions, calibration separated from test;
- **invariant**: every bound is at least every exact score in its fibre;
- **postcondition**: ordered top-k equals the reference, or fallback is declared;
- **budget**: proposal + bound + rescoring MACs, latency, index memory;
- **trace**: parameters, checkpoint hash, seeds, contexts and per-context outcomes.

Passing tests proves the tested invariants, not operational utility or latency reduction.

## 4. Tested bound families

### 4.1 AABB box

For coordinate-wise bounds `l_C`, `u_C` of a fibre:

\[
U_{AABB}(C,h)=\sum_j\max(h_jl_{Cj},h_ju_{Cj}).
\]

The bound is admissible but too loose on the tested SmolLM2 embeddings. On the initial eight-state validation it leaves all 256 clusters active and rescored all 49,152 tokens.

### 4.2 Spherical bound

For centre `c_C` and radius `r_C`:

\[
U_{ball}(C,h)=h^\top c_C+\|h\|_2r_C.
\]

It is also admissible and nearly non-selective on this checkpoint. `min(U_AABB,U_ball)` remains admissible but did not create useful pruning.

### 4.3 Hierarchical tree

A tree recursively groups fibres; node bounds enclose all descendants. A node is removed only if its bound is below `tau_k`. The tree adds computation and did not reduce rescored tokens in the SmolLM2 tests.

### 4.4 Global subspace plus residual

For an orthonormal basis `U` and `e_i = U z_i + r_i`:

\[
s_i=(U^\top h)^\top z_i+(h-UU^\top h)^\top r_i.
\]

With conservative residual radius `rho_i >= ||r_i||`:

\[
U_i(h)=(U^\top h)^\top z_i+\|h-UU^\top h\|_2\rho_i.
\]

The basis is orthonormal and radii are computed without test data. Query-PCA projections are the most useful, but the tests still prune only a modest fraction of candidates.

### 4.5 Global/local dual observer — DAS

The global/local version uses:

- `Q`: shared subspace learned from calibration hidden states only;
- `E_C`: local subspace of a fibre, learned from embedding residuals after projection outside `Q`;
- `U_C=[Q,E_C]`, orthonormal.

For fibre centre `m_C`:

\[
e_i=m_C+U_Cz_i+r_i,
\]

and a residual-box upper bound:

\[
U_C(h)=h^\top m_C+\operatorname{support}_{Z_C}(U_C^\top h)
+\|h-U_CU_C^\top h\|_2\rho_C.
\]

`support` is computed over the bounding box of `z_i`. A joint-covariance variant chooses `U_C` from:

\[
C_C(\alpha)=\alpha\frac{H_{cal}^\top H_{cal}}{\|H_{cal}\|_F^2}
+(1-\alpha)\frac{X_C^\top X_C}{\|X_C\|_F^2},\quad X_C=W_C-\mu_C.
\]

This is the closest formalization of the two-observer analogy. It is mathematically certifiable, but not computationally profitable on the tested contexts: Q32/E16 rescored 86.27% of tokens and costs 3.09% more head MACs; Q64/E16 rescored 83.33% and costs 5.48% more. Index storage is 79.9 MB and 130.9 MB respectively. PCH seeding does not improve the result.

### 4.6 Approximate MIPS followed by certification

A basis `U` produces approximate inner products. Coordinates are added progressively, query-conditionally. For coordinate subset `S`:

\[
\hat s_i=(U_S^\top h)^\top(U_S^\top e_i),
\]

\[
s_i\leq\hat s_i+\|h-U_SU_S^\top h\|_2\|e_i-U_SU_S^\top e_i\|_2.
\]

The proposer may be approximate; exclusion is still governed by the bound and final certification. The query-PCA rank-64 screen yielded 87.54% candidates and an estimated 2.28% MAC reduction on eight states (small screen, not final validation). Rank 128 did not improve cost and used about 7.55% more MACs.

## 5. Comparative results and limitations

Dense output-head cost is `V × H = 49,152 × 576 = 28,311,552 MAC` per token. MACs are analytic estimates, not hardware counters.

| Method | Sample | Rescored candidates | Head MAC change | Exactness/certification | Assessment |
|---|---:|---:|---:|---|---|
| Dense FP64 | reference | 100% | 0% | reference | baseline cost |
| AABB / sphere / hierarchy | 8 states | 100% | ~0.5–1.9% overhead | exact certified | no pruning |
| Initial projected MIPS | 8 states | 87.53% | ~9.93% overhead | exact certified | ~376 ms median |
| DDD fibres d=4, delta=0.5 | 8 states | 96.38% | ~6.27% overhead | top-40 contained | screening only |
| Q32/E16 dual view | 71 positions | 86.27% | ~3.09% overhead | ordered top-1/5/40 100%, certified 100% | no net gain |
| Q64/E16 dual view | 71 positions | 83.33% | ~5.48% overhead | ordered top-1/5/40 100%, certified 100% | best selectivity, higher cost |
| Joint covariance alpha=0.5 | 24 positions | 98.85% | ~22.09% overhead | exact certified | rejected |
| Joint covariance alpha=1 | 24 positions | 88.66% | ~11.69% overhead | exact certified | rejected |
| Query-PCA MIPS rank 64 | 8 positions | 87.54% | ~2.28% estimated saving | exact certified | weak lead, unconfirmed |

The first Q32/E16 screen on four positions suggested 50.13% candidates. Expanding to 24 and then 71 positions showed those first positions were atypical, especially BOS states. This preliminary result must not be cited as representative performance.

A full 71-position joint-covariance run did not complete; `joint_local_sweep.json` is explicitly `complete=false` and contains only the first alpha result. Only `joint_local_sweep_screen.json` is complete for alpha=0.5 and alpha=1 on 24 positions. Interrupted results are not counted as completed.

## 6. Transformer internal-compute profile

The instrumented profile uses the 12 calibration prompts and 8 held-out prompts, 197 tokens total, prompt lengths 6–14 tokens (mean 9.85). No pruning is performed.

Analytic projection MACs per token:

| Block | MACs | Share |
|---|---:|---:|
| SwiGLU MLP (gate + up + down), 30 layers | 79.63 M | 59.21% |
| Attention linear projections (Q/K/V/O) | 26.54 M | 19.74% |
| Shared LM head | 28.31 M | 21.05% |

For MLP, the per-neuron proxy is `|SiLU(a_j) * b_j| * ||W_down[:,j]||`. The sum of these norms is a triangle-inequality upper bound on the omitted MLP output norm when neurons are removed. The profile measures the mean neuron fraction needed to retain a fraction of this proxy total:

| Proxy total retained | Mean neurons kept | Apparent omission |
|---|---:|---:|
| 90% | 50.76% | 49.24% |
| 99% | 81.20% | 18.80% |
| 99.9% | 93.28% | 6.72% |

The profile first computes all activations and then ranks them: it is an oracle diagnostic, not a method that saves the gate/up projections. It does not prove that final logit error or top-k remains unchanged after propagation through later layers.

A separate oracle ablation was run on two held-out prompts (16 tokens total), across all 30 layers: 480 token-layer positions. It ranks neurons only after computing all gate/up activations, then compares the dense local MLP output with the output using retained neurons:

| Neurons retained | Mean relative MLP-output error | P95 of layer/prompt means | Maximum observed relative error |
|---:|---:|---:|---:|
| 50% | 9.19% | 15.64% | 16.55% |
| 80% | 1.60% | 2.90% | 3.20% |
| 90% | 0.468% | 0.878% | 0.963% |
| 99% | 0.0099% | 0.0243% | 0.0436% |

This supports local concentration of contributions, but remains an oracle: full gate/up activations are required to choose the neurons. It does not demonstrate saved gate/up computation or unchanged logits after propagation through later layers.

A second proposal uses only input and weight norms:

\[ B_j(x)=\max(\|w_{g,j}\|_2\|x\|_2,0.278465)\,\|w_{u,j}\|_2\|x\|_2\,\|W_{down,:,j}\|_2. \]

By the triangle inequality, the sum of omitted `B_j` values upper-bounds the norm of the omitted output contributions. The bound had zero violations over the same 480 token-layer positions, but is too loose: at omission budgets 10%, 1%, and 0.1% of the total bound, mean kept-neuron fractions were 85.24%, 97.99%, and 99.78%, respectively. The corresponding actual local relative output errors were 49.68%, 26.63%, and 10.07%. This is a valid but ineffective baseline, not a pruning result.

For attention, mean probability mass in the 1/2/4/8 largest weights is 74.66%, 87.66%, 96.26% and 99.63%. However, measured prompts are only 6–14 tokens; these figures do not support claims about long contexts. Removing keys changes the softmax denominator, so observed concentration is not proof of exact equivalence.

Theoretical BF16 KV cache payload per sequence:

\[
2\times L\times n_{KV}\times d_{head}\times2\;bytes
=23,040\;bytes/token.
\]

That is 45 MiB at 2,048 tokens, 180 MiB at 8,192 tokens and 720 MiB at 32,768 tokens, excluding allocator overhead and metadata. KV cache work primarily targets memory/capacity/bandwidth, not LM-head MACs directly.

## 7. Ranked research directions

### Exact output-head search

1. **Query-global + local-fibre dual view (DAS)**: strongest observed selectivity across 71 positions (83.33% rescored); it does not yet reduce MACs or latency and requires up to 131 MB of index storage. Retain it as the leading research question, not as a delivered optimization.
2. **Query-PCA adaptive MIPS + certification**: only screen with a small positive estimated MAC saving (~2.28%) on eight positions; sample too small, 87.5% candidates remain, no extended multi-prompt validation.
3. **Joint query/embedding local covariance**: mathematically valid, but negative results on 24 positions and expensive index construction.
4. **Discrete DDD fibres**: useful for partition language and refinement, but current fingerprints are either too fine (singletons) or too coarse (large residuals).
5. **K-means subspace partitioning, AABB/sphere and hierarchy**: no observed gain; almost all fibres remain admissible.
6. **PCH seeds alone**: tested and slightly detrimental; use for proposal/ranking only if a future experiment proves a benefit.

### Transformer internal targets

1. **Contextual MLP / neuron selection**: top research priority because 59.21% of measured projection MACs are in MLPs. It needs a cheap neuron predictor and an error bound propagated to logits, without computing all gate/up activations.
2. **Long-context sparse attention**: potentially valuable as context length grows; current prompts are too short to validate. The softmax error and omitted-value contribution must be bounded.
3. **KV cache**: priority for long-context memory and bandwidth, not projection MAC reduction. Quantization or eviction is generally approximate; exactness must be separately defined.
4. **LM head**: the only output-search target with exact certification in this project, but it accounts for only 21.05% of projection MACs and current searches cost too much.

## 8. Required protocol for future work

- Separate calibration and test by prompt; no test statistics may enter index bases.
- Report per-position and per-prompt results, not only averages.
- Always compare to dense on the same `h`, dtype and score ordering.
- Include projection, bound, seed and rescoring cost in MAC accounting.
- Measure P50/P95 latency with warm-up and repeated runs, plus RSS and index memory.
- Separate preprocessing/index-construction cost from amortized per-token cost.
- `100% top-k` is not an optimization when the full vocabulary has been rescored.
- Approximate-only methods cannot claim certification; certification failure must trigger explicit fallback.
- MAC reduction is not latency reduction until the target hardware implementation confirms it.

## 9. Related external work

- Liu et al., *Deja Vu: Contextual Sparsity for Efficient LLMs at Inference Time*, ICML 2023, PMLR 202. Contextual sparsity uses input-dependent sets and hardware-aware implementation; adjacent research, not evidence for DDD/PCH. https://proceedings.mlr.press/v202/liu23am.html
- Behnam et al., *RocketKV: Accelerating Long-Context LLM Inference via Two-Stage KV Cache Compression*, ICML 2025, PMLR 267. Combines eviction and approximate sparse attention for long contexts. https://proceedings.mlr.press/v267/behnam25a.html
- Shutova et al., *Cache Me If You Must: Adaptive Key-Value Quantization for Large Language Models*, ICML 2025, PMLR 267. It targets near-lossless task metrics, not exact token-by-token logit equality. https://proceedings.mlr.press/v267/shutova25a.html
