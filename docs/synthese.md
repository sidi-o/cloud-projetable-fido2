# Authentification biométrique FIDO2 sur cloud projetable – synthèse des résultats

L’authentification biométrique FIDO2 est deux fois plus rapide que le mot de passe et près de quatre fois plus rapide que mot de passe + OTP, résiste au phishing et fonctionne hors ligne. Ses deux limites principales : l’humidité du doigt (0 réussite sur 10), qui impose un moyen de secours, et la vérification de l’utilisateur, qui peut se faire par un code plutôt que par l’empreinte.

## Montage testé

Le POC reproduit un cloud privé projetable sur deux postes reliés en réseau local, sans dépendance à Internet.

| Élément | Choix |
| --- | --- |
| Serveur | PC Windows 11 (16 Go), Docker Desktop sous WSL2 |
| Poste opérateur | PC Windows 10 (Celeron N4100, 4 Go), lecteur d’empreinte, navigateur seul |
| Fournisseur d’identité | Keycloak 26.8.2, flow FIDO2 sans mot de passe (passkey, vérification de l’utilisateur obligatoire) |
| Authentificateur | Windows Hello, empreinte digitale (authentificateur de plateforme, TPM) |
| Services protégés | Grafana 13.1.1 (OIDC natif), portail whoami derrière oauth2-proxy 7.15.3 |
| Transport | nginx, HTTPS avec PKI interne (racine EC P-384 → intermédiaire → \*.cloud.internal) |

Trois méthodes ont été comparées : empreinte FIDO2 (op.bio), mot de passe seul (op.legacy) et mot de passe + code OTP (op.otp). Les mots de passe legacy font 16 caractères et sont saisis de mémoire.

## Comparaison au legacy

L’empreinte fait gagner environ 10 secondes par connexion face au legacy renforcé (mot de passe + OTP). Mesures : 10 essais par méthode et par condition, chronométrés du clic sur « Se connecter » à l’affichage de Grafana.

| Méthode | Condition | Réussite du 1er coup | Médiane | Moyenne | Min – max |
| --- | --- | --- | --- | --- | --- |
| Empreinte FIDO2 | Normale | 10/10 | 3,7 s | 3,9 s | 3,3 – 5,2 s |
| Empreinte FIDO2 | Main froide | 10/10 | 3,8 s | 3,9 s | 3,3 – 5,1 s |
| Empreinte FIDO2 | Doigt humide | 0/10 | – | – | aucune reconnaissance |
| Mot de passe | Normale | 10/10 | 7,3 s | 8,1 s | 6,3 – 16,4 s |
| Mot de passe + OTP | Normale | 10/10 | 13,9 s | 14,1 s | 11,8 – 17,5 s |

La médiane est retenue comme valeur de référence : le premier essai de chaque série est plus lent (chargement initial des pages sur le poste opérateur, ou remémoration du mot de passe). Les temps absolus dépendent du matériel d’entrée de gamme du poste opérateur ; les écarts entre méthodes restent la donnée utile.

## Tests de sécurité et de disponibilité

Sur 10 tests, 7 sont réussis, 2 révèlent une limite forte (T5, T9) et 1 n’est pas applicable (T3). Une faille de sécurité et un défaut de disponibilité ont été découverts puis corrigés pendant la campagne.

| Test | Objectif | Résultat |
| --- | --- | --- |
| T1 – SSO | Une seule authentification pour Grafana et le portail | Réussi : accès au portail sans nouvelle authentification |
| T2 – Doigt non enrôlé | Refuser une empreinte inconnue | Réussi : refus ; le PIN n’est pas proposé automatiquement sous Windows 10 1903 |
| T3 – Filtrage AAGUID | N’accepter qu’un modèle d’authentificateur | Non applicable : Keycloak exige l’attestation pour filtrer, or l’attestation TPM a dû être désactivée (chaîne non validable) |
| T4 – Hors ligne | Fonctionner sans Internet | Réussi : connexion par empreinte avec l’accès Internet coupé (vidéo) |
| T5 – Hybride | S’authentifier depuis un smartphone | Limite : en ligne, connexion réussie en 19,2 s (QR code + Bluetooth, iPhone), validée par le code de l’appareil sans biométrie. Hors ligne (box sans fibre, iPhone sans Wi-Fi ni données, Bluetooth actif) : échec, le mode a besoin d’Internet |
| T6 – Anti-phishing | Résister à une page sosie | Réussi : la passkey refuse de signer pour le faux domaine, alors que le mot de passe y est capturé |
| T7 – Force brute | Verrouiller après plusieurs échecs | Réussi : 5 échecs en 15 s, puis compte verrouillé : les tentatives suivantes sont refusées |
| T8 – Perte de l’authentificateur | Révoquer et réenrôler | Réussi : révocation immédiate, réenrôlement complet en 2 min 30 (chronométré). Faille trouvée et corrigée (ci-dessous) |
| T9 – Conditions dégradées | Main froide, doigt humide | Limite : main froide 10/10, doigt humide 0/10 |
| T10 – Redémarrage | Reprise sans intervention | Réussi : passkeys conservées ; Keycloak et Grafana disponibles en 30 s, le portail se stabilise seul ensuite (environ 2 min). Boucle de redémarrage corrigée (ci-dessous) |

**Problèmes découverts et corrigés**

- **Faille de sécurité : contournement de la biométrie (T8).** Le mot de passe provisoire du réenrôlement restait actif : le compte op.bio, administrateur, pouvait se connecter sans empreinte. Correction : suppression du mot de passe après enregistrement de la passkey ; Keycloak ne propose alors plus que la passkey.
- **Défaut de disponibilité : boucle au redémarrage (T10).** Une dépendance circulaire entre nginx et oauth2-proxy provoquait une boucle de redémarrage (environ 16 min d’indisponibilité observées). Correction : résolution DNS différée dans nginx (`resolver` du DNS Docker et adresses en variables) ; Keycloak et Grafana reviennent en 30 s, le portail se stabilise seul dans les 2 minutes.

**Compléments à la campagne**

- **Installation hors ligne.** Images Docker supprimées et accès Internet coupé : réinstallation depuis un kit de 777 Mo en 4 min 30 jusqu’à la première connexion par empreinte, intégrité vérifiée par SHA-256.
- **Détection avec Wazuh.** La force brute est détectée 9 s après le premier échec, et une connexion d’un compte biométrique sans passkey déclenche une alerte de niveau 12, sans fausse alerte sur les connexions légitimes. Wazuh n’est pas inclus dans le kit hors ligne : la détection n’a pas été testée sans Internet.

## Limites du POC

- **Humidité** : aucune empreinte humide n’est reconnue par le lecteur intégré du poste de test (0/10).
- **Attestation désactivée** : la chaîne d’attestation TPM n’étant pas validable, Keycloak ne vérifie pas le modèle d’authentificateur, et le filtrage par AAGUID est impossible.
- **IP source masquée** : sous Docker Desktop, Keycloak enregistre l’adresse de la passerelle Docker (172.18.0.1) et non celle du poste attaquant. Les journaux ne permettent pas d’identifier ni de bloquer la machine à l’origine d’une attaque.
- **Méthode invisible pour les applications** : Grafana ne sait pas comment l’utilisateur s’est authentifié. Seuls les événements Keycloak le montrent : une connexion par empreinte porte credential\_type="webauthn-passwordless" et user\_verification\_checked="true", une connexion par mot de passe n’a pas ce champ (vérifié dans les journaux du POC).
- **Vérification pas forcément biométrique** : FIDO2 impose une vérification de l’utilisateur, mais le code de l’appareil la satisfait aussi (constaté en T5 sur iPhone ; Windows Hello accepte de même un PIN). Keycloak enregistre user\_verification\_checked="true" dans les deux cas.
- **Mode téléphone inutilisable sur le terrain** : il échoue sans Internet et dépend d’un appareil personnel.
- **Matériel de test** : poste opérateur d’entrée de gamme sous Windows 10 1903, version qui n’est plus maintenue (acceptable pour un POC, à proscrire en production) ; authentificateur de plateforme au lieu d’une clé matérielle externe.

## Recommandations pour un déploiement

1. **Prévoir un moyen de secours** pour les conditions de terrain : PIN Windows Hello ou clé FIDO2 externe, et enrôlement de deux doigts par opérateur.
2. **Évaluer des clés FIDO2 biométriques externes** (type YubiKey Bio) : authentificateur portable entre postes, attestation exploitable, donc filtrage par AAGUID possible.
3. **Formaliser le réenrôlement** : vérification d’identité en présentiel, révocation de l’ancienne passkey, puis suppression systématique du mot de passe provisoire.
4. **Réserver la méthode « mot de passe » aux comptes legacy** dans le flow Keycloak, pour qu’un compte biométrique ne puisse jamais l’utiliser.
5. **Superviser l’authentification** dans le SIEM : alerte sur tout LOGIN d’un compte biométrique sans `credential_type="webauthn-passwordless"`, et sur les verrouillages pour force brute.
6. **Déployer sur un hôte Linux** (et non Docker Desktop) et propager l’IP réelle du client jusqu’à Keycloak, pour des journaux exploitables.
7. **Tester le redémarrage à chaque évolution** de la plateforme : une reprise sans intervention est une exigence de base pour un système projetable.
