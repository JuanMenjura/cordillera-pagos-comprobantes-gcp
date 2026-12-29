locals {
  labels = {
    aplicacion       = "comprobantes"
    ambiente         = var.environment
    centro_costo     = "pagos"
    administrado_por = "terraform"
  }
}

provider "google" {
  project        = var.project_id
  region         = var.region
  default_labels = local.labels
}

module "receipt_service" {
  source = "../../modules/receipt_service"

  project_id  = var.project_id
  region      = var.region
  zone        = var.zone
  environment = var.environment
  labels      = local.labels

  documents_bucket_name    = var.documents_bucket_name
  retention_days           = var.retention_days
  documents_deletable      = var.documents_deletable
  vm_service_account_email = var.vm_service_account_email

  machine_type         = var.machine_type
  boot_image           = var.boot_image
  boot_disk_size_gb    = var.boot_disk_size_gb
  local_retention_days = var.local_retention_days

  certificate_name = var.certificate_name
}
