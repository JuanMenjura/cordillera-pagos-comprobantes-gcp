#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 1 || ! "$1" =~ ^[0-9]+$ ]]; then
  echo "Uso: [REGION=us-central1] [ENVIRONMENT=dev] [COST_CENTER=pagos] $0 <id-numerico-del-repositorio>" >&2
  exit 1
fi

REPOSITORY_ID="$1"
REGION="${REGION:-us-central1}"
ENVIRONMENT="${ENVIRONMENT:-dev}"
COST_CENTER="${COST_CENTER:-pagos}"

ACCOUNT="$(gcloud config get-value account 2>/dev/null)"
PROJECT_ID="$(gcloud config get-value project 2>/dev/null)"
if [[ -z "$ACCOUNT" || -z "$PROJECT_ID" ]]; then
  echo "Falta la cuenta o el proyecto activo en gcloud." >&2
  exit 1
fi

STATE_BUCKET="${PROJECT_ID}-tfstate"
DOCUMENTS_BUCKET="${PROJECT_ID}-${ENVIRONMENT}-receipts"
CERTIFICATE="${ENVIRONMENT}-receipts"
POOL="github"
PROVIDER="github"
PLAN_SA="${ENVIRONMENT}-plan@${PROJECT_ID}.iam.gserviceaccount.com"
APPLY_SA="${ENVIRONMENT}-apply@${PROJECT_ID}.iam.gserviceaccount.com"
VM_SA="${ENVIRONMENT}-receipts-vm@${PROJECT_ID}.iam.gserviceaccount.com"

cat <<EOF
Cuenta activa:         $ACCOUNT
Proyecto activo:       $PROJECT_ID
Región:                $REGION
Ambiente:              $ENVIRONMENT
Repositorio (id):      $REPOSITORY_ID
Bucket de estado:      $STATE_BUCKET
Bucket de documentos:  $DOCUMENTS_BUCKET (lo crea Terraform)
EOF
read -r -p "Escriba el id del proyecto para continuar: " answer
if [[ "$answer" != "$PROJECT_ID" ]]; then
  echo "Cancelado. No se hizo ningún cambio." >&2
  exit 1
fi

export CLOUDSDK_CORE_ACCOUNT="$ACCOUNT"
export CLOUDSDK_CORE_PROJECT="$PROJECT_ID"
export CLOUDSDK_CORE_DISABLE_PROMPTS=1

exists() {
  "$@" >/dev/null 2>&1
}

# Una API recién habilitada o una identidad recién creada puede tardar en responder.
retry() {
  local attempt
  for attempt in 1 2 3 4 5; do
    "$@" && return 0
    echo "Intento $attempt de 5 sin éxito." >&2
    sleep 10
  done
  return 1
}

grant_project() {
  retry gcloud projects add-iam-policy-binding "$PROJECT_ID" \
    --member="$1" --role="$2" --condition="${3:-None}" --format=none
}

grant_state_bucket() {
  retry gcloud storage buckets add-iam-policy-binding "gs://$STATE_BUCKET" \
    --member="$1" --role="$2" --format=none
}

grant_service_account() {
  retry gcloud iam service-accounts add-iam-policy-binding "$1" \
    --member="$2" --role="$3" --condition=None --format=none
}

ensure_service_account() {
  exists gcloud iam service-accounts describe "$1" ||
    gcloud iam service-accounts create "${1%%@*}"
}

ensure_role() {
  local action=create
  if exists gcloud iam roles describe "$1" --project="$PROJECT_ID"; then
    action=update
  fi
  gcloud iam roles "$action" "$1" --project="$PROJECT_ID" \
    --title="$1" --permissions="$2" --stage=GA --format=none
}

echo "== API"
gcloud services enable \
  cloudresourcemanager.googleapis.com \
  compute.googleapis.com \
  iam.googleapis.com \
  iamcredentials.googleapis.com \
  iap.googleapis.com \
  logging.googleapis.com \
  oslogin.googleapis.com \
  storage.googleapis.com \
  sts.googleapis.com

echo "== Cuota N2D"
quota="$(retry gcloud compute regions describe "$REGION" --flatten='quotas[]' \
  --format='csv[no-heading](quotas.metric,quotas.limit,quotas.usage)')"
free_cpus="$(awk -F, '$1 == "N2D_CPUS" { free = $2 - $3 } END { print int(free) }' <<<"$quota")"
if ((free_cpus < 2)); then
  echo "AVISO: quedan $free_cpus vCPU N2D en $REGION y se necesitan 2. Use machine_type = \"e2-custom-2-4096\"." >&2
else
  echo "Quedan $free_cpus vCPU N2D en $REGION."
fi

echo "== Bucket de estado"
exists gcloud storage buckets describe "gs://$STATE_BUCKET" ||
  gcloud storage buckets create "gs://$STATE_BUCKET" --location="$REGION" \
    --uniform-bucket-level-access --public-access-prevention
gcloud storage buckets update "gs://$STATE_BUCKET" \
  --uniform-bucket-level-access --public-access-prevention --versioning \
  --update-labels="aplicacion=comprobantes,ambiente=$ENVIRONMENT,centro_costo=$COST_CENTER,administrado_por=bootstrap"

echo "== Federación de identidad"
exists gcloud iam workload-identity-pools describe "$POOL" --location=global ||
  gcloud iam workload-identity-pools create "$POOL" --location=global
provider_action=create-oidc
if exists gcloud iam workload-identity-pools providers describe "$PROVIDER" \
  --location=global --workload-identity-pool="$POOL"; then
  provider_action=update-oidc
fi
retry gcloud iam workload-identity-pools providers "$provider_action" "$PROVIDER" \
  --location=global --workload-identity-pool="$POOL" \
  --issuer-uri="https://token.actions.githubusercontent.com" \
  --attribute-mapping="google.subject=assertion.sub,attribute.repository_id=assertion.repository_id,attribute.environment=has(assertion.environment) ? assertion.environment : 'none'" \
  --attribute-condition="assertion.repository_id == '$REPOSITORY_ID'"

PROJECT_NUMBER="$(gcloud projects describe "$PROJECT_ID" --format='value(projectNumber)')"
POOL_NAME="projects/$PROJECT_NUMBER/locations/global/workloadIdentityPools/$POOL"

echo "== Identidad de plan"
ensure_service_account "$PLAN_SA"
ensure_role receiptBucketConfigViewer storage.buckets.get,storage.buckets.getIamPolicy
grant_project "serviceAccount:$PLAN_SA" roles/compute.viewer
grant_project "serviceAccount:$PLAN_SA" "projects/$PROJECT_ID/roles/receiptBucketConfigViewer"
ensure_role projectIamPolicyViewer resourcemanager.projects.getIamPolicy
grant_project "serviceAccount:$PLAN_SA" "projects/$PROJECT_ID/roles/projectIamPolicyViewer"
grant_state_bucket "serviceAccount:$PLAN_SA" roles/storage.objectViewer
grant_service_account "$PLAN_SA" \
  "principalSet://iam.googleapis.com/$POOL_NAME/attribute.repository_id/$REPOSITORY_ID" \
  roles/iam.workloadIdentityUser

echo "== Identidad de apply"
ensure_service_account "$APPLY_SA"
ensure_role receiptBucketCreator storage.buckets.create
grant_project "serviceAccount:$APPLY_SA" roles/compute.networkAdmin
grant_project "serviceAccount:$APPLY_SA" roles/compute.securityAdmin
grant_project "serviceAccount:$APPLY_SA" roles/compute.instanceAdmin.v1
grant_project "serviceAccount:$APPLY_SA" "projects/$PROJECT_ID/roles/receiptBucketCreator"
bucket_resource="projects/_/buckets/$DOCUMENTS_BUCKET"
grant_project "serviceAccount:$APPLY_SA" roles/storage.admin \
  "title=${ENVIRONMENT}-documents-bucket,expression=resource.name == \"$bucket_resource\" || resource.name.startsWith(\"$bucket_resource/objects/\")"
ensure_role projectAuditConfigEditor \
  resourcemanager.projects.getIamPolicy,resourcemanager.projects.setIamPolicy
# setIamPolicy también asigna roles. La condición rechaza toda solicitud que cambie alguno.
# ^:^ cambia el separador de gcloud, porque la expresión contiene una coma.
grant_project "serviceAccount:$APPLY_SA" "projects/$PROJECT_ID/roles/projectAuditConfigEditor" \
  "^:^title=${ENVIRONMENT}-audit-config-only:expression=api.getAttribute('iam.googleapis.com/modifiedGrantsByRole', []).hasOnly([])"
grant_state_bucket "serviceAccount:$APPLY_SA" roles/storage.objectUser
grant_service_account "$APPLY_SA" \
  "principalSet://iam.googleapis.com/$POOL_NAME/attribute.environment/$ENVIRONMENT" \
  roles/iam.workloadIdentityUser

echo "== Identidad de la VM y acceso del administrador"
ensure_service_account "$VM_SA"
grant_service_account "$VM_SA" "serviceAccount:$APPLY_SA" roles/iam.serviceAccountUser
grant_service_account "$VM_SA" "user:$ACCOUNT" roles/iam.serviceAccountUser
grant_project "user:$ACCOUNT" roles/iap.tunnelResourceAccessor \
  "title=ssh-only,expression=destination.port == 22"
grant_project "user:$ACCOUNT" roles/compute.osAdminLogin

echo "== Certificado"
if ! exists gcloud compute ssl-certificates describe "$CERTIFICATE" --global; then
  key_dir="$(mktemp -d)"
  trap 'rm -rf "$key_dir"' EXIT
  openssl req -x509 -newkey rsa:2048 -nodes -days 365 \
    -subj "/CN=receipts.internal" -addext "subjectAltName=DNS:receipts.internal" \
    -keyout "$key_dir/tls.key" -out "$key_dir/tls.crt"
  gcloud compute ssl-certificates create "$CERTIFICATE" --global \
    --certificate="$key_dir/tls.crt" --private-key="$key_dir/tls.key"
fi

cat <<EOF

Bootstrap completo.

environments/$ENVIRONMENT/backend.tf
  bucket = "$STATE_BUCKET"

environments/$ENVIRONMENT/terraform.tfvars
  project_id               = "$PROJECT_ID"
  documents_bucket_name    = "$DOCUMENTS_BUCKET"
  vm_service_account_email = "$VM_SA"
  certificate_name         = "$CERTIFICATE"

Variables del repositorio en GitHub
  WORKLOAD_IDENTITY_PROVIDER = $POOL_NAME/providers/$PROVIDER
  PLAN_SERVICE_ACCOUNT       = $PLAN_SA
  APPLY_SERVICE_ACCOUNT      = $APPLY_SA
EOF
