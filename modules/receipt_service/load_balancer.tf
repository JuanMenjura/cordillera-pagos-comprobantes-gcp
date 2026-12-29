resource "google_compute_global_address" "service" {
  project = var.project_id
  name    = "${var.environment}-receipts"
}

resource "google_compute_health_check" "load_balancer" {
  project             = var.project_id
  name                = "${var.environment}-receipts-load-balancer"
  check_interval_sec  = 5
  timeout_sec         = 5
  healthy_threshold   = 2
  unhealthy_threshold = 2

  http_health_check {
    port         = 8080
    request_path = "/health"
  }
}

resource "google_compute_backend_service" "server" {
  project                         = var.project_id
  name                            = "${var.environment}-receipts"
  load_balancing_scheme           = "EXTERNAL_MANAGED"
  protocol                        = "HTTP"
  port_name                       = "http"
  health_checks                   = [google_compute_health_check.load_balancer.id]
  connection_draining_timeout_sec = 10

  backend {
    group = google_compute_instance_group_manager.server.instance_group
  }
}

resource "google_compute_url_map" "service" {
  project         = var.project_id
  name            = "${var.environment}-receipts"
  default_service = google_compute_backend_service.server.id
}

resource "google_compute_ssl_policy" "service" {
  project         = var.project_id
  name            = "${var.environment}-receipts"
  profile         = "MODERN"
  min_tls_version = "TLS_1_2"
}

resource "google_compute_target_https_proxy" "service" {
  project          = var.project_id
  name             = "${var.environment}-receipts"
  url_map          = google_compute_url_map.service.id
  ssl_certificates = ["projects/${var.project_id}/global/sslCertificates/${var.certificate_name}"]
  ssl_policy       = google_compute_ssl_policy.service.id
}

resource "google_compute_global_forwarding_rule" "https" {
  project               = var.project_id
  name                  = "${var.environment}-receipts-https"
  load_balancing_scheme = "EXTERNAL_MANAGED"
  ip_address            = google_compute_global_address.service.id
  port_range            = "443"
  target                = google_compute_target_https_proxy.service.id
}
