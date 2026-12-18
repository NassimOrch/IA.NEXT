# SondeOps LLM Research 3.0 — résultats consolidés

**Date de consolidation : 17 décembre 2026**  
**Modèle : SmolLM2-135M-Instruct fourni par l'utilisateur**  
**Checkpoint SHA-256 :** `5af571cbf074e6d21a03528d2330792e532ca608f24ac70a143f6b369968ab8c`

## 1. Objet et verdict

Cette phase approfondit deux mécanismes, sans supposer qu'ils sont déjà efficaces :

1. **Discrimination multi-vues DDD/PCH pour la recherche top-k de la tête de sortie.**
2. **Sélection contextuelle de neurones dans les blocs SwiGLU/MLP.**

Le résultat est négatif au sens de l'objectif de déploiement : aucune configuration mesurée n'a simultanément conservé exactement les sorties du modèle et réduit le coût ou la latence de bout en bout. Le travail a néanmoins permis de séparer les pistes mathématiquement certifiables des sélecteurs statistiques, et d'identifier les coûts cachés (projection de la vue, classement, gather, orchestration Python et propagation des erreurs entre couches).

**Aucune réduction de 50 % du coût du LLM complet n'est démontrée.** Les MACs sont des estimations analytiques de projections, pas des compteurs matériels ni une mesure d'énergie.

## 2. Sources théoriques examinées

Les formalismes originaux conservés dans `theory_sources/` ont été relus pour leur rôle réel dans l'expérience :

- `DDD_Base_theorie_des_empreintes_complete_order_5.tex` : distinction, empreintes, fibres d'indiscernabilité et raffinement multi-résolution. Instanciation ici : partitions de vocabulaire, bases globales/locales et vues successives. DDD ne garantit pas que les fibres seront assez sélectives.
- `PCH_route_variationnelle_final_v11.tex` et `PCH_routing_theory_extension.tex` : sélection/routage variationnel entre contextes. Instanciation explorée : arbitrage de vues et sélection conditionnée par le contexte. Aucun gain additionnel robuste du routage PCH n'a été observé dans les tests présentés.
- `PCM_compositionnelle_NG_0.tex` : contrats, composition, contraintes et validation des transformations. Instanciation ici : contrats d'admissibilité des bornes, comptes de MAC explicites, séparation des phases de calibration/test et marquage des expériences interrompues.
- `LLM_PCH_architecture.tex`, `formalise_model_eLLM_v1.tex` et `source_th_emp_llm_v02.tex` : contexte architectural eLLM/eGenBrain. Ces documents motivent les hypothèses, mais ne constituent pas une preuve expérimentale de gain.

Les théories sont donc des outils de formalisation et de conception, pas des certificats de performance.

## 3. Protocole commun et environnement

- Checkpoint original BF16, matrice d'embeddings liée à la tête de sortie.
- Architecture : vocabulaire 49 152 ; dimension cachée 576 ; largeur MLP 1 536 ; 30 couches ; 9 têtes d'attention ; 3 têtes KV.
- Calibration : les huit premiers prompts de `CAL_PROMPTS`.
- Test tenu à l'écart : les quatre premiers prompts de `TEST_PROMPTS` pour les évaluations multi-vues ; les huit premiers prompts de test pour l'évaluation locale du prédicteur, et quatre prompts tenus à l'écart pour la comparaison end-to-end consolidée.
- Le choix de régularisation du prédicteur est fait par validation groupée par prompt à l'intérieur du seul ensemble de calibration, puis le modèle final est réajusté sur les prompts de calibration. Les prompts de test ne sont pas utilisés pour ajuster les bases ou les régularisations.
- CPU uniquement : Python 3.13.5, PyTorch 2.10.0+cpu, NumPy 2.3.5, safetensors 0.7.0 ; un thread de calcul dans les benchmarks rapportés.
- Runtime Llama local PyTorch/safetensors. `transformers` n'était pas disponible hors ligne ; aucune équivalence tensorielle officielle Hugging Face n'est revendiquée.

Les mesures sont issues de prompts courts. Elles ne permettent pas d'inférer les performances sur un long contexte, un GPU, Windows physique ou une charge multi-utilisateur.

## 4. Mécanisme A — discrimination multi-vues DDD/PCH

### 4.1 Problème exact

Pour un état caché final `h` et la matrice d'embeddings de sortie `E`, le logit d'un token `i` est :

\[
s_i(h)=h^\top e_i,\qquad e_i\in\mathbb{R}^{576}.
\]

L'objectif du moteur de recherche est d'obtenir le même top-k ordonné que le produit dense, sans calculer tous les produits scalaires.

### 4.2 Vue globale par sous-espace de requête

Soit `Q` une base orthonormale apprise à partir des états cachés de calibration. On décompose :

\[
h=QQ^\top h+h_\perp,\qquad e_i=QQ^\top e_i+e_{i,\perp}.
\]

Alors :

\[
s_i=(Q^\top h)^\top(Q^\top e_i)+h_\perp^\top e_{i,\perp}
\]

et une borne supérieure admissible est :

\[
U_Q(i\mid h)=(Q^\top h)^\top(Q^\top e_i)+\|h_\perp\|_2\,\|e_{i,\perp}\|_2.
\]

Cette borne est exacte au sens de l'inégalité de Cauchy–Schwarz ; sa sélectivité dépend de la qualité du sous-espace de requête.

### 4.3 Vue issue de la géométrie du vocabulaire

On construit une autre base orthonormale `P` à partir des embeddings :

\[
U_P(i\mid h)=(P^\top h)^\top(P^\top e_i)+
\|(I-PP^\top)h\|_2\,\|(I-PP^\top)e_i\|_2.
\]

La vue est indépendante de la base construite à partir des états cachés. Elle est admissible, mais son admissibilité ne garantit pas qu'elle soit discriminante pour les requêtes réelles.

### 4.4 Vue locale DDD par fibre

Pour une fibre/partition `C`, un centroïde `μ_C`, une base locale orthonormale `R_C`, des coordonnées `z_i=R_C^T(e_i-μ_C)` et un résidu `r_i`, on a :

\[
e_i=\mu_C+R_Cz_i+r_i.
\]

Une borne par fibre peut être écrite :

\[
U_C(h)=h^\top\mu_C+
\|R_C^\top h\|_2\max_{i\in C}\|z_i\|_2+
\|h\|_2\max_{i\in C}\|r_i\|_2.
\]

La borne locale est valable si les rayons sont calculés sur tous les éléments de la fibre avec une marge numérique conservatrice. La borne par token s'obtient en affectant la borne de sa fibre.

### 4.5 Fusion et certification

Si `U_1`, `U_2`, … sont des bornes supérieures admissibles du même logit, alors :

\[
U_{\mathrm{fused}}(i\mid h)=\min_j U_j(i\mid h)
\]

reste une borne supérieure admissible.

Le moteur choisit des graines, les rescoring exactement, obtient un seuil exact provisoire `τ_k`, puis calcule exactement tous les tokens non encore évalués dont la borne est supérieure ou égale à ce seuil. La certification finale exige :

\[
\max_{i\;\mathrm{non\ évalué}}U_{\mathrm{fused}}(i\mid h)<s_{(k)}.
\]

L'inégalité est stricte afin de ne pas éliminer un candidat à égalité avec le seuil. Les tests vérifient l'égalité du top-40 ordonné avec le calcul dense.

### 4.6 Résultat multi-vues indépendant

30 positions tenues à l'écart sur quatre prompts, `Q=32`, base locale `16`, 256 fibres DDD. Résultats de `reports/multiview_independent.json` :

| Vues actives | Fraction moyenne rescorrée | Économie MAC estimée de la tête | Accord top-40 ordonné | Latence médiane recherche |
|---|---:|---:|---:|---:|
| État caché seul | 86,86 % | 7,52 % | 100 % | 57,27 ms |
| Embeddings seuls | 100 % | -5,62 % | 100 % | 58,08 ms |
| Caché + embeddings | 86,86 % | 1,90 % | 100 % | 57,71 ms |
| Caché + local DDD | 86,86 % | -1,33 % | 100 % | 56,52 ms |
| Trois vues | 86,86 % | -6,95 % | 100 % | 56,21 ms |

La vue cachée seule est la meilleure configuration mesurée. Les vues embedding et DDD locale ne retirent aucun candidat supplémentaire sur cet échantillon ; leur coût réduit ou annule l'économie. La vue cachée seule déclenche encore une passe complète sur 83,33 % des positions.

Le benchmark dense `E @ h` a une latence médiane de 14,53 ms (P95 16,56 ms), contre 57,27 ms pour la recherche cachée seule (P95 68,01 ms). Index : environ 53,45 Mo, temps de construction 1,48 s. Les projections de vues sont comptées dans l'estimation MAC en ligne, tandis que la construction d'index et leur stockage sont rapportés séparément ; tri, comparaisons et top-k ne sont pas des MAC et sont néanmoins coûteux en temps CPU.

**Conclusion A :** une borne query-conditioned certifiée économise modestement des MAC de tête dans une minorité de contextes, mais la multi-vue n'ajoute pas de sélectivité et le temps réel reste nettement inférieur au dense. L'hypothèse des deux observateurs n'est donc pas encore confirmée par cette instanciation.

## 5. Mécanisme B — sélection contextuelle des neurones MLP

### 5.1 Définition de la couche

Pour `x` (sortie de la normalisation post-attention), les poids gate `G`, up `U` et down `D` :

\[
a=Gx,\quad b=Ux,\quad f=\operatorname{SiLU}(a)\odot b,\quad y=Df.
\]

La largeur intermédiaire est `N=1536`, la dimension cachée `H=576`.

### 5.2 Prédicteur d'activations contextuel

Sur les activations de calibration, on calcule une base `R∈R^{N×r}` orthonormale et une moyenne `μ_f` :

\[
f\approx\mu_f+Rz.
\]

Un prédicteur ridge estime le code latent à partir de l'entrée normalisée :

\[
\hat z(x)=(x-\mu_x)^\top W+\mu_z,\qquad
\hat f(x)=\mu_f+R\hat z(x).
\]

Les neurones sont classés par un proxy :

\[
q_j(x)=|\hat f_j(x)|\,\|D_{:,j}\|_2.
\]

Les `K` neurones avec les plus grands proxies sont calculés exactement à partir des poids originaux gate/up/down ; les autres contributions sont omises.

### 5.3 Comptabilité du coût

Le coût dense gate/up/down est estimé à `3HN` MAC par token et couche. Le prédicteur coûte `Hr+Nr` MAC ; les projections exactes des canaux retenus coûtent `3HK`. Le ratio de MAC estimé est donc :

\[
\rho_{\mathrm{saved}}=1-\frac{Hr+Nr+3HK}{3HN}.
\]

Ce compte n'inclut pas les coûts non-MAC du top-k, du gather, des conversions, ni les effets de cache. Il ne constitue pas une mesure de latence.

**Aucune certification déterministe n'existe pour le prédicteur appris.** Les erreurs présentées ci-dessous sont des mesures empiriques sur des données tenues à l'écart.

### 5.4 Qualité locale MLP

Rapports `mlp_predictor_rank16_4prompts.json` et `mlp_predictor_rank64_4prompts.json` : 720 observations token-couche (24 positions échantillonnées sur quatre prompts, 30 couches). La fraction de neurones conservés est imposée ; le classement prédit est comparé à la sortie MLP dense calculée après sélection, ainsi qu'à un oracle de contribution.

| Rang du code | Neurones gardés | MAC MLP économisés estimés, prédicteur inclus | Erreur locale moyenne relative | P95 erreur locale | Rappel moyen du top neurones oracle |
|---:|---:|---:|---:|---:|---:|
| 16 | 50 % | 48,73 % | 40,38 % | 64,68 % | 59,12 % |
| 16 | 70 % | 28,67 % | 30,20 % | 50,24 % | 73,85 % |
| 16 | 80 % | 18,71 % | 24,32 % | 40,85 % | 82,03 % |
| 64 | 50 % | 44,91 % | 35,93 % | 62,41 % | 62,71 % |
| 64 | 70 % | 24,86 % | 26,79 % | 48,02 % | 75,44 % |
| 64 | 80 % | 14,89 % | 21,69 % | 40,72 % | 82,75 % |

L'économie locale potentielle s'accompagne d'une erreur locale élevée. Le rang 64 améliore l'erreur, mais augmente le coût du prédicteur et réduit l'économie MAC.

### 5.5 Effet dans le Transformer complet

Le runtime utilise les poids fournis ; le prédicteur est entraîné uniquement sur les huit prompts de calibration. Les quatre prompts de test suivants sont distincts et sont évalués dans toutes leurs positions :

- `Climate change affects coastal cities through` (7 tokens)
- `To debug a Python program, first inspect` (9 tokens)
- `The history of ancient Rome includes` (7 tokens)
- `A healthy ecosystem depends on interactions between` (8 tokens)

Total : 31 positions d’entrée par exécution. Il s’agit d’une comparaison teacher-forced : le dense et le sélecteur reçoivent exactement les mêmes IDs de tokens ; ce n’est pas une génération autorégressive libre où les tokens modifiés seraient réinjectés. Les logits vocabulaire sont comparés à chaque position. Les taux d’accord et erreurs moyens sont agrégés avec une pondération par le nombre de positions de chaque prompt. Mesures de `reports/mlp_end_to_end_*_4prompts.json` :

| Rang / conservation | Économie estimée de l'ensemble des MAC de projections* | Accord top-1 | Top-5 ordonné exact | Top-40 ordonné exact | Erreur relative L2 des logits | KL moyenne | Latence dense médiane | Latence sélecteur médiane |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 16 / 50 % | 28,85 % | 32,26 % | 0 % | 0 % | 41,21 % | 1,330 | 66,23 ms | 462,45 ms |
| 64 / 80 % | 8,82 % | 70,97 % | 3,23 % | 0 % | 19,73 % | 0,378 | 63,37 ms | 848,82 ms |
| 64 / 90 % | 2,88 % | 87,10 % | 12,90 % | 0 % | 13,56 % | 0,162 | 62,51 ms | 1 030,19 ms |
| 64 / 95 % | -0,09 % | 90,32 % | 9,68 % | 0 % | 8,08 % | 0,074 | 65,01 ms | 1 085,37 ms |

`*` Les MAC de projections incluent les projections attention, MLP et tête de sortie. Ils excluent le produit attentionnel QK/AV, les non-linéarités, les normalisations, l'embedding lookup et les opérations mémoire. La baisse agrégée est donc une mesure de projections, pas du coût total d'inférence.

Le sélecteur est environ 7,0× à 16,7× plus lent en CPU que le dense sur les prompts mesurés. Chaque prompt ne fournit qu’une observation chronométrée ; les médianes/P95 sont des quantiles descriptifs entre quatre prompts, sans répétitions de warm-up/steady-state. Ces latences ne sont pas un benchmark de production. Le top-40 n'est jamais identique. À 95 % de neurones conservés, il n'y a plus d'économie de MAC de projection ; l'approximation reste cependant distincte du dense.

**Conclusion B :** le modèle apprend un ordre contextuel utile, mais les erreurs locales se propagent à travers 30 couches et modifient fortement les logits. Les gains MAC partiels ne sont pas accompagnés de la fidélité requise et ne produisent aucune accélération.

### 5.6 Contrôles déterministes rejetés

- L'ablation oracle sélectionne les neurones à partir des activations réelles complètes. Elle montre le plafond de qualité mais calcule déjà gate/up sur tous les neurones ; elle n'est pas une optimisation exécutable.
- La borne universelle par normes est admissible, mais trop large : elle garde la plupart des neurones et laisse une erreur locale élevée pour les budgets testés.
- La borne avec sous-espace des activations est mathématiquement certifiée sur 180 positions token-couche : zéro violation observée. Mais Q32/R16 garde 99,989 % des neurones et augmente les MAC MLP d'environ 5,66 % ; Q64/R32 garde 99,967 % et augmente les MAC d'environ 11,31 %. Le balayage est incomplet (`complete=false`) et les chiffres ne constituent pas une recherche exhaustive.

## 6. Classement des pistes

Deux classements doivent être distingués : la solidité mathématique et le potentiel d'optimisation.

1. **Vue globale conditionnée par l'état caché + Branch-and-Bound** : meilleure garantie expérimentale (top-40 exact et certifié) ; économie estimée modeste de MAC de tête (7,52 %), latence CPU défavorable.
2. **Prédicteur contextuel d'activations MLP** : potentiel de réduction arithmétique le plus important, mais résultat actuellement non certifié, imprécis en bout de chaîne et beaucoup plus lent.
3. **Vue locale DDD complémentaire** : formalisme valable, mais aucun candidat supplémentaire éliminé sur les 30 contextes indépendants ; coût supplémentaire.
4. **Sous-espace d'activations certifié pour le MLP** : borne prouvée et zéro violation observée, mais sélection trop proche du dense et surcoût MAC.
5. **Vue PCA embeddings seule** : 100 % du vocabulaire rescorré ; pas d'intérêt dans la configuration testée.

## 7. Limites et expériences non terminées

- Aucun résultat GPU, énergie, puissance électrique ou benchmark Windows physique.
- Pas d'équivalence de runtime avec une version officielle Hugging Face Transformers.
- Les prompts de test sont courts ; aucun résultat ne décrit un long contexte.
- Les latences viennent du runtime PyTorch local et incluent l'orchestration de sélection ; elles ne sont pas des mesures de kernel fusionné optimisé.
- Les fichiers `mlp_dualview_experiment.json`, `mlp_activation_subspace.json`, `joint_local_sweep.json` et tout fichier explicitement marqué `complete=false` sont des expériences interrompues/incomplètes, conservées pour audit et exclues des conclusions positives.
- Les mesures oracle sont diagnostiques et ne sont jamais comptées comme économies exécutables.

## 8. Verdict

La multi-vue certifiée préserve les logits top-k, mais les vues supplémentaires n'améliorent pas la sélectivité sur SmolLM2. Le prédicteur contextuel MLP obtient des économies de MAC analytiques seulement en acceptant des écarts importants de sortie ; à une conservation élevée, les économies disparaissent et la latence reste défavorable.

La prochaine avancée scientifique nécessaire n'est pas d'ajouter plus de vues ou de réduire davantage K : il faut soit une vue indépendante réellement discriminante et peu coûteuse, soit une borne d'erreur MLP suffisamment serrée pour sélectionner avant calcul tout en contrôlant la propagation jusqu'aux logits finaux.
