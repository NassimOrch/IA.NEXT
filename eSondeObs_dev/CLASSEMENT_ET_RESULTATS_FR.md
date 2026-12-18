# Classement des hypothèses et synthèse des résultats

## Verdict global

Aucune méthode étudiée ne réalise une réduction d'au moins 50 % des MACs de la tête, encore moins une réduction de 50 % du coût total ou de la latence du LLM. La meilleure sélectivité robuste observée est Q64/E16 : 83,33 % des tokens restent à rescorrer sur 71 positions. Cette configuration consomme néanmoins environ 5,48 % de MACs de tête supplémentaires et utilise 130,9 MB d'index.

## Classement — recherche de la tête

1. **DAS global/local Q64/E16** — meilleure réduction du nombre de tokens exacts à rescorrer sur les 71 positions (16,67 % éliminés), certification et top-1/5/40 ordonnés à 100 %. Mais coût supérieur, latence médiane ~207 ms et index ~124,8 MiB. Meilleur candidat de recherche, pas un gagnant opérationnel.
2. **MIPS adaptatif query-PCA rang 64** — sur 8 positions, ~87,54 % de candidats et ~2,28 % de MACs estimés économisés, exact/certifié. Trop peu de positions pour conclure ; presque 7/8 du vocabulaire reste rescorré.
3. **Covariance conjointe query/embedding** — sur 24 positions, alpha 1: 88,66 % candidats et 11,69 % de MACs supplémentaires ; alpha 0,5 : 98,85 % candidats et 22,09 % de MACs supplémentaires. Rejetée en l'état.
4. **DDD fibres discrètes** — 96,38 % des tokens rescorrés, 6,27 % de MACs supplémentaires, screen seulement.
5. **K-means / sous-espaces / AABB / sphères / arbre hiérarchique** — presque totalité du vocabulaire toujours admissible. Aucun avantage constaté.
6. **Seeds PCH seuls** — petit accroissement du nombre exact de candidats (Q32/E16 et Q64/E16). Pas d'effet utile démontré.

## Classement — zones du Transformer

1. **MLP contextuel** : meilleure priorité à étudier, part de 59,21 % des MACs de projection. Les profils d'activation sont encourageants mais utilisent toutes les activations complètes ; la prédiction cheap et la certification de l'erreur de bout en bout ne sont pas encore implémentées.
2. **Attention pour contextes longs** : potentiel sur le coût quadratique en longueur, mais le corpus actuel (6–14 tokens) ne permet pas de conclure. La suppression de clés est généralement approximative à cause de la normalisation softmax.
3. **KV cache** : utile surtout pour mémoire/bande passante. Taille théorique BF16 : 22,5 KiB par token et par séquence, avant overhead.
4. **LM Head** : certification exacte possible, mais part de 21,05 % des projections seulement et résultats non rentables sur SmolLM2.

## Observations expérimentales conservées

- Le premier résultat Q32/E16 sur 4 positions (~50,13 % candidats) était trompeur ; sur 24 positions, la moyenne passe à 88,03 % et, sur toutes les 71 positions, à 86,27 %.
- Q64/E16, testé sur les mêmes 71 positions, rescrore en moyenne 83,33 % des tokens.
- La joint covariance complète sur 71 positions n'a pas terminé. Son rapport est marqué `complete=false` et n'est pas utilisé comme un balayage fini.
- La covariance alpha 0,5/1 est un criblage complet limité à 24 positions, pas une validation finale.
- PCH est un routeur/proposeur, jamais un certificat ; les seeds ajoutés n'ont pas amélioré la sélectivité.
- Tous les chiffres MAC sont des estimations analytiques. Aucun compteur matériel ni compteur énergie n'était disponible.
