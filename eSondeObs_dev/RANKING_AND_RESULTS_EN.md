# Hypothesis ranking and results summary

## Overall verdict

No tested method achieves at least a 50% reduction in head MACs, let alone a 50% reduction in total LLM compute or latency. The strongest robust selectivity is Q64/E16: 83.33% of tokens still need exact rescoring over 71 positions. This configuration nevertheless uses about 5.48% more head MACs and requires a 130.9 MB index.

## Ranking — output-head search

1. **DAS global/local Q64/E16** — best reduction in exact rescored tokens over 71 positions (16.67% pruned), with 100% ordered top-1/5/40 agreement and certification. However, it costs more, has ~207 ms median search latency and a ~124.8 MiB index. Best research lead, not an operational winner.
2. **Adaptive query-PCA MIPS rank 64** — on 8 positions, ~87.54% candidates and ~2.28% estimated MAC savings, exact/certified. Too few positions to conclude; almost 7/8 of the vocabulary is still rescored.
3. **Joint query/embedding covariance** — on 24 positions, alpha 1: 88.66% candidates and 11.69% extra MACs; alpha 0.5: 98.85% candidates and 22.09% extra MACs. Rejected in its current form.
4. **Discrete DDD fibres** — 96.38% of tokens rescored, 6.27% extra MACs, screening only.
5. **K-means / subspaces / AABB / spheres / hierarchical tree** — nearly the full vocabulary remains admissible. No observed benefit.
6. **PCH seeds alone** — slightly increase exact candidate counts in Q32/E16 and Q64/E16. No useful effect demonstrated.

## Ranking — Transformer locations

1. **Contextual MLP**: highest-priority target to investigate, at 59.21% of projection MACs. Activation profiles are encouraging, but they use fully computed activations; a cheap predictor and end-to-end error certification are not implemented.
2. **Attention for long contexts**: potential for cost that grows quadratically with sequence length, but the current 6–14 token prompts cannot support a conclusion. Key removal is generally approximate because of softmax normalization.
3. **KV cache**: primarily a memory/bandwidth target. Theoretical BF16 payload: 22.5 KiB per token per sequence, before overhead.
4. **LM Head**: exact search certification is possible, but it accounts for only 21.05% of projection MACs and current results are not cost-effective on SmolLM2.

## Preserved experimental observations

- The first Q32/E16 result on 4 positions (~50.13% candidates) was misleading; over 24 positions the mean became 88.03%, and over all 71 positions it was 86.27%.
- Q64/E16, evaluated on the same 71 positions, rescored 83.33% of tokens on average.
- The full 71-position joint covariance run did not finish. Its report is marked `complete=false` and is not treated as a completed sweep.
- The alpha 0.5/1 covariance screen is complete for only 24 positions, not a final validation.
- PCH is a router/proposer, never a certificate; added seeds did not improve selectivity.
- All MAC values are analytic estimates. No hardware or energy counters were available.
