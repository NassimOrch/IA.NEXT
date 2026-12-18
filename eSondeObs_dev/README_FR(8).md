# SmolLM2-135M-Instruct — expérimentation hybride SondeOps DDD/PCH + Branch-and-Bound

**Résultat expérimental négatif**

Ce paquet applique au checkpoint **fourni par l'utilisateur** `SmolLM2-135M-Instruct` une tête de sortie expérimentale DDD/PCH + Branch-and-Bound certifiée, conserve les poids originaux et compare la voie hybride à la tête dense standard.

**Résultat principal : le seuil −50 % n'est pas atteint.** Sur les 15 cas top-k, les bornes sont trop larges et déclenchent le repli exact vers la tête dense dans 100 % des cas. L'accord top-1/top-5/top-40 est exact parce que ce repli recalcule les 49 152 logits. La latence médiane de la tête augmente de 13,68 ms à 31,85 ms (2,33×). Le coût estimé des projections combinées augmente d'environ 0,91 %.

Le rapport complet et bilingue se trouve dans `docs/RESULTATS_FR.md` et `docs/RESULTS_EN.md`.

## Contenu du paquet

- `model/` — le checkpoint et les fichiers tokenizer/configuration originaux reçus, y compris `model.safetensors`.
- `src/smolhybrid/runtime.py` — runtime CPU PyTorch pour l'architecture Llama du modèle.
- `src/smolhybrid/ddd_pch.py` et `pch.py` — vues DDD et routage PCH-R.
- `src/smolhybrid/head.py` — index, bornes, rescoring exact, certification et repli dense.
- `indices/cluster_index.npz` — index dérivé des embeddings du checkpoint (256 clusters).
- `scripts/` — construction de l'index, benchmark, génération, vérification optionnelle Hugging Face et scripts Windows.
- `tests/` — tests automatisés.
- `reports/` — résultats de mesure et diagnostics de géométrie.

## Installation Windows

Python 3.11 est recommandé. Les poids du modèle sont inclus : aucun téléchargement du checkpoint n'est nécessaire.

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\scripts\install_windows.ps1
.\scripts\test_windows.ps1
```

Si le modèle BF16 n'est pas pris en charge par le processeur ou le build PyTorch local, utiliser `--dtype float32` pour les scripts qui le proposent. L'index est lié aux valeurs de la matrice d'embedding et son empreinte est indépendante du fait que les mêmes valeurs BF16 soient chargées en BF16 ou converties en FP32.

## Reconstruire l'index

```powershell
$env:PYTHONPATH = "src"
.\.venv\Scripts\python.exe scripts\build_index.py --clusters 256 --projected-dim 12 --iterations 12 --dtype bfloat16
```

La commande écrit `indices/cluster_index.npz` et `reports/index_build.json`. La construction est hors ligne et dépend du checkpoint local.

## Lancer le benchmark baseline / hybride

```powershell
.\scripts\benchmark_windows.ps1
```

Ou manuellement :

```powershell
$env:PYTHONPATH = "src"
.\.venv\Scripts\python.exe scripts\benchmark.py --threads 4 --reps 5 --max-new-tokens 4
```

Le benchmark vérifie top-1, top-5 et top-40, compare le temps de tête et une courte génération gloutonne, et écrit un JSON dans `reports/`. Les mesures sont propres à la machine qui exécute le script.

## Générer du texte

```powershell
.\scripts\run_windows.ps1 -Prompt "Explique la photosynthèse." -Engine hybrid -Mode chat -MaxNewTokens 64 -TopK 40 -Temperature 0.0
```

Pour la référence dense :

```powershell
.\scripts\run_windows.ps1 -Prompt "Explique la photosynthèse." -Engine baseline -Mode chat -MaxNewTokens 64 -TopK 40 -Temperature 0.0
```

La génération utilise top-k sampling ou gloutonne selon `Temperature`. Pour une comparaison déterministe, utiliser `Temperature 0.0` et le même prompt.

## Validation contre Hugging Face

Le runtime local reproduit les briques Llama décrites dans `model/config.json`. `transformers` n'était pas installable dans l'environnement de mesure, donc la comparaison tensorielle Hugging Face n'a pas été exécutée ici. Le script facultatif `scripts/compare_hf.py` est fourni. Sur une machine connectée, installer `transformers==4.42.3` puis lancer :

```powershell
python -m pip install "transformers==4.42.3"
$env:PYTHONPATH = "src"
python scripts/compare_hf.py --prompt "The capital of France is"
```

Ne pas interpréter les résultats de ce paquet comme une validation Hugging Face tant que ce contrôle n'a pas été exécuté.

## Tests

```powershell
$env:PYTHONPATH = "src"
python -m unittest discover -s tests -v
```

8 tests doivent réussir. Ils couvrent le chargement, le tokenizer, l'index, les bornes réelles, la comparaison dense/hybride et un cas synthétique où Branch-and-Bound peut effectivement élaguer.

## Interprétation importante

Le taux de fallback de 100 % sur SmolLM2 n'est pas caché : c'est la conclusion expérimentale. Le code conserve la correction en revenant à la tête dense lorsque les bornes ne permettent pas de certifier un sous-ensemble utile. Les résultats ne démontrent donc aucune économie de calcul sur ce checkpoint.

## Audit et intégrité

- `reports/archive_audit.json` documente l'archive RAR reçue, l'empreinte des poids et les paramètres du checkpoint.
- `reports/benchmark_cpu.json` contient les mesures brutes comparatives ; `reports/cluster_scale_sweep.json` et `reports/embedding_spectrum.json` contiennent les diagnostics supplémentaires.
- `MANIFEST_SHA256.txt` permet de vérifier les fichiers du projet avec `python tools/verify_manifest.py`.
- Si le ZIP est distribué en plusieurs morceaux, utiliser le guide `ASSEMBLY_GUIDE_FR_EN.md` et les scripts d'assemblage fournis avec les morceaux.
