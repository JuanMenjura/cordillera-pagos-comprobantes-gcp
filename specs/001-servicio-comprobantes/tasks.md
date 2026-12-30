# Tareas: servicio de comprobantes

**Entrada**: [spec.md](./spec.md), [plan.md](./plan.md), [research.md](./research.md),
[data-model.md](./data-model.md), [contracts/](./contracts/) y [quickstart.md](./quickstart.md)

**Organización**: las fases siguen el orden de construcción del plan. La etiqueta de historia indica a
cuál sirve cada tarea, porque la red, el bucket y la VM sirven a varias.

**Formato**: `- [ ] ID [P] [Historia] Descripción con ruta (requisito)`

- **[P]**: se puede hacer en paralelo con otras tareas [P] de la misma fase.
- **[US1] a [US6]**: historia de `spec.md`. Las tareas comunes no llevan etiqueta.
- **Aprobación**: la tarea crea, cambia o borra recursos en la nube, o publica cambios. Requiere la
  aprobación del autor.

## Fase 1: Bootstrap

**Objetivo**: estado remoto, identidades y certificado listos.

- [X] T001 Crear `bootstrap/bootstrap.sh` con sus parámetros, que muestre la cuenta y el proyecto activos, pida confirmación y habilite las API. Debe poder repetirse sin duplicar recursos (FR-018)
- [X] T002 Agregar a `bootstrap/bootstrap.sh` el bucket de estado: privado, versionado, con acceso uniforme y con las cuatro etiquetas de costo, según D9 (FR-017, FR-018)
- [X] T003 [US5] Agregar a `bootstrap/bootstrap.sh` la federación de identidad, limitada al identificador numérico del repositorio, según D10 (FR-015)
- [X] T004 [US5] Agregar a `bootstrap/bootstrap.sh` las identidades de plan y de apply, solo con los permisos de D11. La de plan no puede leer documentos (FR-015)
- [X] T005 [US4] Agregar a `bootstrap/bootstrap.sh` la identidad de la VM, sin roles en el proyecto, el permiso de la identidad de apply para usarla y los accesos del administrador por IAP y OS Login (FR-005)
- [X] T006 [US1] Agregar a `bootstrap/bootstrap.sh` el certificado autofirmado: crear la llave en una carpeta temporal, cargarlo y borrar la llave, según D8 (FR-003)
- [X] T007 Agregar a `bootstrap/bootstrap.sh` la consulta de cuota N2D en la región, con aviso si no alcanza (FR-018)
- [X] T008 Escribir `bootstrap/README.md`: requisitos, ejecución, protección de `main`, environment `dev`, variables del repositorio y retiro del bootstrap (FR-015, FR-018)
- [X] T009 Ejecutar `bootstrap/bootstrap.sh` y registrar cuánto tarda, para P7. Primera ejecución: 2 min 50 s. Segunda: 1 min 16 s, sin crear recursos. 16 vCPU N2D libres. Aprobación (FR-018)

**Verificación**: una segunda ejecución no crea ni cambia nada, y no queda ninguna llave en el disco.

## Fase 2: Base de Terraform y red

**Objetivo**: ambiente `dev` inicializado y red sin entrada directa desde internet.

- [X] T010 Crear `environments/dev/versions.tf` con las versiones exactas de Terraform y del proveedor (FR-018)
- [X] T011 [P] Crear `environments/dev/backend.tf` con el bucket de estado (FR-017, FR-018)
- [X] T012 [P] Crear `environments/dev/variables.tf` y `environments/dev/terraform.tfvars` con el proyecto, la ubicación y el ambiente, según el [contrato del módulo](./contracts/module.md). Las demás entradas se agregan en la tarea que las usa (FR-018)
- [X] T013 Crear `environments/dev/main.tf` con el proveedor, las cuatro etiquetas de costo y la llamada al módulo (FR-018, FR-019)
- [X] T014 Crear `modules/receipt_service/variables.tf` con las entradas de proyecto, ubicación y ambiente (FR-018)
- [X] T015 [US4] Crear la red y la subred con Private Google Access en `modules/receipt_service/network.tf`, según D6 (FR-004)
- [X] T016 [US4] Agregar a `modules/receipt_service/network.tf` la regla que permite el puerto 8080 solo desde los rangos del balanceador (FR-004)
- [X] T017 [US4] Agregar a `modules/receipt_service/network.tf` la regla que permite el puerto 22 solo desde el rango de IAP, según D7 (FR-004, FR-005)
- [X] T018 Generar `environments/dev/.terraform.lock.hcl` para macOS y Linux, porque el pipeline corre en Linux (FR-018)

**Verificación**: `terraform validate` pasa en local.

## Fase 3: Pipeline

**Objetivo**: cada bloque siguiente recibe su plan en la nube, según el [contrato del pipeline](./contracts/pipeline.md).

- [X] T019 [P] [US5] Crear `.tflint.hcl` para TFLint 0.66.0 con las reglas de Google 0.41.0 (FR-015)
- [X] T020 [P] [US5] Ejecutar Checkov 3.4.20 sobre `modules/receipt_service/` y corregir los hallazgos de la red, o justificar cada excepción junto al recurso (FR-015)
- [X] T021 [US5] Crear `.github/workflows/pull-request.yml` con formato, validación, TFLint 0.66.0 y Checkov 3.4.20, Terraform 1.17.3 y las acciones fijadas por SHA (FR-015)
- [X] T022 [US5] Agregar a `.github/workflows/pull-request.yml` el plan con la identidad de lectura, publicado como comentario (`data-model.md`, `Cambio de infraestructura.Efecto previsto`) (FR-015)
- [X] T023 [US5] Crear `.github/workflows/deploy.yml` con el plan guardado como artefacto de 1 día y una ejecución por ambiente a la vez. Debe indicar si el plan tiene cambios (FR-016)
- [X] T024 [US5] Agregar a `.github/workflows/deploy.yml` el apply del plan guardado, en el environment `dev` y con la identidad de apply. Si el plan no tiene cambios, se omiten la aprobación y el apply (`data-model.md`, `Cambio de infraestructura.Aprobador y fecha` y `Cambio de infraestructura.Resultado`) (FR-015, FR-016, FR-017)
- [X] T025 [US5] Aplicar la protección de `main` y el environment `dev`, y crear las variables del repositorio, según `bootstrap/README.md`, y registrar cuánto tarda, para P7. Configuración: unos 6 min. Hasta el primer plan en verde, con el diagnóstico del estado inicial incluido: unos 13 min. Son estimaciones a partir de la hora de los mensajes; no se cronometraron. Aprobación (`data-model.md`, `Cambio de infraestructura.Autor y contenido`) (FR-015, FR-017)
- [X] T026 [US5] Publicar la rama, abrir el pull request en borrador hacia `main` y revisar el plan de la red que publica `.github/workflows/pull-request.yml`. Aprobación (FR-015)

**Verificación**: el pull request en borrador muestra las verificaciones en verde y un plan con solo la red y dos reglas.

## Fase 4: Bucket de documentos

**Objetivo**: copias conservadas 5 años y protegidas contra borrado.

- [X] T027 [US2] Crear el bucket en `modules/receipt_service/storage.tf`: acceso uniforme, prevención de acceso público, borrado temporal de 7 días y versionado para conservar cada versión (`data-model.md`, `Copia conservada.Versión`). Declarar `documents_bucket_name` en `modules/receipt_service/variables.tf` y conectarla desde `environments/dev/` (FR-008, FR-010)
- [X] T028 [US2] Agregar a `modules/receipt_service/storage.tf` la retención sin bloquear, con `retention_days` (`data-model.md`, `Copia conservada.Conservada hasta`). Declarar la variable en `modules/receipt_service/variables.tf` y conectarla desde `environments/dev/` (FR-007, FR-008)
- [X] T029 [US6] Agregar la variable `documents_deletable` a `modules/receipt_service/variables.tf` y usarla en `modules/receipt_service/storage.tf` para retirar la retención y permitir el borrado, según D4. Conectarla desde `environments/dev/` (FR-018)
- [X] T030 [US2] Dar a la identidad de la VM solo creación y lectura de objetos en `modules/receipt_service/storage.tf`. Declarar `vm_service_account_email` en `modules/receipt_service/variables.tf` y conectarla desde `environments/dev/` (FR-008)
- [X] T031 [US2] Crear `modules/receipt_service/outputs.tf` y `environments/dev/outputs.tf` con `documents_bucket` (FR-007)
- [X] T032 [US6] Crear `.github/workflows/destroy.yml`, manual, con plan de destrucción guardado y aprobación. Debe fallar si `documents_deletable` es `false` (FR-016, FR-018)
- [X] T033 [US5] Publicar la rama y revisar en el pull request el plan de `.github/workflows/pull-request.yml`: retención de 1827 días y ningún permiso de borrado para la VM. Aprobación (FR-015)

**Verificación**: las verificaciones siguen en verde, con cada excepción de Checkov justificada.

## Fase 5: VM, aplicación, copia y retiro

**Objetivo**: servidor reemplazable que copia, retira y entrega documentos.

- [X] T034 [US3] Elegir la imagen exacta de Debian 12 y fijarla en `boot_image`, declarada en `environments/dev/variables.tf` y `environments/dev/terraform.tfvars`. Comprobar Python 3 con una VM temporal con las cuatro etiquetas de costo, también en su disco, sin IP pública ni identidad, cuyo script de arranque imprime la versión en la consola serie. Borrarla al terminar, junto con su red si hubo que crearla. Al terminar, borrar la red `default` del proyecto y sus reglas de firewall, porque permite SSH y ninguna necesidad la pide. Aprobación (FR-004, FR-011)
- [X] T035 [P] [US1] Crear `modules/receipt_service/files/server.py` con `/health` y la entrega desde el disco, según el [contrato HTTP](./contracts/http.md). Validar la ruta con `data-model.md`: `Documento.Tipo`, `Documento.Fecha` y `Documento.Nombre` (FR-001)
- [X] T036 [US3] Agregar a `modules/receipt_service/files/server.py` la lectura desde el bucket cuando el documento no está en disco, según D15 (FR-014)
- [X] T037 [P] [US2] Crear `modules/receipt_service/files/sync_documents.sh`: cada minuto, carpetas con archivos modificados en la última hora; cada hora, todas las del disco. Omitir lo modificado en el último minuto y no reemplazar objetos, según D5 (`data-model.md`, `Documento.Contenido` y `Copia conservada.Fecha de copia`) (FR-006, FR-009)
- [X] T038 [P] [US2] Crear `modules/receipt_service/files/prune_documents.py`: retirar lo que supera `local_retention_days` solo si la copia coincide (`data-model.md`, `Copia conservada.MD5`), según D15 (FR-020)
- [X] T039 [US3] Crear `modules/receipt_service/files/startup.sh`, que instala la aplicación y los temporizadores de systemd sin descargar paquetes (FR-006, FR-011, FR-020)
- [X] T040 [US3] Crear la plantilla de la VM en `modules/receipt_service/compute.tf`: tipo de máquina, imagen, disco, identidad, sin IP externa y con OS Login. Comprobar que las etiquetas de costo llegan a la VM y a su disco (FR-004, FR-005)
- [X] T041 [US3] Agregar a `modules/receipt_service/compute.tf` la verificación de estado sobre `/health` para el autohealing (FR-011, FR-012)
- [X] T042 [US3] Agregar a `modules/receipt_service/compute.tf` el grupo administrado de tamaño 1, con RECREATE, sin instancia adicional y con autohealing, según D2 y D3 (FR-011, FR-012, FR-013)
- [X] T043 [US3] Agregar `instance_group` a `modules/receipt_service/outputs.tf` y a `environments/dev/outputs.tf`, y las entradas de la VM a `modules/receipt_service/variables.tf`, y conectarlas desde `environments/dev/` (FR-011)
- [X] T044 [US1] Probar `modules/receipt_service/files/server.py` en local contra cada respuesta del [contrato HTTP](./contracts/http.md) que no depende del bucket (FR-001)
- [X] T045 [US5] Publicar la rama y revisar en el pull request el plan de `.github/workflows/pull-request.yml`: una sola VM, sin IP externa. Aprobación (FR-015)

**Verificación**: las rutas inválidas responden `404` en local y las verificaciones siguen en verde.

## Fase 6: Balanceador

**Objetivo**: una dirección HTTPS que no cambia.

- [X] T046 [US1] Crear la IP estática global en `modules/receipt_service/load_balancer.tf` (FR-001, FR-002)
- [X] T047 [US1] Agregar a `modules/receipt_service/load_balancer.tf` el servicio de backend hacia el grupo administrado, con su verificación de estado (FR-001)
- [X] T048 [US1] Agregar a `modules/receipt_service/load_balancer.tf` el proxy HTTPS con el certificado referenciado por nombre y una política que exige TLS 1.2 o superior (FR-003)
- [X] T049 [US1] Agregar a `modules/receipt_service/load_balancer.tf` la regla de reenvío, solo en el puerto 443 (FR-001, FR-003)
- [X] T050 [US1] Agregar `service_ip` a `modules/receipt_service/outputs.tf` y a `environments/dev/outputs.tf`, y `certificate_name` a `modules/receipt_service/variables.tf`, y conectarla desde `environments/dev/` (FR-002)
- [X] T051 [US5] Publicar la rama y revisar en el pull request el plan de `.github/workflows/pull-request.yml`: plan completo, con el puerto 443 como único publicado y TLS 1.2 como mínimo. Aprobación (FR-015)

**Verificación**: las verificaciones siguen en verde.

## Fase 7: Despliegue

**Objetivo**: primer apply, siempre por el pipeline.

- [X] T052 [US5] Marcar el pull request como listo y revisar el plan completo que publica `.github/workflows/pull-request.yml`. Aprobación (FR-015)
- [X] T053 [US5] Integrar sin squash, aprobar el apply de `.github/workflows/deploy.yml` y registrar la hora de integración y la de la primera respuesta de `/health`. Integración: 2026-12-29, 08:00:18 (UTC-5). La primera respuesta de `/health` no se cronometró. Aprobación (FR-015, FR-016, FR-018)
- [X] T054 [US5] Si el apply falla al crear un recurso, corregirlo en `modules/receipt_service/` con un pull request aparte y repetir la aprobación. **No aplicó**: ningún apply falló. Aprobación (FR-015, FR-016)

**Verificación**: `https://<IP>/health` responde `200`.

## Fase 8: Pruebas y documentación final

**Objetivo**: demostrar cada requisito con las pruebas P1 a P8 de [quickstart.md](./quickstart.md). El ambiente queda desplegado.

- [X] T055 Crear una rama nueva desde `main` y `docs/resultados.md` con prueba, requisito, fecha, resultado y evidencia, y el registro de las excepciones a FR-015 (FR-015, FR-017)
- [X] T056 [US1] Ejecutar P1 y anotar el resultado en `docs/resultados.md` (FR-001, FR-003)
- [X] T057 [US4] Ejecutar P2, con la cuenta de servicio temporal, anotar el resultado y el error de IAP en `docs/resultados.md`, y eliminar la cuenta y sus permisos. Aprobación (FR-004, FR-005)
- [X] T058 [US2] Ejecutar P3 y anotar el resultado en `docs/resultados.md` (FR-006, FR-007, FR-008, FR-009, FR-010)
- [X] T059 [US3] Ejecutar P4 en sus dos casos, aplicación detenida y VM eliminada, medir el corte de cada uno y anotar el resultado en `docs/resultados.md`. Aprobación (FR-002, FR-011, FR-012, FR-013, FR-014)
- [X] T060 [US2] Ejecutar P5 y anotar el resultado en `docs/resultados.md` (FR-020)
- [ ] T061 [US5] Ejecutar P6 con dos pull requests, uno para un cambio de plantilla en `modules/receipt_service/compute.tf` y otro que solo toque documentos, y anotar el resultado en `docs/resultados.md`. **En parte**: el cambio de solo documentos se comprobó con el pull request 4, y la aprobación y el plan guardado, con el 2 y el 3. Falta el cambio de plantilla: el autor decidió no abrir un pull request solo para la prueba, y el ambiente ya se destruyó. Aprobación (FR-013, FR-015, FR-016, FR-017)
- [X] T062 [US6] Calcular P7 con el tiempo de T009, el de T025 y el del primer despliegue (T053), y anotar el total y la espera de aprobación en `docs/resultados.md`. Si hubo correcciones (T054), indicar que la medición no es limpia (FR-018)
- [X] T063 [US6] Confirmar los precios en la calculadora de Google Cloud, según P8, y actualizar `specs/001-servicio-comprobantes/plan.md` (FR-019)
- [X] T064 Completar `README.md`: propósito, arquitectura, despliegue, segundo ambiente, resultados, costo, limitaciones y destrucción (FR-018, FR-019)
- [X] T065 [US5] Abrir e integrar el pull request con `docs/resultados.md`, `README.md` y el costo confirmado. Aprobación (FR-015, FR-017)
- [X] T082 [US5] Agregar al job `static-checks` de `.github/workflows/pull-request.yml` un paso que ejecute las pruebas locales con `python3 -m unittest discover -s tests`. Se marca cuando el paso pase en un pull request (FR-015)

**Verificación**: cada requisito tiene un resultado con evidencia en `main`.

## Fase 9: Destrucción final

**Objetivo**: retirar el ambiente. Esta fase no empieza hasta que el autor la pida.

- [X] T066 [US6] Integrar `documents_deletable = true` en `environments/dev/terraform.tfvars`. Solo a pedido del autor. Aprobación (FR-018)
- [X] T067 [US6] Ejecutar `.github/workflows/destroy.yml` y comprobar que no quedan recursos, salvo los objetos en borrado temporal. Solo a pedido del autor. Aprobación (FR-019)

**Verificación**: no quedan VM, balanceador, IP ni bucket de documentos.

## Dependencias

- Las fases van en orden. La fase 2 necesita el bucket de estado de T009.
- T026 depende de T022, T018 y T025: el plan en la nube necesita el workflow, el lock file para Linux y
  las variables del repositorio.
- T032 depende de T029, porque revisa `documents_deletable`.
- T036 depende de T035. T039 depende de T035, T037 y T038. T042 depende de T040 y T041.
- T047 depende de T042. T053 depende de T024 y de las fases 1 a 6.
- T030 depende de T005, porque usa la identidad de la VM.
- T065 depende de T056 a T064.
- T066 y T067 dependen de T065 y del pedido del autor.
- T082 depende de T021. Su número sigue a los de la funcionalidad 002, porque se agregó en el cierre.

### Historias

| Historia | Construcción | Prueba |
|---|---|---|
| US1. Descargar documentos | T006, T035, T044, T046 a T050 | T056 |
| US2. Conservar documentos | T027, T028, T030, T031, T037, T038 | T058, T060 |
| US3. Reemplazar el servidor | T034, T036, T039 a T043 | T059 |
| US4. Impedir el acceso directo | T005, T015 a T017 | T057 |
| US5. Revisar cada cambio | T003, T004, T019 a T026, T033, T045, T051, T052 a T054, T065, T082 | T061 |
| US6. Reconstruir con presupuesto | T029, T032, T066, T067 | T062, T063 |

### Trabajo en paralelo

- Fase 2: T011 y T012.
- Fase 3: T019 y T020.
- Fase 5: T035, T037 y T038, porque son archivos independientes.

## Estrategia

- **Alcance mínimo**: US1 y US2. Un servicio que entrega documentos sin conservarlos repetiría la pérdida
  del caso.
- **Un tema por fase**: cada fase termina con su verificación y sus commits antes de seguir.
- **Plan en la nube desde la fase 3**: el pull request queda en borrador y cada bloque agrega su plan.
- **Sin apply local**: el primer apply ocurre al integrar en `main`. Los errores de creación se corrigen
  con un pull request aparte.
- **Tres entregas**: el servicio, las correcciones si hacen falta, y los resultados con el README.
