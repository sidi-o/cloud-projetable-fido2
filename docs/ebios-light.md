# Analyse de risques EBIOS RM allégée – authentification biométrique sur cloud projetable

L’authentification FIDO2 biométrique fait passer le risque d’usurpation d’identité par hameçonnage de critique à modéré, ce que le test T6 démontre. Le risque résiduel le plus élevé porte sur le vol d’un poste opérateur, car la vérification de l’utilisateur peut se faire par le code de l’appareil plutôt que par l’empreinte ; la disponibilité sur le terrain reste à consolider.

Cette étude applique les cinq ateliers de la méthode EBIOS Risk Manager de l’ANSSI (guide v1.5) sous une forme allégée, au périmètre du POC. Chaque mesure est reliée au test qui la prouve.

## Atelier 1 – Cadrage et socle de sécurité

**Objet de l’étude :** le service d’authentification d’un cloud privé projetable, déployé hors ligne sur le terrain (Keycloak, poste opérateur avec Windows Hello, applications protégées Grafana et portail).

**Hors périmètre :** la sécurité physique du site, le durcissement des systèmes hôtes, la chaîne d’approvisionnement des matériels.

### Valeurs métier

| Réf. | Valeur métier | Besoin principal |
| --- | --- | --- |
| VM1 | Accès des opérateurs aux services de mission | Disponibilité, y compris sans Internet |
| VM2 | Contrôle d’accès aux données et à l’administration du cloud | Intégrité et confidentialité : seul l’opérateur légitime accède |
| VM3 | Traçabilité des connexions | Intégrité et exploitabilité des journaux |

### Biens supports

| Réf. | Bien support | Valeurs métier servies |
| --- | --- | --- |
| BS1 | Fournisseur d’identité : Keycloak et sa base PostgreSQL | VM1, VM2, VM3 |
| BS2 | Poste opérateur : lecteur d’empreinte, TPM, Windows Hello | VM1, VM2 |
| BS3 | Réseau local, reverse proxy nginx et PKI interne | VM1, VM2 |
| BS4 | Applications protégées : Grafana, portail (oauth2-proxy) | VM1, VM2 |
| BS5 | Journaux d’événements Keycloak | VM3 |

### Événements redoutés et gravité

Échelle de gravité retenue : G1 Mineure, G2 Significative, G3 Grave, G4 Critique.

| Réf. | Événement redouté | Impact | Gravité |
| --- | --- | --- | --- |
| ER1 | Usurpation de l’identité d’un opérateur | Accès illégitime aux données de mission ; accès administrateur au cloud si le compte est privilégié | G4 Critique |
| ER2 | Indisponibilité de l’authentification sur le terrain | Opérateurs bloqués, services de mission inaccessibles | G3 Grave |
| ER3 | Compromission du fournisseur d’identité | Création ou détournement de comptes, contrôle de tous les accès | G4 Critique |
| ER4 | Attaque non détectée ou non attribuable | Réaction tardive, enquête impossible | G2 Significative |

### Socle de sécurité

Référentiel principal : les recommandations de l’ANSSI relatives à l’authentification multifacteur et aux mots de passe. Écarts constatés sur le legacy : le mot de passe seul reste un facteur unique, rejouable et hameçonnable ; mot de passe + OTP reste hameçonnable en temps réel.

## Atelier 2 – Sources de risque

Trois couples source de risque / objectif visé sont retenus, adaptés à un système déployé en opération.

| Réf. | Source de risque | Objectif visé | Motivation et ressources | Retenu |
| --- | --- | --- | --- | --- |
| SR1 | Service de renseignement ou groupe d’attaque étatique | Accéder aux données de mission en usurpant un opérateur | Très motivé, ressources élevées, capable de mener un hameçonnage ciblé | Oui |
| SR2 | Adversaire sur le théâtre d’opération | Exploiter un poste opérateur perdu ou capturé | Motivé, opportuniste, accès physique au matériel | Oui |
| SR3 | Initié malveillant ou négligent | Obtenir des droits au-delà des siens, contourner la biométrie | Motivation variable, connaissance interne du système | Oui |
| SR4 | Cybercriminel opportuniste | Gain financier (rançongiciel) | Peu exposé : système isolé et hors ligne | Non |

## Atelier 3 – Scénarios stratégiques

Cinq scénarios relient les sources de risque aux événements redoutés. L’écosystème à surveiller se limite à deux parties prenantes : les opérateurs eux-mêmes, et les services en ligne des fabricants de téléphones, dont dépend le mode passkey sur smartphone.

| Réf. | Scénario stratégique | Source | Événement redouté | Gravité |
| --- | --- | --- | --- | --- |
| SS1 | Hameçonnage d’un opérateur par une page sosie pour usurper son identité | SR1 | ER1 | G4 |
| SS2 | Exploitation d’un poste opérateur perdu ou capturé | SR2 | ER1 | G4 |
| SS3 | Contournement de la biométrie par un mot de passe resté actif sur un compte privilégié | SR3 | ER1, ER3 | G4 |
| SS4 | Attaque par force brute sur les comptes encore en mot de passe | SR1, SR3 | ER1, ER4 | G4 |
| SS5 | Blocage des opérateurs : authentificateur inutilisable, plateforme qui ne redémarre pas, dépendance à Internet | Conditions de terrain, SR2 | ER2 | G3 |

SS5 inclut des causes non intentionnelles (humidité, coupure d’alimentation). EBIOS RM se concentre sur les menaces intentionnelles ; ce scénario est conservé car un adversaire peut chercher à provoquer ces conditions, et parce que la disponibilité est critique pour un système projetable.

## Atelier 4 – Scénarios opérationnels

La vraisemblance initiale est estimée avant les mesures de l’atelier 5 : avec l’authentification legacy pour SO1, SO2 et SO4, et avec le POC avant ses corrections pour SO3 et SO5. Échelle retenue : V1 Peu vraisemblable, V2 Vraisemblable, V3 Très vraisemblable, V4 Quasi certain.

| Réf. | Mode opératoire | Vraisemblance initiale | Justification |
| --- | --- | --- | --- |
| SO1 (SS1) | L’attaquant héberge une page sosie du portail de connexion, y attire l’opérateur, capture son mot de passe (et son code OTP en temps réel) puis le rejoue | V4 | Technique simple et éprouvée ; T6 montre la capture du mot de passe |
| SO2 (SS2) | L’attaquant récupère le poste, tente de s’authentifier avec un doigt non enrôlé ou un code observé | V2 | Accès physique nécessaire ; le code de l’appareil reste une voie |
| SO3 (SS3) | L’initié connaît le mot de passe provisoire laissé après un réenrôlement et se connecte sans empreinte, avec les droits administrateur | V3 | Constaté en T8 : le mot de passe restait actif et donnait l’accès administrateur |
| SO4 (SS4) | L’attaquant automatise des essais de mots de passe sur un compte legacy | V3 | Sans verrouillage, l’attaque n’est limitée que par la robustesse du mot de passe |
| SO5 (SS5) | L’opérateur ne peut pas s’authentifier : doigt humide, redémarrage en boucle de la plateforme, mode téléphone sans Internet | V3 | Constaté en T9 (0/10 doigt humide), T10 (environ 16 min d’indisponibilité) et T5 (échec hors ligne) |

### Chemin d’attaque détaillé : SO1 Hameçonnage

Décomposé selon les quatre phases d’une attaque (connaître, rentrer, trouver, exploiter), le scénario montre où FIDO2 rompt la chaîne : dès la phase « rentrer », alors que le legacy laisse l’attaquant aller jusqu’au bout.

| Phase | Action de l’attaquant | Avec le legacy | Avec FIDO2 |
| --- | --- | --- | --- |
| Connaître | Repère l’adresse du portail de connexion, le format des identifiants et les opérateurs à cibler | Réussit | Réussit : cette phase ne dépend pas de la méthode d’authentification |
| Rentrer | Attire l’opérateur sur une page sosie d’un domaine proche et capte ses facteurs d’authentification | Réussit : mot de passe capturé, code OTP relayé en temps réel | **Échoue** : la passkey est liée au domaine sso.cloud.internal et refuse de signer pour le faux domaine (T6) |
| Trouver | Se connecte avec l’identité volée et repère les données de mission et les droits d’administration | Réussit ; les accès paraissent légitimes dans les journaux | Sans objet |
| Exploiter | Exfiltre les données, ou crée un compte persistant si l’opérateur est administrateur (ER1, ER3) | Réussit | Sans objet |

## Atelier 5 – Traitement du risque

Les mesures du POC ramènent quatre scénarios sur cinq au niveau modéré ; seul le vol du poste reste élevé. Niveau de risque retenu : critique (G4 avec V3 ou V4), élevé (G4 avec V2, ou G3 avec V3 ou V4), modéré (G4 avec V1, G3 avec V2, ou G2 avec V3 ou V4), faible pour le reste.

| Scénario | Risque initial | Mesures mises en œuvre | Preuve | Risque résiduel |
| --- | --- | --- | --- | --- |
| SO1 Hameçonnage | G4 V4 – critique | Passkey FIDO2 liée au domaine : elle refuse de signer pour un autre site | T6 : refus sur la page sosie, alors que le mot de passe y est capturé | G4 V1 – modéré |
| SO2 Vol du poste | G4 V2 – élevé | Vérification de l’utilisateur obligatoire ; révocation immédiate de la passkey depuis la console | T2 : empreinte inconnue refusée ; T8 : passkey révoquée refusée | G4 V2 – élevé : le code de l’appareil peut remplacer l’empreinte (constaté en T5) |
| SO3 Contournement par mot de passe | G4 V3 – critique | Suppression du mot de passe provisoire après enregistrement de la passkey | T8 : Keycloak ne propose plus que la passkey | G4 V1 – modéré, tant que la procédure est appliquée |
| SO4 Force brute | G4 V3 – critique | Verrouillage après 5 échecs ; mots de passe de 16 caractères ; journalisation des échecs | T7 : compte verrouillé, séquence visible dans les journaux | G4 V1 – modéré ; détection limitée (IP masquée) |
| SO5 Blocage des opérateurs | G3 V3 – élevé | Résolution DNS différée dans nginx ; mode téléphone exclu (politique Platform) ; secours par code de l’appareil | T10 : reprise sans intervention (Keycloak en 30 s, portail en environ 2 min) ; T4 : fonctionnement hors ligne ; T5 : échec hors ligne du mode téléphone | G3 V2 – modéré ; le doigt humide reste un échec (T9) |

### Risques résiduels et actions complémentaires

Deux constats limitent la réduction des risques : le moyen de secours de SO5 (le code de l’appareil) est aussi ce qui maintient SO2 à un niveau élevé, et les journaux ne permettent pas d’identifier le poste attaquant.

1. **Clés FIDO2 biométriques dédiées**, sans code de secours, avec attestation et filtrage par AAGUID : réduit SO2 et permet T3.
2. **Moyen de secours distinct de l’authentificateur principal** (seconde clé conservée par l’unité) et deux doigts enrôlés : réduit SO5 sans rouvrir SO2.
3. **Automatiser la suppression du mot de passe provisoire** après le réenrôlement, ou réserver la méthode « mot de passe » aux comptes legacy dans le flow : rend SO3 indépendant de l’erreur humaine.
4. **Alertes SIEM** sur les verrouillages et sur toute connexion d’un compte biométrique sans `credential_type="webauthn-passwordless"` : réduit ER4.
5. **Déploiement sur un hôte Linux** avec propagation de l’IP client jusqu’à Keycloak : rend les journaux exploitables pour l’enquête.

## Sources

- [Guide EBIOS Risk Manager, version 1.5 (ANSSI, septembre 2024)](https://cyber.gouv.fr/sites/default/files/document/20240901_Guide-EBIOS-RM-V1.5.pdf)
- [Fiche méthode : évaluer la vraisemblance des scénarios opérationnels (ANSSI)](https://messervices.cyber.gouv.fr/documents-guides/Fiche_methode-Evaluer_la_vraisemblance_des_scenarios_operationnels-atelier_4.pdf)
- [Recommandations relatives à l’authentification multifacteur et aux mots de passe (ANSSI, 2021)](https://cyber.gouv.fr/publications/recommandations-relatives-lauthentification-multifacteur-et-aux-mots-de-passe)
- Résultats des tests T1 à T10 et mesures : synthèse des résultats du POC (docs/synthese.md)
