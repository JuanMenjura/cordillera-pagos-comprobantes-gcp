project_id  = "cordillera-pagos-comprobantes"
region      = "us-central1"
environment = "dev"

documents_bucket_name    = "cordillera-pagos-comprobantes-dev-receipts"
retention_days           = 1827
documents_deletable      = false
vm_service_account_email = "dev-receipts-vm@cordillera-pagos-comprobantes.iam.gserviceaccount.com"

zone                 = "us-central1-a"
machine_type         = "n2d-custom-2-4096"
boot_image           = "projects/debian-cloud/global/images/debian-12-bookworm-v20261222"
boot_disk_size_gb    = 30
local_retention_days = 7

certificate_name = "dev-receipts"
