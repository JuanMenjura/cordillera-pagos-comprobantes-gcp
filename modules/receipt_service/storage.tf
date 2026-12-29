resource "google_storage_bucket" "documents" {
  #checkov:skip=CKV_GCP_62:Los accesos se registran con la auditoría de Cloud Storage (audit.tf). Los registros de uso exigen otro bucket y Google no garantiza su entrega.
  project                     = var.project_id
  name                        = var.documents_bucket_name
  location                    = var.region
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
  force_destroy               = var.documents_deletable

  versioning {
    enabled = true
  }

  soft_delete_policy {
    retention_duration_seconds = 7 * 24 * 60 * 60
  }

  lifecycle_rule {
    action {
      type          = "SetStorageClass"
      storage_class = "COLDLINE"
    }

    condition {
      age            = 90
      matches_prefix = ["comprobantes/"]
    }
  }

  dynamic "retention_policy" {
    for_each = var.documents_deletable ? [] : [var.retention_days]

    content {
      is_locked        = false
      retention_period = retention_policy.value * 24 * 60 * 60
    }
  }
}

resource "google_storage_bucket_iam_member" "vm_creates_documents" {
  bucket = google_storage_bucket.documents.name
  role   = "roles/storage.objectCreator"
  member = "serviceAccount:${var.vm_service_account_email}"
}

resource "google_storage_bucket_iam_member" "vm_reads_documents" {
  bucket = google_storage_bucket.documents.name
  role   = "roles/storage.objectViewer"
  member = "serviceAccount:${var.vm_service_account_email}"
}
