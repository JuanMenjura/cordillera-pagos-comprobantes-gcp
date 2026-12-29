resource "google_compute_network" "main" {
  project                 = var.project_id
  name                    = "${var.environment}-receipts"
  auto_create_subnetworks = false
}

resource "google_compute_subnetwork" "main" {
  #checkov:skip=CKV_GCP_26:Ninguna necesidad pide registrar conexiones de red. Se activarían en producción para investigar incidentes.
  project                  = var.project_id
  name                     = "${var.environment}-receipts"
  region                   = var.region
  network                  = google_compute_network.main.id
  ip_cidr_range            = "10.10.0.0/24"
  private_ip_google_access = true
}

resource "google_compute_firewall" "allow_iap_ssh" {
  project       = var.project_id
  name          = "${var.environment}-receipts-allow-iap-ssh"
  network       = google_compute_network.main.id
  direction     = "INGRESS"
  source_ranges = ["35.235.240.0/20"]

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }
}

resource "google_compute_firewall" "allow_load_balancer" {
  project       = var.project_id
  name          = "${var.environment}-receipts-allow-load-balancer"
  network       = google_compute_network.main.id
  direction     = "INGRESS"
  source_ranges = ["130.211.0.0/22", "35.191.0.0/16"]

  allow {
    protocol = "tcp"
    ports    = ["8080"]
  }
}
