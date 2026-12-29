#!/usr/bin/env bash
set -euo pipefail

filters=(-name '*.pdf' ! -newermt '1 minute ago')
case "${1:-}" in
  # La fecha de cambio incluye los archivos movidos con su fecha original.
  recent) filters+=(-newerct '1 hour ago') ;;
  all) ;;
  *)
    echo "Uso: $0 recent|all" >&2
    exit 1
    ;;
esac

# rsync recibe enlaces solo a los archivos completos: uno que se empiece a escribir después no entra.
staging="$(mktemp -d)"
trap 'rm -rf "$staging"' EXIT

cd "$DOCUMENTS_DIR"
folders="$(find comprobantes certificados -mindepth 4 -maxdepth 4 -type f "${filters[@]}" |
  sed 's|/[^/]*$||' | sort -u)"

status=0
while IFS= read -r folder; do
  [[ -n "$folder" ]] || continue
  mkdir -p "$staging/$folder"
  find "$PWD/$folder" -maxdepth 1 -type f "${filters[@]}" \
    -exec sh -c 'ln -s "$@" "$0"' "$staging/$folder" {} +
  gcloud storage rsync --no-clobber --no-ignore-symlinks \
    "$staging/$folder" "gs://$DOCUMENTS_BUCKET/$folder" </dev/null || status=1
done <<<"$folders"
exit "$status"
