# Contrato del módulo `receipt_service`

## Entradas

| Variable | Descripción | Valor en `dev` |
|---|---|---|
| `project_id` | Proyecto de Google Cloud | Definido por ambiente |
| `documents_bucket_name` | Nombre del bucket de documentos, el mismo de la condición del bootstrap | Definido por ambiente |
| `region`, `zone` | Ubicación | `us-central1`, `us-central1-a` |
| `environment` | Nombre del ambiente; prefijo de los recursos | `dev` |
| `labels` | Etiquetas de costo del disco, que no recibe las del proveedor | Las cuatro del ambiente |
| `machine_type` | Tipo de VM | `n2d-custom-2-4096` |
| `boot_image` | Imagen exacta de Debian 12 | Fijada |
| `boot_disk_size_gb` | Tamaño del disco | `30` |
| `vm_service_account_email` | Identidad de la VM, creada por el bootstrap | Definida por ambiente |
| `certificate_name` | Certificado cargado por el bootstrap | Definido por ambiente |
| `retention_days` | Conservación de las copias | `1827` |
| `local_retention_days` | Permanencia en disco | `7` |
| `documents_deletable` | Permite destruir el bucket con su contenido | `false` |

Las etiquetas `aplicacion`, `ambiente`, `centro_costo` y `administrado_por` se definen en cada ambiente. El
proveedor las aplica a los recursos y el módulo las recibe en `labels` para el disco de la VM.

## Salidas

| Salida | Uso |
|---|---|
| `service_ip` | Dirección del servicio |
| `documents_bucket` | Pruebas de conservación |
| `instance_group` | Pruebas de reemplazo |
