provider "google" {
  project = var.project_id
  region  = var.region

  default_labels = {
    aplicacion       = "comprobantes"
    ambiente         = var.environment
    centro_costo     = "pagos"
    administrado_por = "terraform"
  }
}

module "receipt_service" {
  source = "../../modules/receipt_service"

  project_id  = var.project_id
  region      = var.region
  environment = var.environment

  documents_bucket_name    = var.documents_bucket_name
  retention_days           = var.retention_days
  documents_deletable      = var.documents_deletable
  vm_service_account_email = var.vm_service_account_email
}
