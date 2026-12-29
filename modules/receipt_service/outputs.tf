output "documents_bucket" {
  description = "Bucket de documentos"
  value       = google_storage_bucket.documents.name
}
