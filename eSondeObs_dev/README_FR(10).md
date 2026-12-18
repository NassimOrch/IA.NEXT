# SondeOps LLM Research 3.0 — SmolLM2-135M-Instruct

**Livraison de recherche reproductible — 17 décembre 2026**

Cette version approfondit deux mécanismes : (A) la recherche top-k certifiée par vues DDD/PCH complémentaires et (B) la sélection contextuelle de neurones SwiGLU/MLP. Elle reprend le checkpoint fourni et les sources théoriques originales conservées dans le dépôt.

## Verdict

- **Multi-vues :** la vue query-hidden seule certifie le top-40 ordonné sur 30 contextes et économise environ 7,52 % des MAC estimés de la tête. La vue embedding et la vue locale DDD n'apportent aucun élagage supplémentaire. La recherche est toutefois environ 3,9 fois plus lente que le produit dense sur le CPU mesuré.
- **Sélection MLP :** le prédicteur contextuel réduit les MAC arithmétiques estimés, mais l'erreur locale et sa propagation dans le Transformer changent fortement les logits. Sur quatre prompts tenus à l'écart, le top-40 final n'est identique dans aucun des réglages testés. Le sélecteur est 7 à 17 fois plus lent dans le test descriptif (une mesure par prompt, quatre prompts ; pas un benchmark de latence steady-state).
- **Conclusion :** aucun gain de coût ou de latence de bout en bout n'est validé. Aucune réduction de 50 % n'est revendiquée.

Les résultats consolidés, formalismes, limites et tableaux sont dans [`docs/RESEARCH3_RESULTS_FR.md`](docs/RESEARCH3_RESULTS_FR.md) et [`docs/RESEARCH3_RESULTS_EN.md`](docs/RESEARCH3_RESULTS_EN.md).

## Contenu du dépôt

- `model/` : checkpoint `model.safetensors`, tokenizer, configuration et licence fournie.
- `theory_sources/` : sources originales DDD, PCH, PCM et eLLM.
- `source_reference/` : audit et extraits de référence SondeOps.
- `src/sondeops_research/` : runtime local, bornes certifiées, vues DDD, routage PCH, prédicteurs MLP et sélecteur runtime expérimental.
- `scripts/` : expériences reproductibles, vérification du checkpoint, installation et tests Windows/Linux.
- `artifacts/` : poids des prédicteurs de calibration rang 16 et 64 (ils ne remplacent pas le checkpoint LLM).
- `indices/` : index de partition du vocabulaire.
- `reports/` : résultats JSON, incluant les expériences incomplètes explicitement marquées.
- `tests/` : 24 tests automatisés.
- `docs/` : documentation scientifique française et anglaise.

## Environnement mesuré

Python 3.13.5, PyTorch 2.10.0+cpu, NumPy 2.3.5, safetensors 0.7.0, CPU, un thread de calcul. Le runtime Llama est une implémentation locale PyTorch/safetensors. `transformers` n'était pas disponible hors ligne ; aucune équivalence avec une version officielle Hugging Face n'est revendiquée.

## Installation Windows

À la racine après extraction :

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\scripts\install_windows.ps1
.\scripts\test_windows.ps1
```

L'installation peut nécessiter un accès Internet pour installer les dépendances Python. Les poids du modèle restent locaux.

## Reproduire les expériences principales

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

La reproductibilité exacte des latences dépend du CPU, de la version BLAS et du système. Les rapports livrés sont les mesures exécutées dans l'environnement Linux CPU décrit plus haut.

## Vérification de la livraison

```powershell
.\.venv\Scripts\python.exe scripts\verify_checkpoint.py
.\.venv\Scripts\python.exe scripts\verify_artifacts.py
.\.venv\Scripts\python.exe scripts\verify_manifest.py --verify
```

Consulter `ASSEMBLY_GUIDE_FR_EN.md` pour reconstituer l'archive divisée.

## Limites reconnues

- Aucune mesure GPU, énergétique, wattmètre ou Windows physique.
- Les prompts de test sont courts ; pas de revendication long-contexte.
- Les MAC sont des estimations analytiques de projections, pas des compteurs matériels.
- La multi-vue est certifiée mais plus lente que le dense.
- Le sélecteur MLP est approximatif, sans certificat déterministe, et modifie les logits.
- Les rapports `complete=false` sont conservés comme traces d'expériences interrompues et ne sont pas utilisés pour soutenir les conclusions.
