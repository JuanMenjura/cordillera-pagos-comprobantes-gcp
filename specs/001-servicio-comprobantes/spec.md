# Especificación: servicio de comprobantes

**Rama**: `001-linea-base`

**Creada**: 2026-12-28

**Estado**: Implementada

**Solicitud**: Reemplazar el servidor único de comprobantes por un servicio con dirección estable,
documentos protegidos, reemplazo rápido del servidor y cambios revisados.

## Contexto

Cordillera Pagos (empresa ficticia) procesa pagos para 4.000 comercios. Cada comercio descarga desde
un portal sus comprobantes de pago y certificados tributarios en PDF. Hoy el servicio vive en un
único servidor armado a mano, expuesto a internet, con los PDF en su disco local.

Incidentes del último año:

- El disco se llenó en marzo, temporada de certificados: 6 horas de caída.
- Una falla de disco borró dos semanas de comprobantes, sin copia externa.
- Un cambio manual de firewall expuso el puerto de administración 11 días.
- Reconstruir el servidor tomó 3 días por falta de documentación.

### Necesidades

| ID | Necesidad | Área |
|---|---|---|
| N1 | Una única dirección HTTPS que no cambia cuando se reemplaza el servidor | Producto |
| N2 | El servidor de aplicación no se alcanza de forma directa desde internet | Seguridad |
| N3 | Los comprobantes sobreviven a la pérdida o reemplazo del servidor y se conservan 5 años | Cumplimiento |
| N4 | Un comprobante no se puede borrar ni sobrescribir por error | Cumplimiento |
| N5 | Reemplazar el servidor deja sin servicio 5 minutos como máximo | Operaciones |
| N6 | Todo cambio de infraestructura lo revisa otra persona y deja rastro auditable | Auditoría |
| N7 | El ambiente completo se reconstruye desde el repositorio en menos de 1 hora | Operaciones |
| N8 | El ambiente inicial cuesta USD 150 al mes como máximo | Finanzas |

## Escenarios de usuario y pruebas

### Historia 1 - Descargar documentos desde una dirección estable (Prioridad: P1)

Un comercio entra al portal por una única dirección HTTPS y descarga sus documentos.

**Por qué esta prioridad**: es la razón de ser del servicio.

**Prueba independiente**: descargar un PDF de prueba desde una red externa.

**Necesidades**: N1

**Escenarios de aceptación**:

1. **Dado** un PDF disponible en el portal, **cuando** se solicita por la dirección HTTPS,
   **entonces** se descarga completo e idéntico al original.
2. **Dado** el servicio en operación, **cuando** se intenta usar una conexión sin cifrar,
   **entonces** no se entrega ningún contenido del portal.
3. **Dado** el servicio en operación, **cuando** un cliente ofrece como máximo TLS 1.1,
   **entonces** la conexión se rechaza.

---

### Historia 2 - Conservar los documentos (Prioridad: P1)

Cumplimiento necesita que cada documento exista durante 5 años, aunque el servidor se pierda o
alguien intente borrarlo.

**Por qué esta prioridad**: ya se perdieron dos semanas de comprobantes.

**Prueba independiente**: generar un PDF, esperar su copia, eliminar el servidor e intentar borrar y
sobrescribir la copia.

**Necesidades**: N3, N4

**Escenarios de aceptación**:

1. **Dado** un PDF nuevo en el servidor, **cuando** pasan 5 minutos, **entonces** existe una copia
   idéntica fuera del servidor.
2. **Dado** un PDF ya copiado, **cuando** se pierde el servidor con su disco, **entonces** la copia
   sigue disponible y sin cambios.
3. **Dado** un PDF copiado hace menos de 5 años, **cuando** alguien intenta borrarlo o
   sobrescribirlo, **entonces** el contenido original se conserva y se puede recuperar.
4. **Dado** un PDF ya copiado, **cuando** se borra del disco del servidor, **entonces** la copia no
   se borra.

---

### Historia 3 - Reemplazar el servidor (Prioridad: P2)

Operaciones reemplaza el servidor, por falla o por mantenimiento, sin reconstruirlo a mano.

**Por qué esta prioridad**: depende de que los documentos ya estén a salvo (historia 2).

**Prueba independiente**: eliminar el servidor, medir desde afuera el tiempo sin servicio y descargar
un documento que solo existe en la copia.

**Necesidades**: N1, N3, N5

**Escenarios de aceptación**:

1. **Dado** el servicio en operación, **cuando** el servidor falla o se elimina, **entonces** otro lo
   reemplaza sin intervención manual y el corte dura 5 minutos como máximo.
2. **Dado** un servidor reemplazado, **cuando** un comercio vuelve a entrar, **entonces** usa la misma
   dirección que antes.
3. **Dado** un servidor reemplazado y un documento copiado hace 3 meses, **cuando** el comercio lo
   solicita, **entonces** lo descarga completo por la misma dirección.

---

### Historia 4 - Impedir el acceso directo al servidor (Prioridad: P2)

Seguridad necesita que internet solo alcance la entrada del servicio, nunca el servidor.

**Por qué esta prioridad**: el puerto de administración estuvo expuesto 11 días.

**Prueba independiente**: buscar puertos abiertos desde una red externa e intentar administrar el
servidor con y sin autorización.

**Necesidades**: N2

**Escenarios de aceptación**:

1. **Dado** el servicio en operación, **cuando** se intenta llegar al servidor desde internet,
   **entonces** ningún puerto responde, incluido el de administración.
2. **Dado** un administrador autorizado, **cuando** necesita entrar al servidor, **entonces** lo hace
   con su identidad personal y sin abrir puertos a internet.
3. **Dada** una persona sin autorización, **cuando** intenta administrar el servidor, **entonces** el
   acceso se rechaza.

---

### Historia 5 - Revisar y rastrear cada cambio (Prioridad: P2)

Auditoría necesita saber qué cambió, quién lo propuso, quién lo aprobó y cuándo.

**Por qué esta prioridad**: los cambios manuales causaron la exposición y la reconstrucción lenta.

**Prueba independiente**: proponer un cambio menor y seguirlo hasta su aplicación.

**Necesidades**: N6

**Escenarios de aceptación**:

1. **Dado** un cambio propuesto, **cuando** se abre a revisión, **entonces** el revisor ve su efecto
   sobre la infraestructura antes de aprobar.
2. **Dado** un cambio sin aprobación, **cuando** se intenta aplicar, **entonces** no se aplica.
3. **Dado** un cambio aprobado, **cuando** se aplica, **entonces** se ejecuta exactamente lo aprobado.
4. **Dado** un cambio aplicado, **cuando** Auditoría lo consulta, **entonces** encuentra autor,
   aprobador, fecha y contenido.

---

### Historia 6 - Reconstruir el ambiente dentro del presupuesto (Prioridad: P3)

Operaciones levanta el ambiente completo desde el repositorio, y Finanzas conoce su costo.

**Por qué esta prioridad**: se valida cuando las demás historias ya funcionan.

**Prueba independiente**: seguir la documentación desde cero, con cronómetro, y comparar el costo
estimado con el límite.

**Necesidades**: N7, N8

**Escenarios de aceptación**:

1. **Dado** un ambiente inexistente, **cuando** una persona sigue solo la documentación del
   repositorio, **entonces** el servicio responde en menos de 1 hora.
2. **Dado** el ambiente inicial, **cuando** se estima su costo mensual con precios vigentes,
   **entonces** el total no supera USD 150.

### Casos límite

- **El servidor se pierde antes de copiar un PDF**: se pierden como máximo los documentos de los
  últimos 5 minutos, que se regeneran (S3).
- **La copia externa no responde**: el portal entrega los documentos que están en el servidor. Los
  demás no se descargan hasta que la copia se recupera. Los documentos pendientes se copian entonces.
- **Un documento se genera de nuevo con el mismo nombre**: el contenido original se conserva.
- **El volumen se multiplica en marzo**: el servidor retiene solo los documentos de los últimos 7 días,
  cerca de 17 GB al ritmo de S2.
- **Un documento supera los 7 días sin copia confirmada**: permanece en el servidor hasta que la copia
  se confirme.

## Requisitos

### Requisitos funcionales

- **FR-001**: El servicio DEBE ofrecer una única dirección de acceso para los comercios.
- **FR-002**: La dirección NO DEBE cambiar cuando se reemplaza el servidor.
- **FR-003**: El servicio DEBE entregar contenido solo por HTTPS, con TLS 1.2 o superior.
- **FR-004**: El servidor NO DEBE aceptar conexiones directas desde internet en ningún puerto.
- **FR-005**: La administración del servidor DEBE exigir una identidad personal autorizada.
- **FR-006**: Cada documento nuevo DEBE copiarse fuera del servidor en 5 minutos como máximo.
- **FR-007**: Cada documento copiado DEBE conservarse 5 años desde su copia.
- **FR-008**: Un intento de borrar o sobrescribir un documento copiado NO DEBE eliminar el contenido
  original durante el periodo de conservación.
- **FR-009**: Borrar un documento del servidor NO DEBE borrar su copia.
- **FR-010**: La copia de los documentos NO DEBE ser accesible de forma pública.
- **FR-011**: El servicio DEBE detectar la falla del servidor y reemplazarlo sin intervención manual.
- **FR-012**: El reemplazo del servidor DEBE dejar sin servicio 5 minutos como máximo.
- **FR-013**: El reemplazo DEBE conservar el nombre del host y NO DEBE mantener dos servidores activos
  a la vez, por la licencia del software (S4).
- **FR-014**: Un documento que ya no está en el servidor DEBE descargarse desde su copia, por la misma
  dirección.
- **FR-015**: Todo cambio de infraestructura DEBE mostrar su efecto y recibir aprobación antes de
  aplicarse.
- **FR-016**: El cambio aplicado DEBE ser idéntico al aprobado.
- **FR-017**: Cada cambio DEBE dejar registro de autor, aprobador, fecha y contenido.
- **FR-018**: El ambiente completo DEBE reconstruirse solo con el contenido del repositorio y su
  documentación, en menos de 1 hora.
- **FR-019**: El costo mensual estimado del ambiente inicial NO DEBE superar USD 150.
- **FR-020**: El servicio DEBE retirar del servidor los documentos con más de 7 días, solo si su copia
  está confirmada.

### Trazabilidad

El recurso que cumple cada requisito se asigna en el plan.

| Requisito | Necesidad o incidente | Verificación |
|---|---|---|
| FR-001 | N1 | Descargar un PDF desde una red externa |
| FR-002 | N1 | Comparar la dirección antes y después de un reemplazo |
| FR-003 | N1 | Intentar una conexión sin cifrar y otra con TLS 1.1 |
| FR-004 | N2 | Buscar puertos abiertos desde una red externa |
| FR-005 | N2 | Intentar el acceso con y sin autorización |
| FR-006 | N3 | Medir el tiempo entre la creación de un PDF y su copia |
| FR-007 | N3 | Revisar el periodo de conservación aplicado a un documento copiado |
| FR-008 | N4 | Intentar borrar y sobrescribir una copia, y recuperar el original |
| FR-009 | N4 | Borrar un PDF del servidor y comprobar que la copia existe |
| FR-010 | N2 | Solicitar una copia sin identificarse |
| FR-011 | N5 | Eliminar el servidor y no intervenir |
| FR-012 | N5 | Medir desde afuera el tiempo sin servicio durante un reemplazo |
| FR-013 | N5 | Comparar el nombre del host y contar los servidores activos durante un reemplazo |
| FR-014 | N3 | Reemplazar el servidor y descargar un PDF de prueba con fecha de hace 3 meses |
| FR-015 | N6 | Intentar aplicar un cambio sin aprobación |
| FR-016 | N6 | Comparar el efecto aprobado con el aplicado |
| FR-017 | N6 | Consultar el registro de un cambio aplicado |
| FR-018 | N7 | Reconstruir desde cero con cronómetro |
| FR-019 | N8 | Estimar el costo con precios vigentes |
| FR-020 | Incidente de marzo | Revisar que se retira un PDF de más de 7 días con copia y que permanece uno sin copia |

### Entidades clave

- **Documento**: PDF de un comercio. Es un comprobante de pago o un certificado tributario. Tiene
  nombre, tipo, fecha y contenido.
- **Copia conservada**: réplica de un documento fuera del servidor. Tiene fecha de copia y fecha hasta
  la que se conserva.
- **Cambio de infraestructura**: modificación propuesta. Tiene autor, efecto previsto, aprobador, fecha
  y resultado.

## Criterios de éxito

### Resultados medibles

- **SC-001**: El 100 % de los PDF de prueba ya copiados se descarga por la misma dirección antes y
  después de reemplazar el servidor, incluidos los que solo existen en la copia.
- **SC-002**: Ningún puerto del servidor responde desde internet.
- **SC-003**: El 100 % de los PDF con más de 5 minutos de creados sobrevive a la pérdida del servidor.
- **SC-004**: El 100 % de los intentos de borrar o sobrescribir una copia deja recuperable el original.
- **SC-005**: Un reemplazo del servidor interrumpe el servicio 5 minutos como máximo.
- **SC-006**: El 100 % de los cambios aplicados tiene autor, aprobador, fecha y contenido consultables.
- **SC-007**: El ambiente se reconstruye en menos de 1 hora, frente a los 3 días del incidente.
- **SC-008**: El costo mensual estimado es de USD 150 o menos.
- **SC-009**: Ningún documento con más de 7 días y copia confirmada permanece en el servidor, y ninguno
  sin copia confirmada se retira.

## Restricciones

- El software que genera los PDF es de un tercero. Corre en Linux, su licencia está atada al host y no
  tiene soporte en contenedores ni en plataformas sin servidor.
- El servidor es una máquina virtual Linux de 2 vCPU y 4 GB de memoria.
- La aplicación atiende HTTP en el puerto 8080 y expone `/health` para verificar su estado.
- Un servidor web simple reemplaza al software licenciado en esta entrega.
- Se construye un solo ambiente. El diseño muestra cómo agregar un segundo sin duplicar código.
- No hay dominio ni certificado: la solución de TLS se decide en el plan.
- El repositorio no contiene datos reales, credenciales ni nombres de empresas reales, salvo los
  productos usados.

## Supuestos

| ID | Supuesto | Cómo se validaría |
|---|---|---|
| S1 | 4.000 PDF por día de 200 KB: cerca de 0,8 GB por día y 1,5 TB en 5 años, sin contar los picos | Conteo y tamaño en el servidor actual |
| S2 | En marzo el volumen diario se multiplica por 3: cerca de 2,4 GB por día y 0,25 TB más en 5 años | Registros de la temporada anterior |
| S3 | Se tolera perder hasta 5 minutos de PDF nuevos, porque se pueden regenerar | Confirmar con Cumplimiento y con el proveedor |
| S4 | La licencia se ata al nombre del host. Si usa otro identificador, FR-013 se revisa | Confirmar con el proveedor |
| S5 | El software no necesita salida a internet para operar ni validar la licencia | Confirmar con el proveedor |
| S6 | No hay restricción de residencia de datos | Confirmar con Cumplimiento |
| S7 | La mayoría de las descargas son de los últimos 7 días, salvo los certificados en marzo | Registros de descarga actuales |
| S8 | Los comprobantes y los certificados se guardan separados por tipo y por fecha | Revisar la configuración del software |
| S9 | El software del proveedor decide qué comercio ve cada documento. En producción, la lectura desde la copia respeta esa autorización. El servidor de prueba no la implementa y solo maneja archivos de prueba | Confirmar con el proveedor |
| S14 | Unas 500.000 descargas al mes de 200 KB: cerca de 100 GB al mes y unas 125 descargas por comercio. Los comercios están en Suramérica y en marzo las descargas se triplican | Conteo de descargas, bytes entregados y país de origen en los registros del servidor actual, en un mes normal y en marzo |

## Limitaciones

- **Revisión**: el trabajo es individual y no hay un segundo revisor real. Se exige una propuesta de
  cambio, verificaciones aprobadas y aprobación antes de aplicar. En operación aprobaría otra persona,
  como pide N6.
- **Conservación**: un administrador puede retirar la regla de conservación. En producción se
  bloquearía tras validar el periodo con Cumplimiento.
- **Certificado**: sin dominio propio, el navegador muestra una advertencia. En producción se usaría un
  dominio y un certificado reconocido.
- **Zona única**: una caída de la zona deja el servicio sin operar. Los documentos ya copiados se
  conservan.
- **Autorización por comercio**: el servidor de prueba no la implementa. En producción, la lectura
  desde la copia debe respetar la autorización del software del proveedor.

## Fuera de alcance

- Integrar la lectura desde la copia con la autorización por comercio del software del proveedor.
- Migrar los documentos del servidor actual.
