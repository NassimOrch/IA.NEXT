# eSondeObs-Corde — README (FR / EN)

## PART I — ENGLISH

### 1. Purpose and scope

eSondeObs-Corde investigates a collective, hierarchical latent representation of the contributions made by a Transformer SwiGLU MLP. The delivered prototype targets **SmolLM2-135M-Instruct, layer 15 only** (out of 30), with the base checkpoint frozen. It trains a chord dictionary and small predictive experts; it does not retrain the base model.

The design assigns three distinct roles: **DDD** builds observations/signatures and a space of distinctions; **PCH** ranks refinements and selects experts according to context and budget; **PCM** carries contracts, guarantee states, traces, integrity checks, and fallback policy. These roles are not interchangeable: a router does not certify an error, and a contract does not make an empirical predictor exact.

### 2. What is a neural chord?

A chord is not merely a group of neurons, a semantic concept, or a biological unit. In the documents it is a **latent direction, subspace, or coordinate block** constructed from activations and their contribution to the MLP output, together with an expert that predicts its intensity from the current layer input. Different chords may have overlapping supports in neuron coordinates; the latent representation must avoid naïvely counting the same contribution more than once.

The central mathematical idea is the observable quotient induced by the MLP down-projection \(D\). For intermediate activations \(a\), the output is \(Da\). Two activations are equivalent when \(Da=Da'\), i.e. their difference lies in \(\ker(D)\). The quotient \(\mathbb R^m/\ker(D)\) is isomorphic to \(\mathrm{range}(D)\). Given \(D=U\Sigma V^\top\), coordinates \(z=V^\top a\) describe exactly what is observable through the local output.

This is more principled than ranking neurons by individual norms: individual contributions can cancel or reinforce one another collectively. The preservation target is therefore the MLP output, not every individual activation.

### 3. Architecture and computation path

1. **Reference MLP**: \(g=W_gx\), \(u=W_ux\), \(a=\mathrm{SiLU}(g)\odot u\), then \(y=Da\).
2. **DDD observation**: capture inputs/outputs on disjoint TRAIN, VALIDATION, and TEST prompts; factorize the down-projection and construct observable coordinates.
3. **Chord dictionary**: reduce observable coordinates with PCA and organize them into a root/detail hierarchy. The main artifact uses rank 128, an 8-coordinate root, and 15 detail blocks of 8 coordinates each.
4. **Overlapping supports**: a neuron-space basis derived from the factorization allows chords to overlap without naïvely summing independent contributions twice.
5. **Experts**: a shared encoder (576-dimensional input, hidden width 128) and heads predict root/detail coefficients directly from the layer input. The prototype does not first compute all individual activations and then select among them.
6. **PCH routing**: ranks details using context and estimated cost; this ranking is empirical and is not an error bound.
7. **Reconstruction and PCM**: reconstruct an approximate MLP output; check fingerprints, dimensions and finite values, with an exact dense fallback path available.

### 4. Theory versus implemented functionality

The two LaTeX documents describe a broader target than the delivered prototype. The complete version develops possible spectral truncation bounds, expert-error bounds, Transformer error propagation, certified adaptive stopping, and conditional Top-k stability based on a margin. The operational version lays out the steps needed to achieve those guarantees, guarantee levels G0/G1/G2/G3, baselines, and profitability criteria.

**Those guarantees are not implemented in the delivered prototype.** The implementation is **G3_EMPIRICAL**: it reports errors measured on a small test set, without a deterministic upper bound for omitted coordinates. Dense PCM fallback is G0-exact in the tests that were run, but it is explicitly requested; there is not yet an automatic certified mechanism that chooses approximation versus fallback using a computed error bound.

### 5. Model, data, and protocol

- Model: SmolLM2-135M-Instruct; 30 layers; hidden size 576; intermediate size 1536.
- Replaced layer: layer 15 only; the other 29 layers remain dense.
- Evaluated runtime: CPU, BF16, local Llama-style runtime; local GPT-2 ByteLevel BPE tokenizer.
- Data: 22 TRAIN prompt families (503 token positions), 5 VALIDATION (111), and 6 TEST (130). Text partitions are disjoint; TEST is not used to train the dictionary or experts.
- Main dictionary: observable rank 576, learned rank 128; cumulative TRAIN explained variance: 94.666%.
- Training: best epoch 103; reported validation MSE 1.31896; 138 epochs executed with early stopping.

The 130 test token positions are not 130 independent observations; the reported averages are descriptive of six prompt families.

### 6. Measured results

For PCH routing with four details selected per token, test averages are:

| Metric | Result |
|---|---:|
| Relative error of target MLP output | 57.78% |
| Mean MLP-output cosine similarity | 0.6983 |
| Relative final-logit error | 7.70% |
| Top-1 agreement | 94.83% |
| Top-5 overlap | 92.76% |
| KL, dense to chords | 0.03036 |
| Estimated MAC reduction in target MLP | 98.97% |
| Amortized reduction over MACs of all 30 MLPs, assuming one replaced layer and equal layer costs | about 3.30% |
| Median full-forward slowdown | about 1.06x |

With 15 details, local MLP error falls to 53.07%, but mean top-1 agreement is 90.23% and target-MLP MAC reduction falls to 96.63%. Metrics do not all improve together and are not monotonic.

The PCH versus fixed-energy comparison does not establish universal PCH superiority. At four details, PCH has better top-1 agreement (94.83% versus 90.96%), while fixed-energy has lower MLP error (54.50% versus 57.78%) and slightly higher top-5 overlap. At fifteen details both methods select every detail and therefore coincide on these metrics. Latency runs were separate, not a paired A/B benchmark.

### 7. Does the method reduce computational cost?

**Short answer: it greatly reduces estimated MACs inside the targeted MLP, but the prototype does not demonstrate lower total model compute or practical acceleration.**

The dense target MLP is estimated at 2,654,208 MAC/token. With four details, the chord path is estimated at about 27,429 MAC/token, approximately 98.97% fewer for that MLP alone. However, this analytical estimate does not fully measure sorting, routing, allocations, copies, memory traffic, kernel launches, or actual numerical-library efficiency.

Only one of 30 MLPs is replaced. Under the simplifying assumption that MLP costs are comparable, the amortized saving over the sum of all MLP MACs is about 3.3%. This is not a saving over the whole Transformer: attention, normalization, embeddings, output head, and other costs remain.

Measured latency reinforces the caution: at four details, median full-forward time is about 73.59 ms in chord mode versus 67.75 ms dense; the median per-prompt slowdown ratio is about 1.06x. Thus, the prototype can use far fewer estimated MACs in the replaced MLP while making the full forward pass slower. Do not claim energy savings or speedup without dedicated instrumentation and measurements; energy was not measured here.

### 8. Scientific value, significance, and originality

**Scientific value:** shift the approximation unit from individual neurons to collective directions observable through the output projection; explicitly separate representation discovery, context-dependent routing, and certification; and support hierarchical refinement rather than a binary dense/pruned choice. The quotient by the null space of \(D\) gives a mathematically clean foundation tied to the actual function computed by the MLP.

**Defensible originality at this stage:** the particular combination of observable quotient, hierarchical chord dictionary, overlapping supports, parent/child experts, PCH routing, and PCM contracts is a coherent and interesting architectural proposal. However, the individual ingredients (SVD, PCA, predictors, budgeted routing, mixture-of-experts, and contract checking) have known precedents. The supplied documents alone cannot establish global research priority or patent-level novelty; that would require a literature review and systematic comparisons.

**Current significance:** a feasibility demonstration of an architecture and an honest experimental protocol, including an important negative finding: local MAC savings do not automatically translate into lower latency or total cost. This is preliminary research, not yet a breakthrough in LLM optimization. It is promising as a representation/approximation method, but weak as evidence of operational performance gains.

### 9. Potential use cases — pending validation

- **Compression / budgeted execution** of MLP sub-networks where local approximation is acceptable and quality is monitored.
- **Adaptive inference:** open only the details needed for a context, provided a genuine error bound and low routing overhead are added.
- **Functional redundancy analysis:** study which collective directions in the intermediate space are visible at the output and how they vary with context.
- **Structured distillation / functional interpretability:** analyze chord coefficients and contributions without treating them as human semantic concepts.
- **Embedded or edge inference:** a possible direction only if encoder, routing, and reconstruction costs are lower than the computation they replace on target hardware.
- **Fidelity control:** dense fallback to preserve reference behavior when approximation is unacceptable.

These are research directions, not capabilities already validated on a full model.

### 10. Consequences and limitations

1. Approximating one MLP output can change logits and generated sequences; the smoke test confirms chord generation differs from dense generation.
2. Local MLP error remains high (about 53–64% depending on budget), despite substantially better logit similarity; propagation must be measured across more contexts.
3. No deterministic certificate justifies omitting details; the current guarantee is empirical.
4. The test set is small and does not support strong statistical generalization claims.
5. Only one layer and one checkpoint were tested; transfer to other layers, model sizes, or model families is unproven.
6. CPU/BF16 measurements and the local runtime do not establish performance on GPU, batches, quantized execution, or edge hardware.
7. Memory and energy are not exhaustively characterized; no energy saving should be claimed.

### 11. Highest-priority next experiments

- Compare against individual-neuron selection, disjoint groups, K-means, plain PCA, quotient SVD, flat MoE, and other approximations at matched compute/parameter budgets.
- Add several representative layers and then measure the full Transformer.
- Develop a usable deterministic bound for omitted details and expert error; measure the cost of computing that bound.
- Run paired P50/P95 latency tests, batch 1 and realistic batches, on CPU and GPU with identical kernels and warm-up.
- Measure per-component MACs, tokens/s, persistent and peak RSS/VRAM; instrument joules/token where possible.
- Expand prompts, domains, and lengths; separate teacher-forced from autoregressive evaluation; report confidence intervals and bound-violation rates.
- Activate a chord only when the full DDD + PCH + experts + reconstruction + certification cost is lower than dense execution.

### 12. Repository layout and commands

The prototype contains `src/esonde_corde/` (DDD, chords, experts, PCH, PCM, pipeline, and runtime), `artifacts/` (trained dictionaries and experts), `model/` (checkpoint and tokenizer), `data/` (partitioned prompts), `reports/` (raw measurements and summaries), `scripts/` (training, evaluation, generation, validation, integrity), `tests/`, and `reference/` (theoretical and operational documents).

Python 3.11+ is recommended. Install and verify:

```bash
python -m venv .venv
# Linux/macOS
source .venv/bin/activate
# Windows PowerShell: .venv\\Scripts\\Activate.ps1
python -m pip install --upgrade pip
pip install -r requirements.txt
pip install -r requirements-dev.txt
python scripts/run_tests.py
python scripts/verify_artifacts.py
python scripts/verify_manifest.py
```

Examples:

```bash
python scripts/04_generate.py --mode dense --prompt "Explain why rainwater collection can help a household." --max-new-tokens 48
python scripts/04_generate.py --mode chord --artifact-dir artifacts/chord_layer15_rank128 --details 4 --prompt "Explain why rainwater collection can help a household." --max-new-tokens 48
python scripts/04_generate.py --mode fallback --artifact-dir artifacts/chord_layer15_rank128 --prompt "Explain why rainwater collection can help a household." --max-new-tokens 48
python scripts/03_validate_fallback.py
```

Re-evaluation:

```bash
python scripts/02_evaluate_chords.py --artifact-dir artifacts/chord_layer15_rank128 --routing pch --detail-configs 0,1,2,4,8,15 --warmups 1 --repeats 3 --out reports/evaluation_reproduced_pch.json
python scripts/02_evaluate_chords.py --artifact-dir artifacts/chord_layer15_rank128 --routing fixed_energy --detail-configs 1,4,15 --warmups 1 --repeats 2 --out reports/evaluation_reproduced_fixed_energy.json
```

PCH and fixed-energy latency should be compared cautiously because the runs are separate. `fallback` recomputes the original dense SwiGLU MLP at layer 15 and is an exact reference path, not an accelerator.

### 13. Source documents reviewed

- `eSondeObs_corde_v_complet_0.tex`: mathematical foundation, chord definition, observable quotient, hierarchy, experts, routing, proposed certification, cost model, and falsifiable criteria.
- `eSondeObs_corde_v_operationnelle_0.tex`: target operational architecture, pipeline, guarantee levels, fallback policy, metrics, and validation stages.
- `eSondeObs_corde_v0_bundle.zip`: documentation bundle containing both LaTeX sources, their PDFs, checksums, and a short README.
- `eSondeObs_corde_prototype_0.zip.part001` and `part002`: split archive parts for the prototype; reassemble them with the supplied script before extraction/execution. The prototype directory in the delivery was also inspected to review code and reports.

---


## PARTIE II — FRANÇAIS
!
### 1. Objet et périmètre

eSondeObs-Corde étudie une représentation latente collective et hiérarchique des contributions d'une MLP SwiGLU de Transformer. Le prototype livré cible **SmolLM2-135M-Instruct, couche 15 uniquement** (sur 30 couches), avec checkpoint gelé. Il apprend un dictionnaire de cordes et de petits experts prédictifs ; il ne réentraîne pas le modèle de base.

Le projet articule trois rôles : **DDD** construit des observations/signatures et un espace de distinctions ; **PCH** ordonne les raffinements et sélectionne les experts selon le contexte et un budget ; **PCM** porte les contrats, les statuts de garantie, les traces, les contrôles d'intégrité et la politique de repli. Ces rôles ne sont pas interchangeables : un routeur ne certifie pas une erreur, et un contrat ne rend pas exact un prédicteur empirique.

### 2. Qu'est-ce qu'une corde neuronale ?

Une corde n'est pas simplement un groupe de neurones, ni un concept sémantique, ni une unité biologique. Dans les documents, c'est une **direction, un sous-espace ou un bloc de coordonnées latentes** construit à partir des activations et de leur contribution à la sortie de la MLP, associé à un expert qui en prédit l'intensité depuis l'entrée courante. Les supports de plusieurs cordes peuvent se chevaucher dans les coordonnées neuronales ; la représentation latente doit alors éviter de compter deux fois une même contribution.

Le point mathématique central est le quotient observable induit par la projection descendante \(D\) de la MLP. Pour les activations intermédiaires \(a\), la sortie vaut \(Da\). Deux activations sont équivalentes si \(Da=Da'\), c'est-à-dire si leur différence appartient à \(\ker(D)\). Le quotient \(\mathbb R^m/\ker(D)\) est isomorphe à \(\mathrm{range}(D)\). Avec \(D=U\Sigma V^\top\), les coordonnées \(z=V^\top a\) décrivent exactement ce qui est observable par la sortie locale.

Cela fournit un fondement plus pertinent que le simple classement des neurones par norme : des contributions individuelles peuvent s'annuler ou s'additionner collectivement. La cible est donc la sortie de la MLP, et non la fidélité de chaque activation isolée.

### 3. Architecture et chemin de calcul

1. **MLP de référence** : \(g=W_gx\), \(u=W_ux\), \(a=\mathrm{SiLU}(g)\odot u\), puis \(y=Da\).
2. **Observation DDD** : collecte d'entrées/sorties sur des prompts séparés en TRAIN, VALIDATION et TEST ; factorisation de la projection descendante et construction des coordonnées observables.
3. **Dictionnaire de cordes** : réduction PCA des coordonnées observables, puis hiérarchie racine/détails. L'artefact principal utilise rang 128, racine de 8 coordonnées et 15 blocs de détails de 8 coordonnées.
4. **Supports chevauchants** : une base neuronale reconstruite à partir de la factorisation permet à plusieurs cordes d'avoir des supports qui se recouvrent sans addition naïve de contributions indépendantes.
5. **Experts** : encodeur partagé (entrée de dimension 576, largeur cachée 128) et têtes qui prédisent les coefficients de la racine et des détails depuis l'entrée de couche. Le prototype ne calcule donc pas d'abord toutes les activations individuelles pour les sélectionner ensuite.
6. **Routage PCH** : classe les détails en fonction du contexte et du coût estimé ; l'ordre est empirique et ne constitue pas une borne d'erreur.
7. **Reconstruction et PCM** : reconstruction d'une sortie MLP approximée ; vérification des empreintes/dimensions/valeurs et possibilité d'un chemin dense exact de repli.

### 4. Ce qui est théorique et ce qui est effectivement implémenté

Les deux textes LaTeX décrivent une ambition plus large que le prototype. La version complète formule notamment des bornes de troncature spectrale, d'erreur des experts, de propagation dans le Transformer, un arrêt adaptatif certifié et une garantie de stabilité Top-k sous condition de marge. La version opérationnelle décrit les étapes nécessaires pour atteindre ces garanties, les niveaux G0/G1/G2/G3, les baselines et les critères de rentabilité.

**Ces garanties ne sont pas réalisées dans le prototype livré.** L'implémentation disponible est au niveau **G3_EMPIRICAL** : elle rapporte des erreurs mesurées sur un petit test, sans majorant déterministe de l'erreur des coordonnées omises. Le fallback dense est G0 exact dans les tests exécutés, mais il est demandé explicitement ; le système ne possède pas encore de mécanisme automatique certifié qui choisit entre approximation et repli en fonction d'une borne calculée.

### 5. Modèle, données et protocole

- Modèle : SmolLM2-135M-Instruct ; 30 couches ; dimension cachée 576 ; dimension intermédiaire 1536.
- Couche remplacée : couche 15 seulement ; les 29 autres restent denses.
- Exécution évaluée : CPU, BF16, runtime local de type Llama ; tokenizer local GPT-2 ByteLevel BPE.
- Données : 22 familles de prompts TRAIN (503 positions), 5 VALIDATION (111 positions), 6 TEST (130 positions). Les partitions sont disjointes par texte ; TEST n'est pas utilisé pour apprendre le dictionnaire ou les experts.
- Dictionnaire principal : rang observable 576, rang appris 128 ; variance cumulée expliquée sur TRAIN : 94,666 %.
- Entraînement : meilleur epoch 103 ; MSE de validation rapportée 1,31896 ; 138 epochs exécutées avec arrêt anticipé.

Les 130 positions de test ne sont pas 130 observations indépendantes : les statistiques restent descriptives de six familles de prompts.

### 6. Résultats mesurés

Pour le routage PCH avec quatre détails sélectionnés par token, les moyennes du test sont :

| Mesure | Résultat |
|---|---:|
| Erreur relative de sortie de la MLP ciblée | 57,78 % |
| Cosinus moyen de sortie MLP | 0,6983 |
| Erreur relative des logits finaux | 7,70 % |
| Accord top-1 | 94,83 % |
| Recouvrement top-5 | 92,76 % |
| KL dense vers cordes | 0,03036 |
| Réduction MAC estimée dans la MLP ciblée | 98,97 % |
| Réduction amortie sur la somme des MAC des 30 MLP, si une seule couche sur 30 est remplacée et coûts égaux | environ 3,30 % |
| Ralentissement médian de la passe complète | environ 1,06× |

Avec 15 détails, l'erreur locale MLP baisse à 53,07 %, mais l'accord top-1 moyen est 90,23 % et la réduction MAC de la MLP ciblée tombe à 96,63 %. Les indicateurs ne progressent donc pas tous ensemble et ne sont pas monotones.

Le comparatif PCH / énergie fixe n'établit pas une supériorité universelle de PCH. À quatre détails, PCH obtient un meilleur top-1 (94,83 % contre 90,96 %), mais l'énergie fixe a une erreur MLP plus faible (54,50 % contre 57,78 %) et un recouvrement top-5 légèrement supérieur. À quinze détails, les deux méthodes sélectionnent tous les détails et deviennent identiques sur ces mesures. Les mesures de latence proviennent de lancements distincts et ne forment pas un test A/B apparié.

### 7. La méthode réduit-elle le coût de calcul ?

**Réponse courte : elle réduit fortement le nombre de MAC estimé dans la MLP ciblée, mais le prototype ne démontre pas une réduction du coût de calcul total ni une accélération pratique.**

La MLP dense de la couche testée est estimée à 2 654 208 MAC/token. Pour quatre détails, la voie cordes est estimée à environ 27 429 MAC/token, soit environ 98,97 % de moins pour cette seule MLP. Mais cette estimation analytique ne mesure pas fidèlement le tri, le routage, les allocations, les copies, les mouvements mémoire, les lancements de noyaux ou l'efficacité réelle des bibliothèques numériques.

Comme une seule MLP sur 30 est remplacée, et sous l'hypothèse simplificatrice que les coûts MLP sont comparables, le gain amorti sur la somme des MAC des MLP est d'environ 3,3 %. Ce chiffre ne représente pas le coût total du Transformer : attention, normalisations, embeddings, tête de sortie et autres coûts ne sont pas éliminés.

La latence mesurée confirme la prudence : à quatre détails, la médiane du passage complet est environ 73,59 ms en mode cordes contre 67,75 ms en dense ; la médiane des ratios par prompt indique environ 1,06× de ralentissement. Le prototype peut donc effectuer beaucoup moins de MAC estimés dans la MLP substituée tout en étant plus lent au niveau du passage complet. Il ne faut pas annoncer une économie d'énergie ou une accélération sans instrumentation et mesures dédiées ; l'énergie n'a pas été mesurée ici.

### 8. Intérêt scientifique, importance et originalité

**Intérêt scientifique :** déplacer l'unité d'approximation du neurone individuel vers des directions collectives observables par la projection de sortie ; séparer explicitement la découverte de représentation, le routage contextuel et la certification ; permettre un raffinement hiérarchique au lieu d'un choix binaire dense/élagué. Le quotient par le noyau de \(D\) est un fondement mathématique propre à la fonction observée de la MLP.

**Originalité défendable à ce stade :** l'assemblage précis quotient observable + dictionnaire hiérarchique de cordes + supports chevauchants + experts parent/enfant + routage PCH + contrats PCM constitue une proposition architecturale cohérente et intéressante. En revanche, les briques prises séparément (SVD, PCA, prédicteurs, routage par budget, MoE, vérification contractuelle) ont des antécédents connus. Les documents ne suffisent pas à établir une priorité mondiale ni une nouveauté brevetable ; il faudrait une revue bibliographique et des comparaisons systématiques.

**Importance actuelle du résultat :** preuve de faisabilité d'une architecture et d'un protocole expérimental honnête, avec une observation négative importante : le gain local en MAC ne se convertit pas automatiquement en gain de latence ou de coût global. C'est un résultat de recherche préliminaire, pas encore une percée d'optimisation des LLM. Le niveau est prometteur comme méthode de représentation/approximation, mais faible comme preuve de performance opérationnelle.

### 9. Cas d'usage possibles — sous réserve de validation

- **Compression / exécution sous budget** de sous-réseaux MLP quand une approximation locale est acceptable et que la qualité est contrôlée.
- **Inférence adaptative** : n'ouvrir que les détails nécessaires selon le contexte, à condition d'ajouter une vraie borne d'erreur et un coût de routage faible.
- **Analyse de redondance fonctionnelle** : étudier quelles directions collectives de l'espace intermédiaire sont visibles à la sortie et comment elles varient selon les contextes.
- **Distillation structurée / interprétabilité fonctionnelle** : analyser les coefficients et les contributions des cordes, sans les assimiler à des concepts sémantiques humains.
- **Déploiement embarqué ou edge** : piste potentielle seulement si le coût d'encodeur, de routage et de reconstruction est inférieur au calcul évité sur le matériel cible.
- **Contrôle de fidélité** : fallback dense pour préserver exactement le comportement de référence lorsque le mode approximatif n'est pas acceptable.

Ces usages sont des pistes, pas des capacités déjà validées à l'échelle d'un modèle complet.

### 10. Conséquences et limites

1. Une approximation de la sortie d'une seule MLP peut modifier les logits et les séquences générées ; le test smoke confirme que la génération cordes diffère de la génération dense.
2. L'erreur locale MLP reste élevée (environ 53–64 % selon le budget), malgré une similarité des logits nettement meilleure ; il faut mesurer la propagation sur davantage de contextes.
3. Aucun certificat déterministe ne justifie l'omission de détails ; le statut est empirique.
4. Le jeu de test est petit ; les résultats ne permettent pas une généralisation statistique solide.
5. Un seul niveau de couche et un seul checkpoint ont été testés ; pas de preuve de transfert à d'autres couches, tailles ou familles de modèles.
6. Les mesures CPU/BF16 et runtime local ne suffisent pas à conclure pour GPU, batchs, quantification ou matériel edge.
7. Mémoire et énergie ne sont pas caractérisées de façon exhaustive ; aucune économie énergétique ne doit être revendiquée.

### 11. Prochaines expériences prioritaires

- Comparer contre neurones individuels, groupes disjoints, K-means, PCA simple, SVD du quotient, MoE plat et autres approximations à budget/paramètres identiques.
- Ajouter plusieurs couches représentatives puis mesurer l'ensemble du Transformer.
- Construire une borne déterministe exploitable sur les détails omis et sur l'erreur des experts ; vérifier son coût d'inférence.
- Mesurer les latences P50/P95 appariées, batch 1 et batch réaliste, sur CPU et GPU, avec mêmes noyaux et warm-up.
- Mesurer MAC par composant, débit tokens/s, mémoire persistante et pic RSS/VRAM ; instrumenter les joules/token si possible.
- Étendre les prompts, domaines et longueurs ; séparer teacher-forced et génération autorégressive ; publier intervalles de confiance et taux de violation.
- N'activer une corde que si le coût complet DDD + PCH + experts + reconstruction + certification est inférieur au dense.

### 12. Arborescence et commandes

Le prototype comprend `src/esonde_corde/` (DDD, cordes, experts, PCH, PCM, pipeline et runtime), `artifacts/` (dictionnaires et experts entraînés), `model/` (checkpoint et tokenizer), `data/` (prompts séparés), `reports/` (mesures brutes et synthèses), `scripts/` (entraînement, évaluation, génération, validation, intégrité), `tests/` et `reference/` (textes théoriques et opérationnels).

Environnement Python 3.11+ recommandé. Installation et vérification :

```bash
python -m venv .venv
# Linux/macOS
source .venv/bin/activate
# Windows PowerShell : .venv\\Scripts\\Activate.ps1
python -m pip install --upgrade pip
pip install -r requirements.txt
pip install -r requirements-dev.txt
python scripts/run_tests.py
python scripts/verify_artifacts.py
python scripts/verify_manifest.py
```

Exemples :

```bash
python scripts/04_generate.py --mode dense --prompt "Explain why rainwater collection can help a household." --max-new-tokens 48
python scripts/04_generate.py --mode chord --artifact-dir artifacts/chord_layer15_rank128 --details 4 --prompt "Explain why rainwater collection can help a household." --max-new-tokens 48
python scripts/04_generate.py --mode fallback --artifact-dir artifacts/chord_layer15_rank128 --prompt "Explain why rainwater collection can help a household." --max-new-tokens 48
python scripts/03_validate_fallback.py
```

Réévaluation :

```bash
python scripts/02_evaluate_chords.py --artifact-dir artifacts/chord_layer15_rank128 --routing pch --detail-configs 0,1,2,4,8,15 --warmups 1 --repeats 3 --out reports/evaluation_reproduced_pch.json
python scripts/02_evaluate_chords.py --artifact-dir artifacts/chord_layer15_rank128 --routing fixed_energy --detail-configs 1,4,15 --warmups 1 --repeats 2 --out reports/evaluation_reproduced_fixed_energy.json
```

Les temps PCH et énergie fixe doivent être comparés avec prudence : les campagnes sont distinctes. `fallback` recalcule la MLP SwiGLU dense de la couche 15 et sert de référence exacte, pas d'accélérateur.

### 13. Fichiers documentaires étudiés

- `eSondeObs_corde_v_complet_0.tex` : fondement mathématique, définition des cordes, quotient observable, hiérarchie, experts, routage, certification envisagée, coûts et critères falsifiables.
- `eSondeObs_corde_v_operationnelle_0.tex` : architecture cible opérationnelle, pipeline, niveaux de garantie, politique de fallback, mesures et étapes de validation.
- `eSondeObs_corde_v0_bundle.zip` : bundle documentaire comprenant les deux sources LaTeX, leurs PDF, empreintes et README court.
- `eSondeObs_corde_prototype_0.zip.part001` et `part002` : fragments de l'archive du prototype ; à réassembler avec le script fourni avant inspection/exécution. Le répertoire prototype présent dans la livraison a également été inspecté pour analyser le code et les rapports.

---

