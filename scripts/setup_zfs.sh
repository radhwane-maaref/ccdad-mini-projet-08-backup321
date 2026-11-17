#!/bin/bash
set -e
echo "[*] Installation et configuration du stockage ZFS local (CCDAD-Corp)..."
sudo apt update && sudo apt install -y zfsutils-linux

if ! sudo zpool list ccdad_pool &>/dev/null; then
    sudo zpool create -f ccdad_pool mirror /dev/sdb /dev/sdc
fi

sudo zfs set compression=lz4 ccdad_pool

if ! sudo zfs list ccdad_pool/production &>/dev/null; then
    sudo zfs create -o mountpoint=/srv/ccdad-data ccdad_pool/production
fi

sudo zfs set snapdir=visible ccdad_pool/production
echo "[*] Stockage ZFS configuré avec succès sur /srv/ccdad-data."
