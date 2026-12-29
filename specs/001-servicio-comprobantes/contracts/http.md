# Contrato HTTP

Los comercios usan `https://<IP>/`. El balanceador entrega la solicitud a la VM por HTTP en el puerto
8080.

| Solicitud | Respuesta |
|---|---|
| `GET /health` | `200` con `ok`. No consulta el bucket |
| `GET /<tipo>/<AAAA>/<MM>/<DD>/<nombre>.pdf`, en disco | `200`, `application/pdf`, desde el disco |
| La misma ruta, solo en el bucket | `200`, `application/pdf`, desde el bucket |
| La misma ruta, en ninguno de los dos | `404` |
| Documento fuera del disco y bucket sin respuesta | `503` |
| Ruta con otro formato, incluidos `..` y listados | `404`, sin consultar el disco ni el bucket |
| Otro método | `405` |

- El puerto 80 no está publicado.
- La versión mínima es TLS 1.2.
- El encabezado `X-Document-Source` indica `disk` o `bucket`. Las pruebas lo usan para comprobar el
  origen.
- No hay autorización por comercio. El servidor de prueba solo maneja archivos de prueba.
