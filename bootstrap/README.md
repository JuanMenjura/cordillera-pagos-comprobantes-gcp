# Bootstrap

Crea lo que el pipeline necesita antes de su primera ejecución: el estado remoto, las identidades y el
certificado. Se ejecuta una vez por proyecto, desde el equipo del administrador. Repetirlo no duplica
recursos. Es una excepción a FR-015, declarada en el
[plan](../specs/001-servicio-comprobantes/plan.md#excepciones-a-fr-015).

## Requisitos

- Proyecto de Google Cloud con facturación activa, usado solo por este ambiente.
- Rol de propietario en el proyecto.
- Terraform 1.17.3.
- `gcloud`, `openssl` y `gh`, con sesión iniciada en `gcloud` y en `gh`.
- Repositorio público en GitHub, con la rama `main`.

## Ejecución

```bash
gcloud config set project <proyecto>
REPO=<dueño>/<repositorio>
REPOSITORY_ID=$(gh api "repos/$REPO" --jq .id)
time ./bootstrap/bootstrap.sh "$REPOSITORY_ID"
```

El script muestra la cuenta y el proyecto activos, y no cambia nada hasta que se escribe el id del
proyecto. La cuenta activa queda como administradora de la VM.

| Variable opcional | Valor por defecto |
|---|---|
| `REGION` | `us-central1` |
| `ENVIRONMENT` | `dev` |
| `COST_CENTER` | `pagos` |

Al terminar, imprime los valores para `backend.tf`, `terraform.tfvars` y GitHub. Si avisa que no hay cuota
N2D, se usa `machine_type = "e2-custom-2-4096"`.

El certificado vence a los 365 días. Para renovarlo se carga otro con un nombre nuevo y se cambia
`certificate_name` por pull request.

### Permisos para el registro de accesos

El registro de accesos se activa en la política de IAM del proyecto. El script crea dos roles
personalizados para eso:

| Rol | Identidad | Permite |
|---|---|---|
| `projectIamPolicyViewer` | Plan | Leer la política |
| `projectAuditConfigEditor` | Apply | Leer y cambiar la política, con una condición que rechaza cualquier cambio de roles |

En un ambiente que ya existe, el script se repite antes del apply que activa el registro. El motivo está en
[D18](../specs/002-archivado-y-auditoria/research.md#d18-quién-activa-el-registro).

## Estado inicial

Se ejecuta una vez, después del script y antes del primer pull request, con el bucket de estado ya escrito
en `environments/dev/backend.tf`:

```bash
gcloud auth application-default login
terraform -chdir=environments/dev init -lockfile=readonly
```

Si el estado no existe, `terraform init` crea uno vacío en el bucket. La identidad de plan solo lee, así que
el primer plan del pipeline fallaría. Lo crea el administrador para no darle permiso de escritura a esa
identidad. Repetir el comando no cambia el estado.

## Borrado de la red `default`

Google Cloud crea esta red en los proyectos nuevos, con reglas que permiten SSH y RDP desde cualquier
dirección. El servicio usa su propia red, así que se borra después de ejecutar el script.

- **Primer montaje**: se hace al terminar T034, porque la VM temporal de esa tarea usa esta red.
- **Reconstrucción**: se hace apenas termina el script. La imagen ya está comprobada y no hay VM temporal.

Primero se confirma que ninguna VM usa la red y cuáles son sus reglas:

```bash
gcloud compute instances list
gcloud compute firewall-rules list --filter='network~/default$' \
  --format='table(name,sourceRanges.list(),allowed[].map().firewall_rule().list())'
```

Después se borran las reglas y la red, en ese orden:

```bash
gcloud compute firewall-rules delete \
  default-allow-icmp default-allow-internal default-allow-rdp default-allow-ssh
gcloud compute networks delete default
```

Ambos comandos piden confirmación. Si la red tiene otras reglas o recursos, Google Cloud rechaza su
borrado. Si la lista de reglas sale vacía y la red no existe, no hay nada que borrar.

## Configuración de GitHub

### Protección de `main`

Exige un pull request con las dos verificaciones de `pull-request.yml` en verde, también a los
administradores. No exige la aprobación de otra persona, porque GitHub no permite aprobar un pull request
propio y el proyecto tiene un solo autor. La aprobación ocurre en el environment.

```bash
gh api -X PUT "repos/$REPO/branches/main/protection" --input - <<'JSON'
{
  "required_status_checks": { "strict": true, "contexts": ["static-checks", "plan"] },
  "enforce_admins": true,
  "required_pull_request_reviews": { "required_approving_review_count": 0 },
  "restrictions": null
}
JSON

gh api -X PATCH "repos/$REPO" -F allow_squash_merge=false -F allow_rebase_merge=false
```

### Environment `dev`

Exige aprobación y solo admite `main`.

```bash
REVIEWER_ID=$(gh api user --jq .id)
gh api -X PUT "repos/$REPO/environments/dev" --input - <<JSON
{
  "reviewers": [{ "type": "User", "id": $REVIEWER_ID }],
  "deployment_branch_policy": { "protected_branches": false, "custom_branch_policies": true }
}
JSON
gh api -X POST "repos/$REPO/environments/dev/deployment-branch-policies" -f name=main
```

En **Settings > Environments > dev**, desactivar **Allow administrators to bypass configured protection
rules**.

### Variables del repositorio

Con los valores que imprime el script. Ninguna es un secreto.

```bash
gh variable set WORKLOAD_IDENTITY_PROVIDER --repo "$REPO" --body "<valor>"
gh variable set PLAN_SERVICE_ACCOUNT --repo "$REPO" --body "<valor>"
gh variable set APPLY_SERVICE_ACCOUNT --repo "$REPO" --body "<valor>"
```

## Retiro

Solo después de `destroy.yml`: sin el bucket de estado, Terraform deja de reconocer lo que creó.

Como el proyecto es exclusivo del ambiente, se retira completo:

```bash
gcloud projects delete <proyecto>
```

El proyecto se puede recuperar durante 30 días. Reconstruir el ambiente después exige un proyecto nuevo,
porque el identificador no se puede reutilizar.
