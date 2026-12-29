output "documents_bucket" {
  description = "Bucket de documentos"
  value       = google_storage_bucket.documents.name
}

output "instance_group" {
  description = "Grupo administrado de la VM"
  value       = google_compute_instance_group_manager.server.name
}

output "service_ip" {
  description = "Dirección del servicio"
  value       = google_compute_global_address.service.address
}
