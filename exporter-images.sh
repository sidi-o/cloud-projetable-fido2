#!/usr/bin/env bash
# À lancer sur une machine CONNECTÉE à Internet, depuis la racine du projet.
# Produit le dossier kit/ : les 6 images Docker du lab, leurs empreintes et le code du projet,
# à copier sur un support amovible pour une installation sans Internet (importer-images.sh).
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p kit

echo "== 1. Liste des images du lab"
docker compose config --images | sort -u > kit/images.txt
cat kit/images.txt

echo "== 2. Téléchargement des images"
while read -r img; do docker pull "$img"; done < kit/images.txt

echo "== 3. Empreintes exactes des images (traçabilité : une étiquette peut changer, une empreinte non)"
while read -r img; do
  docker image inspect --format '{{index .RepoDigests 0}}' "$img"
done < kit/images.txt > kit/images-digests.txt
cat kit/images-digests.txt

echo "== 4. Export des images (plusieurs minutes, environ 1 à 2 Go)"
docker save $(cat kit/images.txt) | gzip > kit/kit-images.tar.gz

echo "== 5. Code du projet (sans secrets : uniquement les fichiers suivis par Git)"
git archive --format=tar.gz -o kit/projet.tar.gz HEAD

echo "== 6. Sommes de contrôle, pour vérifier l'intégrité à l'arrivée"
(cd kit && sha256sum kit-images.tar.gz projet.tar.gz > SHA256SUMS && cat SHA256SUMS)
cp importer-images.sh kit/

echo
du -sh kit/*
echo "Kit prêt dans kit/ : copie tout le dossier sur le support amovible."
