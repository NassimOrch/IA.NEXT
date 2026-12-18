# Formalisation mathématique — SondeOps LLM Research 2.0

Version de recherche : 2026-12-17  
Modèle : SmolLM2-135M-Instruct fourni par l'utilisateur  
Statut : formalismes exécutables et validés sur propriétés synthétiques ; aucune réduction de 50 % n'est démontrée sur le modèle complet.

## 1. Objet exact de l'étude

Le checkpoint possède un vocabulaire de 49 152 tokens, une dimension cachée de 576, 30 couches, une MLP SwiGLU de largeur 1 536 et des embeddings partagés entre entrée et tête de sortie. Pour l'état caché final `h`, le logit du token `i` est :

\[
s_i = h^\top e_i,\qquad i\in\{1,\ldots,V\},\quad V=49\,152.
\]

Il n'y a pas de biais de tête distinct dans le checkpoint testé. La recherche vise le `top-k` ordonné des `s_i` et non une génération linguistique différente. La référence numérique des expériences de recherche convertit les poids BF16 et l'état caché BF16 en FP64 avant le produit scalaire. « Exact » signifie donc exact par rapport à cette référence FP64 sur les valeurs BF16 effectivement chargées, avec une marge numérique conservatrice dans les bornes. Ce n'est pas une affirmation d'équivalence bit à bit avec toutes les implémentations GEMM BF16 possibles.

## 2. Contrat de certification Branch-and-Bound

Soit une partition du vocabulaire en fibres/clusters `C`. Pour chaque fibre, on calcule une borne supérieure admissible :

\[
U(C,h)\geq \max_{i\in C} h^\top e_i.
\]

On calcule exactement des scores pour des tokens amorces (seeds). Si `tau_k` est le k-ième meilleur score exact courant, une fibre n'est éliminée que si :

\[
U(C,h)<\tau_k.
\]

L'inégalité est stricte afin de traiter les égalités de façon conservatrice. La certification finale exige que toutes les fibres non visitées aient une borne strictement inférieure au k-ième score exact final. Sinon, la recherche continue ou rescrore le reste. Aucun score approximatif ni routage PCH n'est autorisé à certifier une élimination.

Le contrat PCM associé consigne : référence, bornes, seuil, fibres éliminées, tokens rescorrés, coût des vues, éventuel repli dense, et statut de certification. Une sortie identique après repli dense n'est pas un succès d'optimisation.

## 3. Instanciation des théories originales

### 3.1 DDD : empreintes, fibres et raffinement

Une vue DDD de niveau `ell` est une application d'observation :

\[
\Phi_\ell : \mathcal V \to \mathcal F_\ell.
\]

Elle définit une relation d'indiscernabilité relative à cette vue :

\[
i\sim_\ell j\iff \Phi_\ell(i)=\Phi_\ell(j).
\]

Une empreinte emboîtée ajoute de l'information quand le niveau augmente. Le raffinement requis est :

\[
\ell_2\geq\ell_1\implies (i\sim_{\ell_2}j\Rightarrow i\sim_{\ell_1}j).
\]

Les classes d'équivalence sont les fibres du moteur de recherche. Cette équivalence est relative à l'empreinte, pas une équivalence sémantique entre tokens. Les mesures réelles montrent que les empreintes de grande dimension produisent presque toutes des singletons : dimension 16, 49 139 fibres uniques sur 49 152 tokens. Cela les rend peu utiles comme partition grossière. Une empreinte volontairement coarsifiée (dimension 4, échelle 0,5) forme 4 863 fibres, mais laisse encore 96,38 % des tokens à rescorrer et ajoute du calcul.

### 3.2 PCH : routage variationnel, pas preuve d'exclusion

PCH calcule une valeur réduite/proximale entre vues ou contextes et choisit une route ou des seeds. Dans ce projet, le routage affine variationnel est un mécanisme de proposition uniquement. Il peut ordonner des fibres et ajouter des seeds, mais il ne peut pas réduire l'ensemble certifié sans une borne supérieure indépendante.

La comparaison observée sur 71 états cachés : avec Q32/E16, les seeds PCH font passer la fraction rescorrée de 86,27 % à 86,43 % et ajoutent environ 4,39 ms de routage médian. Avec Q64/E16, la fraction rescorrée passe de 83,33 % à 83,53 %. PCH seul n'améliore donc pas la sélectivité dans cette instanciation.

### 3.3 PCM : contrats, budgets et traçabilité

Chaque transformation est enregistrée comme un contrat :

- **précondition** : index construit sur le checkpoint exact, dimensions déclarées, calibration séparée du test ;
- **invariant** : chaque borne est supérieure ou égale au score exact de tout élément de sa fibre ;
- **postcondition** : `top-k` ordonné égal à la référence, ou repli déclaré ;
- **budget** : MACs de proposition + bornes + rescoring, latence, mémoire de l'index ;
- **trace** : paramètres, hash du checkpoint, graines, contextes et résultats par contexte.

Le passage des tests prouve les invariants testés, pas l'utilité opérationnelle ni une réduction de latence.

## 4. Familles de bornes testées

### 4.1 Boîte AABB

Pour les bornes coordonnées `l_C`, `u_C` d'une fibre :

\[
U_{AABB}(C,h)=\sum_j\max(h_j l_{Cj},h_j u_{Cj}).
\]

Cette borne est admissible mais trop large sur les embeddings SmolLM2 testés. Sur les 8 états de la première validation, elle maintient les 256 clusters actifs et rescrore les 49 152 tokens.

### 4.2 Borne sphérique

Pour centre `c_C` et rayon `r_C` :

\[
U_{ball}(C,h)=h^\top c_C+\|h\|_2r_C.
\]

Elle est également admissible et pratiquement non sélective sur ce checkpoint. `min(U_AABB,U_ball)` reste admissible, mais n'a pas créé d'élagage utile.

### 4.3 Arbre hiérarchique

Un arbre regroupe récursivement des fibres ; les bornes d'un nœud enveloppent tous ses descendants. Un nœud n'est éliminé que si sa borne est sous `tau_k`. L'arbre ajoute un niveau de calcul et n'a pas réduit le nombre de tokens rescorrés dans les tests SmolLM2.

### 4.4 Sous-espace global avec résidu

Pour une base orthonormale `U` et `e_i = U z_i + r_i` :

\[
s_i=(U^\top h)^\top z_i + (h-UU^\top h)^\top r_i.
\]

En utilisant une borne résiduelle `rho_i >= ||r_i||` :

\[
U_i(h)=(U^\top h)^\top z_i+\|h-UU^\top h\|_2\rho_i.
\]

La base est orthonormale et les rayons sont calculés hors test. Les projections query-PCA sont les plus utiles, mais les tests réduisent encore seulement une partie modeste des candidats.

### 4.5 Double observateur global/local — DAS

La version globale/local utilise :

- `Q` : sous-espace commun construit à partir des états cachés de calibration uniquement ;
- `E_C` : sous-espace local de la fibre, construit sur les résidus des embeddings après projection hors de `Q` ;
- `U_C=[Q,E_C]`, orthonormal.

Pour une fibre de centre `m_C` :

\[
e_i=m_C+U_Cz_i+r_i,
\]

et une borne de boîte résiduelle :

\[
U_C(h)=h^\top m_C+\operatorname{support}_{Z_C}(U_C^\top h)
+\|h-U_CU_C^\top h\|_2\rho_C.
\]

`support` est calculé sur la boîte englobante des coordonnées `z_i`. Une variante par covariance conjointe choisit `U_C` à partir de :

\[
C_C(\alpha)=\alpha\frac{H_{cal}^\top H_{cal}}{\|H_{cal}\|_F^2}
+(1-\alpha)\frac{X_C^\top X_C}{\|X_C\|_F^2},\quad X_C=W_C-\mu_C.
\]

Cette hypothèse correspond le mieux à l'analogie des deux observateurs. Elle est certifiée mathématiquement, mais n'est pas économiquement rentable sur les contextes testés : Q32/E16 conserve 86,27 % des tokens et coûte 3,09 % de MACs de tête en plus ; Q64/E16 conserve 83,33 % des tokens et coûte 5,48 % de plus. L'index occupe respectivement 79,9 MB et 130,9 MB. PCH-seeding n'améliore pas les résultats.

### 4.6 MIPS approximatif puis certification

Une base `U` produit une approximation de produit scalaire. Les axes sont ajoutés progressivement, selon la pertinence query-conditioned. Pour le sous-ensemble de coordonnées `S` :

\[
\hat s_i=(U_S^\top h)^\top(U_S^\top e_i),
\]

\[
s_i\leq\hat s_i+\|h-U_SU_S^\top h\|_2
\|e_i-U_SU_S^\top e_i\|_2.
\]

Le proposeur peut être approximatif ; l'élimination reste gouvernée par la borne et la certification finale. Le criblage query-PCA rang 64 donne 87,54 % de candidats et environ +2,28 % de MAC économisés sur 8 états (petit échantillon, pas une validation finale). Rang 128 n'améliore pas le coût, environ 7,55 % de MAC en plus.

## 5. Résultats comparatifs et limites

Le coût dense de la tête vaut `V × H = 49 152 × 576 = 28 311 552 MAC` par token. Les MAC sont des estimations analytiques, pas des compteurs matériels.

| Méthode | Échantillon | Candidats rescorrés | Variation MAC tête | Exactitude/certification | Diagnostic |
|---|---:|---:|---:|---|---|
| Dense FP64 | référence | 100 % | 0 % | référence | coût de base |
| AABB / sphère / hiérarchie | 8 états | 100 % | surcoût ~0,5–1,9 % | exact certifié | pas d'élagage |
| MIPS projeté initial | 8 états | 87,53 % | surcoût ~9,93 % | exact certifié | temps médian ~376 ms |
| DDD fibres d=4, delta=0,5 | 8 états | 96,38 % | surcoût ~6,27 % | top-40 contenu | criblage seulement |
| Q32/E16 dual-view | 71 positions | 86,27 % | surcoût ~3,09 % | top-1/5/40 ordonné 100 %, certifié 100 % | pas de gain net |
| Q64/E16 dual-view | 71 positions | 83,33 % | surcoût ~5,48 % | top-1/5/40 ordonné 100 %, certifié 100 % | meilleure sélectivité, coût supérieur |
| covariance jointe α=0,5 | 24 positions | 98,85 % | surcoût ~22,09 % | exact certifié | rejetée |
| covariance jointe α=1 | 24 positions | 88,66 % | surcoût ~11,69 % | exact certifié | rejetée |
| MIPS query-PCA rang64 | 8 positions | 87,54 % | économie estimée ~2,28 % | exact certifié | piste faible, non confirmée |

Le premier criblage Q32/E16 sur quatre positions avait annoncé 50,13 % de candidats. L'évaluation étendue à 24 puis 71 positions a montré que ces premières positions étaient atypiques, notamment les états BOS. Ce résultat préliminaire ne doit pas être cité comme performance représentative.

Un run covariance complète sur 71 positions n'a pas terminé ; le fichier `joint_local_sweep.json` est explicitement `complete=false` et contient uniquement le résultat du premier α. Seul `joint_local_sweep_screen.json` est complet pour α=0,5 et α=1, avec 24 positions. Aucun résultat interrompu n'est traité comme terminé.

## 6. Profil du calcul interne du Transformer

Le profil instrumenté est exécuté sur les 12 prompts de calibration et les 8 prompts held-out, 197 tokens au total, longueur de prompt 6–14 tokens (moyenne 9,85). Il n'exécute aucune suppression.

MACs analytiques des projections par token :

| Bloc | MACs | Part |
|---|---:|---:|
| SwiGLU MLP (gate + up + down), 30 couches | 79,63 M | 59,21 % |
| Projections linéaires attention (Q/K/V/O) | 26,54 M | 19,74 % |
| LM Head partagée | 28,31 M | 21,05 % |

Pour le MLP, le proxy par neurone est `|SiLU(a_j) * b_j| * ||W_down[:,j]||`. La somme des normes proxy est une borne triangulaire supérieure du résidu de sortie MLP si des neurones sont omis. Le profil mesure la fraction moyenne de neurones à garder pour conserver une fraction du total de ce proxy :

| Fraction proxy conservée | Neurones à garder en moyenne | Omission apparente |
|---|---:|---:|
| 90 % | 50,76 % | 49,24 % |
| 99 % | 81,20 % | 18,80 % |
| 99,9 % | 93,28 % | 6,72 % |

Ce profil calcule d'abord toutes les activations puis les classe : c'est un oracle diagnostique, pas une méthode économisant les deux projections gate/up. Il ne prouve pas que l'erreur finale des logits ou le top-k reste inchangé après propagation dans les couches suivantes.

Une ablation oracle MLP supplémentaire a été menée sur 2 prompts held-out (16 tokens au total), sur 30 couches, soit 480 positions token-couche. Elle choisit les neurones après avoir calculé toutes les activations, puis compare la sortie MLP dense à la sortie obtenue avec les seuls neurones conservés :

| Neurones conservés | Erreur relative moyenne de sortie MLP | P95 des moyennes couche/prompt | Erreur relative maximale observée |
|---:|---:|---:|---:|
| 50 % | 9,19 % | 15,64 % | 16,55 % |
| 80 % | 1,60 % | 2,90 % | 3,20 % |
| 90 % | 0,468 % | 0,878 % | 0,963 % |
| 99 % | 0,0099 % | 0,0243 % | 0,0436 % |

Cette ablation confirme une concentration locale des contributions, mais c'est un oracle : il a besoin des activations gate/up complètes pour sélectionner les neurones. Elle ne démontre ni économie gate/up, ni conservation des logits après propagation dans les couches suivantes.

Un second proposeur strictement borné par les normes de poids et la norme d'entrée utilise :

\[
B_j(x)=\max(\|w_{g,j}\|_2\|x\|_2,0.278465)\,\|w_{u,j}\|_2\|x\|_2\,\|W_{down,:,j}\|_2.
\]

Par triangle, la somme des `B_j` des neurones omis borne la norme de la somme de leurs contributions. Sur les mêmes 480 positions token-couche, la borne est admissible (aucune violation), mais elle est trop large : même avec un budget d'omission égal à 0,1 % de la somme des bornes, il faut garder 99,78 % des neurones en moyenne. C'est un baseline mathématique, pas une optimisation.

Pour l'attention, la masse moyenne concentrée dans les 1/2/4/8 plus grands poids vaut respectivement 74,66 %, 87,66 %, 96,26 % et 99,63 %. Mais les prompts mesurés ne font que 6–14 tokens ; ces chiffres ne permettent aucune conclusion fiable sur les contextes longs. Supprimer des clés modifie le dénominateur softmax : la concentration observée n'est pas une preuve d'équivalence exacte.

KV cache BF16 théorique, par séquence :

\[
2\times L\times n_{KV}\times d_{head}\times2\;bytes
=23\,040\;bytes/token.
\]

Cela représente 45 MiB à 2 048 tokens, 180 MiB à 8 192 tokens et 720 MiB à 32 768 tokens, sans allocator ni métadonnées. Le KV cache relève principalement de mémoire/capacité/bande passante, pas directement des MAC du LM head.

## 7. Classement des pistes

### Recherche exacte de la tête

1. **Double vue query-global + fibre locale (DAS)** : la plus forte sélectivité observée sur 71 positions (83,33 % rescorrés) ; elle ne réduit pas encore les MAC ni la latence et réclame jusqu'à 131 MB d'index. À conserver comme meilleur sujet de recherche, pas comme optimisation livrée.
2. **MIPS adaptatif query-PCA + certification** : seul criblage qui montre un petit gain MAC positif (≈2,28 %) sur 8 positions ; échantillon trop petit, candidats encore 87,5 %, et aucune validation multi-prompts étendue.
3. **Covariance query/embedding locale** : mathématiquement valide, mais résultats négatifs sur 24 positions et coût de construction élevé.
4. **DDD fibres discrètes** : utile pour le langage de partitionnement et le raffinement, mais les empreintes actuelles sont soit trop fines (singletons), soit trop larges (résidus élevés).
5. **Partition K-means en sous-espaces, AABB/sphère et hiérarchie** : aucun gain observé, presque toutes les fibres restent admissibles.
6. **PCH seed seul** : testé et légèrement défavorable ; à utiliser pour proposer/ordonner uniquement si une nouvelle preuve de gain apparaît.

### Cibles à l'intérieur du Transformer

1. **MLP contextuel / sélection de neurones** : priorité de recherche, car 59,21 % des MAC de projection mesurés sont dans les MLP. Il faut un prédicteur cheap des neurones et une borne d'erreur propagée jusqu'aux logits, sans calculer les gate/up de tous les neurones.
2. **Attention clairsemée sous long contexte** : potentiel élevé lorsque la longueur augmente ; les données présentes sont trop courtes pour le valider. Il faut contrôler l'erreur de softmax et la contribution des valeurs omises.
3. **KV cache** : priorité pour mémoire et bande passante en long contexte, pas pour réduire les MAC de projection. Une compression quantifiée ou une éviction est généralement approximative ; l'objectif exact doit être défini séparément.
4. **LM Head** : seule cible de calcul exactement certifiée dans ce projet, mais la part théorique est limitée à 21,05 % des MAC de projection et les recherches courantes sont trop coûteuses.

## 8. Protocole à respecter pour les prochains travaux

- Calibration et test séparés par prompt ; aucune statistique de test n'entre dans les bases.
- Résultats par position et par prompt, pas seulement une moyenne.
- Comparer toujours au dense sur les mêmes `h`, dtype et ordre des scores.
- Inclure le coût des projections, des bornes, des seeds et des rescoring dans les MAC.
- Mesurer latence P50/P95 avec warm-up et plusieurs répétitions, plus RSS et mémoire index.
- Séparer coût de prétraitement/indexation et coût amorti par token.
- Un résultat `100 % top-k` ne compte pas comme accélération si tout le vocabulaire a été rescorré.
- Aucune méthode approximate-only ne peut revendiquer certification ; l'échec du certificat déclenche un repli explicite.
- Un gain MAC n'est pas un gain de latence tant que l'implémentation matérielle ne le confirme pas.

## 9. Références externes connexes

- Liu et al., *Deja Vu: Contextual Sparsity for Efficient LLMs at Inference Time*, ICML 2023, PMLR 202. La sparsité contextuelle concerne des ensembles dépendant des entrées et une implémentation matérielle dédiée ; ce travail est adjacent, pas une preuve pour DDD/PCH. https://proceedings.mlr.press/v202/liu23am.html
- Behnam et al., *RocketKV: Accelerating Long-Context LLM Inference via Two-Stage KV Cache Compression*, ICML 2025, PMLR 267. Le travail combine éviction et attention sparse approximative, pour contextes longs. https://proceedings.mlr.press/v267/behnam25a.html
- Shutova et al., *Cache Me If You Must: Adaptive Key-Value Quantization for Large Language Models*, ICML 2025, PMLR 267. Il vise une inférence quasi sans perte selon des métriques de tâche, pas l'égalité exacte des logits token par token. https://proceedings.mlr.press/v267/shutova25a.html
