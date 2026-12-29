<!--
Sync Impact Report
- Version change: plantilla sin versión -> 1.0.0
- Principios añadidos: I a X
- Secciones añadidas: Core Principles, Governance
- Secciones removidas: las dos secciones libres de la plantilla (sin contenido propio que añadir)
- TODOs pendientes: ninguno
-->

# Constitución de Cordillera Pagos: servicio de comprobantes

## Core Principles

### I. La especificación precede al código

Todo cambio DEBE empezar en `spec.md`. No se escribe código para un comportamiento que la
especificación no describa.

Se exceptúan los cambios que no alteran ningún requisito, como subir la versión de un proveedor.
Aun así, esos cambios exigen un pull request con el plan revisado.

Motivo: la intención se revisa antes que la implementación.

### II. Trazabilidad de cada requisito

Cada requisito DEBE trazarse a una necesidad, a un recurso y a una verificación.

Motivo: permite demostrar por qué existe cada recurso y cómo se comprueba que cumple.

### III. Sin secretos

El repositorio, el estado de Terraform y los archivos de plan NO DEBEN contener secretos.

Motivo: los tres se comparten o se conservan, y un secreto escrito en ellos queda expuesto.

### IV. Privilegio mínimo

Las identidades, la red y el pipeline DEBEN tener únicamente los permisos y accesos que su
función exige.

Motivo: limita el alcance de un error o de una credencial comprometida.

### V. Versiones fijadas

Terraform, los proveedores, los módulos y las acciones DEBEN usar versiones fijadas.

Motivo: el mismo código produce el mismo resultado al reconstruir el ambiente.

### VI. Etiquetas de costo

Todo recurso que admita etiquetas DEBE llevar `aplicacion`, `ambiente`, `centro_costo` y
`administrado_por`.

Motivo: el gasto se puede atribuir y filtrar.

### VII. Solo lo necesario

Lo que no pide una necesidad NO se construye.

Motivo: cada recurso adicional suma costo, superficie de ataque y mantenimiento.

### VIII. Comentarios mínimos

Solo se comenta lo que el código no puede explicar. El motivo de una decisión DEBE quedar en la
especificación, el plan o el commit.

Motivo: un comentario que repite el código se desactualiza.

### IX. Idioma y estilo

Los documentos y las etiquetas de costo DEBEN escribirse en español. Los nombres de recursos,
variables y archivos de código DEBEN estar en inglés. No se usan emojis.

Motivo: los documentos y los reportes de costo los lee el negocio; el código sigue la convención
de la herramienta.

### X. Historial de cambios

Los commits DEBEN ser pequeños, en español y con formato Conventional Commits. El historial NO se
reescribe y no se usa squash al integrar.

Motivo: el historial es parte del rastro de cambios.

## Governance

Esta constitución prevalece sobre cualquier otra práctica del proyecto.

- **Enmiendas**: se proponen en un pull request que explique el motivo y actualice la versión.
- **Versionado**: MAJOR si se elimina o redefine un principio; MINOR si se añade un principio o una
  sección, o se amplía de forma sustancial; PATCH para aclaraciones de redacción.
- **Cumplimiento**: cada plan y cada pull request DEBEN verificarse contra estos principios. Toda
  excepción se justifica por escrito en el plan.

**Version**: 1.0.1 | **Ratified**: 2026-12-28 | **Last Amended**: 2026-12-28
