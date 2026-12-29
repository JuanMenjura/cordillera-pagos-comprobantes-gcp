terraform {
  backend "gcs" {
    bucket = "cordillera-pagos-comprobantes-tfstate"
    prefix = "dev"
  }
}
