# Transformer cost map / Cartographie des coûts Transformer

## Model geometry / Géométrie du modèle

| Parameter / Paramètre | Value / Valeur |
|---|---:|
| Layers / Couches | 30 |
| Hidden size / Dimension cachée | 576 |
| SwiGLU intermediate / Intermédiaire SwiGLU | 1,536 |
| Query heads / Têtes Q | 9 |
| KV heads / Têtes KV | 3 |
| Head dimension / Dimension de tête | 64 |
| Vocabulary / Vocabulaire | 49,152 |
| Embedding/head | tied / partagés |
| Weights | BF16 |

## Projection MACs per generated token / MACs de projection par token généré

| Component / Composant | Formula / Formule | MACs | Share / Part |
|---|---|---:|---:|
| SwiGLU MLP | `30 × 3 × 576 × 1536` | 79,626,240 | 59.21% |
| Q/K/V/O linear attention | `30 × (2×576² + 2×576×192)` | 26,542,080 | 19.74% |
| LM head | `49,152 × 576` | 28,311,552 | 21.05% |
| Total linear projections | sum | 134,479,872 | 100% |

The model's attention score/value MACs are additional and depend on context length. For one-token decode with full cached history of length T:

`30 layers × 2 × 9 query heads × 64 head dim × T = 34,560 × T MAC`.

At T=2,048 this is approximately 70.78M MAC per generated token; at T=8,192 approximately 283.1M. This excludes softmax, masking, cache movement and kernel overhead.

## KV cache BF16 payload / Charge utile KV cache BF16

`2 (K,V) × 30 layers × 3 KV heads × 64 × 2 bytes = 23,040 bytes/token`.

| Context length / Longueur contexte | Payload per sequence / Charge par séquence |
|---:|---:|
| 2,048 | 45 MiB |
| 8,192 | 180 MiB |
| 32,768 | 720 MiB |

Allocator overhead, cache metadata, batch size and replication are excluded. KV cache optimization primarily targets memory capacity and bandwidth; it should not be described as a direct reduction of MLP or LM-head MACs.

## MLP and attention diagnostic / Diagnostic MLP et attention

Instrumented prompts: 20 prompts, 197 tokens, prompt lengths 6–14 (mean 9.85). No pruning was performed.

| Metric / Indicateur | Result / Résultat |
|---|---:|
| MLP neurons kept for 90% of contribution-norm proxy | 50.76% |
| MLP neurons kept for 99% of proxy | 81.20% |
| MLP neurons kept for 99.9% of proxy | 93.28% |
| Attention mass in largest 1 key weight (mean) | 74.66% |
| Attention mass in largest 4 key weights (mean) | 96.26% |
| Attention mass in largest 8 key weights (mean) | 99.63% |

The MLP proxy uses exact full activations, so it is an oracle diagnostic rather than a deployable sparse predictor. Attention prompts are too short for long-context inference. Both conclusions need dedicated follow-up experiments.

A second MLP oracle ablation used 2 held-out prompts, 16 tokens and 30 layers (480 token-layer positions). At 50/80/90/99% retained neurons, mean local MLP-output relative error was 9.19/1.60/0.468/0.0099%, respectively. This selection is performed after calculating the full gate/up activations, so it cannot save those projections and does not certify downstream logits.

A weight-norm/input-norm upper bound had zero violations on those 480 positions, but remained loose. With omitted-bound budgets of 10/1/0.1%, mean retained-neuron fractions were 85.24/97.99/99.78%, while actual local relative output error was 49.68/26.63/10.07%. It is a safe but ineffective baseline. See `reports/mlp_oracle_ablation.json` and `reports/mlp_bound_proposal.json`.
