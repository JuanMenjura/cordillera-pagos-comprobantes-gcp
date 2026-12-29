# Plan de implementación: servicio de comprobantes

**Rama**: `001-linea-base` | **Fecha**: 2026-12-28 | **Especificación**: [spec.md](./spec.md)

## Resumen

El servicio queda detrás de un balanceador HTTPS con IP estática. Una sola VM sin IP externa atiende
las solicitudes, y un grupo administrado la reemplaza si falla. La VM copia cada PDF a un bucket con
retención de 5 años, retira de su disco lo que ya tiene más de 7 días y lee del bucket lo que no
tiene en disco. Todo cambio pasa por un pull request, un plan guardado y una aprobación.

Los motivos y las alternativas de cada decisión (D1 a D15) están en [research.md](./research.md).

## Contexto técnico

| Tema | Elección |
|---|---|
| Nube | Google Cloud, `us-central1`, zona `us-central1-a`, ambas como variables |
| Infraestructura como código | Terraform 1.17.3 y proveedor `hashicorp/google` 8.12.0, con lock file versionado |
| Pipeline | GitHub Actions, con acciones fijadas por SHA |
| Verificación estática | `terraform fmt`, `terraform validate`, TFLint 0.66.0 con reglas de Google 0.41.0, Checkov 3.4.20 |
| Servidor | VM `n2d-custom-2-4096` (2 vCPU y 4 GB), como variable; Debian 12 con imagen fijada, disco de 30 GB |
| Aplicación de prueba | Servidor HTTP con la biblioteca estándar de Python 3, sin paquetes adicionales |
| Almacenamiento | Bucket de documentos y bucket de estado, separados |
| Pruebas | Escenarios de [quickstart.md](./quickstart.md) sobre el ambiente `dev` |
| Metas | Copia en 5 minutos, reemplazo en 5 minutos, reconstrucción en 1 hora, USD 150 al mes |
| Escala | 0,8 GB por día; 2,4 GB por día en marzo; cerca de 1,75 TB en 5 años |

La VM no tiene salida a internet, así que no puede instalar paquetes al arrancar. Por eso la
aplicación usa solo lo que trae la imagen.

## Verificación contra la constitución

| Principio | Cómo se cumple | Resultado |
|---|---|---|
| I. Especificación primero | El plan parte de `spec.md`; ningún recurso agrega comportamiento | Cumple |
| II. Trazabilidad | Tabla de requisitos, recursos y verificación en este plan | Cumple |
| III. Sin secretos | Identidad federada en vez de llaves; la llave TLS no pasa por Terraform (D8) | Cumple |
| IV. Privilegio mínimo | Identidades separadas para la VM, el plan y el apply. La VM no puede borrar copias, el apply solo administra el bucket de documentos y el plan no puede leerlos (D11) | Cumple |
| V. Versiones fijadas | Terraform, proveedor, imagen, herramientas y acciones con versión exacta | Cumple |
| VI. Etiquetas de costo | Las cuatro etiquetas se definen en el proveedor; el bootstrap las pone en el bucket de estado y la plantilla en el disco de la VM | Cumple |
| VII. Solo lo necesario | Sin Cloud NAT, sin CDN, sin monitoreo adicional | Cumple |
| VIII. Comentarios mínimos | Los motivos están en `research.md` | Cumple |
| IX. Idioma y estilo | Documentos y etiquetas en español; código en inglés | Cumple |
| X. Historial | Un commit por tema, sin squash | Cumple |

Revisión posterior al diseño: sin cambios. Ningún principio necesita excepción.

### Excepciones a FR-015

FR-015 pide que todo cambio de infraestructura muestre su efecto y se apruebe en el pipeline. Tres cambios
se hacen fuera de él, desde el equipo del autor:

| Excepción | Motivo | Quién aprueba | Registro |
|---|---|---|---|
| Bootstrap (T009), con la creación del estado vacío mediante `terraform init` | El pipeline necesita el estado y las identidades que crea. La identidad de plan solo lee y no puede crear el estado | El autor, antes de ejecutarlo | Script en el pull request, `docs/resultados.md` y registros de auditoría de Google Cloud |
| VM temporal para comprobar Python 3 y borrado de la red `default` (T034) | La comprobación va antes del primer apply, y la VM se borra al terminar. La red `default` la crea Google Cloud, no Terraform, y permite SSH desde internet | El autor, antes de cada acción | `docs/resultados.md` y registros de auditoría de Google Cloud |
| Cuenta de servicio temporal de P2 (T057) | Es parte de una prueba, no del servicio, y se elimina al terminar | El autor, antes de crearla | `docs/resultados.md` y registros de auditoría de Google Cloud |

## Requisitos y recursos

| Requisito | Origen | Recurso | Prueba |
|---|---|---|---|
| FR-001, FR-002 | N1 | IP estática global y regla de reenvío | P1, P4 |
| FR-003 | N1 | Proxy HTTPS, certificado y política TLS 1.2; solo se publica el puerto 443 | P1 |
| FR-004 | N2 | VM sin IP externa; reglas de firewall para el balanceador e IAP | P2 |
| FR-005 | N2 | Identity-Aware Proxy y OS Login | P2 |
| FR-006 | N3 | Temporizador de copia en la VM | P3 |
| FR-007 | N3 | Política de retención del bucket | P3 |
| FR-008 | N4 | Retención, versionado y VM sin permiso de borrado | P3 |
| FR-009 | N4 | Copia sin propagar borrados | P3 |
| FR-010 | N2 | Acceso uniforme y prevención de acceso público | P3 |
| FR-011, FR-012 | N5 | Grupo administrado con autohealing y verificación de `/health` | P4 |
| FR-013 | N5 | Reemplazo RECREATE, sin instancia adicional | P4, P6 |
| FR-014 | N3 | Lectura desde el bucket en el servidor web | P4 |
| FR-015 | N6 | Protección de rama y environment con aprobación | P6 |
| FR-016 | N6 | Plan guardado que se aplica sin recalcular | P6 |
| FR-017 | N6 | Pull request, ejecución del pipeline y registros de auditoría | P6 |
| FR-018 | N7 | Bootstrap documentado, módulo y pipeline | P7 |
| FR-019 | N8 | Todos; estimación en este plan | P8 |
| FR-020 | Incidente de marzo | Temporizador de retiro en la VM | P5 |

## Estructura del proyecto

```text
.tflint.hcl
bootstrap/
├── bootstrap.sh             # API, estado, identidades y certificado
└── README.md
environments/
└── dev/
    ├── .terraform.lock.hcl
    ├── backend.tf
    ├── main.tf              # Llama al módulo
    ├── variables.tf
    ├── outputs.tf
    ├── terraform.tfvars
    └── versions.tf
modules/
└── receipt_service/
    ├── network.tf
    ├── storage.tf
    ├── compute.tf
    ├── load_balancer.tf
    ├── variables.tf
    ├── outputs.tf
    ├── versions.tf
    └── files/               # Servidor web, copia, retiro y arranque
tests/                       # Pruebas locales de files/, con gcloud y bucket simulados
.github/workflows/
├── pull-request.yml
├── deploy.yml
└── destroy.yml
docs/
├── resultados.md            # Evidencia de las pruebas
└── uso-de-ia.md
```

Un segundo ambiente es otra carpeta en `environments/` con sus valores. Llama al mismo módulo, así
que no duplica recursos.

## Orden de construcción

1. Bootstrap: estado, identidades y certificado.
2. Red.
3. Pipeline, con un pull request en borrador. Desde aquí, cada bloque recibe su plan en la nube.
4. Bucket de documentos.
5. VM, aplicación, copia y retiro.
6. Balanceador.
7. Despliegue: el primer apply ocurre al integrar en `main`. Los errores de creación se corrigen con un
   pull request aparte.
8. Pruebas, medición de tiempos y costo. Los resultados y el README van en un pull request posterior.
9. Destrucción, solo a pedido del autor.

## Costo estimado

Precios de lista en `us-central1` con 730 horas. La VM, el disco, la regla de reenvío, el tráfico que procesa el
balanceador y el almacenamiento del primer mes se confirmaron en la calculadora de Google Cloud el 2026-12-29: USD 76,69
([P8](../../docs/resultados.md#p8-costo)). Ese valor **no incluye** las operaciones del bucket ni la salida a internet, que
estima este plan.

| Componente | USD al mes | Base |
|---|---|---|
| Regla de reenvío | 18,25 | USD 0,025 por hora |
| Tráfico que procesa el balanceador | 1,60 | 100 GB en cada sentido, a USD 0,008 por GB |
| VM `n2d-custom-2-4096` | 53,46 | USD 0,0288771 por vCPU-hora y 0,0038703 por GiB-hora, sin descuento por uso continuo |
| Disco de 30 GB | 3,00 | Confirmado en la calculadora |
| Almacenamiento, primer mes | 0,38 | 24 GB, a 0,8 GB por día (S1) |
| Operaciones del bucket | 3,00 | Listados de la copia cada minuto (D5) |
| Salida a internet | 17,70 | 100 GB de descargas (S14), que son 93,1 GiB, a [USD 0,19 por GiB](https://cloud.google.com/vpc/network-pricing) hacia Suramérica |
| **Total** | **97,39, unos 97** | Límite: 150 |

Con 5 años de documentos (1,75 TB), el almacenamiento sube a unos USD 35 al mes y el total llega a
unos USD 132, por debajo del límite. El ambiente de prueba, casi sin descargas, cuesta cerca de USD 2,50 por día.

**En marzo**, con descargas al triple, se suman unos USD 37: 35,40 de salida a internet y 1,60 del balanceador. El mes cuesta
unos USD 134 al inicio y unos USD 169 con 5 años de documentos, por encima del límite. El archivado reduce ese valor: ver
el [plan de la 002](../002-archivado-y-auditoria/plan.md#costo-estimado).

## Riesgos y puntos por verificar

| Punto | Cuándo se verifica | Si falla |
|---|---|---|
| El autohealing conserva el nombre de la VM. La documentación lo confirma para RECREATE, no de forma expresa para autohealing | P4 | Fijar el nombre con una configuración por instancia |
| El reemplazo tarda menos de 5 minutos | P4 | Ajustar la verificación de estado y el arranque |
| La imagen de Debian 12 incluye Python 3 | Comprobado en T034: `debian-12-bookworm-v20261222` trae Python 3.11.2 y Google Cloud SDK 596.0.1 | Usar otra imagen pública de Google Cloud que lo incluya. Una imagen propia agregaría un paso de construcción a N7 |
| El proyecto tiene cuota N2D en `us-central1` | Bootstrap | Usar `e2-custom-2-4096` |
| La identidad de plan puede leer todos los recursos con roles de solo lectura | Primer pull request | Agregar el permiso de lectura faltante |

## Fuera de alcance

Estimación automática de costos, detección de drift, pruebas con Terratest y política como código.
