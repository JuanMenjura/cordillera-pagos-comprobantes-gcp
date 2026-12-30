# Especificación: archivado de comprobantes y registro de accesos

**Rama**: `002-archivado-y-auditoria`

**Creada**: 2026-12-29

**Estado**: Implementada

**Solicitud** (Cumplimiento): "los comprobantes con más de 90 días pasan a una clase de almacenamiento más
económica y todo acceso al almacenamiento queda registrado".

## Contexto

La [línea base](../001-servicio-comprobantes/spec.md) está desplegada. Conserva cada documento 5 años en
una copia fuera del servidor. Hoy todas las copias tienen el mismo costo de almacenamiento, sin importar su
antigüedad, y no queda registro de quién las lee o las escribe.

Esta especificación solo describe lo que cambia. Los requisitos de la línea base siguen vigentes, y la
numeración continúa la suya para que ningún identificador se repita.

### Necesidades

| ID | Necesidad | Área |
|---|---|---|
| N9 | Los comprobantes con más de 90 días se conservan a menor costo | Cumplimiento |
| N10 | Todo acceso al almacenamiento de documentos queda registrado | Cumplimiento |

También aplican N1, N3, N4, N6 y N8 de la línea base.

### Alcance

| Tema | Comprobantes | Certificados tributarios |
|---|---|---|
| Cambio a la clase económica | Sí, con más de 90 días | No: la solicitud no los nombra y se consultan en marzo |
| Registro de accesos | Sí | Sí: la solicitud pide registrar todo acceso al almacenamiento |

## Escenarios de usuario y pruebas

### Historia 1 - Registrar todo acceso al almacenamiento (Prioridad: P1)

Cumplimiento consulta quién leyó, escribió o intentó acceder a los documentos conservados, y cuándo.

**Por qué esta prioridad**: un acceso que no se registra no se puede reconstruir después. El ahorro, en
cambio, se puede empezar más tarde.

**Prueba independiente**: leer, escribir e intentar un acceso sin permiso, y buscar los tres eventos en el
registro.

**Necesidades**: N10

**Escenarios de aceptación**:

1. **Dado** un documento conservado, **cuando** una identidad autorizada lo lee, **entonces** el registro
   muestra la lectura, el documento, la identidad y la hora.
2. **Dado** un documento nuevo, **cuando** el servidor lo copia, **entonces** el registro muestra la
   escritura, el documento, la identidad del servidor y la hora.
3. **Dada** una identidad sin permiso, **cuando** intenta leer, sobrescribir o borrar un documento,
   **entonces** el acceso se rechaza y el registro muestra el intento, la identidad y la hora.
4. **Dado** un certificado tributario, **cuando** se lee o se escribe, **entonces** queda registrado igual
   que un comprobante.

---

### Historia 2 - Archivar los comprobantes antiguos (Prioridad: P2)

Los comprobantes con más de 90 días pasan solos a una clase de almacenamiento más económica.

**Por qué esta prioridad**: reduce el costo, pero no protege información que hoy esté en riesgo.

**Prueba independiente**: revisar la regla aplicada y a qué documentos alcanza.

**Necesidades**: N9, N8

**Escenarios de aceptación**:

1. **Dado** un comprobante copiado hace más de 90 días, **cuando** se aplica la regla, **entonces** pasa a
   la clase económica sin intervención manual.
2. **Dado** un comprobante copiado hace 90 días o menos, **cuando** se aplica la regla, **entonces** no
   cambia de clase.
3. **Dado** un certificado tributario de cualquier antigüedad, **cuando** se aplica la regla, **entonces**
   no cambia de clase.

---

### Historia 3 - Mantener el servicio sin cambios para los comercios (Prioridad: P1)

Un comercio descarga un comprobante archivado igual que cualquier otro.

**Por qué esta prioridad**: el ahorro no puede costar disponibilidad ni conservación.

**Prueba independiente**: descargar un comprobante en la clase económica e intentar borrarlo.

**Necesidades**: N1, N3, N4, N6

**Escenarios de aceptación**:

1. **Dado** un comprobante en la clase económica, **cuando** un comercio lo solicita por la dirección de
   siempre, **entonces** lo descarga completo, idéntico al original y sin pasos adicionales.
2. **Dado** un comprobante que cambió de clase, **cuando** se consulta su fecha de conservación,
   **entonces** es la misma que antes del cambio.
3. **Dado** un comprobante en la clase económica, **cuando** alguien intenta borrarlo o sobrescribirlo
   antes de 5 años, **entonces** el contenido original se conserva y se puede recuperar.
4. **Dado** el cambio propuesto, **cuando** se revisa su efecto sobre la infraestructura, **entonces** solo
   aparecen diferencias que esta solicitud explica.

### Casos límite

- **Un comprobante se genera de nuevo con una fecha anterior**: los 90 días cuentan desde su copia, no
  desde la fecha del documento (S10).
- **Una copia sobrescrita por un administrador**: la versión original de un comprobante sigue la misma regla
  de 90 días y mantiene su conservación.
- **Un documento reciente se descarga desde el disco del servidor**: no hay acceso al almacenamiento y no
  aparece en este registro.
- **Un intento de acceso sin identificarse**: se rechaza. Si queda registrado, aparece sin identidad, porque
  no la hay.
- **Accesos anteriores a la activación**: no se pueden recuperar. El registro empieza al aplicar el cambio.

## Requisitos

### Requisitos funcionales

**Archivado**

- **FR-021**: Los comprobantes DEBEN pasar a una clase de almacenamiento más económica cuando su copia tiene
  más de 90 días, sin intervención manual.
- **FR-022**: Los certificados tributarios NO DEBEN cambiar de clase de almacenamiento.
- **FR-023**: Un comprobante en la clase económica DEBE descargarse por la misma dirección, con el mismo
  contenido y sin pasos adicionales.
- **FR-024**: El cambio de clase NO DEBE modificar la fecha de conservación de un documento ni permitir que
  se borre antes de 5 años.

**Registro de accesos**

- **FR-025**: Toda lectura y toda escritura en el almacenamiento de documentos DEBE quedar registrada, para
  comprobantes y certificados.
- **FR-026**: Todo intento rechazado de una identidad sin permiso DEBE quedar registrado.
- **FR-027**: Cada registro DEBE indicar la identidad, la hora, la operación, el documento y si el acceso se
  permitió o se rechazó.

**Cambio sobre la línea base**

- **FR-028**: El efecto previsto sobre la infraestructura DEBE mostrar solo diferencias que explique esta
  solicitud. NO DEBE reemplazar el servidor, cambiar la dirección ni eliminar recursos.
- **FR-029**: El costo mensual estimado del ambiente, con archivado y registro, NO DEBE superar USD 150.

### Trazabilidad

El recurso que cumple cada requisito se asigna en el plan.

| Requisito | Necesidad | Verificación |
|---|---|---|
| FR-021 | N9 | Revisar la regla aplicada: clase, plazo y documentos que alcanza |
| FR-022 | N9 | Revisar que la regla no alcanza a los certificados |
| FR-023 | N1, N3 | Descargar un comprobante de prueba en la clase económica y comparar su contenido |
| FR-024 | N3, N4 | Comparar la fecha de conservación antes y después de un cambio de clase, e intentar borrar |
| FR-025 | N10 | Leer y escribir un comprobante y un certificado, y buscar los eventos |
| FR-026 | N10 | Intentar un acceso con una identidad sin permiso y buscar el rechazo |
| FR-027 | N10 | Revisar los cinco datos en cada evento de las pruebas anteriores |
| FR-028 | N6 | Revisar cada diferencia del efecto previsto contra un requisito de esta especificación |
| FR-029 | N8 | Estimar el costo con precios vigentes, incluido el registro |

### Entidades clave

- **Copia conservada**: la de la línea base. Se agrega su clase de almacenamiento, estándar o económica.
- **Registro de acceso**: evento sobre el almacenamiento de documentos. Tiene identidad, hora, operación,
  documento y resultado.

## Criterios de éxito

### Resultados medibles

- **SC-010**: El 100 % de los accesos de prueba, permitidos y rechazados, aparece en el registro con los cinco
  datos de FR-027.
- **SC-011**: La regla de archivado alcanza al 100 % de los comprobantes con más de 90 días y a ningún
  certificado.
- **SC-012**: El 100 % de los comprobantes de prueba en la clase económica se descarga idéntico al original
  por la misma dirección.
- **SC-013**: Ningún documento cambia su fecha de conservación.
- **SC-014**: El 100 % de las diferencias del efecto previsto corresponde a un requisito de esta
  especificación.
- **SC-015**: El costo mensual estimado sigue en USD 150 o menos.

## Supuestos

| ID | Supuesto | Cómo se validaría |
|---|---|---|
| S10 | Los 90 días cuentan desde la copia del comprobante, que ocurre a los pocos minutos de crearlo | Confirmar con Cumplimiento |
| S11 | "Almacenamiento" es donde se conservan los documentos. No incluye el disco del servidor ni los archivos internos de administración | Confirmar con Cumplimiento |
| S12 | Se usa la conservación predeterminada del registro. El plan indica cuántos días son | Cumplimiento debe confirmar si necesita más |
| S13 | Los comprobantes con más de 90 días se descargan poco. Si no, el costo de leerlos puede superar el ahorro | Registro de accesos de esta entrega |

## Limitaciones

- **Identidad del comercio**: cuando un comercio descarga una copia, el registro muestra la identidad del
  servidor, que es quien la lee. No muestra qué comercio la pidió. Saberlo exige la autorización por comercio,
  que la línea base deja en el software del proveedor.
- **Rechazos de personas**: en una lectura rechazada de una persona, el registro puede no mostrar su identidad. FR-027 no
  se garantiza en ese caso.
- **Rechazo al sobrescribir, sin registro**: en la prueba P12 del 2026-12-29, una cuenta sin permiso intentó sobrescribir
  un comprobante. El intento se rechazó y el documento no cambió, pero no quedó registrado. Los intentos de leer y de
  borrar de la misma cuenta sí quedaron. **FR-026 no se cumple en ese caso**, y tampoco SC-010. La documentación oficial
  del proveedor no lo explica. Una alternativa es activar también los registros de uso del almacenamiento, que no
  indican la identidad y cuya entrega no está garantizada. No se implementó. Cumplimiento debe decidir si acepta la
  limitación. El detalle está en los [resultados](../../docs/resultados.md#intento-de-sobrescribir-sin-registro).
- **Descargas recientes**: los documentos de los últimos 7 días se entregan desde el disco del servidor, y esas
  descargas no pasan por el almacenamiento.
- **Cambio automático a los 90 días**: no se puede observar durante la entrega, porque ninguna copia tiene esa
  antigüedad. Se comprueban la regla aplicada, el comportamiento de un comprobante de prueba que ya está en la
  clase económica y, en un almacenamiento temporal, un cambio automático sin esperar ese plazo.

## Fuera de alcance

- Cambiar de clase los certificados tributarios.
- Reducir o ampliar la conservación de 5 años.
- Alertas, reportes o tableros sobre los accesos.
- Registrar qué comercio descarga cada documento.
