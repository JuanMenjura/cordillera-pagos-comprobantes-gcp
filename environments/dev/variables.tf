variable "project_id" {
  description = "Proyecto de Google Cloud"
  type        = string
}

variable "region" {
  description = "Región de los recursos"
  type        = string
}

variable "environment" {
  description = "Nombre del ambiente; prefijo de los recursos"
  type        = string
}
