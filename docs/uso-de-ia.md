# Uso de IA

- **Corrección asistida**: el autor decide y la herramienta aplica el cambio.
- **Corrección a mano**: el autor escribe el cambio.

Herramientas: Claude y Claude Code, con GitHub Spec Kit. Se usaron para redactar, contrastar alternativas y generar código. Las decisiones de diseño, su aprobación y las pruebas son del autor.

| Paso | Decisión del autor | Corrección asistida | Corrección a mano |
|---|---|---|---|
| Constitución | Aprobar los 10 principios. Exceptuar del principio I los cambios que no alteran requisitos | Principio IX: etiquetas de costo en español. Motivo de la excepción, versión 1.1.0 y retiro del informe temporal. Principios II y VII: admitir incidentes del caso como origen de un requisito | Excepción del principio I |
| Especificación | Retirar del servidor los documentos con más de 7 días y copia confirmada, y leer los demás desde la copia. Aceptar FR-010, S9, el volumen de marzo en S2 y dejar fuera la migración | FR-014, FR-020, historia 3, casos límite, trazabilidad, criterios de éxito, S7, S9, limitaciones y alcance | - |
| Plan | Google Cloud, us-central1, desplegar para verificar, limitar el gasto, descartar e2-medium y aprobar D1 a D15 | Tipo de máquina, costo y riesgos | - |
| Tareas | Tareas pequeñas con su requisito; pipeline después de la red, para validar cada bloque en la nube | Orden de las fases y destrucción al final | - |
| Análisis | Corregir los 13 hallazgos antes de escribir código y probar el acceso no autorizado con una cuenta de servicio temporal | Permisos de la identidad de apply, retención de 1827 días, criterio de copia, prueba de pérdida de la VM, excepciones a FR-015 y permisos de la identidad de plan | - |
| Bootstrap | Script repetible que muestra la cuenta y el proyecto antes de confirmar; escribirlo sin ejecutarlo. Un proyecto por ambiente, centro de costo `pagos`, aprobación en el environment y certificado de 365 días | Eliminar la red default | Reintento en la consulta de cuota |
| Red | Escribir la regla del balanceador | - | Regla de firewall del puerto 8080 |
| Pipeline | Permisos mínimos por job, acciones fijadas por SHA y un único comentario del plan | Crear el estado inicial en el bootstrap, sin ampliar permisos | Justificación de la excepción de Checkov |
| Bucket | Escribir la retención y decidir la excepción de Checkov | - | Retención del bucket y justificación de CKV_GCP_62 |
| VM y aplicación | Delegar la escritura del código con límites: solo archivos y pruebas locales, sin excepciones de Checkov, y revisarlo antes de publicarlo. Conservar las pruebas locales y fijar el nombre exacto de la imagen, tras un primer intento con una ARM64 | - | Imagen de arranque |
| Balanceador | Exigir TLS 1.2 o superior y comprobar que TLS 1.1 se rechaza | Trazabilidad de FR-003 y prueba P1 | Política TLS 1.2 y FR-003 |
| Pruebas | Contar como activa una VM que se apaga, probar cinco puertos y declarar ese alcance, y anotar que el Esperado se ajustó después de ejecutar | Scripts de prueba, Esperado de P1 y P2 | - |
| Especificación 002 | Archivar solo comprobantes, registrar también los rechazos, no cambiar dirección, descarga ni conservación, y limitar el plan a lo que explica la solicitud | - | - |
| Plan 002 | Coldline a los 90 días solo para `comprobantes/`, auditoría de Cloud Storage activada desde Terraform con una condición que impide cambiar roles, y bucket temporal para observar un cambio de clase real | Limitación de FR-027 en la especificación y criterio "sin observar" en P11 | - |
| Tiempo de reemplazo | Corregir el drenado y volver a medir, en lugar de relajar N5 | Formato, decisión y medición en D3, y script de P4 | `connection_draining_timeout_sec` |
| Implementación 002 | Probar el bootstrap con `gcloud` simulado y estimar el volumen con las horas disponibles | Control en P9 y medición de P13 | Justificación de CKV_GCP_62 |
| Resultados 002 | Conservar la medición fallida y declarar el incumplimiento de FR-026 sin cambiar el requisito | Resultados y limitación en la especificación | - |
| README y diagrama | Lectura de 5 minutos para un evaluador: resumir y enlazar, con N6 y N10 en parte | README y diagrama | - |
| Costo y cambio revisado | Confirmar los precios en la calculadora y declarar P6 en parte, sin pull requests solo para la prueba | P6 y P8 en resultados, planes y README | - |
| Cierre | Medir un reemplazo planeado sin pull requests extra, destruir el ambiente y devolver `documents_deletable` a `false` | Resultados, README, plan y `documents_deletable` | - |
| Revisión final | Declarar el volumen de descargas, confirmar el precio de salida a internet y recalcular el costo, explicar el rechazo del apply y el origen de N9 y N10, justificar T054 y T061, y correr las pruebas locales en cada pull request | S14, costos, estado de las especificaciones, README, tareas, diagrama, y pruebas en `pull-request.yml` y su contrato | - |
| Revisión de P11 | Observar un cambio real antes de declarar el resultado y borrar el bucket solo después de guardar la evidencia | Resultados, README y tareas | - |
