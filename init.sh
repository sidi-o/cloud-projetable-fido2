#!/usr/bin/env bash
# Prépare le lab : secrets, PKI, dossiers de logs. À lancer une seule fois.
set -euo pipefail
cd "$(dirname "$0")"

if [ ! -f .env ]; then
  gen() { openssl rand -base64 48 | tr -dc 'A-Za-z0-9' | head -c "$1"; }
  cat > .env <<EOV
POSTGRES_PASSWORD=$(gen 32)
KC_ADMIN_PASSWORD=$(gen 24)
GRAFANA_OIDC_SECRET=$(gen 40)
PORTAIL_OIDC_SECRET=$(gen 40)
OAUTH2_COOKIE_SECRET=$(gen 32)
LAB_ENROLEMENT_PASSWORD=$(gen 20)
LAB_LEGACY_PASSWORD=$(gen 20)
EOV
  chmod 600 .env
  echo "[+] .env créé (secrets aléatoires)"
fi

[ -f pki/out/racine.crt ] || bash pki/creer-pki.sh
mkdir -p logs/keycloak logs/nginx
chmod 777 logs/keycloak   # Keycloak tourne en uid 1000 dans le conteneur

grep -q "sso.cloud.internal" /etc/hosts || \
  echo "[i] Facultatif, pour tester depuis Ubuntu : ajouter dans /etc/hosts : 127.0.0.1 sso.cloud.internal grafana.cloud.internal portail.cloud.internal phish.cloud.internal"
echo "[+] Prêt. Lance : docker compose up -d"