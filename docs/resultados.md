# Resultados

Pruebas sobre el ambiente `dev`: P1 a P8, de la
[guía de la línea base](../specs/001-servicio-comprobantes/quickstart.md), y P9 a P13, de la
[guía del archivado y el registro](../specs/002-archivado-y-auditoria/quickstart.md).

Evidencia de P1, P2, P3 y P5: salida del script de pruebas del autor, ejecutado el 2026-12-29 entre las 08:20 y
las 08:29 (UTC-5) desde una red externa. P4, P9 y P12 usan otros scripts del autor, ejecutados el mismo día
entre las 08:37 y las 10:16. Los scripts no están en el repositorio.

El ambiente se [destruyó](#destrucción) el 2026-12-29, después de las pruebas. El cambio de clase automático
de [P11](#bucket-temporal) se comprobó el 2026-12-30 en un bucket temporal, que ya se eliminó.

## P1. Descarga por HTTPS

| Requisito | Fecha | Esperado | Resultado | Evidencia |
|---|---|---|---|---|
| FR-001 | 2026-12-29 | El PDF descargado es idéntico al original | Cumple | HTTP 200, `X-Document-Source: disk`. SHA-256 en la VM y en la descarga: `ace7cffffab5b5a49818a0c93e19597fe95835d06ac342437de44efb2a880fee` |
| FR-003 | 2026-12-29 | Sin cifrar no se entrega contenido | Cumple, con el Esperado ajustado | `curl http://` termina con el código 56, sin contenido. Ver [Puerto 80](#puerto-80) |
| FR-003 | 2026-12-29 | El servidor rechaza TLS 1.1 | Cumple | `curl` termina con el código 35: `tlsv1 alert protocol version` |
| FR-003 | 2026-12-29 | TLS 1.2 responde | Cumple | `/health` responde `200` |

### Puerto 80

- **Qué se observó**: el puerto 80 acepta la conexión TCP y la corta sin entregar contenido.
- **Configuración**: la única regla de reenvío está en el puerto 443
  ([load_balancer.tf](../modules/receipt_service/load_balancer.tf)).
- **Respaldo**: Google documenta que los balanceadores de aplicaciones externos globales siempre muestran
  abiertos los puertos 80 y 443, y que rechazan las conexiones a esos puertos si no tienen una regla de reenvío
  ([documentación](https://docs.cloud.google.com/load-balancing/docs/https/request-distribution#open_ports)).
- **Explicación probable**: el código 56 de `curl` es la forma en que se ve ese rechazo, después de aceptar la
  conexión TCP. La documentación no describe ese detalle.
- **Ajuste**: el script marcó P1 y P2 para revisión por este puerto. El Esperado de ambas pruebas en la guía de
  validación se precisó después de ejecutarlas. FR-003 no cambió.

## P2. Sin acceso directo

| Requisito | Fecha | Esperado | Resultado | Evidencia |
|---|---|---|---|---|
| FR-004 | 2026-12-29 | La VM no tiene IP externa | Cumple | La consulta de la VM no devuelve IP externa |
| FR-004 | 2026-12-29 | En la dirección del balanceador, solo el 443 entrega el servicio | Cumple, con el Esperado ajustado | Abiertos: 80 y 443. Cerrados: 22, 3389 y 8080. Ver [Puerto 80](#puerto-80) |
| FR-005 | 2026-12-29 | La identidad autorizada entra por IAP con su usuario de OS Login | Cumple | El usuario de la sesión coincide con el perfil de OS Login |
| FR-005 | 2026-12-29 | IAP rechaza una cuenta sin permiso | Cumple | La cuenta temporal ve la VM, pero el túnel falla: `Error while connecting [4033: 'not authorized']`. La identidad autorizada abre el mismo túnel |

La cuenta de servicio temporal y sus permisos se eliminaron al terminar, y se comprobó.

**Alcance de la búsqueda de puertos**: se prueban cinco puertos (22, 80, 443, 3389 y 8080) desde una red
externa, no un barrido completo. La dirección probada es la del balanceador, no la de la VM, que no tiene
IP externa. Por eso esta búsqueda muestra qué publica el servicio. Que la VM no se alcance directamente
desde internet se comprueba aparte, al confirmar que no tiene IP externa.

## P3. Conservación

| Requisito | Fecha | Esperado | Resultado | Evidencia |
|---|---|---|---|---|
| FR-006 | 2026-12-29 | Copia en 5 minutos como máximo | Cumple | 109 s en la carpeta de hoy y 79 s en una de hace 30 días |
| FR-007 | 2026-12-29 | Conservación de 5 años | Cumple | 1827 días: del 2026-12-29 al 2031-12-30 |
| FR-008 | 2026-12-29 | La VM no puede borrar ni sobrescribir | Cumple | Ambos intentos se rechazan y el objeto no cambia |
| FR-008 | 2026-12-29 | El original se recupera si un administrador sobrescribe | Cumple | Quedan 2 versiones, la original se puede leer y el administrador no puede borrarla |
| FR-009 | 2026-12-29 | Borrar el PDF del disco no borra la copia | Cumple | Tras dos ciclos de copia siguen la copia y la versión original |
| FR-010 | 2026-12-29 | El acceso anónimo falla | Cumple | HTTP 403 |

El tiempo de copia se cuenta desde antes de crear el PDF, así que incluye la conexión a la VM.

## P4. Reemplazo del servidor

FR-012 no se cumplió en la primera medición. Se corrigió la causa y se volvió a medir.

| Medición | Drenado de conexiones | Caso | Corte | FR-012: 300 s como máximo |
|---|---|---|---|---|
| Primera, 08:37 | 300 s | A. Aplicación detenida | 532 s | **No cumple** |
| Primera, 08:58 | 300 s | B. VM eliminada | - | Sin medir: falló la conexión SSH de la preparación y no se tocó la VM |
| Segunda, 09:18 | 10 s | A. Aplicación detenida | 239 s | Cumple |
| Segunda, 09:29 | 10 s | B. VM eliminada | 132 s | Cumple |
| Segunda, 10:12 | 10 s | C. Reemplazo planeado | 201 s | Cumple |

- **Cómo se midió la primera**: `/health` se consultó cada segundo. El corte va de la última respuesta 200 antes de la
  falla (08:39:17) a la primera de 15 respuestas 200 seguidas (08:48:09). El script no lo calculó, porque esperaba un
  identificador de VM nuevo, y el autor lo obtuvo del registro de respuestas.
- **Causa**: antes de recrear una VM, el grupo espera el drenado de conexiones del balanceador más 60 segundos,
  aunque la VM no tenga conexiones
  ([documentación](https://docs.cloud.google.com/compute/docs/instance-groups/autohealing-instances-in-migs)).
  El drenado no estaba declarado y valía 300 segundos por defecto.
- **Corrección**: drenado de 10 segundos, en el
  [pull request 2](https://github.com/JuanMenjura/cordillera-pagos-comprobantes-gcp/pull/2). El límite de 5 minutos
  no cambió.
- **Efecto medido en el caso A**: de la orden de reparación al disco nuevo pasaron 363 s en la primera medición y
  73 s en la segunda. La espera documentada es de 360 s y 70 s.
- **Caso C**: no estaba en la guía de validación. El autor pidió el reemplazo con `recreate-instances`, sin que la VM
  fallara. El grupo la reconstruyó con la misma plantilla, el mismo nombre y un disco nuevo, y nunca hubo más de 1 VM
  activa en 63 consultas. No prueba un cambio de plantilla.
- **Fallo de conexión en el caso B**: la VM reconstruida cambia su llave de host y conserva su identificador, así que
  el equipo del autor rechazó la conexión. Fue un problema del script, no del servicio.

Resultado de los demás requisitos, en los casos A y B de la segunda medición:

| Requisito | Fecha | Esperado | Resultado | Evidencia |
|---|---|---|---|---|
| FR-002 | 2026-12-29 | La IP no cambia | Cumple | La misma en ambos casos |
| FR-011 | 2026-12-29 | Reemplazo sin intervención | Cumple | `compute.instances.repair.recreateInstance` en ambos casos, y el disco de arranque es nuevo |
| FR-013 | 2026-12-29 | Mismo nombre y nunca dos VM activas | Cumple | Mismo nombre. Máximo de 1 VM en 69 consultas (A) y 42 (B) |
| FR-014, SC-003 | 2026-12-29 | Los PDF de la VM anterior se descargan desde la copia | Cumple | `X-Document-Source: bucket`, también para el de una carpeta de hace 3 meses |

## P5. Retiro del disco

| Requisito | Fecha | Esperado | Resultado | Evidencia |
|---|---|---|---|---|
| FR-020, SC-009 | 2026-12-29 | Se retira el PDF de 8 días con copia confirmada | Cumple | Copiado en 61 s y retirado del disco. Se descarga con `X-Document-Source: bucket` |
| FR-020, SC-009 | 2026-12-29 | Se conserva el PDF de 8 días cuya copia tiene otro contenido | Cumple | Sigue en disco después del retiro |

## P6. Cambio revisado

**Cumple en parte**: falta probar un cambio de plantilla. No se hicieron pull requests solo para esta prueba: se usa la
evidencia de los pull requests
[2](https://github.com/JuanMenjura/cordillera-pagos-comprobantes-gcp/pull/2), [3](https://github.com/JuanMenjura/cordillera-pagos-comprobantes-gcp/pull/3) y [4](https://github.com/JuanMenjura/cordillera-pagos-comprobantes-gcp/pull/4), integrados el 2026-12-29.

| Requisito | Esperado | Resultado | Evidencia |
|---|---|---|---|
| FR-015 | Nada se aplica antes de la aprobación | Cumple | El apply esperó la aprobación del environment `dev` y empezó después. Ver la tabla siguiente |
| FR-016 | Se aplica el plan guardado | Cumple | El job `apply` descarga el plan que guardó el job `plan` y no recalcula. El resultado coincide: `0 added, 1 changed` y `1 added, 1 changed`, sin destruir nada |
| FR-017 | Autor, aprobador, fecha y contenido disponibles | Cumple | Están en cada pull request y en su ejecución. Autor y aprobador son la misma persona |
| FR-013 | Un cambio de plantilla reemplaza la VM con el mismo nombre y sin una segunda activa | **Sin probar** | Ningún pull request cambió la plantilla. [P4](#p4-reemplazo-del-servidor) lo comprueba con la misma plantilla: por falla y en un reemplazo planeado |
| FR-015 | Un cambio que solo toca documentos no pide aprobación ni ejecuta el apply | Cumple | Pull request 4: el plan terminó sin cambios y el job `apply` se omitió |

| Pull request | Integración (UTC) | Espera de aprobación (UTC) | Inicio del apply (UTC) | Ejecución |
|---|---|---|---|---|
| 2 | 14:08:22 | 14:08:49 | 14:09:00 | [52537797009](https://github.com/JuanMenjura/cordillera-pagos-comprobantes-gcp/actions/runs/52537797009) |
| 3 | 14:40:05 | 14:40:31 | 14:40:40 | [52543595216](https://github.com/JuanMenjura/cordillera-pagos-comprobantes-gcp/actions/runs/52543595216) |
| 4 | 15:17:58 | No se pidió | Omitido | [52550622728](https://github.com/JuanMenjura/cordillera-pagos-comprobantes-gcp/actions/runs/52550622728) |

**Límite**: N6 pide que revise otra persona. El trabajo es individual, así que el control se ejecuta, pero no hay un segundo
revisor.

## P7. Reconstrucción

| Requisito | Fecha | Esperado | Resultado |
|---|---|---|---|
| FR-018, SC-007 | 2026-12-29 | Menos de 1 hora | Cumple: unos 18 minutos como máximo, estimado |

| Tramo | Tiempo | Tipo | Fuente |
|---|---|---|---|
| Bootstrap | 2 min 50 s | Medido | Primera ejecución de `bootstrap/bootstrap.sh` |
| Configuración de GitHub | Unos 6 min | Estimado | Hora de los mensajes durante el trabajo |
| De la integración en `main` a la primera respuesta de `/health` | Unos 9 min como máximo | Estimado | Integración a las 08:00:18, según GitHub. Primer `ok` confirmado a las 08:09, hora del mensaje (UTC-5) |
| **Total** | **Unos 18 min como máximo** | **Estimado** | Suma de los tres tramos |

- **Primera respuesta de `/health`**: no se cronometró. Pudo llegar antes de las 08:09, así que los 9 minutos
  son un límite superior.
- **Workflow de despliegue**: 5 min 33 s, medidos por GitHub
  ([ejecución](https://github.com/JuanMenjura/cordillera-pagos-comprobantes-gcp/actions/runs/52525926591)). Ya están
  dentro de los 9 minutos.
- **Espera de la aprobación**: 51 s, ya incluidos en el workflow. Es el tiempo entre el fin del job `plan`
  y el inicio del job `apply`, según GitHub.
- **Correcciones**: ninguna durante el despliegue.

**Límites de la medición**: los tramos no se ejecutaron seguidos, así que el total no es una reconstrucción
cronometrada de principio a fin. No incluye el diagnóstico del estado inicial, que hizo fallar el primer
plan del pull request antes del despliegue. La solución quedó documentada en
[bootstrap/README.md](../bootstrap/README.md).

## P8. Costo

| Requisito | Fecha | Esperado | Resultado |
|---|---|---|---|
| FR-019 | 2026-12-29 | USD 150 al mes o menos | Cumple en el ambiente inicial: USD 76,69 en la calculadora y unos 100 en total, estimado. En marzo, unos 137 |

| Componente en la calculadora de Google Cloud, `us-central1` | USD al mes |
|---|---|
| VM `n2d-custom-2-4096` y disco de 30 GB | 56,46 |
| Balanceador: regla de reenvío y 100 GB procesados en cada sentido | 19,85 |
| Cloud Storage, 24 GiB | 0,38 |
| **Total** | **76,69** |

- **Evidencia**: [exportación de la calculadora](calculadora_gcp.csv), con precios del 2026-12-29.
- **Comparación con el plan**: coinciden los precios de la VM, el disco y la regla de reenvío.
- **La calculadora no incluye** la salida a internet, las operaciones del bucket ni el cambio de clase. El
  [plan](../specs/002-archivado-y-auditoria/plan.md#costo-estimado) los estima aparte:

| Concepto | USD al mes |
|---|---|
| Calculadora | 76,69 |
| Salida a internet: 100 GB, que son 93,1 GiB, a [USD 0,19 por GiB](https://cloud.google.com/vpc/network-pricing) hacia Suramérica | 17,70 |
| Operaciones del bucket | 3,00 |
| Cambio de clase, desde el día 90 | 2,40 |
| **Total estimado** | **99,79** |

- **En marzo**, con descargas al triple: unos USD 137 al inicio y **unos 148 con 5 años de documentos, casi sin margen**.
  El volumen de descargas es un supuesto (S14): hay que medir las descargas reales antes de llegar a ese volumen.
- **Corrección**: la primera estimación, de unos USD 85, contaba la salida a internet de solo 24 GB y no
  sumaba el tráfico que procesa el balanceador.

## P9. Límite de la identidad de apply

Se ejecutó a las 09:35, después del bootstrap y antes del apply que activó el registro.

| Requisito | Fecha | Esperado | Resultado | Evidencia |
|---|---|---|---|---|
| Principio IV | 2026-12-29 | El rol tiene una sola asignación, con la condición de D18 | Cumple | La condición aplicada es idéntica a la de D18 |
| Principio IV | 2026-12-29 | Con ese rol se puede guardar la política sin cambios | Cumple | La cuenta temporal la lee y la guarda |
| Principio IV | 2026-12-29 | Con ese rol no se pueden asignar roles | Cumple | La cuenta temporal intenta asignarse `roles/viewer`: se rechaza y la política no cambia |

La cuenta temporal y sus permisos se eliminaron, y se comprobó.

## P10. Solo las diferencias esperadas

| Requisito | Fecha | Esperado | Resultado | Evidencia |
|---|---|---|---|---|
| FR-028, SC-014 | 2026-12-29 | `1 to add, 1 to change, 0 to destroy` | Cumple | Plan del [pull request 3](https://github.com/JuanMenjura/cordillera-pagos-comprobantes-gcp/pull/3): crea la configuración de auditoría y solo agrega `lifecycle_rule` al bucket |
| FR-028 | 2026-12-29 | El apply coincide con el plan | Cumple | `1 added, 1 changed, 0 destroyed` ([ejecución](https://github.com/JuanMenjura/cordillera-pagos-comprobantes-gcp/actions/runs/52543595216)) |

## P11. Archivado

| Requisito | Fecha | Esperado | Resultado | Evidencia |
|---|---|---|---|---|
| FR-021 | 2026-12-29 | Coldline a los 90 días | Cumple en la regla aplicada | Regla del bucket: `SetStorageClass` a `COLDLINE`, 90 días. El plazo no se puede observar en la entrega |
| FR-022 | 2026-12-29 | Los certificados no cambian de clase | Cumple en la regla aplicada | La regla solo alcanza a `comprobantes/` |
| FR-023, SC-012 | 2026-12-29 | Un comprobante en Coldline se descarga igual | Cumple | `X-Document-Source: bucket`. SHA-256 en el origen y en la descarga: `40375e72fe56aa7ee5a38c8f8a2b55d8bec769335c15a01bf6201ad2f36bec3c` |
| FR-024 | 2026-12-29 | Un comprobante en Coldline no se puede borrar antes de 5 años | Cumple | Borrado rechazado: retención hasta el 2031-12-30 |
| FR-022, FR-024, SC-013 | 2026-12-30 | El cambio automático no altera la fecha de conservación ni alcanza a los certificados | Cumple | En el [bucket temporal](#bucket-temporal), el comprobante pasó de `STANDARD` a `COLDLINE` a las 05:23:53 UTC (00:23:53, UTC-5), por la regla y sin intervención. El certificado sigue en `STANDARD`. En ambos, la versión, el MD5 y la fecha de conservación no cambiaron |

### Bucket temporal

Tenía la misma regla con edad 0, versionado y una retención de 7 días sin bloquear. Estado inicial, el 2026-12-29, y final,
el 2026-12-30:

| Campo | `comprobantes/p11.pdf` | `certificados/p11.pdf` |
|---|---|---|
| Clase inicial | `STANDARD` | `STANDARD` |
| Clase final | **`COLDLINE`**, desde el 2026-12-30 05:23:53 (UTC) | `STANDARD` |
| Versión, sin cambios | `1798552232652339` | `1798552235625781` |
| Creación (UTC) | 2026-12-29 13:50:32 | 2026-12-29 13:50:35 |
| Conservación hasta (UTC), sin cambios | 2027-01-05 13:50:32 | 2027-01-05 13:50:35 |
| MD5, sin cambios | `WWDW2MBYAV8blBVHa6uYsw==` | `WWDW2MBYAV8blBVHa6uYsw==` |

Los dos PDF tenían el mismo contenido. El MD5 inicial se leyó el 2026-12-29 a las 22:14 (UTC-5), antes del cambio de clase.

**Límite**: con edad 0, la prueba demuestra el cambio automático, pero no el plazo de 90 días. Ese plazo solo se comprueba en
la regla aplicada a `dev`.

El bucket se eliminó después de la revisión, retirando antes la retención.

## P12. Registro de accesos

**Cumple en parte**: el intento rechazado de sobrescribir no quedó registrado.

| Requisito | Fecha | Esperado | Resultado | Evidencia |
|---|---|---|---|---|
| FR-025 | 2026-12-29 | Las lecturas y escrituras quedan registradas | Cumple | `storage.objects.create` de la VM y `storage.objects.get` del autor, para un comprobante y un certificado |
| FR-026 | 2026-12-29 | Todo intento rechazado queda registrado | **No cumple al sobrescribir**. Cumple al leer y al borrar | Ver la tabla siguiente |
| FR-027 | 2026-12-29 | Cada registro tiene los cinco datos | Cumple en los eventos registrados. Al sobrescribir no hay evento | Identidad, hora, operación, documento y resultado |
| SC-010 | 2026-12-29 | El 100 % de los accesos de prueba queda registrado | **No cumple**: 6 de 7 | Falta el intento de sobrescribir |
| FR-025 | 2026-12-29 | También se registra el bucket de estado | Cumple | 18 accesos de la identidad de plan, `storage.objects.get` y `storage.objects.list`, en los dos planes del pull request 4: el de revisión y el de `main` |

Intentos de una cuenta temporal sin permisos sobre el bucket:

| Intento | Respuesta | En el registro |
|---|---|---|
| Leer (`storage.objects.get`) | 403 | Sí, código 7 |
| Sobrescribir (`storage.objects.create`) | 403 | **No** |
| Borrar (`storage.objects.delete`) | 403 | Sí, código 7 |

### Intento de sobrescribir sin registro

- **El documento estuvo protegido**: el intento se rechazó y el comprobante no cambió. Lo que falta es su rastro.
- **Búsqueda**: el autor buscó por la cuenta temporal y, aparte, todos los `storage.objects.create` con código 7. No
  hay ninguno.
- **No es un retraso de la activación**: los otros dos intentos, hechos por la misma cuenta en los mismos segundos, sí
  aparecen.
- **La documentación no lo explica**: incluye la creación de objetos entre las operaciones registradas y no menciona
  esta excepción en sus
  [restricciones](https://docs.cloud.google.com/storage/docs/audit-logging#restrictions). La causa queda sin
  determinar.
- **Alcance**: se probó una vez, con una subida simple por la API JSON. No se probaron otros métodos de subida.
- **Alternativa, sin implementar**: los
  [registros de uso](https://docs.cloud.google.com/storage/docs/access-logs) del bucket cubren todas sus solicitudes,
  con el código de respuesta. No sustituyen a la auditoría: no tienen un campo de identidad, exigen un bucket de
  destino y Google no garantiza su entrega completa ni puntual. No se comprobó si registran este intento.

La limitación está declarada para Cumplimiento en la
[especificación](../specs/002-archivado-y-auditoria/spec.md#limitaciones).

### Intento anónimo

La lectura anónima se rechazó con 403. A esa hora aparece un `storage.objects.get` con código 7 y sin una identidad
conocida. Es probable que corresponda a ese intento, pero no se confirmó.

La cuenta temporal y sus permisos se eliminaron, y se comprobó.

## P13. Costo del registro

| Requisito | Fecha | Esperado | Resultado |
|---|---|---|---|
| FR-029, SC-015 | 2026-12-29 | USD 150 al mes o menos | Cumple en el ambiente inicial, **estimado**: el registro no agrega costo. El total es de unos USD 100, y de unos 137 en marzo. Con 5 años de documentos, marzo llegaría a unos 148, casi sin margen ([P8](#p8-costo)) |

| Dato | Valor | Tipo |
|---|---|---|
| Entradas | 245 en 0,6 horas, de 14:42 a 15:18 (UTC) | Medido |
| Tamaño medio | 1,9 KB por entrada | Medido en la exportación JSON, no en la factura |
| Al mes, con el ritmo medido | 0,53 GiB | Extrapolado a 730 horas |
| Al mes, con 12.000 entradas por día | **0,64 GiB** | Extrapolado con el supuesto del plan |

Se usa el mayor de los dos. Los primeros 50 GiB al mes por proyecto no se cobran
([precios](https://cloud.google.com/products/observability/pricing)).

**Límite**: es menos de una hora, sin tráfico real y con pruebas en curso. Sirve para el orden de magnitud: el volumen
estimado es unas 78 veces menor que el límite sin costo.

## Destrucción

| Paso | Resultado | Evidencia |
|---|---|---|
| Autorizar el borrado de los documentos | `documents_deletable = true` retira la retención: `0 added, 1 changed, 0 destroyed` | [Pull request 5](https://github.com/JuanMenjura/cordillera-pagos-comprobantes-gcp/pull/5) y su [ejecución](https://github.com/JuanMenjura/cordillera-pagos-comprobantes-gcp/actions/runs/52551485884) |
| Destruir el ambiente, con aprobación | **18 recursos eliminados**: `0 added, 0 changed, 18 destroyed`, en 4 min 10 s | [Ejecución de Destroy](https://github.com/JuanMenjura/cordillera-pagos-comprobantes-gcp/actions/runs/52551736296) |

Los 18 son todos los que creó el pipeline: 17 de la línea base y la configuración de auditoría.

Quedan, porque no los administra Terraform:

- El bucket de estado, las identidades con sus roles, la federación con GitHub y el certificado, que crea el bootstrap.
- Los documentos de prueba, en borrado temporal durante 7 días, con un cobro mínimo.

**Volver a crear el ambiente**: `documents_deletable` vuelve a `false`, para que un despliegue nuevo proteja los documentos.
Como el ambiente no existe, el plan de ese cambio, y el de cualquier otro, muestra todo por crear. Al integrarlo, el
apply se rechaza a propósito. Para crear el ambiente, se aprueba.

## Excepciones a FR-015

Cambios hechos fuera del pipeline, desde el equipo del autor y con su aprobación. Los motivos están en los planes de la
[línea base](../specs/001-servicio-comprobantes/plan.md#excepciones-a-fr-015) y del
[archivado y el registro](../specs/002-archivado-y-auditoria/plan.md#excepciones-a-fr-015).

| Cambio | Tarea o prueba | Estado |
|---|---|---|
| Bootstrap de la línea base y creación del estado vacío | T009 | Vigente. La primera ejecución tardó 2 min 50 s y la segunda no creó recursos |
| VM temporal para comprobar la imagen | T034 | Eliminada |
| Borrado de la red `default` y sus reglas | T034 | Hecho |
| Bootstrap con los permisos para activar el registro | T070 | Vigente. Límite comprobado en [P9](#p9-límite-de-la-identidad-de-apply) |
| Cuentas de servicio temporales | P2, P9 y P12 | Eliminadas, con sus permisos |
| Eliminación manual de la VM | P4, caso B | Es la falla que se prueba. El grupo la reconstruyó |
| Reemplazo planeado con `recreate-instances`, a las 10:12:44 (UTC-5) | P4, caso C | Terminado. El grupo reconstruyó la VM con la misma plantilla |
| Bucket temporal | P11 | Eliminado el 2026-12-30, después de la revisión y de retirar la retención |

El registro de actividad de administración de Google Cloud guarda estos cambios. El script del bootstrap se revisó en los
pull requests 1 y 3.
