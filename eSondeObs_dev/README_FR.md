# SondeOps_model_0 — moteur hybride de prédiction du prochain token

**Version livrée : 0.3.0 hybride certifié (CPU).** Cette livraison transforme le mécanisme utile du diagnostic SondeOps en une chaîne autoregressive de prédiction du prochain token. Il s'agit d'un modèle neuronal paramétrique expérimental, pas d'une mémoire, d'un moteur RAG ni d'un LLM généraliste.

## Ce que fait réellement le modèle

À chaque étape, le système prend les tokens du contexte et produit une distribution de continuation :

1. **DDD** construit plusieurs vues numériques du contexte (lexicale, sémantique, morphologique, structurelle et rythmique) et leur état de base.
2. Le réseau causal déjà entraîné calcule les états latents. Une factorisation de rang 1 de la matrice de sortie produit des propositions approximatives pour ces six états.
3. **PCH-R** combine les vues et propose une shortlist de tokens et des régions du vocabulaire à examiner en priorité.
4. La **tête neuronale standard** recalcule les logits exacts des candidats examinés, avec les poids et biais originaux du checkpoint.
5. Un index de 512 clusters fournit des bornes supérieures conservatrices. Le moteur ouvre les clusters pertinents jusqu'à ce que la meilleure borne des régions non visitées soit inférieure ou égale au score exact du k-ième token. La sélection top-k est alors certifiée par rapport à la tête standard. En cas de doute, l'expansion continue ; le code n'accepte pas un résultat approximatif comme résultat exact.
6. **PCM** impose l'ordre et les contrats des composants, et peut produire une trace d'exécution.

La génération répète ce cycle token par token. Elle utilise les poids appris, et non des exemples récupérés.

## Résultats disponibles et limites

Sur 1 800 positions issues des 8 documents de surveillance : accord top-1, top-5 et top-40 de **100 %** avec la tête standard ; 100 % de certificats ; zéro repli complet ; 1 025 tokens rescorrés en moyenne sur 4 093 entrées de vocabulaire possibles.

L'estimation MACs de la **tête de sortie uniquement**, incluant les six projections de proposition, les 512 bornes de clusters et le rescoring exact, est réduite de **52,95 %** par rapport à la projection complète de sortie. Ce n'est pas une réduction de 52,95 % du calcul total du réseau.

Le benchmark CPU de développement est au contraire plus lent : médiane d'environ **5,04 ms** pour l'hybride, contre **1,75 ms** pour la voie de référence tête standard + observation DDD, sur 64 contextes répétés trois fois. La surcharge Python/NumPy, PCH, PCM, des bornes et de la recherche par clusters domine le gain arithmétique. **L'objectif de −50 % de latence totale n'est donc pas atteint.** Ce résultat négatif est conservé dans les rapports.

Ce benchmark provient des 8 documents monitor qui avaient déjà participé à la sélection du checkpoint 0.22. Il s'agit d'une validation de développement, et non d'un test indépendant scellé. Le jeu scellé historique `Next 0.1.2` n'a pas été utilisé.

La qualité linguistique reste limitée : le checkpoint 0.22 est un petit modèle expérimental (832 732 paramètres, vocabulaire BPE de 4 096 tokens, contexte 64). Ses résultats historiques de sélection étaient top-1 22,39 % / top-5 34,83 %, et son test final historique top-1 21,94 % / top-5 33,89 %. Ces chiffres viennent du protocole historique distinct et ne doivent pas être mélangés au test hybride de 1 800 positions.

## Installation sur Windows 10/11

Prérequis : Windows 10/11 64 bits, PowerShell et Python 3.11+ 64 bits. Une connexion est requise pendant l'installation des dépendances ; l'inférence peut ensuite tourner hors ligne.

Ouvrir PowerShell dans le dossier extrait :

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\scripts\install_windows.ps1
.\scripts\test_windows.ps1
```

La première commande crée `.venv`, installe NumPy, SentencePiece, pytest et PyTorch CPU. La seconde vérifie les empreintes, exécute la suite de tests, charge le modèle hybride et lance une génération courte.

Génération :

```powershell
.\.venv\Scripts\python.exe .\scripts\run_hybrid.py --prompt "Le diagnostic commence par l'observation des traces" --tokens 64 --temperature 0.8 --top-k 40 --seed 20261217
```

Mode glouton :

```powershell
.\.venv\Scripts\python.exe .\scripts\run_hybrid.py --prompt "Le mécanisme DDD observe" --tokens 32 --greedy
```

État du modèle :

```powershell
.\.venv\Scripts\python.exe .\scripts\run_hybrid.py --status
```

Trace PCM : ajoutez `--trace`. Le hachage des états intermédiaires n’est effectué que dans ce mode afin de limiter le coût normal d’inférence. Les traces décrivent des étapes techniques, pas une explication fidèle de type raisonnement humain.

## Reproduire les expériences

```powershell
.\.venv\Scripts\python.exe .\scripts\calibrate_hybrid.py
.\.venv\Scripts\python.exe .\scripts\build_hybrid_index.py
.\.venv\Scripts\python.exe .\scripts\evaluate_hybrid.py --limit 1800 --stride 5 --batch-size 24 --candidate-count 128 --growth-batch 32 --latency-contexts 64 --latency-repeats 3 --threads 2
```

Ces scripts recalibrent/reconstruisent les artefacts et réécrivent les rapports correspondants. Gardez une copie des artefacts existants si vous souhaitez conserver la livraison initiale.

## Arborescence

- `src/sondeops_model/` : réseau causal, DDD, PCH, PCM, runtime hybride, tokenizer et entraînement.
- `model/` : checkpoint 0.22, tokenizer, calibration PCH, factorisation rang 1, index de clusters certifiant.
- `scripts/` : installation Windows, génération, calibration, construction d'index, benchmark et intégrité.
- `tests/` : tests du réseau et de la parité, tests hybrides de bornes et d'accord top-k exact.
- `reports/` : évaluations historiques et rapport hybride reproductible.
- `training_data/` : corpus propre qui a effectivement servi à entraîner le checkpoint 0.22.
- `dataset/` : datasets supplémentaires fournis dans l'archive source, conservés mais non concaténés au corpus d'entraînement.
- `provenance/` : sources originales SondeOps 0.2.2, formalismes et documents de recherche sélectionnés.
- `MANIFEST_SHA256.txt` : empreintes des fichiers distribués.

## Ce qui n'est pas revendiqué

Aucun entraînement massif nouveau, aucune compréhension sémantique garantie, aucun gain de latence globale, aucune précision parfaite sur la vérité linguistique et aucune indépendance expérimentale du split monitor ne sont revendiqués. Le modèle n'utilise ni mémoire épisodique, ni base d'exemples, ni recherche documentaire, ni API distante.

Voir `docs/ARCHITECTURE_FR.md`, `docs/RESULTATS_FR.md`, `docs/DATASET_AUDIT_FR_EN.md`, `docs/SCIENTIFIC_LIMITS_FR.md` et leurs versions anglaises.
