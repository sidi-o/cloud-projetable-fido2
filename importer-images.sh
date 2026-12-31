#!/usr/bin/env bash
# À lancer sur la machine HORS LIGNE, depuis le dossier kit/ copié depuis le support amovible.
# Vérifie l'intégrité du kit, charge les images, installe et démarre le lab sans aucun accès à Internet.
set -euo pipefail
cd "$(dirname "$0")"
KIT="$(pwd)"
DEST="${1:-$HOME/cloud-projetable-fido2}"

echo "== 1. Vérification de l'intégrité du kit"
sha256sum -c SHA256SUMS

echo "== 2. Chargement des images Docker"
gunzip -c kit-images.tar.gz | docker load

echo "== 3. Installation du projet dans $DEST"
if [ -e "$DEST/docker-compose.yml" ]; then
  echo "Projet déjà présent dans $DEST : fichiers conservés."
else
  mkdir -p "$DEST"
  tar -xzf projet.tar.gz -C "$DEST"
fi
cd "$DEST"

echo "== 4. Secrets et PKI générés localement (s'ils n'existent pas encore)"
[ -f .env ] || bash init.sh

echo "== 5. Démarrage sans téléchargement"
docker compose up -d --pull never
docker compose ps
echo
echo "Lab démarré hors ligne. Empreintes attendues des images : $KIT/images-digests.txt"
