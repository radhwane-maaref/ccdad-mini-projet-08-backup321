# Projet CCDAD : Stratégie de Sauvegarde 3-2-1 vers le Cloud

Ce projet déploie une infrastructure de sauvegarde résiliente pour les données critiques, en appliquant la règle 3-2-1 avec un stockage local **ZFS** et une externalisation chiffrée vers **Amazon S3** via **Restic**.

## Architecture en bref

1. **ZFS (Local)** : Création de snapshots quasi-instantanés en lecture seule.
2. **Restic (Moteur)** : Déduplication, chiffrement AES-256 et transfert des données.
3. **AWS S3 (Distant)** : Rétention immuable WORM (Object Lock - Mode Gouvernance) contre les rançongiciels.
4. **Systemd (Orchestration)** : Automatisation quotidienne et alertes webhooks.

## ⚠️ Prérequis

* **Système d'exploitation :** Distribution Linux (ex: Debian/Ubuntu).
* **Disques :** La machine doit posséder **deux disques vierges supplémentaires** (`/dev/sdb` et `/dev/sdc`). *Avertissement : Le script de configuration ZFS écrasera la totalité des données présentes sur ces disques sans confirmation.*
* **Outils :** `curl`, `restic`, `zfsutils-linux`, `git`. **Terraform** doit être installé via le dépôt officiel HashiCorp (non présent dans les dépôts Debian par défaut).
* **Cloud :** Identifiants AWS **temporaires** valides (type AWS Academy Learner Lab). Le script de sauvegarde exige la présence d'un jeton de session (`AWS_SESSION_TOKEN`).
* **Documentation :** Consultez le fichier `docs/POLITIQUE_SAUVEGARDE.md` pour le détail de la classification.

## 1. Clonage et Authentification AWS

Clonez le dépôt. Configurez vos identifiants AWS temporaires en variables d'environnement pour l'exécution de Terraform. **Note :** Ces mêmes valeurs devront être réutilisées à l'étape 3 pour configurer la sauvegarde automatisée.

```bash
git clone https://github.com/radhwane-maaref/ccdad-mini-projet-08-backup321.git
cd ccdad-mini-projet-08-backup321

export AWS_ACCESS_KEY_ID="votre_access_key"
export AWS_SECRET_ACCESS_KEY="votre_secret_key"
export AWS_SESSION_TOKEN="votre_session_token" # Obligatoire
```

## 2. Déploiement de l'Infrastructure S3 (Terraform)

Provisionnez le bucket immuable. Le code Terraform intègre l'Object Lock en mode Gouvernance avec une rétention courte (1 jour) pour permettre le nettoyage du laboratoire.

> ⚠️ **COÛTS AWS :** Ce déploiement créera des ressources facturables.

```bash
terraform init
terraform apply -auto-approve
```

**Validation :** Notez le nom du bucket généré affiché à la fin (ex: `ccdad-backup-1a2b3c4d`).

## 3. Configuration de l'environnement d'exécution

Les secrets d'exécution doivent être stockés en dehors du dépôt Git (dans `/etc/restic/`). Le fichier `.gitignore` présent n'est qu'un filet de sécurité supplémentaire.

```bash
sudo mkdir -p /etc/restic
sudo cp ccdad.env.example /etc/restic/ccdad.env

# Sécurisation stricte du fichier contenant les secrets
sudo chown root:root /etc/restic/ccdad.env
sudo chmod 600 /etc/restic/ccdad.env

sudo nano /etc/restic/ccdad.env
```

**Variables à modifier :**
* `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN` : Vos accès AWS temporaires.
* `RESTIC_REPOSITORY` : Format attendu `s3:s3.amazonaws.com/NOM_DU_BUCKET_TERRAFORM`
* `RESTIC_PASSWORD` : La phrase secrète de chiffrement de votre sauvegarde.

> 💡 **Renouvellement du token :** Si votre jeton expire, éditez simplement ce fichier pour y coller le nouveau token. Aucun redémarrage de service n'est requis.

## 4. Préparation du stockage local (ZFS)

Installez et configurez le pool ZFS `ccdad_pool` en miroir sur les disques supplémentaires :

```bash
sudo bash scripts/setup_zfs.sh
```

## 5. Initialisation et Automatisation (Restic + Systemd)

Initialisez le dépôt distant sur S3, installez le script métier dans le `PATH`, et activez la planification systemd.

```bash
# 5.1 - Initialisation du dépôt S3
sudo bash -c 'set -a; source /etc/restic/ccdad.env; set +a; restic init'

# 5.2 - Installation du binaire métier
sudo install -m 0755 scripts/ccdad-backup-job.sh /usr/local/bin/ccdad-backup-job.sh

# 5.3 - Configuration Systemd
sudo cp systemd/* /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable --now ccdad-backup.timer
```

Vérifiez que le timer est actif (prochaine exécution à 02h00) :

```bash
systemctl list-timers | grep ccdad
```

## 6. Simulation d'attaque par Rançongiciel (Ransomware)

Vérifiez la résilience de l'architecture. À n'exécuter que sur cet environnement de test !

**6.1 Génération de données et Sauvegarde initiale**
Créez des fichiers critiques, forcez l'exécution du service, et vérifiez la création du snapshot :

```bash
sudo sh -c 'echo "Mot de passe admin: 1234" > /srv/ccdad-data/secret1.txt'
sudo sh -c 'echo "SELECT * FROM users;" > /srv/ccdad-data/db_dump.sql'

sudo systemctl start ccdad-backup.service

# Vérification du succès de la sauvegarde
sudo journalctl -u ccdad-backup.service -n 20
sudo bash -c 'set -a; source /etc/restic/ccdad.env; set +a; restic snapshots'
```

**6.2 Exécution de l'attaque**
Lancez le script malveillant :

```bash
sudo bash scripts/simulate_ransomware.sh

# Constater les dégâts locaux :
ls -la /srv/ccdad-data
```

*Observation : Le script chiffre les fichiers en `.enc` et supprime les originaux locaux. La commande `restic forget` incluse dans le script ne supprimera rien sur le bucket (la politique de rétention de Restic l'ignore). Notez que sur un bucket S3 versionné, une suppression simple créerait un marqueur de suppression. Seule la suppression définitive d'une version spécifique serait bloquée net par l'immuabilité (Object Lock).*

**6.3 Restauration complète depuis le Cloud**
Restaurez la dernière sauvegarde dans un dossier temporaire :

```bash
sudo mkdir -p /tmp/ccdad_restore
sudo bash -c 'set -a; source /etc/restic/ccdad.env; set +a; restic restore latest --target /tmp/ccdad_restore'
```

**Validation finale :**
Vérifiez que vos originaux ont survécu à l'attaque :

```bash
cat /tmp/ccdad_restore/srv/ccdad-data/.zfs/snapshot/backup-*/secret1.txt
```

## 7. Nettoyage de l'infrastructure (Teardown)

Désactivez immédiatement l'automatisation pour éviter des erreurs en boucle :

```bash
sudo systemctl disable --now ccdad-backup.timer
```

**⚠️ Suppression du bucket S3 (Object Lock) :**
La rétention *Gouvernance* est fixée à 1 jour. Terraform ne peut pas détruire un bucket verrouillé.
1. **Attendez 24 heures** l'expiration du verrou, ou utilisez des droits étendus (`s3:BypassGovernanceRetention`) si vous les possédez, pour supprimer les versions des objets dans la console AWS.
2. Videz complètement le bucket via la console AWS S3.
3. Détruisez l'infrastructure Terraform :

```bash
terraform destroy -auto-approve
```

Nettoyez le système local :

```bash
sudo rm -f /usr/local/bin/ccdad-backup-job.sh
sudo rm -f /etc/systemd/system/ccdad-backup.* /etc/systemd/system/backup-failure-alert@.service
sudo rm -rf /etc/restic
sudo rm -rf /tmp/ccdad_restore
sudo systemctl daemon-reload
sudo zpool destroy -f ccdad_pool
```

## 🛠️ Dépannage rapide

* **Erreur "The AWS Access Key Id you provided does not exist in our records"** : Votre jeton de session (Learner Lab) a expiré. Mettez à jour le fichier `/etc/restic/ccdad.env`.
* **Erreur ZFS "no such device" ou montage impossible** : Les noms des disques peuvent varier selon l'hyperviseur (ex: `/dev/vdb` au lieu de `/dev/sdb`). Utilisez `lsblk` pour identifier vos disques vierges et adaptez les chemins dans `scripts/setup_zfs.sh`.
* **Terraform "BucketNotEmpty"** : Vous devez vider manuellement toutes les versions des fichiers dans S3 avant de lancer `terraform destroy`.