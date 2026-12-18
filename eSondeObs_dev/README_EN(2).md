# SmolLM2-135M-Instruct — SondeOps DDD/PCH + Branch-and-Bound experiment

**Negative experimental result**

This package applies an experimental, certified DDD/PCH + Branch-and-Bound output head to the **user-supplied** `SmolLM2-135M-Instruct` checkpoint. It keeps the original weights and compares the hybrid path with the standard dense output head.

**Main result: the 50% target was not reached.** Across all 15 top-k cases, the bounds are too loose and trigger exact dense fallback in 100% of cases. Top-1/top-5/top-40 agreement is exact because the fallback recomputes all 49,152 logits. Median head latency rises from 13.68 ms to 31.85 ms (2.33×). Estimated combined projection compute rises by about 0.91%.

The full bilingual report is in `docs/RESULTATS_FR.md` and `docs/RESULTS_EN.md`.

## Package contents

- `model/` — original checkpoint, tokenizer and configuration files from the supplied archive, including `model.safetensors`.
- `src/smolhybrid/runtime.py` — PyTorch CPU runtime for this model's Llama architecture.
- `src/smolhybrid/ddd_pch.py` and `pch.py` — DDD context views and PCH-R routing.
- `src/smolhybrid/head.py` — index, upper bounds, exact rescoring, certification and dense fallback.
- `indices/cluster_index.npz` — auxiliary index built from checkpoint embeddings (256 clusters).
- `scripts/` — index building, benchmarking, text generation, optional Hugging Face check and Windows scripts.
- `tests/` — automated tests.
- `reports/` — measurements and geometry diagnostics.

## Windows installation

Python 3.11 is recommended. The model weights are included; downloading the checkpoint is not required.

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\scripts\install_windows.ps1
.\scripts\test_windows.ps1
```

If BF16 is not supported by the CPU or local PyTorch build, use `--dtype float32` in scripts that expose that option. The index fingerprint is based on the numerical embedding values and is invariant to loading the same BF16 values as BF16 or converting them to FP32.

## Rebuild the index

```powershell
$env:PYTHONPATH = "src"
.\.venv\Scripts\python.exe scripts\build_index.py --clusters 256 --projected-dim 12 --iterations 12 --dtype bfloat16
```

This writes `indices/cluster_index.npz` and `reports/index_build.json`. Index construction is offline and uses the local checkpoint.

## Run the baseline / hybrid benchmark

```powershell
.\scripts\benchmark_windows.ps1
```

Or manually:

```powershell
$env:PYTHONPATH = "src"
.\.venv\Scripts\python.exe scripts\benchmark.py --threads 4 --reps 5 --max-new-tokens 4
```

The benchmark checks top-1, top-5 and top-40, measures head latency and a short greedy generation, and writes JSON under `reports/`. Measurements are specific to the machine running the script.

## Generate text

```powershell
.\scripts\run_windows.ps1 -Prompt "Explain photosynthesis." -Engine hybrid -Mode chat -MaxNewTokens 64 -TopK 40 -Temperature 0.0
```

For the dense reference:

```powershell
.\scripts\run_windows.ps1 -Prompt "Explain photosynthesis." -Engine baseline -Mode chat -MaxNewTokens 64 -TopK 40 -Temperature 0.0
```

Generation uses top-k sampling or greedy decoding depending on `Temperature`. For deterministic comparison, use `Temperature 0.0` and the same prompt.

## Hugging Face validation

The local runtime implements the Llama components declared in `model/config.json`. `transformers` could not be installed in the measurement environment, so tensor-level Hugging Face comparison was not run here. The optional `scripts/compare_hf.py` is included. On a connected machine, install `transformers==4.42.3` and run:

```powershell
python -m pip install "transformers==4.42.3"
$env:PYTHONPATH = "src"
python scripts/compare_hf.py --prompt "The capital of France is"
```

Do not treat this package's results as Hugging Face-validated until that check has been run.

## Tests

```powershell
$env:PYTHONPATH = "src"
python -m unittest discover -s tests -v
```

8 tests should pass. They cover loading, tokenizer roundtrip, index integrity, real-state bound coverage, dense/hybrid equivalence and a synthetic case in which Branch-and-Bound actually prunes.

## Important interpretation

The 100% dense-fallback rate on SmolLM2 is not hidden: it is the experimental finding. The code preserves correctness by returning to the dense head whenever the bounds cannot certify a useful subset. Therefore, these results do not demonstrate compute savings on this checkpoint.

## Audit and integrity

- `reports/archive_audit.json` records the supplied RAR archive, model-weight fingerprint and checkpoint configuration.
- `reports/benchmark_cpu.json` contains comparative measurements; `reports/cluster_scale_sweep.json` and `reports/embedding_spectrum.json` contain additional diagnostics.
- `MANIFEST_SHA256.txt` verifies project files with `python tools/verify_manifest.py`.
- When the ZIP is distributed in multiple pieces, follow `ASSEMBLY_GUIDE_FR_EN.md` and use the assembly scripts supplied alongside the pieces.
