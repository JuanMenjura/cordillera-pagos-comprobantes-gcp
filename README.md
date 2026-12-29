# Servicio de comprobantes de Cordillera Pagos en Google Cloud

Cordillera Pagos (empresa ficticia) entrega comprobantes de pago y certificados tributarios en PDF a 4.000 comercios.
Este repositorio reemplaza su servidor único por un servicio con dirección fija, servidor privado y reemplazable, y
documentos que se conservan 5 años. Todo cambio pasa por especificación, pull request, plan y aprobación.

> **El ambiente está destruido.** Se eliminó el 2026-12-29, después de las pruebas, y se vuelve a crear desde el pipeline.
> Mientras no exista, el plan de cualquier pull request muestra todo por crear. Al integrarlo, el apply se rechaza a
> propósito para no recrear el ambiente: esa ejecución de Deploy queda en rojo, pero no es un error del pipeline.

![Arquitectura del servicio](docs/arquitectura.png)

Diagrama editable: [arquitectura.drawio](docs/arquitectura.drawio).

## Por dónde empezar

1. **Especificaciones**: [servicio de comprobantes](specs/001-servicio-comprobantes/spec.md) y
   [archivado y registro de accesos](specs/002-archivado-y-auditoria/spec.md).
2. **Cambios**: [línea base](https://github.com/JuanMenjura/cordillera-pagos-comprobantes-gcp/pull/1),
   [corrección del tiempo de reemplazo](https://github.com/JuanMenjura/cordillera-pagos-comprobantes-gcp/pull/2) y
   [archivado y registro](https://github.com/JuanMenjura/cordillera-pagos-comprobantes-gcp/pull/3). Cada uno tiene su
   plan como comentario.
3. **Pipeline**: [ejecución con plan, aprobación y apply](https://github.com/JuanMenjura/cordillera-pagos-comprobantes-gcp/actions/runs/52543595216).
4. **Evidencia**: [resultados de las pruebas](docs/resultados.md), incluidos los que no cumplen.

## Decisiones principales

| Decisión | Motivo |
|---|---|
| [Leer del bucket lo que ya no está en disco](specs/001-servicio-comprobantes/research.md#d15-retiro) | El disco no se llena y un servidor nuevo entrega el historial sin restaurarlo |
| [N2D en lugar de `e2-medium`](specs/001-servicio-comprobantes/research.md#d2-tipo-de-máquina) | `e2-medium` cuesta menos, pero comparte CPU. N2D da los 2 vCPU y 4 GB completos |
| [Retención de 5 años sin bloquear](specs/001-servicio-comprobantes/research.md#d4-retención-con-versionado) | Impide borrar por error. Bloquearla es irreversible e impediría destruir este ambiente de prueba |
| [Certificado fuera de Terraform](specs/001-servicio-comprobantes/research.md#d8-llave-privada) | La llave privada no queda en el estado, en el plan ni en el repositorio |
| [Drenado de conexiones de 300 a 10 s](specs/001-servicio-comprobantes/research.md#d2-y-d3-nombre-y-tiempo-de-reemplazo) | El primer reemplazo midió 532 s y no cumplió. Con el cambio, 239 s |
| [El pipeline activa la auditoría sin poder cambiar roles](specs/002-archivado-y-auditoria/research.md#d18-quién-activa-el-registro) | El cambio se revisa en el plan, y una condición de IAM impide que el pipeline se dé más permisos |

## Necesidades y resultados

N1 a N8 vienen del caso. N9 y N10 las numeró el autor a partir de la solicitud de Cumplimiento de la iteración 2.

**Siglas**: N, necesidad; FR, requisito funcional; SC, criterio de éxito; D, decisión de diseño; P, prueba; T, tarea; S, supuesto.

| Necesidad | Requisitos | Recurso | Verificación | Resultado |
|---|---|---|---|---|
| N1. Dirección HTTPS que no cambia | FR-001 a FR-003 | Balanceador con IP estática y TLS 1.2 | [P1](docs/resultados.md#p1-descarga-por-https), [P4](docs/resultados.md#p4-reemplazo-del-servidor) | Cumple |
| N2. Servidor sin acceso directo | FR-004, FR-005, FR-010 | VM sin IP externa, IAP y bucket privado | [P2](docs/resultados.md#p2-sin-acceso-directo), [P3](docs/resultados.md#p3-conservación) | Cumple |
| N3. Los PDF sobreviven al servidor, 5 años | FR-006, FR-007, FR-014 | Copia cada minuto a un bucket con retención | [P3](docs/resultados.md#p3-conservación), [P4](docs/resultados.md#p4-reemplazo-del-servidor) | Cumple |
| N4. Sin borrados ni reemplazos por error | FR-008, FR-009 | Retención, versionado y VM sin permiso de borrado | [P3](docs/resultados.md#p3-conservación) | Cumple |
| N5. Reemplazo en 5 minutos | FR-011 a FR-013 | Grupo administrado con autohealing | [P4](docs/resultados.md#p4-reemplazo-del-servidor) | Cumple tras corregirlo: 239 s y 132 s por falla, y 201 s en un reemplazo planeado |
| N6. Cambios revisados por otra persona y auditables | FR-015 a FR-017, FR-028 | Rama protegida, plan guardado y environment con aprobación | [P6](docs/resultados.md#p6-cambio-revisado), [P10](docs/resultados.md#p10-solo-las-diferencias-esperadas) | **En parte**: nada se aplica sin aprobación y queda rastro, pero autor y aprobador son la misma persona. No se probó un cambio de plantilla |
| N7. Reconstrucción en menos de 1 hora | FR-018 | Bootstrap, módulo y pipeline | [P7](docs/resultados.md#p7-reconstrucción) | Cumple: unos 18 min como máximo, estimado |
| N8. USD 150 al mes como máximo | FR-019, FR-029 | Todos | [P8](docs/resultados.md#p8-costo), [P13](docs/resultados.md#p13-costo-del-registro) | Cumple en el ambiente inicial: unos USD 100, y 137 en marzo, estimados. Con 5 años de documentos, marzo llegaría a unos 148, casi sin margen |
| N9. Archivar a menor costo tras 90 días | FR-021, FR-022 | Regla de ciclo de vida a Coldline | [P11](docs/resultados.md#p11-archivado) | Cumple en la regla aplicada. El cambio automático está pendiente de observar |
| N10. Registrar todo acceso al almacenamiento | FR-025 a FR-027 | Data Access audit logs de Cloud Storage | [P12](docs/resultados.md#p12-registro-de-accesos) | **En parte**: un intento rechazado de sobrescribir se bloqueó, pero no quedó registrado |

FR-020 responde al incidente del disco lleno y cumple en [P5](docs/resultados.md#p5-retiro-del-disco).

## Cómo ejecutar

**Desplegar.** Seguir [bootstrap/README.md](bootstrap/README.md), que crea el estado, las identidades y el certificado, y
configura GitHub. Después, todo cambio entra por pull request: al integrarlo en `main`, el pipeline espera la
aprobación y aplica el plan guardado. El bootstrap de `dev` sigue vigente: para volver a crear ese ambiente basta
aprobar un apply.

**Verificar en local**, sin credenciales:

```bash
terraform fmt -check -recursive
terraform -chdir=environments/dev init -backend=false -lockfile=readonly
terraform -chdir=environments/dev validate
python3 -m unittest discover -s tests
```

**Agregar un segundo ambiente**, con su propio proyecto de Google Cloud:

1. Ejecutar el bootstrap en ese proyecto, con `ENVIRONMENT=<nombre>`.
2. Copiar `environments/dev` a `environments/<nombre>` y cambiar `backend.tf` y `terraform.tfvars`. El módulo no se copia.
3. Crear su environment en GitHub y agregarlo a los workflows y a sus variables, que hoy apuntan a `dev`.

**Destruir**, con los documentos incluidos:

1. Integrar un pull request con `documents_deletable = true` y aprobar su apply. Esto retira la retención. Después de
   destruir, el valor vuelve a `false`.
2. Ejecutar el workflow [Destroy](.github/workflows/destroy.yml) y aprobarlo.
3. Retirar lo que creó el bootstrap, según su [sección de retiro](bootstrap/README.md#retiro).

## Supuestos y costo

- La licencia del software se ata al nombre del host, que se conserva en cada reemplazo.
- Se pueden perder hasta 5 minutos de PDF nuevos, porque se regeneran.
- Son 4.000 PDF por día de 200 KB, y el triple en marzo.
- Son 500.000 descargas al mes desde Suramérica, unos 100 GB, y el triple en marzo.
- El registro de accesos se conserva 30 días, el valor predeterminado. Cumplimiento debe confirmar si basta.

Lista completa: [línea base](specs/001-servicio-comprobantes/spec.md#supuestos) y
[archivado y registro](specs/002-archivado-y-auditoria/spec.md#supuestos).

| Momento | Mes normal, USD estimados | Marzo, con descargas al triple |
|---|---|---|
| Al inicio, con archivado y registro | Unos 100 | Unos 137 |
| Con 5 años de documentos | Unos 111. Sin archivado serían unos 132 | **Unos 148, casi sin margen**. Sin archivado serían unos 169 |

La [calculadora de Google Cloud](docs/resultados.md#p8-costo) confirma USD 76,69 para la VM, el disco, el balanceador y el
almacenamiento del primer mes. **No incluye la salida a internet**, unos USD 17,70. El resto lo estima el [plan](specs/002-archivado-y-auditoria/plan.md#costo-estimado).

Hay que medir las descargas reales antes de llegar al volumen de 5 años.

## Limitaciones y fuera de alcance

**Limitaciones**

- **Zona única**: si cae la zona, el servicio se detiene. Los documentos ya copiados se conservan.
- **Certificado autofirmado**: no hay dominio, y el navegador muestra una advertencia.
- **Retención sin bloquear**: un administrador puede retirarla.
- **Identidad del comercio**: el registro muestra al servidor que lee el bucket, no al comercio que descarga.

**Pendiente**: el cambio de clase automático de [P11](docs/resultados.md#bucket-temporal), que se revisa el 2026-12-30.

**Sin probar**: el reemplazo de la VM por un cambio de plantilla.

**Fuera de alcance**: el software real del proveedor y su autorización por comercio, la migración de los documentos
actuales, alertas, y conservar el registro más de 30 días.

Detalle: [línea base](specs/001-servicio-comprobantes/spec.md#limitaciones) y
[archivado y registro](specs/002-archivado-y-auditoria/spec.md#limitaciones).

## Uso de IA

Qué decidió el autor y qué hizo la herramienta, paso a paso: [docs/uso-de-ia.md](docs/uso-de-ia.md).
