# SondeOps LLM Research 3.0 — SmolLM2-135M-Instruct

**Reproducible research delivery — 17 December 2026**

This release deepens two mechanisms: (A) exact top-k search using complementary DDD/PCH views and (B) context-dependent SwiGLU/MLP neuron selection. It uses the supplied checkpoint and retains the original theory sources.

## Verdict

- **Multi-view search:** the query-hidden view alone certifies ordered top-40 on 30 contexts and saves an estimated 7.52% of output-head MACs. The embedding and local DDD views add no further pruning. However, search is about 3.9× slower than dense multiplication on the measured CPU.
- **MLP selection:** the contextual predictor reduces estimated arithmetic MACs, but local error and its propagation through the Transformer materially change final logits. Across four held-out prompts, the final ordered top-40 never matches in any tested configuration. The selector is 7–17× slower than dense.
- **Conclusion:** no end-to-end compute or latency improvement is validated. No 50% reduction is claimed.

Consolidated results, formalization, limitations and tables are in [`docs/RESEARCH3_RESULTS_EN.md`](docs/RESEARCH3_RESULTS_EN.md) and [`docs/RESEARCH3_RESULTS_FR.md`](docs/RESEARCH3_RESULTS_FR.md).

## Repository contents

- `model/`: `model.safetensors` checkpoint, tokenizer, config and supplied license.
- `theory_sources/`: original DDD, PCH, PCM and eLLM documents.
- `source_reference/`: SondeOps source audit and reference extracts.
- `src/sondeops_research/`: local runtime, certified bounds, DDD views, PCH routing, MLP predictors and experimental runtime selector.
- `scripts/`: reproducible experiments, checkpoint verification, Windows/Linux setup and tests.
- `artifacts/`: calibration predictor weights for ranks 16 and 64 (these are not replacements for the LLM checkpoint).
- `indices/`: vocabulary partition index.
- `reports/`: JSON results, including explicitly marked incomplete runs.
- `tests/`: 24 automated tests.
- `docs/`: French and English research documentation.

## Measured environment

Python 3.13.5, PyTorch 2.10.0+cpu, NumPy 2.3.5, safetensors 0.7.0, CPU, one compute thread. The Llama runtime is a local PyTorch/safetensors implementation. `transformers` was unavailable offline; no equivalence with an official Hugging Face runtime is claimed.

## Windows installation

From the extracted project root:

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\scripts\install_windows.ps1
.\scripts\test_windows.ps1
```

Internet access may be needed to install Python dependencies. Model weights remain local.

## Reproduce the main experiments

```powershell
.\.venv\Scripts\python.exe -m unittest discover -s tests -v
.\.venv\Scripts\python.exe scripts\verify_checkpoint.py
.\.venv\Scripts\python.exe scripts\check_profile_invariance.py
.\.venv\Scripts\python.exe scripts\run_research3_multiview_independent.py --threads 1 --positions-per-prompt 8
.\.venv\Scripts\python.exe scripts\run_research3_mlp_predictor.py --threads 1 --test-count 4 --rank 16
.\.venv\Scripts\python.exe scripts\run_research3_mlp_predictor.py --threads 1 --test-count 4 --rank 64
.\.venv\Scripts\python.exe scripts\run_research3_mlp_end_to_end.py --threads 1 --test-count 4 --rank 16 --keep 0.5
.\.venv\Scripts\python.exe scripts\run_research3_mlp_end_to_end.py --threads 1 --test-count 4 --rank 64 --keep 0.8
.\.venv\Scripts\python.exe scripts\run_research3_mlp_end_to_end.py --threads 1 --test-count 4 --rank 64 --keep 0.9
.\.venv\Scripts\python.exe scripts\run_research3_mlp_end_to_end.py --threads 1 --test-count 4 --rank 64 --keep 0.95
```

Exact latency reproducibility depends on CPU, BLAS and operating system. The supplied reports are the measurements executed in the Linux CPU environment above.

## Verify the delivery

```powershell
.\.venv\Scripts\python.exe scripts\verify_checkpoint.py
.\.venv\Scripts\python.exe scripts\verify_artifacts.py
.\.venv\Scripts\python.exe scripts\verify_manifest.py --verify
```

See `ASSEMBLY_GUIDE_FR_EN.md` to reassemble the split archive.

## Known limitations

- No GPU, energy, wattmeter or physical Windows measurement.
- Held-out prompts are short; no long-context claim is made.
- MACs are analytical projection estimates, not hardware counters.
- Multi-view search is certified but slower than dense.
- The MLP selector is approximate, has no deterministic certificate and changes logits.
- Reports marked `complete=false` are retained as interrupted-experiment records and are not used to support conclusions.
