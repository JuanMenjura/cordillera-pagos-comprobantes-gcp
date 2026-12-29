# Guía de validación

Continúa las pruebas de la [línea base](../001-servicio-comprobantes/quickstart.md), con su misma preparación. Todo lo
temporal se crea y se borra con aprobación del autor.

## P9. Límite de la identidad de apply (principio IV)

Después del bootstrap y **antes del apply**.

1. Crear una cuenta de servicio temporal con el mismo rol y la misma condición que la identidad de apply.
2. Con esa identidad, leer la política del proyecto.
3. Con esa identidad, intentar asignarse `roles/viewer`.
4. Quitar sus permisos y eliminarla.

**Esperado**: el bootstrap acepta la condición, el paso 2 funciona y el paso 3 se rechaza. El paso 2 descarta que el
rechazo se deba a permisos que aún no se activan.

## P10. Solo las diferencias esperadas (FR-028)

Revisar el comentario del plan en el pull request.

**Esperado**: `1 to add, 1 to change, 0 to destroy`, con los dos recursos de [plan.md](./plan.md#plan-de-terraform-esperado).
En el bucket solo aparece `lifecycle_rule`.

## P11. Archivado (FR-021 a FR-024)

1. Leer la regla con `gcloud storage buckets describe`.
2. Subir como administrador un comprobante de prueba directamente en Coldline, en una carpeta de hace 4 meses.
3. Descargarlo por la dirección del servicio y comparar su SHA-256.
4. Intentar borrar esa versión como administrador.
5. En el bucket temporal `cordillera-pagos-comprobantes-tmp-p11`, anotar de cada PDF la clase, la versión y la fecha de
   conservación. El autor lo creó el 2026-12-29 con retención de 7 días sin bloquear, versionado, la misma regla con
   edad 0, y un PDF en `comprobantes/` y otro en `certificados/`.
6. Revisar ambos PDF el 2026-12-30.
7. Retirar la retención y borrar el bucket temporal, se haya observado el cambio o no.

**Esperado**: la regla indica Coldline, 90 días y solo `comprobantes/`. El PDF se descarga idéntico, con
`X-Document-Source: bucket`, y su borrado se rechaza por la retención. En el bucket temporal, solo cambia de clase el
PDF de `comprobantes/`, y su fecha de conservación y su versión son las mismas.

**Si el 2026-12-30 no ha cambiado de clase**: el resultado se declara "sin observar", no como falla. La regla puede
tardar 24 horas en entrar en vigor, y Google no promete cuándo actúa después. En ese caso, FR-024 se apoya en la
documentación (D16) y en el paso 4.

El bucket temporal no demuestra el plazo de 90 días. Eso se comprueba en la regla.

## P12. Registro de accesos (FR-025 a FR-027)

1. Crear en la VM un comprobante y un certificado, y esperar su copia.
2. Leer ambos con la identidad del autor.
3. Con una cuenta de servicio temporal sin permisos sobre el bucket, intentar leer, sobrescribir y borrar.
4. Intentar una lectura anónima.
5. Buscar los eventos:

   ```bash
   gcloud logging read \
     'logName:"cloudaudit.googleapis.com%2Fdata_access" AND protoPayload.serviceName="storage.googleapis.com"' \
     --freshness=1h \
     --format='table(timestamp,protoPayload.methodName,protoPayload.authenticationInfo.principalEmail,protoPayload.resourceName,protoPayload.status.code)'
   ```

6. Repetir la búsqueda para el bucket de estado, después de un plan del pipeline.
7. Eliminar la cuenta temporal.

**Esperado**: los accesos de los pasos 1 a 3 aparecen con los cinco datos, y los rechazos con el código 7. También
aparecen los del bucket de estado. El resultado del paso 4 se anota, sea cual sea: la documentación no lo define.

La salida contiene correos: no se copia al repositorio sin retirarlos.

## P13. Costo (FR-029)

Medir el volumen del registro tras un día completo y actualizar la tabla de [plan.md](./plan.md#costo-estimado).

**Esperado**: USD 150 al mes o menos.
