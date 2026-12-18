# Rapport expérimental — SmolLM2-135M-Instruct + eLLM DDD/PCH/Branch-and-Bound

**Verdict : objectif de réduction de 50 % non atteint sur ce checkpoint.** Le mécanisme hybride a été appliqué au vrai fichier de poids fourni, comparé à la tête de sortie dense du même runtime, et le résultat est négatif en calcul et en latence. Le repli exact préserve les sorties, mais il annule l'économie attendue.

## 1. Modèle réellement testé

Le RAR5 fourni a été extrait avec succès. Il contenait le checkpoint local `SmolLM2-135M-Instruct` : configuration, poids `model.safetensors`, tokenizer BPE, configuration de génération et métadonnées d'entraînement.

| Propriété | Valeur observée |
|---|---:|
| Architecture indiquée | `LlamaForCausalLM` |
| Couches | 30 |
| Dimension cachée | 576 |
| Vocabulaire | 49 152 tokens |
| Têtes Q / KV | 9 / 3 |
| Dimension intermédiaire MLP | 1 536 |
| Précision des poids fournis | bfloat16 |
| Embeddings entrée/sortie | partagés (`tie_word_embeddings=true`) |
| Taille de `model.safetensors` | 269 060 552 octets |
| SHA-256 des poids | `5af571cbf074e6d21a03528d2330792e532ca608f24ac70a143f6b369968ab8c` |

Les poids du modèle ne sont pas réentraînés, modifiés ni quantifiés dans cette expérience. L'index de clusters est un artefact auxiliaire calculé à partir de la matrice d'embedding fournie.

## 2. Méthode implémentée

La tête de sortie standard est la projection linéaire des états cachés sur la matrice d'embedding partagée :

\[
  z = W h, \qquad W \in \mathbb{R}^{49152\times576}.
\]

Le mécanisme hybride comporte quatre opérations :

1. **DDD** calcule des vues lexicales de contexte, sémantique, morphologique, structurelle et rythmique à partir des derniers tokens et de leurs embeddings.
2. **PCH-R** sélectionne certaines vues et ordonne des clusters de vocabulaire à examiner en priorité. Ces propositions ne déterminent jamais le token final.
3. **Branch-and-Bound** utilise des bornes supérieures de boîte coordonnées par cluster. Pour un cluster `c` et un état `h`, la borne géométrique est :

   \[
   U_c(h)=\sum_j \max(h_j\,lo_{c,j},\;h_j\,hi_{c,j}) + \epsilon.
   \]

   Les bornes sont calculées dans les 576 dimensions originales, pas dans l'espace réduit qui a servi uniquement à construire la partition. Le terme de marge utilisé par le code est `0.02 * max(1, abs(bound)) + 0.001`.

4. **Rescoring exact** calcule les logits des tokens visités avec les vraies lignes bfloat16 de `W`. La recherche ne s'arrête que si la plus grande borne de tous les clusters non visités est strictement inférieure au k-ième logit exact. Si presque tous les clusters restent actifs, le moteur bascule vers la tête dense complète : c'est un repli exact, non un résultat approché.

L'index a été construit par projection aléatoire en 12 dimensions, puis Lloyd/k-means sur cette représentation réduite. Cette projection ne participe pas à la preuve : `lo` et `hi` sont mesurés sur les poids d'origine.

## 3. Résultats principaux

Évaluation sur cinq prompts anglais, top-1, top-5 et top-40, soit 15 cas. Le benchmark de génération compare aussi quatre tokens gloutons sur le même runtime et le même cache KV.

| Indicateur | Baseline dense | Hybride |
|---|---:|---:|
| Accord ordonné top-1 / top-5 / top-40 | référence | 15/15 cas identiques |
| Différence maximale des logits retournés | référence | 0,0 (car repli dense) |
| Taux de repli dense | — | 100 % des cas testés |
| Tokens exactement scorés en moyenne, réévaluation des graines comprise | 49 152 | 49 747 |
| Temps médian tête top-40 | 13,68 ms | 31,85 ms |
| Rapport de latence hybride / baseline | 1,00× | 2,33× |
| Génération gloutonne de 4 tokens | 2 062,7 ms | 2 332,9 ms |

La génération test a produit le même résultat dans les deux voies : `the city of Paris` (IDs `[260, 2240, 282, 7042]`). L'égalité provient du repli sur la tête dense ; elle ne prouve pas que la recherche a éliminé des opérations.

## 4. Calculs et ressources

Un MAC est ici un multiply-accumulate. Les comptes sont analytiques, pas issus de compteurs matériels.

| Estimation par token décodé | Baseline | Hybride |
|---|---:|---:|
| Tête de sortie dense | 28 311 552 MACs | — |
| Tête hybride, proposeur/borne/rescoring compris | 28 311 552 MACs | env. 29 539 008 MACs |
| Projections backbone estimées | 106 168 320 MACs | identiques |
| Total projections estimées | 134 479 872 MACs | env. 135 707 328 MACs |
| Réduction nette estimée | — | **−0,91 %** (légère hausse du calcul) |

Le calcul hybride de tête est estimé comme les lignes rescorrées (incluant le travail initial des clusters graines) plus les opérations de vues DDD/PCH et de bornes `6 × K × D`. La construction de l'index hors ligne est exclue de ce compte par token et rapportée séparément.

La tête dense représente environ **21,05 %** des MACs de projection estimés du modèle pour un token de décodage. Même une réduction hypothétique de 50 % de cette tête ne donnerait qu'environ **10,5 %** de réduction sur ces projections combinées, avant les opérations d'attention et les autres coûts. Le remplacement de la seule tête ne peut donc pas apporter 50 % de réduction globale sur ce modèle par simple arithmétique.

| Ressource observée | Valeur |
|---|---:|
| Environnement | Linux x86_64, Intel Xeon Platinum 8573C exposé à 3 CPU logiques |
| Runtime | Python 3.13.5, PyTorch 2.10.0+cpu |
| GPU / CUDA | aucun |
| Threads PyTorch du benchmark | 4 |
| RSS après chargement et benchmark | ~553,3 Mio |
| Pic RSS du processus (borne max des interfaces mesurées) | ~553,3 Mio |
| Construction de l'index 256 clusters, 12 itérations | ~8,29 s (hors chargement du modèle) |

Les temps sont propres à cet environnement CPU partagé et ne doivent pas être extrapolés à un GPU ou à un PC Windows différent. Les mesures baseline/hybride de tête utilisent les mêmes états cachés déjà calculés, donc elles isolent le coût de la sortie. La mesure de génération inclut le backbone, le cache KV et la tête.

## 5. Pourquoi la recherche n'a-t-elle pas économisé 50 % ?

La borne reste très lâche pour la géométrie de la matrice d'embedding de SmolLM2. Pour le prompt `The capital of France is` et le seuil exact top-40 observé (logit k-ième ≈ 10) :

| Nombre de clusters | Clusters dont la borne reste au-dessus du seuil | Fraction vivante |
|---:|---:|---:|
| 256 | 256 / 256 | 100 % |
| 512 | 512 / 512 | 100 % |
| 1 024 | 1 019 / 1 024 | 99,51 % |

Le diagnostic spectral de `W` confirme que sa masse n'est pas concentrée dans un très petit rang : un rang 4 ne capture qu'environ 53,1 % de l'énergie de Frobenius ; le rang 288 en capture environ 83,8 %. Cela ne prouve pas à lui seul la qualité de classement top-k, mais explique pourquoi une proposition de très faible rang ne suffit pas à garantir des bornes serrées.

Le système active donc le garde-fou de repli dense dès que le seuil des clusters graines laisse au moins 75 % des clusters non visités encore admissibles. Ce choix évite de lancer des centaines de petites projections qui seraient plus lentes que la tête dense. Il protège l'exactitude ; il n'améliore pas le coût.

## 6. Intégrité et limites de validation

- Le fichier RAR5 a été lu et extrait jusqu'à la fin sans erreur de lecture signalée par libarchive.
- Les poids sont des `safetensors` et ont été chargés sans erreur ; 272 tenseurs étaient présents.
- Le hash des poids est reporté ci-dessus et l'index vérifie qu'il est construit pour la même matrice d'embedding.
- 8 tests automatisés passent, dont partition complète, couverture des bornes sur un état réel, équivalence dense/hybride, génération et test synthétique où Branch-and-Bound élague effectivement.
- Les tests d'équivalence SmolLM2 montrent le même résultat parce que le modèle déclenche le repli dense.

**Limite importante :** PyPI et le réseau sortant étaient inaccessibles dans l'environnement de mesure. `transformers` n'a donc pas pu être installé et le runtime local Llama écrit pour ce projet n'a pas pu être comparé ici, tensoriel par tensoriel, à Transformers 4.42.3. Le runtime implémente l'architecture Llama présente dans `config.json` (RoPE, GQA, RMSNorm, SwiGLU, poids partagés), mais cette validation croisée reste à exécuter sur une machine pouvant installer Transformers. Le baseline et l'hybride du rapport utilisent exactement le même runtime local.

## 7. Conclusion

Le mécanisme DDD/PCH + Branch-and-Bound a bien été adapté et exécuté sur le checkpoint SmolLM2 fourni. Il préserve les résultats en revenant au calcul standard lorsque les bornes sont trop larges. **Il ne réalise pas l'objectif de −50 % : il augmente le temps médian de calcul de la tête de 2,33× et le coût estimé de projections d'environ 0,91 %.**

La conclusion technique n'est pas que l'idée est impossible en général, mais que cette borne de cluster sur l'espace d'embeddings de ce checkpoint est insuffisante. Une recherche future devrait commencer par une borne mieux adaptée à la géométrie réelle des embeddings ou par une accélération matérielle/quantifiée mesurée séparément, sans confondre économies de MACs, de bande passante et de latence.

## 8. Portée exacte du terme « certifié »

La borne géométrique est calculée en FP64 sur les intervalles des coordonnées d'embeddings. Le code ajoute une marge d'ingénierie (`2 % × max(1, |borne|) + 0,001`) pour tenir compte des arrondis bfloat16. Cette marge n'est pas une preuve formelle d'erreur d'arrondi valable pour tous les backends matériels. Dans les 15 cas SmolLM2 rapportés ici, cette réserve ne change pas le constat : le moteur a systématiquement utilisé le repli dense complet, donc les top-k observés sont ceux de la référence dense locale. Avant d'affirmer une certification numérique indépendante du backend dans un cas où des clusters seraient réellement élagués, il faut établir et tester une borne d'erreur flottante adaptée au backend ciblé.
