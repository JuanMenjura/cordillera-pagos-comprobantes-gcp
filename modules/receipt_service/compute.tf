resource "google_compute_instance_template" "server" {
  project      = var.project_id
  name_prefix  = "${var.environment}-receipts-"
  region       = var.region
  machine_type = var.machine_type

  disk {
    source_image = var.boot_image
    boot         = true
    auto_delete  = true
    disk_type    = "pd-balanced"
    disk_size_gb = var.boot_disk_size_gb
    labels       = var.labels
  }

  network_interface {
    subnetwork = google_compute_subnetwork.main.id
  }

  service_account {
    email  = var.vm_service_account_email
    scopes = ["cloud-platform"]
  }

  shielded_instance_config {
    enable_secure_boot          = true
    enable_vtpm                 = true
    enable_integrity_monitoring = true
  }

  metadata = {
    enable-oslogin         = "TRUE"
    block-project-ssh-keys = "TRUE"
    startup-script         = file("${path.module}/files/startup.sh")
    bucket-py              = file("${path.module}/files/bucket.py")
    server-py              = file("${path.module}/files/server.py")
    prune_documents-py     = file("${path.module}/files/prune_documents.py")
    sync_documents-sh      = file("${path.module}/files/sync_documents.sh")
    documents-bucket       = google_storage_bucket.documents.name
    local-retention-days   = var.local_retention_days
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "google_compute_health_check" "autohealing" {
  project             = var.project_id
  name                = "${var.environment}-receipts-autohealing"
  check_interval_sec  = 10
  timeout_sec         = 5
  healthy_threshold   = 1
  unhealthy_threshold = 3

  http_health_check {
    port         = 8080
    request_path = "/health"
  }
}

resource "google_compute_instance_group_manager" "server" {
  project            = var.project_id
  name               = "${var.environment}-receipts"
  zone               = var.zone
  base_instance_name = "${var.environment}-receipts"
  target_size        = 1

  version {
    instance_template = google_compute_instance_template.server.self_link_unique
  }

  named_port {
    name = "http"
    port = 8080
  }

  auto_healing_policies {
    health_check      = google_compute_health_check.autohealing.id
    initial_delay_sec = 180
  }

  update_policy {
    type                  = "PROACTIVE"
    minimal_action        = "REPLACE"
    replacement_method    = "RECREATE"
    max_surge_fixed       = 0
    max_unavailable_fixed = 1
  }
}
