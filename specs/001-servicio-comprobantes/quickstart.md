# Guía de validación

Las pruebas corren sobre `dev`, con archivos de prueba. Las respuestas esperadas están en el
[contrato HTTP](./contracts/http.md).

## Preparación

- Ambiente desplegado con [bootstrap](./plan.md#orden-de-construcción) y pipeline.
- `gcloud` autenticado, con acceso por IAP y OS Login.
- Una red externa a Google Cloud.

```bash
IP=$(terraform -chdir=environments/dev output -raw service_ip)
BUCKET=$(terraform -chdir=environments/dev output -raw documents_bucket)
```

`curl` usa `-k` porque el certificado es autofirmado.

## P1. Descarga por HTTPS (FR-001, FR-003)

1. Crear un PDF de prueba en la VM, en la carpeta de hoy.
2. Descargarlo con `curl -k https://$IP/<ruta>` y comparar su SHA-256 con el original.
3. Ejecutar `curl http://$IP/`.

**Esperado**: los SHA-256 coinciden y la conexión sin cifrar falla.

## P2. Sin acceso directo (FR-004, FR-005)

1. Comprobar con `gcloud compute instances list` que la VM no tiene IP externa.
2. Buscar puertos abiertos en `$IP` desde la red externa.
3. Entrar con `gcloud compute ssh --tunnel-through-iap`, con una identidad autorizada y con otra que no
   lo está.

**Esperado**: solo responde el puerto 443 y solo entra la identidad autorizada.

## P3. Conservación (FR-006 a FR-010)

1. Crear un PDF y medir cuánto tarda en aparecer en `gs://$BUCKET`.
2. Consultar la fecha de conservación del objeto.
3. Intentar borrarlo y sobrescribirlo desde la VM.
4. Sobrescribirlo como administrador y listar las versiones con `gcloud storage ls -a`.
5. Borrar el PDF del disco y esperar dos ciclos de copia.
6. Solicitar el objeto sin autenticación.

**Esperado**: la copia tarda 5 minutos como máximo y se conserva 5 años. La VM recibe un rechazo. La
versión original sigue disponible después de los pasos 4 y 5. El acceso anónimo falla.

## P4. Reemplazo del servidor (FR-002, FR-011 a FR-014)

1. Copiar al bucket un PDF en una carpeta de hace 3 meses, sin ponerlo en la VM.
2. Anotar la IP y el nombre de la VM.
3. Consultar `/health` cada segundo desde la red externa y registrar cada respuesta con su hora.
4. Detener la aplicación en la VM y no intervenir.
5. Repetir con un cambio de plantilla aplicado por el pipeline.
6. Descargar el PDF del paso 1.

**Esperado**: el corte dura 5 minutos como máximo en ambos casos. La IP y el nombre no cambian, y nunca
hay dos VM activas. El PDF se descarga con `X-Document-Source: bucket`.

## P5. Retiro del disco (FR-020, SC-009)

1. Crear en la VM dos PDF con fecha de modificación de hace 8 días (`touch -d '8 days ago'`).
2. Copiar uno al bucket. Para el otro, subir a la misma ruta un contenido distinto, de modo que la copia
   no se pueda confirmar.
3. Ejecutar el servicio de retiro.
4. Descargar el PDF retirado.

**Esperado**: se retira solo el que tiene copia confirmada, y se descarga desde el bucket. El otro sigue
en disco.

## P6. Cambio revisado (FR-015 a FR-017)

1. Abrir un pull request con un cambio menor y revisar el comentario del plan.
2. Integrarlo y dejar el apply sin aprobar.
3. Aprobarlo y comparar el resultado con el plan guardado.
4. Localizar autor, aprobador, fecha y contenido.

**Esperado**: nada se aplica antes de la aprobación, el resultado coincide con el plan y los cuatro datos
están disponibles.

## P7. Reconstrucción (FR-018)

Sin ambiente desplegado, seguir solo la documentación del repositorio. Sumar lo que tarda el bootstrap y
lo que pasa entre la integración en `main` y la primera respuesta de `/health`. El primer despliegue sirve
como medición si no necesitó correcciones.

**Esperado**: menos de 1 hora.

## P8. Costo (FR-019)

Cargar los componentes del [plan](./plan.md#costo-estimado) en la calculadora de Google Cloud.

**Esperado**: USD 150 al mes o menos.

## Cierre

Solo a pedido del autor. Tras las pruebas, el ambiente queda desplegado.

1. Integrar un pull request con `documents_deletable = true`.
2. Ejecutar `destroy.yml` y aprobarlo.
3. Comprobar que no quedan VM, balanceador, IP ni bucket de documentos.
