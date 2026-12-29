#!/usr/bin/env bash
# Renomme les captures de docs/captures avec des noms sans accents, classés par test.
# À lancer depuis la racine du projet, après avoir copié les captures dans docs/captures/.
set -u
cd docs/captures || exit 1

ren() {  # ren "motif d'origine" "nouveau nom"
  local src
  src=$(ls -1 $1 2>/dev/null | head -1)
  if [ -n "$src" ] && [ "$src" != "$2" ]; then mv -n "$src" "$2" && echo "OK  $src -> $2"
  elif [ -z "$src" ]; then echo "--  introuvable : $1"; fi
}

ren "5-sans-mot-de-passe.png"            "01-enrolement-passkey-seule.png"
ren "T1-Connexion_biom*SSO.png"           "T1a-grafana-connecte.png"
ren "T2-Mauvais_doigt.png"                "T2-doigt-refuse.png"
ren "8-aaguid-refuse.png"                 "T3-aaguid-refuse.png"
ren "T5a-authentificateur-telephone.png"  "T5a-passkey-telephone.png"
ren "T5a-telephone-en-ligne.png"          "T5b-telephone-en-ligne.png"
ren "T5b-telephone-hors-ligne.png"        "T5c-telephone-hors-ligne.png"
ren "T7_brute_force.png"                  "T7a-compte-verrouille.png"
ren "T7_brute_force_logs.png"             "T7b-logs-force-brute.png"
ren "T7-brute-force.png"                  "T7c-mot-de-passe-invalide.png"
ren "T8a-Avant_revocation.png"            "T8a-avant-revocation.png"
ren "T8b-passkey-revoque.png"             "T8c-passkey-revoquee.png"
ren "T8c-reenrolement.png"                "T8d-reenrolement.png"
ren "T8d1-contournement.png"              "T8e-contournement-mot-de-passe.png"
ren "T8d-contournement.png"               "T8f-contournement-admin.png"
ren "T8d2-contournement-corrige.png"      "T8g-contournement-corrige.png"
ren "T10a-redemarrage-1.png"              "T10a-avant-correction.png"
ren "T10a-redemarrage.png"                "T10b-redemarrage.png"
ren "T10b-connexion-apr*s-redemarrage.png" "T10c-connexion-apres-redemarrage.png"
ren "Logs_passwordless.png"               "SOC-credential-type.png"

# À ne pas publier : la capture d'origine avec le cookie de session (remplacée par
# T1b-portail-sso.png, cookie masqué) et la page d'erreur 500.
rm -f T1-SSO.png T7-brute-force_1.png && echo "Supprimées : T1-SSO.png (cookie), T7-brute-force_1.png (erreur 500)"

echo; echo "Contenu final :"; ls -1
