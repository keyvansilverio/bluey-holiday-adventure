# Oracle Cloud Infrastructure (OCI) Always Free Deployment Guide

This guide describes how to deploy the **Bluey: Holiday Adventure** Cloud Save & Catalog backend (`services/api`) to **Oracle Cloud Infrastructure (OCI) Always Free** in `us-ashburn-1` using the `compara-food` CLI profile, strictly bounded to zero-cost Always Free quotas.

## OCI Always Free Quota Guardrails

[infra/oci/terraform/variables.tf](../infra/oci/terraform/variables.tf) enforces validation rules so provisioning never exceeds Always Free limits:

| Resource | Always Free Limit | `micro_dual` (Default) | `ampere_single` |
| --- | --- | --- | --- |
| Compute Instances | 2× `VM.Standard.E2.1.Micro` **or** up to 4 OCPUs / 24 GB `VM.Standard.A1.Flex` | 2× `VM.Standard.E2.1.Micro` (1 GB RAM + 2 GB swap each) | 1× `VM.Standard.A1.Flex` (`1–4` OCPUs, `1–24` GB RAM) |
| Block + Boot Volumes | Max **200 GB** combined (min 50 GB/volume) | 100 GB (`data-vm`) + 50 GB (`app-vm`) = **150 GB** | 50 GB (boot) + 100 GB (`/data/postgres`) = **150 GB** |
| Object Storage | **20 GB** Standard, 50,000 req/month | `bluey-adventure-backups` (14-day retention) | `bluey-adventure-backups` (14-day retention) |
| Outbound Data Transfer | **10 TB/month** | Caddy HTTPS + JSON save payloads | Caddy HTTPS + JSON save payloads |

---

## Architecture & Topologies

1. **`micro_dual` (Default)**:
   - `bluey-adventure-data-vm`: PostgreSQL 16 (100 GB Boot Volume, port `5432` exposed only on `10.0.1.0/24`), deployed with [infra/compose/docker-compose.oci-data.yml](../infra/compose/docker-compose.oci-data.yml).
   - `bluey-adventure-app-vm`: Caddy HTTPS + FastAPI (50 GB Boot Volume, ports `80`/`443`), deployed with [infra/compose/docker-compose.oci-app.yml](../infra/compose/docker-compose.oci-app.yml).
2. **`ampere_single`**:
   - **1× `VM.Standard.A1.Flex`** (ARM64, 2 OCPUs / 12 GB RAM default) + dedicated 100 GB Block Volume mounted at `/data/postgres`, running Caddy HTTPS + FastAPI + PostgreSQL 16 via [infra/compose/docker-compose.oci.yml](../infra/compose/docker-compose.oci.yml).

---

## 1. Authenticate OCI CLI Session

Run interactive browser authentication using the `compara-food` profile in `us-ashburn-1`:

```bash
oci session authenticate --region us-ashburn-1 --profile-name compara-food
```

Check your `tenancy` OCID in `~/.oci/config` under `[compara-food]` to use as `compartment_ocid`.

---

## 2. Provision Infrastructure with Terraform

```bash
cd infra/oci/terraform
cp terraform.tfvars.example terraform.tfvars
```

Edit `terraform.tfvars`:
- Set `compartment_ocid` to your `[compara-food]` `tenancy` OCID (or target compartment OCID).
- Set `ssh_allowed_cidr` to your current public IP (`"$(curl -s ifconfig.me)/32"`).
- Choose `deployment_mode = "micro_dual"` (default) or `"ampere_single"`.

Format, initialize, and apply:

```bash
terraform fmt -check
terraform init
terraform plan
terraform apply
```

Note the outputs: `app_public_ip`, `data_public_ip`, `data_private_ip`, `ssh_app_command`, `ssh_data_command`, `backup_bucket_name`, and `object_storage_namespace`.

---

## 3. Configure Environment & Start Services

Point your DNS `A` record (e.g. `bluey-api.yourdomain.com`) to `app_public_ip` so Caddy can automatically obtain a Let's Encrypt TLS certificate.

### Option A: `ampere_single` (Single ARM64 VM)

1. SSH into the VM (`terraform output -raw ssh_app_command`).
2. Clone the repository and copy the env template:
   ```bash
   git clone <your-repo-url> bluey-holiday-adventure
   cd bluey-holiday-adventure
   cp .env.example .env
   ```
3. Edit `.env` with strong `POSTGRES_PASSWORD`, `JWT_SECRET_KEY`, `BACKUP_ENCRYPTION_KEY`, `OCI_BACKUP_BUCKET`, and your `DOMAIN_NAME`.
4. (If Docker was not yet installed via cloud-init) run `./infra/oci/bootstrap-vm.sh`.
5. Start the stack:
   ```bash
   docker compose --env-file .env -f infra/compose/docker-compose.oci.yml up -d --build
   ```

### Option B: `micro_dual` (2× `VM.Standard.E2.1.Micro`)

1. On **`data-vm`** (`ssh_data_command`), clone the repo, configure `.env` with `DATA_VM_PRIVATE_IP=<data_private_ip>`, and run:
   ```bash
   docker compose --env-file .env -f infra/compose/docker-compose.oci-data.yml up -d
   ```
2. On **`app-vm`** (`ssh_app_command`), clone the repo, configure `.env` with the same credentials, `DOMAIN_NAME`, and `DATA_VM_PRIVATE_IP=<data_private_ip>`, and run:
   ```bash
   docker compose --env-file .env -f infra/compose/docker-compose.oci-app.yml up -d --build
   ```

---

## 4. Verify Deployment (Smoke Test)

From your workstation (or the VM):

```bash
./infra/oci/smoke-test.sh "https://${DOMAIN_NAME}"
```

This verifies `/health/live`, `/health/ready`, `/v1/catalog`, `/v1/auth/guest`, `/v1/auth/pair`, `GET /v1/saves/me`, and conflict-safe monotonic merge on `PUT /v1/saves/me`.

---

## 5. Encrypted PostgreSQL Backups (Cron Setup)

[infra/oci/backup-postgres.sh](../infra/oci/backup-postgres.sh) runs `pg_dump`, compresses with `gzip`, encrypts with AES-256-CBC (`openssl enc -aes-256-cbc -pbkdf2`), uploads to the Always Free `bluey-adventure-backups` Object Storage bucket, and prunes local archives older than `BACKUP_RETENTION_DAYS=14`.

1. Ensure `.env` sets:
   ```env
   OCI_BACKUP_BUCKET=bluey-adventure-backups
   OCI_BACKUP_NAMESPACE=<object_storage_namespace>
   BACKUP_RETENTION_DAYS=14
   BACKUP_ENCRYPTION_KEY=<strong-random-passphrase>
   ```
2. Schedule daily execution at 03:00 UTC via `crontab -e` on the PostgreSQL VM (`app` VM for `ampere_single`, or `data-vm` for `micro_dual` with `COMPOSE_FILE=/home/ubuntu/bluey-holiday-adventure/infra/compose/docker-compose.oci-data.yml`):
   ```cron
   0 3 * * * /home/ubuntu/bluey-holiday-adventure/infra/oci/backup-postgres.sh >> /var/log/bluey-backup.log 2>&1
   ```

---

## 6. Connect the Android Game Client

1. Open **Bluey: Holiday Adventure** on your Galaxy Tab S8+ (or other Android device).
2. In the Main Menu, open **Cloud Sync (OCI)** and enter `https://<your-domain>` as the backend URL.
3. Tap **Sync Now** to register the guest profile and obtain a shareable `BLUEY-XXXX` family code.
4. On a second device, enter the same `BLUEY-XXXX` family code to pair both devices with conflict-safe save merging.

---

## Local Development Stack

To run the API + PostgreSQL 16 locally without OCI:

```bash
docker compose --env-file .env.example -f infra/compose/docker-compose.yml up -d --build
./infra/oci/smoke-test.sh http://localhost:8000
```
