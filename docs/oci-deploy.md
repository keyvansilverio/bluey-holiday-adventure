# Oracle Cloud Infrastructure (OCI) Always Free Deployment Guide

This guide describes how to deploy the **Bluey: Holiday Adventure** Cloud Save & Catalog backend (`services/api`) to **Oracle Cloud Infrastructure (OCI) Always Free** in `us-ashburn-1` using the `compara-food` CLI profile.

## Architecture & Topologies

The Terraform stack in [infra/oci/terraform/main.tf](../infra/oci/terraform/main.tf) supports two Always Free topologies (`project_name = "bluey-adventure"`):

1. **`micro_dual` (Default)**:
   - **2× `VM.Standard.E2.1.Micro`** (x86_64, 1 GB RAM + 2 GB swap):
     - `bluey-adventure-data-vm`: PostgreSQL 16 (100 GB Boot Volume, port `5432` exposed only on `10.0.1.0/24`), deployed with [infra/compose/docker-compose.oci-data.yml](../infra/compose/docker-compose.oci-data.yml).
     - `bluey-adventure-app-vm`: Caddy HTTPS + FastAPI (50 GB Boot Volume, ports `80`/`443`), deployed with [infra/compose/docker-compose.oci-app.yml](../infra/compose/docker-compose.oci-app.yml).
   - Total boot volumes: `100 GB + 50 GB = 150 GB` (within the 200 GB Always Free limit).
2. **`ampere_single`**:
   - **1× `VM.Standard.A1.Flex`** (ARM64, e.g. 2 OCPUs / 12 GB RAM) + dedicated 100 GB Block Volume mounted at `/data/postgres`, running Caddy HTTPS + FastAPI + PostgreSQL 16 via [infra/compose/docker-compose.oci.yml](../infra/compose/docker-compose.oci.yml).

Both modes also provision an **OCI Object Storage** private backup bucket (`bluey-adventure-backups`).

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

Initialize and apply:

```bash
terraform init
terraform plan
terraform apply
```

Note the outputs: `app_public_ip`, `data_public_ip`, `data_private_ip`, `ssh_app_command`, `ssh_data_command`.

---

## 3. Configure Environment & Start Services

Point your DNS `A` record (e.g. `bluey-api.yourdomain.com`) to `app_public_ip` so Caddy can automatically obtain a Let's Encrypt TLS certificate.

### Option A: `ampere_single` (Single ARM64 VM)

1. SSH into the VM (`terraform output -raw ssh_app_command`).
2. Clone the repository and copy the env template:
   ```bash
   git clone <your-repo-url> bluey-holiday-adventure
   cd bluey-holiday-adventure
   cp infra/compose/.env.example infra/compose/.env
   ```
3. Edit `infra/compose/.env` with strong `POSTGRES_PASSWORD`, `JWT_SECRET_KEY`, and your `DOMAIN_NAME`.
4. (If Docker was not yet installed via cloud-init) run `./infra/oci/terraform/bootstrap-vm.sh`.
5. Start the stack:
   ```bash
   docker compose --env-file infra/compose/.env -f infra/compose/docker-compose.oci.yml up -d --build
   ```

### Option B: `micro_dual` (2× `VM.Standard.E2.1.Micro`)

1. On **`data-vm`** (`ssh_data_command`), clone the repo, configure `infra/compose/.env` with `DATA_VM_PRIVATE_IP=<data_private_ip>`, and run:
   ```bash
   docker compose --env-file infra/compose/.env -f infra/compose/docker-compose.oci-data.yml up -d
   ```
2. On **`app-vm`** (`ssh_app_command`), clone the repo, configure `infra/compose/.env` with the same credentials, `DOMAIN_NAME`, and `DATA_VM_PRIVATE_IP=<data_private_ip>`, and run:
   ```bash
   docker compose --env-file infra/compose/.env -f infra/compose/docker-compose.oci-app.yml up -d --build
   ```

---

## 4. Verify Deployment (Smoke Test)

From your workstation (or the VM):

```bash
./infra/oci/terraform/smoke-test.sh "https://${DOMAIN_NAME}"
```

This verifies `/health/live`, `/health/ready`, `/v1/catalog`, `/v1/auth/guest`, `/v1/auth/pair`, `GET /v1/saves/me`, and conflict-safe monotonic merge on `PUT /v1/saves/me`.

---

## 5. Connect the Android Game Client

1. Open **Bluey: Holiday Adventure** on your Galaxy Tab S8+ (or other Android device).
2. In the Main Menu, open **Cloud Sync (OCI)** and enter `https://<your-domain>` as the backend URL.
3. Tap **Sync Now** to register the guest profile and obtain a shareable `BLUEY-XXXX` family code.
4. On a second device, enter the same `BLUEY-XXXX` family code to pair both devices with conflict-safe save merging.

---

## Local Development Stack

To run the API + PostgreSQL 16 locally without OCI:

```bash
docker compose -f infra/compose/docker-compose.yml up -d --build
./infra/oci/terraform/smoke-test.sh http://localhost:8000
```
