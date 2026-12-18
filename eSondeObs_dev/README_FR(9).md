# SondeOps LLM Research 2.0 — SmolLM2-135M-Instruct

**Livraison de recherche reproductible — 17 décembre 2026**

Ce dépôt étudie l'application des formalismes DDD/PCH/PCM à la recherche certifiée du top-k de la tête de sortie de SmolLM2-135M-Instruct, puis profile les cibles MLP, attention et KV cache.

## Verdict en une phrase

La double vue DDD globale + locale réduit le nombre de tokens rescorrés (Q64/E16 : 83,33 % encore nécessaires sur 71 positions), mais son coût MAC et sa latence restent supérieurs au calcul dense. **Aucune réduction de 50 % n'est démontrée ; aucune optimisation prête à l'emploi n'est revendiquée.**

## Contenu

- `model/` : poids complets `model.safetensors`, tokenizer, configuration et licence fournie.
- `theory_sources/` : sources théoriques originales DDD, PCH, PCM et eLLM.
- `source_reference/` : audit des sources et références de l'application SondeOps.
- `src/sondeops_research/` : runtime PyTorch local, référence dense, bornes certifiées, DDD, PCH, DAS global/local, MIPS adaptatif, sweeps, profiler Transformer et diagnostics MLP (oracle + borne par normes).
- `indices/` : partition K-means-256 construite à partir du checkpoint fourni.
- `tests/` : 14 tests automatisés de propriétés mathématiques, de recherche exacte et de borne MLP.
- `reports/` : mesures JSON, sorties par position, données de profil et un sweep explicitement incomplet.
- `docs/` : formalisation, classement, protocole et cartographie des coûts, en français et en anglais.

## Résultats principaux

| Méthode | Positions | Tokens rescorrés | Variation MAC tête | Exact top-k certifié |
|---|---:|---:|---:|---|
| Double vue Q32/E16 | 71 | 86,27 % | +3,09 % de coût | 100 % |
| Double vue Q64/E16 | 71 | 83,33 % | +5,48 % de coût | 100 % |
| Covariance jointe α=0,5 | 24 | 98,85 % | +22,09 % de coût | 100 % |
| Covariance jointe α=1 | 24 | 88,66 % | +11,69 % de coût | 100 % |
| MIPS query-PCA rang64 | 8 | 87,54 % | ~2,28 % économisés estimés | 100 % |

Ces nombres sont des mesures de recherche de la tête, pas des gains de génération entière. Le résultat MIPS à 8 positions est un criblage préliminaire, non un gain confirmé. Tous les MAC sont analytiques, pas des compteurs matériels.

Le profil de coût indique, par token, 59,21 % des MAC de projections dans le MLP, 19,74 % dans les projections attention et 21,05 % dans la tête. Le profil MLP est un diagnostic oracle qui calcule d'abord toutes les activations. Une ablation locale (480 positions token-couche) et une borne par normes sont incluses : la première ne permet pas d'économiser gate/up, la seconde est sûre mais trop large. Le profil attention ne couvre que des prompts courts de 6 à 14 tokens.

## Installation Windows

Python 3.13 x64 recommandé. Ouvrir PowerShell à la racine du dossier :

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\scripts\install_windows.ps1
.\scripts\test_windows.ps1
```

Le modèle et le tokenizer sont locaux. L'installation peut télécharger les dépendances Python manquantes. Aucune connexion réseau n'est utilisée pour charger ou exécuter le modèle.

## Reproduction

```powershell
.\.venv\Scripts\python.exe -m unittest discover -s tests -v
.\.venv\Scripts\python.exe scripts\verify_checkpoint.py
.\.venv\Scripts\python.exe scripts\check_profile_invariance.py
.\.venv\Scripts\python.exe src\sondeops_research\query_view_sweep.py --output reports\query_view_all_positions_q64e16.json --max-eval 71 --query-ranks 64 --local-max-ranks 16
.\.venv\Scripts\python.exe src\sondeops_research\transformer_cost_profile.py --output reports\transformer_cost_profile.json
```

Les commandes détaillées et les protocoles sont dans `docs/PROTOCOL_FR_EN.md`.
Le guide bilingue `ASSEMBLY_GUIDE_FR_EN.md` explique la reconstitution de l’archive scindée.

## Limites reconnues

- Runtime Llama local PyTorch/safetensors ; `transformers` n'était pas installable dans l'environnement hors ligne. Aucune comparaison tensorielle Hugging Face n'est revendiquée.
- Les mesures ont été effectuées sur CPU Linux ; aucun test sur GPU ni PC Windows physique n'est revendiqué.
- Aucun wattmètre ni compteur énergie n'était disponible.
- Le sweep complet covariance sur 71 positions a été interrompu ; `reports/joint_local_sweep.json` est marqué `complete=false`.
- Le rapport `reports/profile_invariance.json` vérifie que le mode instrumentation ne modifie pas bit à bit la sortie sur un prompt test.
- Aucun résultat négatif ou interrompu n'est supprimé des rapports.

## Licence et provenance

Les poids et le tokenizer sont ceux de l'archive utilisateur SmolLM2-135M-Instruct ; consulter `model/LICENSE-APACHE-2.0.txt` et les notices fournies avec le modèle. Les sources théoriques sont les documents de recherche fournis par l'utilisateur. Les nouveaux scripts de recherche sont inclus dans le dépôt.
