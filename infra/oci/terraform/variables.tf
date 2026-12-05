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
  description = "Ampere A1 OCPUs when deployment_mode = ampere_single"
  type        = number
  default     = 2
}

variable "instance_memory_in_gbs" {
  description = "Ampere A1 RAM in GB when deployment_mode = ampere_single"
  type        = number
  default     = 12
}

variable "boot_volume_size_in_gbs" {
  description = "Boot Volume size for app-vm (or single VM) in GB (minimum 50 GB)"
  type        = number
  default     = 50
}

variable "data_boot_volume_size_in_gbs" {
  description = "Boot Volume size for data-vm in GB under micro_dual (100 + 50 = 150 GB <= 200 GB Always Free)"
  type        = number
  default     = 100
}

variable "data_volume_size_in_gbs" {
  description = "Dedicated Block Volume size for /data/postgres in GB when deployment_mode = ampere_single"
  type        = number
  default     = 100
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
