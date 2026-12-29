#!/usr/bin/env bash
# PKI interne : AC racine (hors ligne) -> AC intermédiaire -> certificat serveur *.cloud.internal
set -euo pipefail
cd "$(dirname "$0")"
DOMAINE="cloud.internal"
mkdir -p out && cd out

# 1. AC racine (10 ans, clé EC P-384) - à garder hors ligne
openssl ecparam -name secp384r1 -genkey -noout -out racine.key
openssl req -x509 -new -key racine.key -sha384 -days 3650 \
  -subj "/C=FR/O=Lab Cloud Projetable/CN=AC Racine Lab" \
  -addext "basicConstraints=critical,CA:TRUE" \
  -addext "keyUsage=critical,keyCertSign,cRLSign" -out racine.crt

# 2. AC intermédiaire (5 ans), signée par la racine
openssl ecparam -name secp384r1 -genkey -noout -out intermediaire.key
openssl req -new -key intermediaire.key -subj "/C=FR/O=Lab Cloud Projetable/CN=AC Intermediaire Lab" -out intermediaire.csr
openssl x509 -req -in intermediaire.csr -CA racine.crt -CAkey racine.key -CAcreateserial \
  -days 1825 -sha384 -out intermediaire.crt \
  -extfile <(printf "basicConstraints=critical,CA:TRUE,pathlen:0\nkeyUsage=critical,keyCertSign,cRLSign\nsubjectKeyIdentifier=hash\nauthorityKeyIdentifier=keyid")

# 3. Certificat serveur (1 an) pour tous les services
openssl ecparam -name prime256v1 -genkey -noout -out serveur.key
openssl req -new -key serveur.key -subj "/C=FR/O=Lab Cloud Projetable/CN=*.${DOMAINE}" -out serveur.csr
openssl x509 -req -in serveur.csr -CA intermediaire.crt -CAkey intermediaire.key -CAcreateserial \
  -days 365 -sha256 -out serveur.crt \
  -extfile <(printf "subjectAltName=DNS:*.${DOMAINE},DNS:${DOMAINE}\nbasicConstraints=critical,CA:FALSE\nkeyUsage=critical,digitalSignature\nextendedKeyUsage=serverAuth\nsubjectKeyIdentifier=hash\nauthorityKeyIdentifier=keyid")

# 4. Chaîne complète pour nginx + vérification
cat serveur.crt intermediaire.crt > serveur-chaine.crt
openssl verify -CAfile racine.crt -untrusted intermediaire.crt serveur.crt
chmod 600 *.key
echo "OK - importe out/racine.crt dans ton navigateur/OS comme autorité de confiance."