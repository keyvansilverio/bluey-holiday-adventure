output "availability_domain" {
  description = "Selected Availability Domain for instances and volumes"
  value       = local.ad_name
}

output "deployment_mode" {
  description = "Active deployment topology (micro_dual or ampere_single)"
  value       = var.deployment_mode
}

output "app_public_ip" {
  description = "Public IP of the application VM (Caddy + FastAPI)"
  value       = var.deployment_mode == "micro_dual" ? oci_core_instance.app_micro[0].public_ip : oci_core_instance.app[0].public_ip
}

output "app_private_ip" {
  description = "Private VCN IP of the application VM"
  value       = var.deployment_mode == "micro_dual" ? oci_core_instance.app_micro[0].private_ip : oci_core_instance.app[0].private_ip
}

output "data_public_ip" {
  description = "Public IP of the data VM (SSH / maintenance)"
  value       = var.deployment_mode == "micro_dual" ? oci_core_instance.data_micro[0].public_ip : oci_core_instance.app[0].public_ip
}

output "data_private_ip" {
  description = "Private VCN IP of the data VM (PostgreSQL)"
  value       = var.deployment_mode == "micro_dual" ? oci_core_instance.data_micro[0].private_ip : oci_core_instance.app[0].private_ip
}

output "ssh_app_command" {
  description = "SSH command to connect to the application VM"
  value       = "ssh -i ~/.ssh/id_ed25519 ubuntu@${var.deployment_mode == "micro_dual" ? oci_core_instance.app_micro[0].public_ip : oci_core_instance.app[0].public_ip}"
}

output "ssh_data_command" {
  description = "SSH command to connect to the data VM"
  value       = "ssh -i ~/.ssh/id_ed25519 ubuntu@${var.deployment_mode == "micro_dual" ? oci_core_instance.data_micro[0].public_ip : oci_core_instance.app[0].public_ip}"
}

output "backup_bucket_name" {
  description = "Object Storage bucket for PostgreSQL backups"
  value       = oci_objectstorage_bucket.backups.name
}

output "object_storage_namespace" {
  description = "OCI tenancy Object Storage namespace"
  value       = data.oci_objectstorage_namespace.ns.namespace
}
