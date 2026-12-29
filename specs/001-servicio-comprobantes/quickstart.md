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

En la VM, los documentos están en `/var/lib/receipts/documents`. Los archivos de prueba se crean con
`sudo -u receipts`, para que el servicio pueda leerlos y retirarlos. Servicios de systemd:
`receipts-server`, `receipts-sync@recent`, `receipts-sync@all` y `receipts-prune`.

## P1. Descarga por HTTPS (FR-001, FR-003)

1. Crear un PDF de prueba en la VM, en la carpeta de hoy.
2. Descargarlo con `curl -k https://$IP/<ruta>` y comparar su SHA-256 con el original.
3. Ejecutar `curl http://$IP/`.
4. Pedir `/health` con TLS 1.1 y luego con TLS 1.2, desde el mismo equipo:

   ```bash
   curl -kv --tlsv1.1 --tls-max 1.1 https://$IP/health
   curl -kv --tlsv1.2 --tls-max 1.2 https://$IP/health
   ```

**Esperado**: los SHA-256 coinciden. Sin cifrar no se entrega contenido: `curl` termina con error y sin
código HTTP, aunque el puerto 80 acepte la conexión TCP. Con TLS 1.1, el servidor rechaza la
conexión con una alerta, como `alert protocol version`; con TLS 1.2 responde `200`.

Un error como `no protocols available` no sirve como evidencia: indica que el cliente bloqueó TLS 1.1 antes
de enviar la solicitud, como hace OpenSSL 3. El `curl` incluido en macOS sí la envía.

*Ajuste del 2026-12-29, posterior a la ejecución*: antes decía que la conexión sin cifrar falla. Se precisó
porque el puerto 80 acepta la conexión TCP y la corta sin entregar contenido.

## P2. Sin acceso directo (FR-004, FR-005)

1. Comprobar con `gcloud compute instances list` que la VM no tiene IP externa.
2. Buscar puertos abiertos en `$IP` desde la red externa.
3. Entrar una vez con la identidad autorizada, con `gcloud compute ssh --tunnel-through-iap`, y comparar
   `whoami` con el usuario de `gcloud compute os-login describe-profile`.
4. Con aprobación del autor, crear con `gcloud` una cuenta de servicio temporal, fuera de Terraform:
   - Recibe solo `roles/compute.viewer`, para que pueda ver la VM.
   - El autor recibe `roles/iam.serviceAccountTokenCreator` solo sobre ella. No se crean llaves.
5. Confirmar que la cuenta temporal ve la VM, con `gcloud compute instances describe` y
   `--impersonate-service-account`.
6. Abrir el túnel con la misma suplantación, con `gcloud compute start-iap-tunnel <VM> 22`, y registrar
   el error. Se usa el túnel y no `ssh` para que OS Login no intervenga.
7. Abrir el mismo túnel con la identidad autorizada.
8. Quitar los permisos y eliminar la cuenta temporal.

**Esperado**: la VM no tiene IP externa. En la dirección del balanceador solo el puerto 443 entrega el
servicio; el 80 también aparece abierto, pero no entrega contenido
([documentación](https://docs.cloud.google.com/load-balancing/docs/https/request-distribution#open_ports)).
El paso 3 entra con el usuario de OS Login. El
paso 5 funciona, el paso 6 falla con un error de IAP (4033) y el paso 7 abre el túnel. El 4033 también
aparece si la VM no existe o está apagada; los pasos 5 y 7 descartan esas causas.

*Ajuste del 2026-12-29, posterior a la ejecución*: antes decía que solo responde el puerto 443. Se precisó
porque los balanceadores externos globales siempre muestran abiertos los puertos 80 y 443.

## P3. Conservación (FR-006 a FR-010)

1. Crear un PDF y medir cuánto tarda en aparecer en `gs://$BUCKET`.
2. Consultar la fecha de conservación del objeto.
3. Intentar borrarlo y sobrescribirlo desde la VM.
4. Sobrescribirlo como administrador y listar las versiones con `gcloud storage ls -a`.
5. Borrar el PDF del disco y esperar dos ciclos de copia.
6. Solicitar el objeto sin autenticación.
7. Crear un PDF nuevo en una carpeta de hace 30 días y medir cuánto tarda su copia.

**Esperado**: las copias de los pasos 1 y 7 tardan 5 minutos como máximo, y se conservan 5 años. La VM recibe un rechazo. La
versión original sigue disponible después de los pasos 4 y 5. El acceso anónimo falla.

## P4. Reemplazo del servidor (FR-002, FR-011 a FR-014, SC-003)

Preparación, antes de cada caso:

1. Crear un PDF en la VM y esperar a que aparezca en el bucket.
2. Copiar al bucket otro PDF, en una carpeta de hace 3 meses, sin ponerlo en la VM.
3. Anotar la IP y el nombre de la VM.
4. Consultar `/health` cada segundo desde la red externa y registrar cada respuesta con su hora.

| Caso | Acción |
|---|---|
| A. Aplicación detenida | Detener la aplicación en la VM y no intervenir |
| B. VM eliminada | Eliminar la VM con `gcloud compute instances delete` y no intervenir |

Después de cada caso, comparar la IP y el nombre, y descargar los dos PDF.

**Esperado**, en cada caso por separado: el corte dura 5 minutos como máximo, la IP y el nombre no cambian
y nunca hay dos VM activas. Los dos PDF se descargan con `X-Document-Source: bucket`, incluido el que
copió la VM anterior.

## P5. Retiro del disco (FR-020, SC-009)

1. Crear en la VM dos PDF con fecha de modificación de hace 8 días (`touch -d '8 days ago'`).
2. Copiar uno al bucket. Para el otro, subir a la misma ruta un contenido distinto, de modo que la copia
   no se pueda confirmar.
3. Ejecutar el servicio de retiro.
4. Descargar el PDF retirado.

**Esperado**: se retira solo el que tiene copia confirmada, y se descarga desde el bucket. El otro sigue
en disco.

## P6. Cambio revisado (FR-013, FR-015 a FR-017)

1. Abrir un pull request con un cambio menor en la plantilla de la VM y revisar el comentario del plan.
2. Integrarlo y dejar el apply sin aprobar.
3. Aprobarlo y comparar el resultado con el plan guardado.
4. Localizar autor, aprobador, fecha y contenido.
5. Comprobar que la VM se reemplazó con el mismo nombre y sin una segunda VM activa.
6. Integrar otro pull request que solo toque documentos.

**Esperado**: nada se aplica antes de la aprobación, el resultado coincide con el plan y los cuatro datos
están disponibles. El cambio de documentos no pide aprobación ni ejecuta el apply.

## P7. Reconstrucción (FR-018)

Sin ambiente desplegado, seguir solo la documentación del repositorio. Sumar lo que tardan el bootstrap y
la configuración de GitHub, y lo que pasa entre la integración en `main` y la primera respuesta de `/health`. El primer despliegue sirve
como medición si no necesitó correcciones. Registrar el total y, por aparte, la espera de la aprobación.

**Esperado**: menos de 1 hora.

## P8. Costo (FR-019)

Cargar los componentes del [plan](./plan.md#costo-estimado) en la calculadora de Google Cloud.

**Esperado**: USD 150 al mes o menos.

## Cierre

Solo a pedido del autor. Tras las pruebas, el ambiente queda desplegado.

1. Integrar un pull request con `documents_deletable = true`.
2. Ejecutar `destroy.yml` y aprobarlo.
3. Comprobar que no quedan VM, balanceador, IP ni bucket de documentos.

El borrado temporal conserva los objetos 7 días más, así que puede quedar un cobro mínimo.
