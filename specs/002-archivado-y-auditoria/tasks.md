# Tareas: archivado de comprobantes y registro de accesos

**Entrada**: [spec.md](./spec.md), [plan.md](./plan.md), [research.md](./research.md),
[data-model.md](./data-model.md) y [quickstart.md](./quickstart.md)

**Organización**: las fases siguen el orden de construcción del plan. La etiqueta de historia indica a cuál
sirve cada tarea. La numeración continúa la de la [línea base](../001-servicio-comprobantes/tasks.md).

**Formato**: `- [ ] ID [P] [Historia] Descripción con ruta (requisito)`

- **[P]**: se puede hacer en paralelo con otras tareas [P] de la misma fase.
- **[US1] a [US3]**: historia de `spec.md`. Las tareas comunes no llevan etiqueta.
- **Aprobación**: la tarea crea, cambia o borra recursos en la nube, o publica cambios. Requiere la
  aprobación del autor.

## Fase 1: Permisos

**Objetivo**: la identidad de apply puede activar el registro, pero no cambiar roles.

- [ ] T068 [P] [US2] Anotar la clase, la versión y la fecha de conservación de los dos PDF del bucket temporal, antes de que cambien, según el paso 5 de P11 en `specs/002-archivado-y-auditoria/quickstart.md` (FR-024)
- [X] T069 [P] [US1] Agregar a `bootstrap/bootstrap.sh` la API `logging.googleapis.com`, el rol personalizado de apply con su condición (D18) y el rol personalizado de lectura de plan (D19), y describirlos en `bootstrap/README.md` (FR-025)
- [ ] T070 [US1] El autor ejecuta `bootstrap/bootstrap.sh` y corre P9 de `specs/002-archivado-y-auditoria/quickstart.md`. Aprobación (principio IV)

**Verificación**: P9 pasa. Si falla, el trabajo se detiene y se usa la alternativa de D18.

## Fase 2: Módulo

**Objetivo**: el código describe el registro y el archivado, sin otros cambios.

- [X] T071 [P] [US1] Crear `modules/receipt_service/audit.tf` con `google_project_iam_audit_config.storage` para `storage.googleapis.com`, tipos `DATA_READ` y `DATA_WRITE` y sin identidades exentas. Debe producir los campos `Registro de acceso.Identidad`, `Registro de acceso.Hora`, `Registro de acceso.Operación`, `Registro de acceso.Documento` y `Registro de acceso.Resultado` de `data-model.md` (FR-025, FR-026, FR-027)
- [X] T072 [P] [US2] Agregar a `google_storage_bucket.documents`, en `modules/receipt_service/storage.tf`, la regla de ciclo de vida que cumple `Copia conservada.Clase` de `data-model.md` (D16; FR-021, FR-022, FR-024)
- [X] T073 [US1] El autor escribe la nueva justificación de CKV_GCP_62 en `modules/receipt_service/storage.tf` (D20; FR-025)
- [X] T074 Pasar `terraform fmt`, `terraform validate`, Checkov y las pruebas locales sobre `modules/receipt_service/` y `environments/dev/`

**Verificación**: todo pasa sin excepciones nuevas de Checkov.

## Fase 3: Despliegue

**Objetivo**: el cambio llega a `dev` por el pipeline y solo con las diferencias esperadas.

- [ ] T075 [US3] Abrir el pull request de `002-archivado-y-auditoria` y revisar P10 contra el plan esperado de `specs/002-archivado-y-auditoria/plan.md`. Aprobación (FR-028)
- [ ] T076 [US3] Integrar el pull request y aprobar el apply de `.github/workflows/deploy.yml`. Aprobación (FR-028)

**Verificación**: el plan muestra `1 to add, 1 to change, 0 to destroy` y el apply termina igual. Cualquier otra
diferencia detiene la integración.

## Fase 4: Pruebas y resultados

**Objetivo**: cada requisito tiene evidencia en `docs/resultados.md`.

- [ ] T077 [P] [US2] El 2026-12-30, revisar los dos PDF del bucket temporal y después borrarlo, según los pasos 6 y 7 de P11 en `specs/002-archivado-y-auditoria/quickstart.md`. Aprobación (FR-022, FR-024)
- [ ] T078 [P] [US2] Correr los pasos 1 a 4 de P11 sobre `dev`, según `specs/002-archivado-y-auditoria/quickstart.md`. Aprobación (FR-021 a FR-024)
- [ ] T079 [P] [US1] Correr P12 de `specs/002-archivado-y-auditoria/quickstart.md` y eliminar la cuenta temporal. Aprobación (FR-025, FR-026, FR-027)
- [ ] T080 [US3] Correr P13 con las horas de registro disponibles antes de destruir el ambiente, y anotar el costo, declarado como estimado, en `specs/002-archivado-y-auditoria/plan.md` (FR-029)
- [ ] T081 Registrar P9 a P13 en `docs/resultados.md`, sin correos, y publicar los resultados con un pull request. Aprobación

**Verificación**: P9 a P13 tienen resultado, aunque sea "sin observar", y no quedan recursos temporales.

## Dependencias

- Las fases van en orden, salvo T077, que tiene fecha fija y solo depende de T068.
- T070 depende de T069. T071 a T076 no empiezan si P9 falla.
- T073 depende de T072, porque cambia el mismo archivo. T074 depende de T071 a T073.
- T076 depende de T075. T078 y T079 dependen de T076. T080 va después de T079 y antes de
  destruir el ambiente.
- T081 depende de T070, T075 y T077 a T080, y de que los resultados de la línea base estén en `main`, porque
  allí se crea `docs/resultados.md`.

### Historias

| Historia | Construcción | Prueba |
|---|---|---|
| US1. Registrar los accesos | T069, T070, T071, T073 | T079 |
| US2. Archivar los comprobantes | T072 | T068, T077, T078 |
| US3. Mantener el servicio sin cambios | T075, T076 | T075, T078, T080 |

### Trabajo en paralelo

- Fase 1: T068 y T069.
- Fase 2: T071 y T072, porque son archivos independientes.
- Fase 4: T077, T078 y T079.

## Estrategia

- **Alcance mínimo**: US1. El registro no recupera accesos anteriores a su activación; el archivado puede
  esperar, porque su primer efecto llega a los 90 días.
- **Una sola entrega**: ambos cambios van en el mismo pull request, con dos diferencias fáciles de revisar.
- **Permisos primero**: si P9 falla, se cambia el diseño antes de tocar la infraestructura.
