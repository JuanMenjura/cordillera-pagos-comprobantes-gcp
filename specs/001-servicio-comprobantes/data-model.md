# Modelo de datos

## Documento

| Campo | Regla |
|---|---|
| Tipo | `comprobantes` o `certificados` |
| Fecha | Año, mes y día de generación |
| Nombre | Termina en `.pdf` |
| Contenido | PDF; no cambia después de generado |

La ruta es la misma en el disco y en el bucket: `<tipo>/<AAAA>/<MM>/<DD>/<nombre>.pdf`. Así el servidor
encuentra la copia sin un índice.

### Estados

| Estado | En disco | En el bucket | Pasa al siguiente cuando |
|---|---|---|---|
| Nuevo | Sí | No | La copia termina, en 5 minutos como máximo |
| Copiado | Sí | Sí | Cumple 7 días y el MD5 coincide |
| Retirado | No | Sí | Cumple 5 años desde su copia |

Un documento nuevo que no logra copiarse sigue en disco, sin importar su edad.

## Copia conservada

| Campo | Regla |
|---|---|
| Fecha de copia | La asigna el bucket |
| Conservada hasta | Fecha de copia más 1827 días: 5 años con hasta dos bisiestos |
| MD5 | Lo calcula el bucket; confirma la copia |
| Versión | Un reemplazo crea otra versión y conserva la original |

## Cambio de infraestructura

| Campo | Dónde queda |
|---|---|
| Autor y contenido | Pull request y commits |
| Efecto previsto | Comentario del plan en el pull request y plan guardado |
| Aprobador y fecha | Environment de GitHub |
| Resultado | Ejecución del pipeline y registros de auditoría de Google Cloud |
