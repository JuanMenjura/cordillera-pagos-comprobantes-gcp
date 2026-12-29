# Uso de IA

- **Corrección asistida**: el autor decide y la herramienta aplica el cambio.
- **Corrección a mano**: el autor escribe el cambio.

| Paso | Herramienta | Decisión del autor | Corrección asistida | Corrección a mano |
|---|---|---|---|---|
| Constitución | Claude Code con Spec Kit (`/speckit-constitution`) | Definir los 10 principios. Exceptuar del principio I los cambios que no alteran requisitos | Principio IX: etiquetas de costo en español. Motivo de la excepción, versión 1.1.0 y retiro del informe temporal. Principios II y VII: admitir incidentes del caso como origen de un requisito | Excepción del principio I |
| Especificación | Claude Code con Spec Kit (`/speckit-specify`) | Retirar del servidor los documentos con más de 7 días y copia confirmada, y leer los demás desde la copia. Aceptar FR-010, S9, el volumen de marzo en S2 y dejar fuera la migración | FR-014, FR-020, historia 3, casos límite, trazabilidad, criterios de éxito, S7, S9, limitaciones y alcance | - |
