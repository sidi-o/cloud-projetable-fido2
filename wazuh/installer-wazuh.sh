#!/usr/bin/env bash
# Installe Wazuh 4.14.12 (single-node, Docker) à côté du lab et lui fait lire les journaux Keycloak.
# Usage, depuis la racine du projet : bash wazuh/installer-wazuh.sh
set -euo pipefail

VERSION="v4.14.12"
PROJET="$(cd "$(dirname "$0")/.." && pwd)"
DEST="$HOME/wazuh-docker"
SN="$DEST/single-node"

echo "== 1. Paramètre noyau requis par l'indexeur (vm.max_map_count)"
docker run --rm --privileged alpine sysctl -w vm.max_map_count=262144

echo "== 2. Récupération de wazuh-docker $VERSION dans $DEST"
if [ ! -d "$DEST" ]; then
  git clone --depth 1 -b "$VERSION" https://github.com/wazuh/wazuh-docker.git "$DEST"
fi
cd "$SN"

echo "== 3. Tableau de bord sur 127.0.0.1:5601 (le port 443 est déjà pris par nginx)"
sed -i 's|^\(\s*\)- 443:5601|\1- "127.0.0.1:5601:5601"|' docker-compose.yml
grep -n '5601' docker-compose.yml

echo "== 4. Lecture du journal Keycloak par le manager"
CONF=config/wazuh_cluster/wazuh_manager.conf
if ! grep -q '/var/log/keycloak/keycloak.log' "$CONF"; then
  python3 - "$CONF" <<'EOF'
import sys
p = sys.argv[1]
s = open(p, encoding="utf-8").read()
bloc = """  <localfile>
    <log_format>syslog</log_format>
    <location>/var/log/keycloak/keycloak.log</location>
  </localfile>

</ossec_config>"""
s = s.replace("</ossec_config>", bloc, 1)
open(p, "w", encoding="utf-8").write(s)
EOF
fi
grep -n -B1 -A2 'keycloak.log' "$CONF"

echo "== 5. Montage des journaux, du décodeur et des règles"
cat > docker-compose.override.yml <<EOF
services:
  wazuh.manager:
    volumes:
      - $PROJET/logs/keycloak:/var/log/keycloak:ro
      - $PROJET/wazuh/keycloak_decoders.xml:/var/ossec/etc/decoders/keycloak_decoders.xml:ro
      - $PROJET/wazuh/keycloak_rules.xml:/var/ossec/etc/rules/keycloak_rules.xml:ro
EOF
cat docker-compose.override.yml

echo "== 6. Certificats internes de Wazuh"
if [ ! -f config/wazuh_indexer_ssl_certs/root-ca.pem ]; then
  docker compose -f generate-indexer-certs.yml run --rm generator
fi

echo "== 7. Démarrage (2 à 3 minutes avant que tout soit prêt)"
docker compose up -d
docker compose ps
echo
echo "Tableau de bord : https://localhost:5601 (sur le MSI uniquement)"
