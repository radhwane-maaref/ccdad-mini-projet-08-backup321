# Politique Formelle de Sauvegarde et Continuité d'Activité — CCDAD-Corp

## 1. Contexte et Objectif
Les données critiques du laboratoire CCDAD-Corp étaient précédemment sauvegardées sur le serveur de production lui-même. En cas de compromission par rançongiciel (Ransomware) ou de défaillance matérielle majeure, l'entreprise s'exposait à une perte totale de ses actifs. Cette politique implémente la stratégie **3-2-1** avec immuabilité Cloud (WORM).

## 2. Implémentation de la Règle 3-2-1
* **3 Copies des données** :
  1. Données actives de production (`/srv/ccdad-data/`).
  2. Snapshots locaux instantanés en lecture seule (`.zfs/snapshot/`).
  3. Dépôt de sauvegarde dédupliqué et chiffré hors site (Restic sur Amazon S3).
* **2 Supports distincts** :
  1. Stockage bloc local en miroir matériel/logiciel (Pool ZFS RAID-1 sur `/dev/sdb` et `/dev/sdc`).
  2. Stockage objet Cloud (Amazon S3).
* **1 Copie hors site et immuable** :
  1. Bucket AWS S3 protégé par **S3 Object Lock** (verrouillage WORM). Laboratoire : mode **Governance**, rétention de 1 jour. Production : mode **Compliance** recommandé, qui empêche toute suppression ou altération, même par un administrateur.

## 3. Cartographie et Classification des Actifs (RPO / RTO)

Les valeurs ci-dessous sont les **cibles de production**.

| Classe de Données | Périmètre (Chemins) | Criticité | RPO Cible | RTO Cible | Stratégie Locale (ZFS) | Stratégie Cloud (Restic + S3) |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Niveau Or** | `/srv/ccdad-data/databases/`<br>`/etc/` | Critique | 1 heure | 30 minutes | Snapshots horaires en lecture seule | Rétention 30 jours avec **Object Lock** actif |
| **Niveau Argent** | `/srv/ccdad-data/projets/` | Important | 24 heures | 2 heures | Snapshots quotidiens | Rétention 14 jours chiffrée AES-256 |
| **Niveau Bronze** | `/srv/ccdad-data/logs/` | Historique | 24 heures | 4 heures | Compression LZ4 locale | Pas d'Object Lock, transition **S3 Glacier** après 7 jours |

> **Mise en œuvre du laboratoire :** le déploiement fourni utilise l'Object Lock en mode Governance (rétention de 1 jour) et une sauvegarde quotidienne à 02h00. Les rétentions par niveau, la transition Glacier et le RPO de 1 heure du niveau Or sont des cibles de production, non implémentées dans ce laboratoire.

## 4. Responsabilités et Maintien en Condition Opérationnelle (MCO)
* **Automatisation** : Orchestration assurée par `systemd` (`ccdad-backup.timer`) exécuté quotidiennement à 02h00.
* **Vérification d'intégrité** : Contrôle cryptographique post-sauvegarde via `restic check --read-data-subset=5%` (relecture et vérification d'un échantillon de 5 % des données depuis S3).
* **Supervision (Alerting SRE)** : Déclenchement automatique d'une unité `OnFailure=` vers un webhook (topic public `ntfy.sh` du laboratoire) en cas de code de retour non nul.
