# Modelo de datos

Solo lo que cambia frente a la [línea base](../001-servicio-comprobantes/data-model.md).

## Copia conservada

| Campo | Regla |
|---|---|
| Clase | `STANDARD` al copiarse. Un comprobante pasa a `COLDLINE` a los 90 días de su copia. Un certificado no cambia |

El cambio va en un solo sentido y no modifica el contenido, el nombre ni la fecha de conservación.

## Registro de acceso

| Campo | Origen en la entrada de auditoría |
|---|---|
| Identidad | `protoPayload.authenticationInfo.principalEmail`. Puede faltar en una lectura rechazada de una persona (D17) |
| Hora | `timestamp` |
| Operación | `protoPayload.methodName` |
| Documento | `protoPayload.resourceName` |
| Resultado | `protoPayload.status`: vacío si se permitió, código 7 si se rechazó por permisos |

Se conserva 30 días.
