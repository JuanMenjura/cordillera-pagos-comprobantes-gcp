# Resultados

Pruebas de la [guía de validación](../specs/001-servicio-comprobantes/quickstart.md) sobre el ambiente `dev`.

Evidencia de P1, P2, P3 y P5: salida del script de pruebas del autor, ejecutado el 2026-12-29 entre las 08:20 y
las 08:29 (UTC-5) desde una red externa. El script no está en el repositorio.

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

## P5. Retiro del disco

| Requisito | Fecha | Esperado | Resultado | Evidencia |
|---|---|---|---|---|
| FR-020, SC-009 | 2026-12-29 | Se retira el PDF de 8 días con copia confirmada | Cumple | Copiado en 61 s y retirado del disco. Se descarga con `X-Document-Source: bucket` |
| FR-020, SC-009 | 2026-12-29 | Se conserva el PDF de 8 días cuya copia tiene otro contenido | Cumple | Sigue en disco después del retiro |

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
