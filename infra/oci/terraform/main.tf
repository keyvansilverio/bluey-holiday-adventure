data "oci_identity_availability_domains" "ads" {
  compartment_id = var.compartment_ocid
}

data "oci_core_images" "ubuntu_arm64" {
  compartment_id           = var.compartment_ocid
  operating_system         = "Canonical Ubuntu"
  operating_system_version = "24.04"
  shape                    = "VM.Standard.A1.Flex"
  sort_by                  = "TIMECREATED"
  sort_order               = "DESC"
}

data "oci_core_images" "ubuntu_amd64" {
  compartment_id           = var.compartment_ocid
  operating_system         = "Canonical Ubuntu"
  operating_system_version = "24.04"
  shape                    = "VM.Standard.E2.1.Micro"
  sort_by                  = "TIMECREATED"
  sort_order               = "DESC"
}

data "oci_objectstorage_namespace" "ns" {
  compartment_id = var.compartment_ocid
}

locals {
  ad_name = data.oci_identity_availability_domains.ads.availability_domains[var.availability_domain_index].name
}

resource "oci_core_vcn" "main" {
  compartment_id = var.compartment_ocid
  cidr_blocks    = ["10.0.0.0/16"]
  display_name   = "${var.project_name}-vcn"
  dns_label      = "blueyadv"
}

resource "oci_core_internet_gateway" "igw" {
  compartment_id = var.compartment_ocid
  vcn_id         = oci_core_vcn.main.id
  display_name   = "${var.project_name}-igw"
  enabled        = true
}

resource "oci_core_route_table" "public" {
  compartment_id = var.compartment_ocid
  vcn_id         = oci_core_vcn.main.id
  display_name   = "${var.project_name}-public-rt"

  route_rules {
    destination       = "0.0.0.0/0"
    destination_type  = "CIDR_BLOCK"
    network_entity_id = oci_core_internet_gateway.igw.id
  }
}

resource "oci_core_security_list" "public" {
  compartment_id = var.compartment_ocid
  vcn_id         = oci_core_vcn.main.id
  display_name   = "${var.project_name}-public-sl"

  egress_security_rules {
    destination = "0.0.0.0/0"
    protocol    = "6"
    stateless   = false
    description = "Outbound HTTPS (ACME, Docker/APT, OCI Object Storage)"
    tcp_options {
      min = 443
      max = 443
    }
  }

  egress_security_rules {
    destination = "0.0.0.0/0"
    protocol    = "6"
    stateless   = false
    description = "Outbound HTTP (APT/OCSP/ACME HTTP-01)"
    tcp_options {
      min = 80
      max = 80
    }
  }

  egress_security_rules {
    destination = "0.0.0.0/0"
    protocol    = "17"
    stateless   = false
    description = "Outbound DNS (UDP)"
    udp_options {
      min = 53
      max = 53
    }
  }

  egress_security_rules {
    destination = "0.0.0.0/0"
    protocol    = "6"
    stateless   = false
    description = "Outbound DNS (TCP)"
    tcp_options {
      min = 53
      max = 53
    }
  }

  egress_security_rules {
    destination = "0.0.0.0/0"
    protocol    = "17"
    stateless   = false
    description = "Outbound NTP time sync"
    udp_options {
      min = 123
      max = 123
    }
  }

  egress_security_rules {
    destination = "10.0.1.0/24"
    protocol    = "6"
    stateless   = false
    description = "Internal PostgreSQL egress within VCN subnet"
    tcp_options {
      min = 5432
      max = 5432
    }
  }

  # Stateless return rules matching stateless ingress rules
  egress_security_rules {
    destination = var.ssh_allowed_cidr
    protocol    = "6"
    stateless   = true
    description = "Stateless return traffic for SSH"
    tcp_options {
      min = 1024
      max = 65535
      source_port_range {
        min = 22
        max = 22
      }
    }
  }

  egress_security_rules {
    destination = "0.0.0.0/0"
    protocol    = "6"
    stateless   = true
    description = "Stateless return traffic for HTTP"
    tcp_options {
      min = 1024
      max = 65535
      source_port_range {
        min = 80
        max = 80
      }
    }
  }

  egress_security_rules {
    destination = "0.0.0.0/0"
    protocol    = "6"
    stateless   = true
    description = "Stateless return traffic for HTTPS"
    tcp_options {
      min = 1024
      max = 65535
      source_port_range {
        min = 443
        max = 443
      }
    }
  }

  egress_security_rules {
    destination = "10.0.1.0/24"
    protocol    = "6"
    stateless   = true
    description = "Stateless return traffic for internal PostgreSQL"
    tcp_options {
      min = 1024
      max = 65535
      source_port_range {
        min = 5432
        max = 5432
      }
    }
  }

  egress_security_rules {
    destination = "0.0.0.0/0"
    protocol    = "1"
    stateless   = true
    description = "ICMP Path MTU discovery egress"
    icmp_options {
      type = 3
      code = 4
    }
  }

  ingress_security_rules {
    protocol    = "6"
    source      = var.ssh_allowed_cidr
    stateless   = true
    description = "SSH access (restricted CIDR)"
    tcp_options {
      min = 22
      max = 22
    }
  }

  ingress_security_rules {
    protocol    = "6"
    source      = "0.0.0.0/0"
    stateless   = true
    description = "HTTP (Caddy ACME)"
    tcp_options {
      min = 80
      max = 80
    }
  }

  ingress_security_rules {
    protocol    = "6"
    source      = "0.0.0.0/0"
    stateless   = true
    description = "HTTPS API"
    tcp_options {
      min = 443
      max = 443
    }
  }

  ingress_security_rules {
    protocol    = "6"
    source      = "10.0.1.0/24"
    stateless   = true
    description = "Internal PostgreSQL between VMs in subnet"
    tcp_options {
      min = 5432
      max = 5432
    }
  }

  ingress_security_rules {
    protocol    = "1"
    source      = "0.0.0.0/0"
    stateless   = true
    description = "ICMP Path MTU discovery"
    icmp_options {
      type = 3
      code = 4
    }
  }
}

resource "oci_core_subnet" "public" {
  compartment_id             = var.compartment_ocid
  vcn_id                     = oci_core_vcn.main.id
  cidr_block                 = "10.0.1.0/24"
  display_name               = "${var.project_name}-public-subnet"
  dns_label                  = "public"
  route_table_id             = oci_core_route_table.public.id
  security_list_ids          = [oci_core_security_list.public.id]
  prohibit_public_ip_on_vnic = false
}

# Mode 1: Dual Micro Always Free topology (2x VM.Standard.E2.1.Micro)
resource "oci_core_instance" "data_micro" {
  count               = var.deployment_mode == "micro_dual" ? 1 : 0
  availability_domain = local.ad_name
  compartment_id      = var.compartment_ocid
  display_name        = "${var.project_name}-data-vm"
  shape               = "VM.Standard.E2.1.Micro"

  create_vnic_details {
    subnet_id        = oci_core_subnet.public.id
    assign_public_ip = true
    display_name     = "${var.project_name}-data-vnic"
  }

  source_details {
    source_type             = "image"
    source_id               = data.oci_core_images.ubuntu_amd64.images[0].id
    boot_volume_size_in_gbs = var.data_boot_volume_size_in_gbs
  }

  launch_options {
    is_pv_encryption_in_transit_enabled = true
    network_type                        = "PARAVIRTUALIZED"
  }

  instance_options {
    are_legacy_imds_endpoints_disabled = true
  }

  metadata = {
    ssh_authorized_keys = trimspace(file(pathexpand(var.ssh_public_key_path)))
    user_data           = base64encode(file("${path.module}/cloud-init-data.yaml"))
  }

  preserve_boot_volume = false
}

resource "oci_core_instance" "app_micro" {
  count               = var.deployment_mode == "micro_dual" ? 1 : 0
  availability_domain = local.ad_name
  compartment_id      = var.compartment_ocid
  display_name        = "${var.project_name}-app-vm"
  shape               = "VM.Standard.E2.1.Micro"

  create_vnic_details {
    subnet_id        = oci_core_subnet.public.id
    assign_public_ip = true
    display_name     = "${var.project_name}-app-vnic"
  }

  source_details {
    source_type             = "image"
    source_id               = data.oci_core_images.ubuntu_amd64.images[0].id
    boot_volume_size_in_gbs = var.boot_volume_size_in_gbs
  }

  launch_options {
    is_pv_encryption_in_transit_enabled = true
    network_type                        = "PARAVIRTUALIZED"
  }

  instance_options {
    are_legacy_imds_endpoints_disabled = true
  }

  metadata = {
    ssh_authorized_keys = trimspace(file(pathexpand(var.ssh_public_key_path)))
    user_data           = base64encode(file("${path.module}/cloud-init-app.yaml"))
  }

  preserve_boot_volume = false
}

# Mode 2: Single Ampere A1 Always Free VM (ARM64)
resource "oci_core_instance" "app" {
  count               = var.deployment_mode == "ampere_single" ? 1 : 0
  availability_domain = local.ad_name
  compartment_id      = var.compartment_ocid
  display_name        = "${var.project_name}-arm64-vm"
  shape               = "VM.Standard.A1.Flex"

  shape_config {
    ocpus         = var.instance_ocpus
    memory_in_gbs = var.instance_memory_in_gbs
  }

  create_vnic_details {
    subnet_id        = oci_core_subnet.public.id
    assign_public_ip = true
    display_name     = "${var.project_name}-vnic"
  }

  source_details {
    source_type             = "image"
    source_id               = data.oci_core_images.ubuntu_arm64.images[0].id
    boot_volume_size_in_gbs = var.boot_volume_size_in_gbs
  }

  launch_options {
    is_pv_encryption_in_transit_enabled = true
    network_type                        = "PARAVIRTUALIZED"
  }

  instance_options {
    are_legacy_imds_endpoints_disabled = true
  }

  metadata = {
    ssh_authorized_keys = trimspace(file(pathexpand(var.ssh_public_key_path)))
    user_data           = base64encode(file("${path.module}/cloud-init.yaml"))
  }

  preserve_boot_volume = false
}

resource "oci_core_volume" "postgres_data" {
  #checkov:skip=CKV_OCI_3:OCI Vault CMK requires paid KMS resources beyond Always Free scope; OCI Block Volumes are encrypted at rest with Oracle-managed keys
  count               = var.deployment_mode == "ampere_single" ? 1 : 0
  availability_domain = local.ad_name
  compartment_id      = var.compartment_ocid
  display_name        = "${var.project_name}-postgres-data"
  size_in_gbs         = var.data_volume_size_in_gbs
  vpus_per_gb         = 10
}

resource "oci_core_volume_attachment" "postgres_data" {
  count           = var.deployment_mode == "ampere_single" ? 1 : 0
  attachment_type = "paravirtualized"
  instance_id     = oci_core_instance.app[0].id
  volume_id       = oci_core_volume.postgres_data[0].id
  device          = "/dev/oracleoci/oraclevdb"
}

resource "oci_objectstorage_bucket" "backups" {
  #checkov:skip=CKV_OCI_9:OCI Vault CMK requires paid KMS resources beyond Always Free scope; bucket uses Oracle-managed encryption at rest plus client-side AES-256-CBC backup encryption
  compartment_id        = var.compartment_ocid
  namespace             = data.oci_objectstorage_namespace.ns.namespace
  name                  = "${var.project_name}-backups"
  access_type           = "NoPublicAccess"
  storage_tier          = "Standard"
  versioning            = "Enabled"
  object_events_enabled = true
}

resource "oci_objectstorage_object_lifecycle_policy" "backups_retention" {
  namespace = data.oci_objectstorage_namespace.ns.namespace
  bucket    = oci_objectstorage_bucket.backups.name

  rules {
    action      = "DELETE"
    is_enabled  = true
    name        = "expire-old-backup-versions"
    target      = "previous-object-versions"
    time_amount = 30
    time_unit   = "DAYS"
  }
}
