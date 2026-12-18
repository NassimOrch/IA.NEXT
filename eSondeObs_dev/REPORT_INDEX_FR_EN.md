# Report index / Index des rapports — Research 3.0

## Completed reports / Rapports terminés

| Report | Purpose / Objet | Status |
|---|---|---|
| `multiview_independent.json` | Independent hidden, embedding and local DDD views; 30 held-out contexts | Complete |
| `multiview_fused_search.json` | Earlier global/local fusion sweep; retain for comparison | Complete |
| `mlp_predictor_4prompts.json` | Local MLP prediction, ranks 16 and 32; 720 token-layer observations | Complete |
| `mlp_predictor_rank64_4prompts.json` | Local MLP prediction, rank 64; 720 token-layer observations | Complete |
| `mlp_end_to_end_rank16_keep50_4prompts.json` | Full Transformer effect, rank 16, 50% channels | Complete |
| `mlp_end_to_end_rank64_keep80_4prompts.json` | Full Transformer effect, rank 64, 80% channels | Complete |
| `mlp_end_to_end_rank64_keep90_4prompts.json` | Full Transformer effect, rank 64, 90% channels | Complete |
| `mlp_end_to_end_rank64_keep95_4prompts.json` | Full Transformer effect, rank 64, 95% channels | Complete |
| `research3_final_summary.json` | Consolidated metrics and release verdict | Complete |
| `mlp_oracle_ablation.json` | Diagnostic oracle (not executable savings) | Complete |
| `mlp_dualview_experiment.json` | MLP dual-view sweep | Incomplete; diagnostics only |
| `mlp_output_observer_checkpoint.json` | Output-observer interrupted checkpoint | Incomplete; diagnostics only |
| `mlp_activation_subspace.json` | Certified activation-subspace bound (only two completed configurations) | Incomplete sweep |
| `mlp_bound_proposal.json` | Static norm bound (admissible, loose) | Complete |
| `mlp_output_observer.json` | Output-space MLP bound experiment | Complete as reported in its own scope |
| `transformer_cost_profile.json` | Projection and KV cost profile | Complete in its short-prompt scope |
| `profile_invariance.json` | Confirms instrumentation does not modify the dense runtime output | Complete; bitwise equal |

## Incomplete / interrupted reports / Rapports incomplets ou interrompus

These files are intentionally preserved. They must not be interpreted as completed sweeps or positive findings.

| Report | Reason / Motif | Usage |
|---|---|---|
| `mlp_dualview_experiment.json` | Full rank/budget sweep exceeded run budget | Partial diagnostics only |
| `mlp_output_observer_checkpoint.json` | Checkpoint attempt interrupted | Partial diagnostics only |
| `mlp_activation_subspace.json` | Only Q32/R16 and Q64/R32 configurations completed; later ranks were interrupted | Report only the completed configurations listed inside; no exhaustive claim |
| `joint_local_sweep.json` | Broad joint-local sweep interrupted | Not a final comparison |

Other screen/smoke reports (filenames containing `screen`, `smoke`, or `one`) are discovery runs and are not used as final held-out validation.

## French summary / Synthèse française

Le rapport `RESEARCH3_RESULTS_FR.md` est la source de référence pour les conclusions. Les JSON détaillent les mesures par configuration ou par contexte. Les expériences interrompues restent visibles pour préserver la traçabilité, mais elles sont exclues des conclusions positives.

## English summary

`RESEARCH3_RESULTS_EN.md` is the primary narrative for conclusions. JSON files expose configuration-level or context-level measurements. Interrupted experiments remain available for traceability but are excluded from positive claims.
