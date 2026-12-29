# Decisiones de diseño

La numeración continúa la de la [línea base](../001-servicio-comprobantes/research.md). Fuentes consultadas el
2026-12-29.

| ID | Decisión | Motivo | Alternativa descartada |
|---|---|---|---|
| D16 | Regla de ciclo de vida a Coldline, a los 90 días, solo en `comprobantes/` | Menor costo con lectura inmediata (N9) | Nearline: más cara. Archive: cuesta lo mismo y leer es 4 veces más caro |
| D17 | Data Access audit logs de Cloud Storage, lectura y escritura | Identidad, hora y resultado de cada acceso (N10) | Registros de uso del bucket: Google no garantiza su entrega |
| D18 | La identidad de apply activa el registro con una condición que le impide cambiar roles | El cambio se revisa en el plan sin dar control del proyecto (N6) | Activarlo desde el bootstrap: queda como respaldo |
| D19 | La identidad de plan recibe solo `resourcemanager.projects.getIamPolicy` | Es la única lectura que falta | `roles/iam.securityReviewer`: muestra nombres de documentos |
| D20 | Nueva justificación de CKV_GCP_62 | La anterior deja de ser cierta | Activar los registros de uso solo para cumplir la regla |

## D16: archivado

### Comparación de clases

Precios de lista en `us-central1` ([precios](https://cloud.google.com/storage/pricing)). El total es por un millón de
comprobantes de 200 KB, desde el día 90 hasta los 5 años.

| Clase | Almacenar 1 GiB al mes | Leer 1 GiB | Permanencia mínima | Cambio de clase, por 1.000 | Lecturas, por 1.000 | Total por millón | Leer el millón una vez |
|---|---|---|---|---|---|---|---|
| Standard | 0,02 | 0 | Ninguna | - | 0,0004 | 212 | 0,4 |
| Nearline | 0,01 | 0,01 | 30 días | 0,01 | 0,001 | 116 | 3 |
| **Coldline** | **0,004** | **0,02** | **90 días** | **0,02** | **0,01** | **63** | **14** |
| Archive | 0,0012 | 0,05 | 365 días | 0,05 | 0,05 | 63 | 59 |

- Con archivos tan pequeños pesa más el cambio de clase que el almacenamiento. Por eso Archive no ahorra más que
  Coldline.
- La permanencia mínima no genera cargos: los comprobantes se conservan 5 años.
- Todas las clases se leen de inmediato y con la misma API
  ([clases](https://docs.cloud.google.com/storage/docs/storage-classes)). El servidor no cambia. La disponibilidad
  típica en una región baja de 99,99 % a 99,9 %.

### Regla

- La edad se cuenta desde que el objeto se escribió en el bucket, y no cambia si deja de ser la versión actual
  ([condiciones](https://docs.cloud.google.com/storage/docs/lifecycle)). Coincide con S10 y alcanza a las versiones
  originales.
- El prefijo termina en `/`: `comprobantes/`. Los certificados están en `certificados/` y no coinciden.
- La regla puede tardar hasta 24 horas en entrar en vigor.
- El plazo queda escrito en el módulo, sin variable: es un requisito, no una opción del ambiente.

### Con retención vigente

El cambio de clase funciona y no modifica la conservación:

- La retención impide borrar o reemplazar un objeto
  ([Bucket Lock](https://docs.cloud.google.com/storage/docs/bucket-lock)).
- El ciclo de vida cambia la clase sin reescribir el objeto, a diferencia de un cambio manual
  ([ciclo de vida](https://docs.cloud.google.com/storage/docs/lifecycle)).
- Google indica que el ciclo de vida puede mover datos retenidos a clases más frías
  ([anuncio](https://cloud.google.com/blog/products/storage-data-transfer/protecting-cloud-storage-with-worm-key-management-and-more-updates)).

La página técnica de retención no lo dice de forma expresa. Por eso P11 lo observa en un bucket temporal. Un cambio
manual no sirve como prueba: reescribe el objeto y crea otra versión, con otra fecha.

## D17: registro

| Pregunta | Respuesta | Fuente |
|---|---|---|
| Qué registra | `DATA_READ`: leer y listar objetos y sus metadatos. `DATA_WRITE`: crear, borrar y modificar objetos | [Cloud Storage](https://docs.cloud.google.com/storage/docs/audit-logging) |
| Cuánto se conserva | 30 días en `_Default`; se puede ampliar, con costo | [Cuotas](https://docs.cloud.google.com/logging/quotas) |
| Qué buckets alcanza | Todos los del proyecto, incluido el de estado. No se puede limitar a uno | [Registros de uso](https://docs.cloud.google.com/storage/docs/access-logs) |
| Registra rechazos | Sí, de identidades autenticadas sin permiso. En lecturas rechazadas puede ocultar el correo, salvo si es una cuenta de servicio | [Auditoría](https://docs.cloud.google.com/logging/docs/audit) |
| Accesos anónimos | No registra el acceso a recursos públicos. No aclara qué pasa con un intento anónimo a un bucket privado | [Cloud Storage](https://docs.cloud.google.com/storage/docs/audit-logging) |
| Quién puede leerlo | Exige `roles/logging.privateLogViewer`; `roles/logging.viewer` no alcanza | [Auditoría](https://docs.cloud.google.com/logging/docs/audit) |

Límites que Cumplimiento debe conocer:

- **Persona rechazada al leer**: el registro puede mostrar el intento sin su correo. FR-027 no se puede garantizar en
  ese caso, y la especificación lo declara. Las escrituras y los accesos permitidos sí lo muestran.
- **Descarga desde un navegador autenticado, fuera de la consola**: el correo y la IP se ocultan.
- **Cambio de clase automático**: lo hace la plataforma y no aparece en este registro.
- **Bucket de estado**: sus accesos también quedan registrados. Es más de lo que pide S11 y no se puede evitar.

No se activa `ADMIN_READ`, que registra lecturas de configuración, porque la solicitud pide accesos a los documentos.
Los cambios de configuración ya se registran siempre.

## D18: quién activa el registro

La configuración de auditoría es parte de la política de IAM del proyecto. Cambiarla exige
`resourcemanager.projects.setIamPolicy`, el mismo permiso que asigna roles
([configuración](https://docs.cloud.google.com/logging/docs/audit/configure-data-access)). Sin límite, la identidad de
apply podría darse cualquier rol.

| Opción | A favor | En contra |
|---|---|---|
| **Terraform, con condición** | El cambio aparece en el plan y se aprueba (N6). No permite cambiar roles | La identidad de apply también puede desactivar el registro |
| Bootstrap | La identidad de apply no recibe nada | El registro queda fuera del plan y de su revisión |
| Terraform, sin condición | Ninguna | Control total del proyecto. Descartada |

La condición sirve:

```text
api.getAttribute('iam.googleapis.com/modifiedGrantsByRole', []).hasOnly([])
```

- El atributo contiene los roles cuyas asignaciones modifica la solicitud. Si no modifica ninguna, está vacío y la
  condición se cumple. Si modifica cualquiera, no se cumple
  ([límites](https://docs.cloud.google.com/iam/docs/setting-limits-on-granting-roles),
  [atributos](https://docs.cloud.google.com/iam/docs/conditions-attribute-reference)).
- Los proyectos admiten esta condición, y Resource Manager reconoce el atributo.
- El proveedor de Terraform envía la política completa con la auditoría modificada y las asignaciones iguales
  ([código](https://github.com/hashicorp/terraform-provider-google/blob/v8.12.0/google/services/resourcemanager/iam_project.go)).
- La documentación no muestra una lista vacía. P9 comprueba antes del apply que se acepta y que bloquea.

El permiso va en un rol personalizado con solo `getIamPolicy` y `setIamPolicy` del proyecto. La identidad de apply no
puede modificar roles personalizados, así que no puede ampliarlo.

**Riesgo que queda**: la identidad de apply puede desactivar el registro o exceptuar identidades. Lo limitan la
aprobación del plan y el registro de actividad de administración, que anota ese cambio, no se puede desactivar y se
conserva 400 días.

En `gcloud`, la expresión contiene una coma, que `--condition` usa como separador. El bootstrap debe indicar otro.

## D19: identidad de plan

Terraform lee la política del proyecto para comparar la auditoría. La configuración del bucket, incluido el ciclo de
vida, ya la cubre `storage.buckets.get`. El permiso nuevo deja ver quién tiene cada rol en el proyecto, pero no los
documentos ni sus nombres.

## D20: CKV_GCP_62

La regla pide registros de uso en el bucket. La justificación actual dice que ninguna necesidad pide registrar los
accesos, y N10 ahora lo pide. Texto propuesto, que escribe el autor:

```text
#checkov:skip=CKV_GCP_62:Los accesos se registran con la auditoría de Cloud Storage (audit.tf). Los registros de uso exigen otro bucket y Google no garantiza su entrega.
```

Google recomienda la auditoría para saber quién accede, y advierte que los registros de uso no garantizan entrega ni
puntualidad ([comparación](https://docs.cloud.google.com/storage/docs/access-logs)).
