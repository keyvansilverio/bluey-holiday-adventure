variable "compartment_ocid" {
  description = "OCI compartment OCID (or root tenancy OCID) where Always Free resources will be created"
  type        = string
}

variable "region" {
  description = "OCI Home Region (e.g. us-ashburn-1)"
  type        = string
  default     = "us-ashburn-1"
}

variable "config_file_profile" {
  description = "Profile name in ~/.oci/config created via oci session authenticate or oci setup config"
  type        = string
  default     = "compara-food"
}

variable "auth_type" {
  description = "OCI provider authentication mode: SecurityToken (oci session authenticate) or ApiKey"
  type        = string
  default     = "SecurityToken"
}

variable "project_name" {
  description = "Resource name prefix for Bluey Holiday Adventure"
  type        = string
  default     = "bluey-adventure"
}

variable "deployment_mode" {
  description = "Always Free topology: micro_dual (2x VM.Standard.E2.1.Micro) or ampere_single (1x VM.Standard.A1.Flex)"
  type        = string
  default     = "micro_dual"

  validation {
    condition     = contains(["micro_dual", "ampere_single"], var.deployment_mode)
    error_message = "deployment_mode must be 'micro_dual' or 'ampere_single'."
  }
}

variable "availability_domain_index" {
  description = "Availability Domain index in the region (0, 1, or 2)"
  type        = number
  default     = 1
}

variable "instance_ocpus" {
  description = "Ampere A1 OCPUs when deployment_mode = ampere_single (Always Free max 4)"
  type        = number
  default     = 2

  validation {
    condition     = var.instance_ocpus >= 1 && var.instance_ocpus <= 4
    error_message = "instance_ocpus must stay within OCI Always Free limits (1 to 4 OCPUs)."
  }
}

variable "instance_memory_in_gbs" {
  description = "Ampere A1 RAM in GB when deployment_mode = ampere_single (Always Free max 24 GB)"
  type        = number
  default     = 12

  validation {
    condition     = var.instance_memory_in_gbs >= 1 && var.instance_memory_in_gbs <= 24
    error_message = "instance_memory_in_gbs must stay within OCI Always Free limits (1 to 24 GB)."
  }
}

variable "boot_volume_size_in_gbs" {
  description = "Boot Volume size for app-vm (or single VM) in GB (50 to 100 GB; total volumes <= 200 GB Always Free)"
  type        = number
  default     = 50

  validation {
    condition     = var.boot_volume_size_in_gbs >= 50 && var.boot_volume_size_in_gbs <= 100
    error_message = "boot_volume_size_in_gbs must be between 50 and 100 GB to stay within OCI Always Free block storage limits."
  }
}

variable "data_boot_volume_size_in_gbs" {
  description = "Boot Volume size for data-vm in GB under micro_dual (50 to 100 GB; 100 + 50 = 150 GB <= 200 GB Always Free)"
  type        = number
  default     = 100

  validation {
    condition     = var.data_boot_volume_size_in_gbs >= 50 && var.data_boot_volume_size_in_gbs <= 100
    error_message = "data_boot_volume_size_in_gbs must be between 50 and 100 GB to stay within OCI Always Free block storage limits."
  }
}

variable "data_volume_size_in_gbs" {
  description = "Dedicated Block Volume size for /data/postgres in GB when deployment_mode = ampere_single (50 to 100 GB)"
  type        = number
  default     = 100

  validation {
    condition     = var.data_volume_size_in_gbs >= 50 && var.data_volume_size_in_gbs <= 100
    error_message = "data_volume_size_in_gbs must be between 50 and 100 GB to stay within OCI Always Free block storage limits."
  }
}

variable "ssh_public_key_path" {
  description = "Path to the SSH public key authorized on the VMs"
  type        = string
  default     = "~/.ssh/id_ed25519.pub"
}

variable "ssh_allowed_cidr" {
  description = "CIDR block allowed for SSH access (replace with your public /32 IP in terraform.tfvars)"
  type        = string
  default     = "203.0.113.0/32"
}
