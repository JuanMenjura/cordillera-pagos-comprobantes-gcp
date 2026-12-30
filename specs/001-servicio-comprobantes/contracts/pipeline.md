# Contrato del pipeline

| Workflow | Se activa con | Identidad | Resultado |
|---|---|---|---|
| `pull-request.yml` | Pull request hacia `main` | Plan, lectura | Formato, validación, pruebas locales, TFLint, Checkov y plan como comentario |
| `deploy.yml` | Integración en `main` | Plan y luego apply | Plan guardado, aprobación y apply de ese archivo |
| `destroy.yml` | Ejecución manual desde `main` | Plan y luego apply | Plan de destrucción guardado, aprobación y destrucción |

## Reglas

- Una verificación fallida impide integrar el pull request.
- Checkov bloquea cualquier hallazgo sin excepción justificada.
- El job de apply usa el environment `dev`, que exige aprobación y solo admite `main`.
- Si el estado cambió después del plan, Terraform rechaza el archivo guardado y se genera otro plan.
- Si el plan de `deploy.yml` no tiene cambios, se omiten la aprobación y el apply.
- Hay una ejecución por ambiente a la vez, y ninguna se cancela a mitad de un apply.
- Los pull requests desde un fork no reciben identidad de Google Cloud, así que no generan plan.
- `destroy.yml` falla si `documents_deletable` es `false`. Destruir exige antes un pull request que lo
  cambie.
