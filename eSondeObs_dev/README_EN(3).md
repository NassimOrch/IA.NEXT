# SondeOps LLM Research 2.0 — SmolLM2-135M-Instruct

**Reproducible research release — 17 December 2026**

This repository studies DDD/PCH/PCM formalizations for certified top-k search over the SmolLM2-135M-Instruct output head, then profiles MLP, attention and KV-cache targets.

## One-sentence verdict

The global/local DDD dual view reduces the number of rescored tokens (Q64/E16: 83.33% still needed over 71 positions), but its MAC cost and latency remain above dense computation. **No 50% reduction is demonstrated; no ready-to-deploy optimization is claimed.**

## Contents

- `model/`: complete `model.safetensors`, tokenizer, config and supplied license.
- `theory_sources/`: original DDD, PCH, PCM and eLLM theory sources.
- `source_reference/`: source audit and SondeOps application references.
- `src/sondeops_research/`: local PyTorch runtime, dense reference, certified bounds, DDD, PCH, global/local DAS, adaptive MIPS, sweeps, Transformer profiler and MLP diagnostics (oracle ablation + norm bound).
- `indices/`: K-means-256 partition built from the supplied checkpoint.
- `tests/`: 14 automated mathematical-property, exact-search and MLP-bound tests.
- `reports/`: JSON measurements, per-position outputs, profile data and one explicitly incomplete sweep.
- `docs/`: formalization, ranking, protocol and cost map in French and English.

## Main results

| Method | Positions | Rescored tokens | Head MAC change | Certified exact top-k |
|---|---:|---:|---:|---|
| Dual view Q32/E16 | 71 | 86.27% | +3.09% cost | 100% |
| Dual view Q64/E16 | 71 | 83.33% | +5.48% cost | 100% |
| Joint covariance α=0.5 | 24 | 98.85% | +22.09% cost | 100% |
| Joint covariance α=1 | 24 | 88.66% | +11.69% cost | 100% |
| Query-PCA MIPS rank64 | 8 | 87.54% | ~2.28% estimated saving | 100% |

These are output-head search measurements, not end-to-end generation savings. The 8-position MIPS result is a preliminary screen, not a confirmed gain. All MAC values are analytical estimates, not hardware counters.

The projection cost profile assigns 59.21% of projection MACs to MLPs, 19.74% to attention projections and 21.05% to the output head. The MLP profile is an oracle diagnostic that first computes all activations. A 480 token-layer local ablation and a weight/input-norm upper bound are included: the former cannot save gate/up work, while the latter is safe but too loose. The attention profile covers only short prompts of 6–14 tokens.

## Windows installation

Python 3.13 x64 recommended. Open PowerShell at the project root:

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\scripts\install_windows.ps1
.\scripts\test_windows.ps1
```

The model and tokenizer are local. Installation may download missing Python dependencies. No network connection is used to load or execute the model.

## Reproduction

```powershell
.\.venv\Scripts\python.exe -m unittest discover -s tests -v
.\.venv\Scripts\python.exe scripts\verify_checkpoint.py
.\.venv\Scripts\python.exe scripts\check_profile_invariance.py
.\.venv\Scripts\python.exe src\sondeops_research\query_view_sweep.py --output reports\query_view_all_positions_q64e16.json --max-eval 71 --query-ranks 64 --local-max-ranks 16
.\.venv\Scripts\python.exe src\sondeops_research\transformer_cost_profile.py --output reports\transformer_cost_profile.json
```

Detailed commands and protocols are in `docs/PROTOCOL_FR_EN.md`.
The bilingual `ASSEMBLY_GUIDE_FR_EN.md` explains how to reassemble the split archive.

## Acknowledged limitations

- Local PyTorch/safetensors Llama runtime; `transformers` could not be installed in the offline environment. No Hugging Face tensor-equivalence comparison is claimed.
- Measurements ran on Linux CPU; no GPU or physical Windows PC test is claimed.
- No wattmeter or energy counter was available.
- The full 71-position joint covariance sweep was interrupted; `reports/joint_local_sweep.json` is marked `complete=false`.
- `reports/profile_invariance.json` verifies bitwise-equal output with profiling enabled/disabled on one held-out prompt.
- No negative or interrupted result is removed from the reports.

## License and provenance

Weights and tokenizer are those from the user-supplied SmolLM2-135M-Instruct archive; see `model/LICENSE-APACHE-2.0.txt` and the supplied model notices. Theory sources are the research documents supplied by the user. New research scripts are included in this repository.
