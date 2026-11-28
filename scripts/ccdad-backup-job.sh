#!/bin/bash
# ==============================================================================
# Script de sauvegarde 3-2-1 (ZFS -> Restic -> AWS S3)
# Projet 08 - CCDAD
# ==============================================================================
set -euo pipefail # Arrêt immédiat en cas d'erreur ou de variable non définie

# Chargement robuste des variables (utile si le script est lancé manuellement hors Systemd)
if [ -f "/etc/restic/ccdad.env" ]; then
    set -a
    source /etc/restic/ccdad.env
    set +a
fi

# Variables de configuration
DATASET="ccdad_pool/production"
MOUNTPOINT="/srv/ccdad-data"
TIMESTAMP=$(date +"%Y%m%d-%H%M%S")
SNAP_NAME="${DATASET}@backup-${TIMESTAMP}"
SNAP_PATH="${MOUNTPOINT}/.zfs/snapshot/backup-${TIMESTAMP}"

echo "[INFO] $(date) - Début du processus de sauvegarde."

# 1. Sécurité : Vérification de la présence des secrets AWS et Restic
if [ -z "${RESTIC_PASSWORD:-}" ] || [ -z "${AWS_SESSION_TOKEN:-}" ]; then
    echo "[ERREUR] Les variables d'environnement Restic/AWS ne sont pas chargées ou le Token est manquant." >&2
    exit 1
fi

# 2. Figer l'état : Création du snapshot ZFS horodaté
echo "[INFO] Création du snapshot ZFS : ${SNAP_NAME}"
/sbin/zfs snapshot "${SNAP_NAME}"

# 3. Sauvegarde Restic : On pointe vers le snapshot ZFS, pas vers la production live !
echo "[INFO] Lancement de la sauvegarde vers S3..."
/usr/bin/restic backup "${SNAP_PATH}" --tag "automated" --tag "zfs-snap"

# 4. Vérification de l'intégrité (Prévention contre la corruption silencieuse)
# Contrairement à un simple 'restic check' qui vérifie les métadonnées locales,
# '--read-data-subset=5%' télécharge et vérifie cryptographiquement 5% des vraies données depuis S3.
echo "[INFO] Vérification de l'intégrité des données sur S3 (échantillon de 5%)..."
/usr/bin/restic check --read-data-subset=5%

echo "[INFO] $(date) - Sauvegarde et vérification terminées avec succès."
exit 0
