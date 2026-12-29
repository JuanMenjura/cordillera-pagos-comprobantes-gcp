output "documents_bucket" {
  description = "Bucket de documentos"
  value       = module.receipt_service.documents_bucket
}

output "instance_group" {
  description = "Grupo administrado de la VM"
  value       = module.receipt_service.instance_group
}

output "service_ip" {
  description = "Dirección del servicio"
  value       = module.receipt_service.service_ip
}
