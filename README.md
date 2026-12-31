# Authentification biométrique FIDO2 pour un cloud privé projetable

POC d'authentification **sans mot de passe** (FIDO2 / WebAuthn, empreinte digitale) pour un mini-cloud privé
déployable en une commande, qui fonctionne **sans Internet**. Il compare la biométrie à l'authentification
« legacy » (mot de passe, mot de passe + OTP) par des mesures et une campagne de 10 tests de sécurité et de disponibilité,
complétée par une détection Wazuh et une installation hors ligne validée.

## En bref

- **2 à 4 fois plus rapide** que le legacy : 3,7 s par empreinte contre 7,3 s (mot de passe) et 13,9 s (mot de passe + OTP), en médiane.
- **Résistant au phishing** : la passkey refuse de signer pour une page sosie, alors que le mot de passe y est capturé.
- **Projetable** : fonctionne sans Internet, s'installe sur une machine hors ligne depuis un kit de 777 Mo (4 min 30) et reprend seul après un arrêt complet.
- **2 problèmes découverts et corrigés** pendant les tests : une faille de sécurité (contournement de la biométrie par mot de passe) et un défaut de disponibilité (boucle de redémarrage).
- **Détection SOC avec Wazuh** : force brute détectée en 9 s, contournement de la biométrie détecté (niveau 12), sans fausse alerte sur les connexions légitimes.
- **Limites mesurées** : doigt humide (0/10), vérification de l'utilisateur possible par un code plutôt que par l'empreinte, mode téléphone inutilisable hors ligne.

📄 Synthèse complète : [docs/synthese.md](docs/synthese.md)

🛡️ Analyse de risques EBIOS RM allégée, chaque mesure reliée au test qui la prouve : [docs/ebios-light.md](docs/ebios-light.md)

## Architecture

```mermaid
flowchart LR
    subgraph P[Poste opérateur]
        N[Navigateur] --- WH[Windows Hello<br/>empreinte, TPM]
    end
    subgraph S[Serveur – cloud privé projetable]
        NG[nginx<br/>HTTPS, PKI interne] --> KC[Keycloak 26.8<br/>FIDO2 sans mot de passe]
        KC --> PG[(PostgreSQL)]
        NG --> GF[Grafana<br/>OIDC]
        NG --> OP[oauth2-proxy] --> WA[Portail whoami]
    end
    N -- HTTPS, réseau local --> NG
```

| Composant | Rôle |
| --- | --- |
| nginx | Reverse proxy HTTPS, certificats d'une PKI interne (racine EC P-384 → intermédiaire → `*.cloud.internal`) |
| Keycloak 26.8.2 + PostgreSQL 17 | Fournisseur d'identité : flow FIDO2 sans mot de passe, vérification de l'utilisateur obligatoire, protection contre la force brute |
| Grafana 13.1.1 | Application protégée en OIDC natif (rôle admin issu de Keycloak) |
| oauth2-proxy 7.15.3 + whoami | Application sans authentification propre, protégée par un proxy OIDC |
| Page sosie (nginx) | Domaine « usurpé » pour le test anti-phishing |

Montage testé : un serveur (Windows 11, Docker Desktop sous WSL2) et un poste opérateur (Windows 10, lecteur
d'empreinte, navigateur seul) sur le même réseau local.

### Flow d'authentification

Session SSO existante, sinon identifiant puis choix de la méthode : passkey FIDO2 (vérification de l'utilisateur
obligatoire) ou, pour les comptes legacy, mot de passe suivi d'un OTP si l'utilisateur en a configuré un.

![Flow d'authentification Keycloak](docs/captures/02-flow-keycloak.png)

## Démarrage rapide

**Prérequis :** Docker avec Docker Compose, `openssl`, `bash`.

```bash
git clone https://github.com/sidi-o/cloud-projetable-fido2.git
cd cloud-projetable-fido2
bash init.sh            # génère .env (secrets aléatoires) et la PKI dans pki/out/
docker compose up -d
docker compose ps       # 6 services Up
```

**Sur chaque poste client :**
1. Ajouter au fichier `hosts` l'IP du serveur pour `sso.cloud.internal`, `grafana.cloud.internal`,
   `portail.cloud.internal` et `phish.cloud.internal`.
2. Installer **uniquement** `pki/out/racine.crt` dans les autorités de certification racines de confiance
   (jamais les fichiers `.key`).
3. Ouvrir `https://grafana.cloud.internal` et se connecter avec `op.bio` : Keycloak demande d'enregistrer une passkey.

### Installation hors ligne

Sur une machine connectée, `bash exporter-images.sh` produit le dossier `kit/` : les 6 images Docker, leurs empreintes
exactes, le code du projet (sans secrets) et des sommes de contrôle SHA-256. Sur la machine hors ligne :

```bash
bash kit/importer-images.sh   # vérifie le kit, charge les images, génère secrets et PKI, démarre sans téléchargement
```

Testé avec les images supprimées et l'accès Internet coupé : lab opérationnel et première connexion par empreinte
en 4 min 30.

### Points d'attention réseau

Sous Windows, le serveur doit autoriser le port 443 en entrée (profil réseau **Privé**). Windows peut repasser
le réseau en Public après une reconnexion : c'est la première chose à vérifier si le site devient inaccessible.
Si le poste opérateur reçoit « hôte inaccessible » alors que le serveur fonctionne, désactiver puis réactiver le
Wi-Fi des deux machines.

## Résultats

### Comparaison au legacy

10 essais par méthode et par condition, chronométrés du clic sur « Se connecter » à l'affichage de Grafana.
Mots de passe legacy de 16 caractères, saisis de mémoire.

| Méthode | Condition | Réussite du 1er coup | Médiane | Min – max |
| --- | --- | --- | --- | --- |
| Empreinte FIDO2 | Normale | 10/10 | 3,7 s | 3,3 – 5,2 s |
| Empreinte FIDO2 | Main froide | 10/10 | 3,8 s | 3,3 – 5,1 s |
| Empreinte FIDO2 | Doigt humide | 0/10 | – | aucune reconnaissance |
| Mot de passe | Normale | 10/10 | 7,3 s | 6,3 – 16,4 s |
| Mot de passe + OTP | Normale | 10/10 | 13,9 s | 11,8 – 17,5 s |

![Temps d'authentification par méthode](tests/temps-authentification.png)

Reproduire l'analyse : `python3 tests/analyser.py` (données brutes : [tests/mesures.csv](tests/mesures.csv)).

### Campagne de tests

| Test | Objectif | Résultat |
| --- | --- | --- |
| T1 – SSO | Une seule authentification pour plusieurs applications | ✅ Accès au portail sans nouvelle authentification |
| T2 – Doigt non enrôlé | Refuser une empreinte inconnue | ✅ Refusée |
| T3 – Filtrage AAGUID | N'accepter qu'un modèle d'authentificateur | ⚪ Non applicable : exige l'attestation, désactivée (chaîne TPM non validable) |
| T4 – Hors ligne | Fonctionner sans Internet | ✅ Connexion par empreinte, accès Internet coupé |
| T5 – Mode téléphone | Passkey stockée sur smartphone | ⚠️ En ligne : 19,2 s, validée par le code de l'appareil. Hors ligne : échec |
| T6 – Anti-phishing | Résister à une page sosie | ✅ La passkey refuse de signer, le mot de passe est capturé |
| T7 – Force brute | Verrouiller après plusieurs échecs | ✅ 5 échecs en 15 s, puis compte verrouillé |
| T8 – Perte de l'authentificateur | Révoquer et réenrôler | ✅ Révocation immédiate, réenrôlement en 2 min 30 |
| T9 – Conditions dégradées | Main froide, doigt humide | ⚠️ Main froide 10/10, doigt humide 0/10 |
| T10 – Redémarrage | Reprise sans intervention | ✅ Passkeys conservées ; Keycloak et Grafana en 30 s, portail stabilisé seul ensuite (environ 2 min) |
| T12 – Installation hors ligne | Déployer sans Internet | ✅ Depuis le kit (777 Mo) en 4 min 30, intégrité vérifiée |

### Problèmes découverts et corrigés

- **Faille de sécurité : contournement de la biométrie (T8).** Après un réenrôlement, le mot de passe provisoire restait actif :
  le compte biométrique, administrateur, pouvait se connecter sans empreinte. **Correction :** suppression du
  mot de passe une fois la passkey enregistrée ; Keycloak ne propose alors plus que la passkey.
- **Défaut de disponibilité : boucle de redémarrage (T10).** nginx refusait de démarrer tant qu'oauth2-proxy n'était pas joignable, et
  oauth2-proxy avait besoin de nginx pour joindre Keycloak : environ 16 min d'indisponibilité observées.
  **Correction :** résolution DNS différée dans nginx (`resolver 127.0.0.11` et adresses en variables).
  Keycloak et Grafana reviennent en 30 s, le portail se stabilise seul dans les 2 minutes.

### Ce que voit le SOC

Les applications ne savent pas comment l'utilisateur s'est authentifié ; les événements Keycloak, si.
Une connexion par empreinte porte `credential_type="webauthn-passwordless"`, une connexion par mot de passe n'a
pas ce champ. Une règle SIEM peut donc alerter sur toute connexion d'un compte biométrique sans passkey.

### Détection avec Wazuh

Wazuh 4.14 lit les événements Keycloak et applique des règles écrites pour ce projet
([wazuh/keycloak_rules.xml](wazuh/keycloak_rules.xml), décodeur [wazuh/keycloak_decoders.xml](wazuh/keycloak_decoders.xml)).
Installation à côté du lab : `bash wazuh/installer-wazuh.sh` (tableau de bord sur `https://localhost:5601`).

| Règle | Détection | Niveau | Validation |
| --- | --- | --- | --- |
| 100502 / 100503 | Échecs de connexion, puis force brute (5 échecs en 2 min sur un compte) | 5 / 10 | Attaque réelle : détectée 9 s après le premier échec |
| 100505 | Tentative sur un compte verrouillé | 10 | Attaque réelle |
| 100508 | Compte biométrique connecté **sans passkey** (contournement de T8) | 12 | `wazuh-logtest` sur la ligne de log réelle du contournement |
| 100507 / 100501 | Connexion par passkey, reprise de session SSO : **pas d'alerte grave** | 3 | `wazuh-logtest` : aucun faux positif |
| 100504 / 100506 | Enregistrement ou suppression d'un authentificateur | 12 | Écrites, non validées (une suppression par l'administrateur relève des événements d'administration) |

Les échecs de connexion ne contiennent pas le nom d'utilisateur : la règle de force brute regroupe donc les
événements par identifiant interne (`userId`).

| | |
| --- | --- |
| ![Alertes Wazuh](docs/captures/T11e-wazuh-tableau-de-bord.png) | ![Contournement détecté](docs/captures/T11a-wazuh-contournement.png) |
| **Force brute vue dans Wazuh** : échecs, détection, compte verrouillé | **Contournement détecté** : règle 100508, niveau 12, MITRE T1078 |

## Captures

| | |
| --- | --- |
| ![Page sosie](docs/captures/T6-phishing.png) | ![Hors ligne](docs/captures/T4-hors-ligne.png) |
| **T6** – Sur la page sosie, le mot de passe est capturé, la passkey refuse de signer | **T4** – Internet coupé, la connexion par empreinte fonctionne |
| ![Doigt refusé](docs/captures/T2-doigt-refuse.png) | ![Identité transmise](docs/captures/T1b-portail-sso.png) |
| **T2** – Empreinte non enrôlée refusée | **T1** – SSO : identité et rôles transmis au portail (cookie masqué) |
| ![Force brute](docs/captures/T7b-logs-force-brute.png) | ![Compte verrouillé](docs/captures/T7a-compte-verrouille.png) |
| **T7** – 5 échecs puis verrouillage, vus dans les logs | **T7** – Compte verrouillé dans la console |
| ![Contournement](docs/captures/T8f-contournement-admin.png) | ![Corrigé](docs/captures/T8g-contournement-corrige.png) |
| **T8** – Avant correction : accès administrateur par mot de passe seul | **T8** – Après correction : seule la passkey est proposée |
| ![Avant correction](docs/captures/T10a-avant-correction.png) | ![Téléphone hors ligne](docs/captures/T5c-telephone-hors-ligne.png) |
| **T10** – Avant correction : oauth2-proxy en boucle de redémarrage | **T5** – Mode téléphone hors ligne : échec |
| ![Après correction](docs/captures/T10b-redemarrage.png) | ![Kit hors ligne](docs/captures/T12-kit-hors-ligne.png) |
| **T10** – Après correction : les 6 services stables | **T12** – Installation depuis le kit, sans Internet |

Toutes les captures, nommées par test : [docs/captures/](docs/captures/).

## Limites

- Lecteur d'empreinte du poste de test inutilisable doigt humide.
- Attestation désactivée : pas de vérification du modèle d'authentificateur, pas de filtrage AAGUID.
- FIDO2 garantit une **vérification de l'utilisateur**, pas spécifiquement biométrique : un PIN ou le code de
  l'appareil la satisfait aussi, et Keycloak ne peut pas les distinguer.
- Sous Docker Desktop, l'IP réelle du client est masquée (172.18.0.1) : les journaux n'identifient pas le poste attaquant.
- Wazuh n'est pas inclus dans le kit hors ligne : la détection n'a pas été testée sans Internet.
- Poste opérateur sous Windows 10 1903, version qui n'est plus maintenue : acceptable pour un POC, à proscrire en production.
- Keycloak sans haute disponibilité ; un seul modèle d'authentificateur testé.

## Recommandations pour un déploiement

1. Clés FIDO2 biométriques dédiées, avec attestation et filtrage AAGUID, pour garantir la biométrie.
2. Moyen de secours prévu pour le terrain, et deux doigts enrôlés par opérateur.
3. Réenrôlement formalisé : vérification d'identité en présentiel, révocation, suppression du mot de passe provisoire.
4. Mode téléphone désactivé (politique `Authenticator Attachment : Platform` ou clé externe).
5. Supervision des événements d'authentification dans le SIEM (règles Wazuh fournies, à étendre avec une liste CDB des comptes biométriques).
6. Hôte Linux plutôt que Docker Desktop, avec propagation de l'IP client.

## Structure du dépôt

```
docker-compose.yml         Les 6 services
init.sh                    Génère .env et la PKI
pki/creer-pki.sh           PKI interne (racine, intermédiaire, serveur)
keycloak/realm-projetable.json   Realm, flows FIDO2 et legacy, clients, comptes de test
nginx/                     Reverse proxy et page sosie
wazuh/                     Décodeur, règles de détection, installation, lignes de test
tests/                     Mesures (CSV), script d'analyse, graphique
docs/                      Synthèse, analyse EBIOS RM, captures
exporter-images.sh         Création du kit hors ligne (images, empreintes, sommes de contrôle)
importer-images.sh         Installation depuis le kit, sur une machine sans Internet
```

## Sécurité du dépôt

Aucun secret n'est versionné : `.env`, `pki/out/` (dont les clés privées) et `logs/` sont exclus par `.gitignore`
et générés localement par `init.sh`. Les comptes du realm sont des comptes de test.
