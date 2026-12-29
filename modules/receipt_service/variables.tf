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

variable "documents_bucket_name" {
  description = "Nombre del bucket de documentos, el mismo de la condición del bootstrap"
  type        = string
}

variable "retention_days" {
  description = "Días que se conserva cada copia"
  type        = number
}

variable "documents_deletable" {
  description = "Retira la retención y permite destruir el bucket con su contenido"
  type        = bool
}

variable "vm_service_account_email" {
  description = "Identidad de la VM, creada por el bootstrap"
  type        = string
}

variable "zone" {
  description = "Zona de la VM"
  type        = string
}

variable "machine_type" {
  description = "Tipo de VM"
  type        = string
}

variable "boot_image" {
  description = "Imagen exacta de Debian 12"
  type        = string
}

variable "boot_disk_size_gb" {
  description = "Tamaño del disco en GB"
  type        = number
}

variable "local_retention_days" {
  description = "Días que un documento copiado permanece en el disco"
  type        = number
}

variable "certificate_name" {
  description = "Certificado cargado por el bootstrap"
  type        = string
}

variable "labels" {
  description = "Etiquetas de costo del disco, que no recibe las del proveedor"
  type        = map(string)
}
