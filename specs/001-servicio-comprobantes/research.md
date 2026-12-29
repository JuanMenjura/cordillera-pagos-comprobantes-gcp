# Decisiones de diseño

Cada decisión responde a una necesidad (N1 a N8) o a un incidente de [spec.md](./spec.md).

## Resumen

| ID | Decisión | Motivo | Alternativa descartada |
|---|---|---|---|
| D1 | Balanceador de aplicaciones externo global con IP estática, solo puerto 443 | Entrada única y estable (N1) | IP pública en la VM: incumple N2 |
| D2 | VM `n2d-custom-2-4096` con Debian 12, sin IP externa, en un grupo administrado zonal de tamaño 1 con autohealing | Reemplazo automático (N5) y la capacidad exacta que pide el caso | VM suelta: el reemplazo depende de una persona. Otros tipos de máquina: ver [D2](#d2-tipo-de-máquina) |
| D3 | Reemplazo RECREATE, sin instancia adicional | Conserva el nombre del host y evita dos hosts con una licencia (N5) | Crear la nueva antes de borrar la anterior: menos corte, pero dos hosts activos |
| D4 | Bucket privado con versionado y retención de 5 años sin bloquear | Conservar e impedir borrados (N3, N4) | Retención bloqueada: es irreversible e impide destruir el ambiente de prueba |
| D5 | Copia cada minuto con `gcloud storage rsync` y un temporizador de systemd | El software solo escribe en disco local (N3) | Cloud Storage FUSE: no admite escritura en buckets con retención |
| D6 | Private Google Access, sin Cloud NAT | La VM solo necesita las API de Google (N2, N8) | Cloud NAT: se agrega si el proveedor exige salida a internet |
| D7 | Administración solo por Identity-Aware Proxy y OS Login | Evita repetir la exposición del puerto (N2) | Bastión con IP pública |
| D8 | Certificado autofirmado que crea el bootstrap; Terraform lo referencia por nombre | No hay dominio, y la llave no queda en el estado ni en el plan (N1) | Certificado administrado por Google: requiere un dominio |
| D9 | Estado remoto en un bucket propio, versionado, cifrado y con bloqueo | Auditable y recuperable (N6, N7) | Estado local |
| D10 | Workload Identity Federation limitada a este repositorio | Sin llaves de larga duración (N6) | Llave JSON en un secreto |
| D11 | Una identidad para el plan, de lectura, y otra para el apply, de escritura | Privilegio mínimo (N6) | Una sola identidad |
| D12 | El plan corre con `-lock=false`; el apply bloquea. Una ejecución por ambiente a la vez | Bloquear exige escritura en el estado (N6) | Dar escritura a la identidad de plan |
| D13 | El plan se guarda, se aprueba y se aplica ese mismo archivo | Lo aprobado es lo que se aplica (N6) | Recalcular el plan en el apply |
| D14 | Un módulo y una carpeta por ambiente | Un segundo ambiente no duplica código (N7) | Copiar los archivos |
| D15 | Disco temporal: se retira lo copiado con más de 7 días y se lee del bucket lo que falta | El disco no se llena y el historial sigue disponible (incidente de marzo, N3) | Restaurar al arrancar: alarga el reemplazo. Ampliar el disco: aplaza el problema |

## Precisiones

### D2: tipo de máquina

`n2d-custom-2-4096` da 2 vCPU sin CPU compartida y 4 GB, justo lo que pide el caso, por USD 53 al mes
sin contar el descuento por uso continuo. El tipo es una variable del módulo.

| Alternativa | USD al mes | Por qué se descarta |
|---|---|---|
| `e2-medium` | 25 | CPU compartida: solo sostiene el 50 % de cada vCPU |
| `e2-custom-2-4096` | 42 | Sin descuento por uso continuo. Queda como respaldo si no hay cuota N2D |
| `n4d-custom` | 55 | Exige Hyperdisk |
| `n4-custom` | 59 | Exige Hyperdisk |
| `n2-custom` | 61 | Más costo por la misma capacidad |
| `n2d-standard-2`, `n2-standard-2` | - | Pagan 4 GB que no se necesitan |
| ARM | - | Compatibilidad del software sin confirmar |

### D2 y D3: nombre y tiempo de reemplazo

- RECREATE exige `max_surge` en 0 y `max_unavailable` mayor que 0, y conserva el nombre de la instancia
  ([documentación](https://docs.cloud.google.com/compute/docs/instance-groups/rolling-out-updates-to-managed-instance-groups)).
- El drenado de conexiones del balanceador se fija en 10 segundos. Antes de recrear una VM, el grupo espera
  al menos el drenado completo más 60 segundos, aunque la VM no tenga conexiones
  ([documentación](https://docs.cloud.google.com/compute/docs/instance-groups/autohealing-instances-in-migs)).
  Sin declararlo, el proveedor de Terraform usa 300
  ([código](https://github.com/hashicorp/terraform-provider-google/blob/v8.12.0/google/services/compute/resource_compute_backend_service.go)).
  - **Medición del 2026-12-29, con 300 segundos**: al detener la aplicación (P4, caso A), el corte duró 532
    segundos y no cumplió FR-012. Entre la orden de reparación (8:40:01) y el disco nuevo (8:46:04) pasaron
    363 segundos, frente a los 360 que explica la documentación.
  - **Efecto esperado con 10 segundos**: 290 segundos menos, un corte de unos 242. Se confirma al repetir P4.
  - **Costo**: una descarga en curso tiene 10 segundos para terminar. Basta para un PDF de unos 200 KB.
- `/health` no consulta el bucket. Si lo hiciera, una falla del bucket provocaría reemplazos continuos
  de una VM sana.
- La imagen se fija por nombre, no por familia. Con la familia, una imagen nueva reemplazaría la VM en
  un cambio que no lo pide.
- La imagen debe ser x86-64, porque N2D no arranca imágenes ARM64. En Debian, las de ARM64 llevan `arm64`
  en el nombre.

### D1: versión mínima de TLS

Sin una política propia, el balanceador acepta desde TLS 1.0
([documentación](https://docs.cloud.google.com/load-balancing/docs/ssl-policies-concepts)). La política
exige TLS 1.2 con el perfil `MODERN` y mantiene TLS 1.3. No se exige TLS 1.3 como mínimo porque dejaría
fuera a los clientes que solo llegan a TLS 1.2.

### D4: retención con versionado

- Ambas funciones se pueden usar juntas. Sobrescribir un objeto retenido lo convierte en versión no
  actual, que sigue protegida
  ([documentación](https://docs.cloud.google.com/storage/docs/bucket-lock)).
- La variable `documents_deletable` vale `false`. En `true` retira la retención y permite borrar el
  bucket con su contenido. Solo se cambia por pull request, antes de destruir el ambiente.
- El borrado temporal se declara en 7 días, el valor por defecto, para que no dependa de la configuración
  de la plataforma. Tras la destrucción puede quedar un cobro mínimo durante esos días.

### D5: copia

- **Permisos**: con un prefijo como destino y sin reemplazar objetos, `rsync` no necesita permiso de
  borrado
  ([documentación](https://docs.cloud.google.com/storage/docs/access-control/iam-gcloud)). La VM tiene
  solo creación y lectura de objetos, sobre el bucket de documentos.
- **Archivos en escritura**: la copia excluye los archivos modificados en el último minuto. Un PDF
  copiado a medias no se podría corregir, porque la VM no puede reemplazar objetos. `rsync` recibe una
  carpeta temporal con enlaces solo a los archivos completos. Así tampoco entra uno que se empiece a escribir
  durante la copia.
- **Alcance**: cada minuto se copian las carpetas con archivos modificados en la última hora; cada hora,
  todas las que están en disco. El criterio no es la fecha de la carpeta: un documento regenerado con
  fecha anterior también debe copiarse en 5 minutos. Se usa la fecha de cambio del sistema de archivos, que
  incluye los archivos movidos con su fecha original. No se copia el árbol completo cada minuto porque
  `rsync` lista todo el destino en cada ejecución: con 5 años de documentos serían más de 7 millones de
  objetos por minuto, lo que excede el tiempo disponible y el presupuesto.
- **Mismo nombre, otro contenido**: se conserva el original. El archivo nuevo permanece en disco,
  sin copia confirmada.
- **Alternativa**: subir cada archivo con la API desde Python. Evita los listados, pero agrega código
  propio donde ya existe una herramienta.

### D8: llave privada

El módulo construye la referencia al certificado con su nombre y no lo lee. El proveedor también admite
`private_key_wo`, que no se guarda en el estado, pero exige entregar la llave al pipeline.

### D10 y D11: identidades

- El proveedor de identidad acepta solo el identificador numérico del repositorio, que no se puede
  reutilizar si el nombre cambia de dueño.
- La identidad de apply acepta solo ejecuciones del environment `dev`, que a su vez solo admite la rama
  principal.
- El bootstrap crea la identidad de la VM. Así, la identidad de apply no necesita crear identidades ni
  asignar roles en el proyecto.
- Con varios equipos o ambientes, las identidades pasarían a un pipeline propio aprobado por Seguridad, y
  solo la primera identidad se crearía a mano. Aquí se usa un script porque hay un solo ambiente.

### D11: permisos de la identidad de plan

| Permiso | Alcance |
|---|---|
| `roles/compute.viewer` | Proyecto |
| Rol personalizado con solo `storage.buckets.get` y `storage.buckets.getIamPolicy` | Proyecto |
| `roles/storage.objectViewer` | Solo el bucket de estado |

- La identidad de plan no puede leer documentos ni listar sus nombres. Solo ve la configuración y la
  política de acceso de los buckets.
- `roles/viewer` se descarta porque puede heredar la lectura de los objetos.
- `roles/iam.securityReviewer` se descarta porque incluye `storage.objects.list`, que muestra los nombres
  de los documentos. El módulo solo administra la política de acceso del bucket, y el rol personalizado
  alcanza para leerla.
- Permisos confirmados en la referencia de roles de
  [Storage](https://docs.cloud.google.com/iam/docs/roles-permissions/storage),
  [Compute](https://docs.cloud.google.com/iam/docs/roles-permissions/compute) e
  [IAM](https://docs.cloud.google.com/iam/docs/roles-permissions/iam).

### D11: permisos de Compute de la identidad de apply

| Rol | Para qué |
|---|---|
| `roles/compute.networkAdmin` | Red, IP estática, verificaciones de estado y balanceador |
| `roles/compute.securityAdmin` | Reglas de firewall |
| `roles/compute.instanceAdmin.v1` | Plantilla, grupo administrado, VM y disco |

`roles/compute.loadBalancerAdmin` no se usa: `networkAdmin` ya incluye los permisos del balanceador que
necesita el módulo. Tampoco `roles/compute.admin`, que los reúne todos.

### D11: permisos de Storage de la identidad de apply

| Permiso | Alcance |
|---|---|
| Rol personalizado con solo `storage.buckets.create` | Proyecto |
| Administración de Storage | Solo el bucket de documentos y sus objetos, con una condición por nombre |
| Lectura y escritura de objetos | Solo el bucket de estado |

- La creación va aparte porque el bucket aún no existe cuando se evalúa el permiso. No se supone que la
  condición por nombre la cubra.
- Cada objeto tiene su propio nombre de recurso, distinto del nombre del bucket
  ([documentación](https://docs.cloud.google.com/iam/docs/conditions-resource-attributes)). Por eso la
  condición acepta el nombre exacto del bucket o el prefijo de sus objetos:

  ```text
  resource.name == "projects/_/buckets/<bucket>" ||
  resource.name.startsWith("projects/_/buckets/<bucket>/objects/")
  ```

- El nombre del bucket de documentos se define antes del bootstrap, porque la condición lo necesita.
- La identidad de apply puede usar la identidad de la VM, y ninguna otra, para crear la VM.

### D12: estado inicial

Si el estado no existe, el backend `gcs` lo crea durante `terraform init`, y `-lock=false` no lo evita. El
administrador lo crea una vez, vacío, después del bootstrap. Así la identidad de plan sigue siendo de solo
lectura.

### D13: plan guardado en un repositorio público

Cualquier usuario de GitHub puede descargar los artefactos de un repositorio público
([documentación](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/download-workflow-artifacts)).
El plan no contiene secretos, pero sí nombres de recursos y permisos. El artefacto se conserva 1 día.
En un repositorio de operación, privado, este riesgo no existe.

Si el plan no tiene cambios, por ejemplo al integrar solo documentos, se omiten la aprobación y el apply.

### D15: retiro

- Cada hora se revisan los archivos con más de 7 días. Se retira el archivo solo si el bucket tiene un
  objeto con el mismo nombre y el mismo MD5.
- 7 días en marzo ocupan cerca de 17 GB. El disco de 30 GB deja margen para el sistema y para unos
  4 días de falla de la copia.
- Si un PDF no está en disco, el servidor lo lee del bucket con la identidad de la VM.

### Verificación estática

Checkov solo filtra por severidad con una llave de su plataforma comercial
([documentación](https://www.checkov.io/2.Basics/Suppressing%20and%20Skipping%20Policies.html)). Por
eso el pipeline bloquea cualquier hallazgo, y cada excepción se declara junto al recurso con su
justificación. Es más estricto que bloquear solo los altos y no agrega un secreto.
