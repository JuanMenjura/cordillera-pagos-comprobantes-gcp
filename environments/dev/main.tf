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
}
