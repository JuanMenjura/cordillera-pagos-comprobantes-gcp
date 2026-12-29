# Plan: archivado de comprobantes y registro de accesos

**Rama**: `002-archivado-y-auditoria` | **Fecha**: 2026-12-29 | **Especificación**: [spec.md](./spec.md)

## Resumen

Dos cambios sobre la línea base: una regla de ciclo de vida en el bucket de documentos y el registro de accesos
a Cloud Storage en el proyecto. La VM, la red, el balanceador y la aplicación no cambian. El bootstrap agrega los
permisos mínimos para activar el registro. Las decisiones D16 a D20 están en [research.md](./research.md).

## Contexto técnico

| Tema | Elección |
|---|---|
| Herramientas | Las de la [línea base](../001-servicio-comprobantes/plan.md), sin cambios de versión |
| Archivado | Regla `SetStorageClass` a Coldline, 90 días, prefijo `comprobantes/` |
| Registro | Data Access audit logs de `storage.googleapis.com`: `DATA_READ` y `DATA_WRITE` |
| Conservación del registro | 30 días, el valor predeterminado del bucket de registros `_Default` |
| Pruebas | P9 a P13 de [quickstart.md](./quickstart.md) |

## Verificación contra la constitución

| Principio | Cómo se cumple | Resultado |
|---|---|---|
| I. Especificación primero | El plan parte de `spec.md` | Cumple |
| II. Trazabilidad | Tabla de requisitos, recursos y verificación | Cumple |
| III. Sin secretos | No hay secretos nuevos | Cumple |
| IV. Privilegio mínimo | La identidad de apply activa el registro, pero no puede cambiar roles (D18). La de plan recibe un solo permiso de lectura | Cumple, si P9 pasa |
| V. Versiones fijadas | Sin versiones nuevas | Cumple |
| VI. Etiquetas de costo | La configuración de auditoría no admite etiquetas | Cumple |
| VII. Solo lo necesario | Sin otro bucket, sin exportar registros y sin variables nuevas | Cumple |
| VIII a X. Comentarios, idioma e historial | Igual que en la línea base | Cumple |

Revisión posterior al diseño: sin cambios.

### Excepciones a FR-015

Las hace el autor desde su equipo, con el mismo registro que las de la línea base.

| Excepción | Motivo |
|---|---|
| Bootstrap, antes del apply | La identidad de apply no puede darse permisos a sí misma |
| Cuenta de servicio temporal de P9 y P12 | Es parte de una prueba y se elimina al terminar |
| Bucket temporal de P11 | Permite observar un cambio de clase automático sin esperar 90 días. El autor lo creó el 2026-12-29 y se elimina al terminar |

## Requisitos y recursos

| Requisito | Origen | Recurso | Prueba |
|---|---|---|---|
| FR-021, FR-022 | N9 | Regla de ciclo de vida del bucket de documentos | P11 |
| FR-023 | N1, N3 | Sin cambios: el servidor lee igual cualquier clase | P11 |
| FR-024 | N3, N4 | Retención existente; el ciclo de vida no reescribe el objeto (D16) | P11 |
| FR-025, FR-026, FR-027 | N10 | Configuración de auditoría del proyecto | P12 |
| FR-028 | N6 | Plan del pull request | P10 |
| FR-029 | N8 | Todos; estimación en este plan | P13 |

## Cambios

```text
bootstrap/
├── bootstrap.sh             # API de registros y dos roles personalizados
└── README.md
modules/receipt_service/
├── storage.tf               # Regla de ciclo de vida y justificación de CKV_GCP_62
└── audit.tf                 # Nuevo: google_project_iam_audit_config
```

### Plan de Terraform esperado

`1 to add, 1 to change, 0 to destroy`:

| Recurso | Acción | Requisito |
|---|---|---|
| `module.receipt_service.google_project_iam_audit_config.storage` | Crear | FR-025, FR-026, FR-027 |
| `module.receipt_service.google_storage_bucket.documents` | Actualizar en el lugar: solo agrega `lifecycle_rule` | FR-021, FR-022 |

Cualquier otra diferencia detiene el cambio. El nombre del bucket no cambia, así que la plantilla de la VM, que lo
usa, tampoco.

## Orden de construcción

1. Permisos en el bootstrap. El autor lo ejecuta y corre P9.
2. Regla de ciclo de vida y configuración de auditoría. El autor escribe la nueva justificación de CKV_GCP_62.
3. Pull request con el plan esperado (P10), aprobación y apply.
4. P11 a P13 y resultados.

## Costo estimado

Precios de lista en `us-central1`, consultados el 2026-12-29 en
[Cloud Storage](https://cloud.google.com/storage/pricing) y
[Cloud Logging](https://cloud.google.com/products/observability/pricing).

| Componente | USD al mes | Base |
|---|---|---|
| Línea base | 97,39 | [Plan de la línea base](../001-servicio-comprobantes/plan.md#costo-estimado), con los precios principales confirmados en la calculadora. Incluye USD 17,70 de salida a internet, que la calculadora no cuenta |
| Cambio de clase, desde el día 90 | 2,40 | 120.000 comprobantes al mes, USD 0,02 por cada 1.000 |
| Registro de accesos | 0 | Cerca de 0,64 GiB al mes, estimado: 12.000 entradas por día, supuestas, de 1,9 KB, medidos en [P13](../../docs/resultados.md#p13-costo-del-registro). Los primeros 50 GiB por proyecto no se cobran |
| **Total** | **99,79, unos 100** | Límite: 150 |

Con 5 años de documentos, el almacenamiento baja de unos USD 35 a unos USD 14 al mes, incluido el cambio de clase, y
el total pasa de unos USD 132 a unos USD 111. Supone 1,5 TB de comprobantes y 0,25 TB de certificados.

**En marzo**, con descargas al triple, se suman unos USD 37. El mes cuesta unos USD 137 al inicio y **unos USD 148 con 5 años de
documentos, casi sin margen** frente al límite de 150. Antes de llegar a ese volumen hay que medir las descargas reales (S14)
y revisar el costo con Finanzas.

El ahorro no es inmediato: los PDF son pequeños y cada uno tarda cerca de 7 meses en Coldline en recuperar el costo
de su cambio de clase.

## Riesgos y puntos por verificar

| Punto | Cuándo se verifica | Si falla |
|---|---|---|
| La condición con la lista de roles vacía se acepta y bloquea cambios de roles. La documentación describe el resultado, pero no muestra ese caso | P9, antes del apply | Activar el registro desde el bootstrap (alternativa de D18) |
| El intento rechazado de una persona puede quedar sin su correo (D17) | P12 usa una cuenta de servicio, que no se oculta | Declarado como límite de FR-027 en la especificación |
| El cambio de clase del bucket temporal puede no ocurrir a tiempo | P11, el 2026-12-30 | Declararlo "sin observar" |
| Los intentos anónimos pueden no quedar registrados (D17) | P12 | La especificación no lo promete |
| El volumen del registro es una suposición | P13, con las horas disponibles y extrapolado: sigue siendo un estimado | Recalcular el costo |

## Fuera de alcance

Conservar el registro más de 30 días, exportarlo, alertas y registros de uso del bucket.
