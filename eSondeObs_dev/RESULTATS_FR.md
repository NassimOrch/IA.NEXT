# Résultats hybrides SondeOps_model_0 0.3.0

## 1. Protocole effectivement exécuté

- Split : 8 documents `VALIDATION monitor` identifiés par les hashes du checkpoint 0.22.
- Cibles : 1 800 positions ; stride 5 ; graine 20261226.
- CPU PyTorch 2.10.0, 2 threads.
- Proposition : 128 candidats, rang 1, six états DDD, PCH-R.
- Index de certification : 512 clusters.
- Élargissement branch-and-bound : 32 clusters par expansion.

**Limite de protocole :** les 8 documents monitor ont été utilisés pour la sélection du checkpoint 0.22 historique. Ce test ne constitue pas un holdout indépendant. Le jeu scellé historique Next 0.1.2 n'a pas été utilisé. Le chiffre de 1 800 est l'effectif de positions d'évaluation, pas 1 800 documents.

## 2. Comparaison à la tête standard

| Mesure | Référence tête standard | Proposeur DDD/PCH approximatif | Hybride certifié |
|---|---:|---:|---:|
| Positions | 1 800 | 1 800 | 1 800 |
| NLL | 5,53195 | 6,87992 | logits top-k identiques à la référence |
| Top-1 cible | 7,39 % | 1,61 % | décision top-1 identique à la référence |
| Top-5 cible | 24,39 % | 5,44 % | top-5 identique à la référence |
| Accord top-1 avec référence | — | 91,28 % recall avant certificat | **100 %** |
| Accord top-5 avec référence | — | 43,00 % recall avant certificat | **100 %** |
| Accord top-40 avec référence | — | 0,39 % recall avant certificat | **100 %** |

Les scores de recall « avant certificat » mesurent la capacité de la shortlist PCH à contenir seule les tokens de la tête standard. Ils montrent pourquoi la shortlist ne peut pas prendre seule la décision. La recherche géométrique certifiée complète le travail.

## 3. Certification et nombre de scores exacts

| Mesure | Résultat |
|---|---:|
| Certificats obtenus | 1 800 / 1 800 |
| Top-1 / top-5 / top-40 identiques à la tête standard | 100 % / 100 % / 100 % |
| Fallback complet | 0 % |
| Tokens rescorrés exactement en moyenne | 1 025,01 / 4 093 |
| Médiane / p95 des tokens rescorrés | 932 / 1 484 |
| Clusters visités en moyenne | 167,64 / 512 |
| Vues proposées sélectionnées | sémantique 1 050 ; morphologie 546 ; structure 18 ; lexical 0 ; rythme 0 |

Les clusters vides sont interdits à la construction. Les tests automatiques vérifient que les bornes couvrent les scores réels de tous les tokens pour des états aléatoires, et que le top-40 hybride égale le top-40 obtenu par la projection complète de la tête standard.

## 4. Coût arithmétique de la tête de sortie

| Opération proxy | MACs moyens par position |
|---|---:|
| Tête standard complète (4096 × 64) | 262 144 |
| Proposeur rang 1 sur 6 vues | 24 960 |
| Bornes sur 512 clusters (512 × 64) | 32 768 |
| Rescoring standard exact (1 025,01 × 64) | 65 600,68 |
| Total hybride de la tête | 123 328,68 |
| Économie estimée de la tête | **52,95 %** |

C'est un décompte MACs de la tête uniquement, avec les opérations de projection du proposeur, les bornes cluster et le rescoring exact. Il exclut le backbone causal partagé, le coût des fonctions PCH/NumPy qui ne se réduit pas à des MACs, la gestion mémoire, le tri et l'orchestration Python/PCM. Il ne doit pas être nommé « réduction du coût total du modèle ».

## 5. Latence CPU mesurée

64 contextes, 3 répétitions par contexte, warm-up écarté :

| Mesure | Médiane | p95 |
|---|---:|---:|
| Référence standard + observation DDD | 1,753 ms | 2,026 ms |
| Hybride complet | 5,044 ms | 6,260 ms |
| Variation de latence médiane | **+187,68 %** | — |

Le hybride est environ 2,88 fois plus lent en médiane dans ce benchmark CPU. La diminution de calcul de la matrice de sortie n'annule pas encore le coût d'exécution du proposeur, des bornes, du branch-and-bound et de PCM. **Le critère « au moins 50 % moins cher pour la même précision » n'est satisfait que pour la quantité de MACs estimés de la tête, pas pour la latence ni pour le calcul total.**

## 6. Résultats historiques de la variante 0.22

Ces chiffres proviennent d'un protocole de sélection distinct, non du benchmark hybride ci-dessus :

| Mesure | Sélection Next 0.1.2 (17 documents) | Test final historique (10 documents) |
|---|---:|---:|
| Top-1 | 22,39 % | 21,94 % |
| Top-5 | 34,83 % | 33,89 % |
| NLL | 4,9076 | 4,9890 |
| Bits/octet | 2,8314 | 3,0165 |

## 7. Artéfacts de preuve

- `reports/hybrid_evaluation.json` : rapport machine complet.
- `model/hybrid_calibration_report.json` : protocole et valeurs de calibration.
- `model/hybrid_cluster_index_report.json` : statistiques de l'index.
- `tests/test_hybrid_certification.py` : tests de couverture des bornes, exactitude top-k et PCM.
- `MANIFEST_SHA256.txt` : intégrité des fichiers livrés.
