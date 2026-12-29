#!/usr/bin/env bash
set -euo pipefail

metadata() {
  curl --fail --silent --show-error --header "Metadata-Flavor: Google" \
    "http://metadata.google.internal/computeMetadata/v1/instance/attributes/$1"
}

id receipts >/dev/null 2>&1 ||
  useradd --system --user-group --home-dir /var/lib/receipts --shell /usr/sbin/nologin receipts
install -d -o receipts -g receipts /var/lib/receipts /var/lib/receipts/documents \
  /var/lib/receipts/documents/comprobantes /var/lib/receipts/documents/certificados

install -d /opt/receipts
for file in bucket.py server.py prune_documents.py sync_documents.sh; do
  metadata "${file//./-}" >"/opt/receipts/$file"
done
chmod 755 /opt/receipts/sync_documents.sh

documents_bucket="$(metadata documents-bucket)"
local_retention_days="$(metadata local-retention-days)"
cat >/etc/receipts.env <<EOF
DOCUMENTS_DIR=/var/lib/receipts/documents
DOCUMENTS_BUCKET=$documents_bucket
LOCAL_RETENTION_DAYS=$local_retention_days
EOF

cat >/etc/systemd/system/receipts-server.service <<'EOF'
[Unit]
Description=Servidor de comprobantes

[Service]
User=receipts
EnvironmentFile=/etc/receipts.env
ExecStart=/usr/bin/python3 /opt/receipts/server.py
Restart=always
EOF

cat >/etc/systemd/system/receipts-sync@.service <<'EOF'
[Unit]
Description=Copia de documentos al bucket (%i)

[Service]
Type=oneshot
User=receipts
EnvironmentFile=/etc/receipts.env
ExecStart=/opt/receipts/sync_documents.sh %i
TimeoutStartSec=30min
EOF

cat >/etc/systemd/system/receipts-sync@recent.timer <<'EOF'
[Unit]
Description=Copia de los documentos recientes cada minuto

[Timer]
OnCalendar=minutely
AccuracySec=1s
EOF

cat >/etc/systemd/system/receipts-sync@all.timer <<'EOF'
[Unit]
Description=Copia de todos los documentos del disco cada hora

[Timer]
OnCalendar=hourly
EOF

cat >/etc/systemd/system/receipts-prune.service <<'EOF'
[Unit]
Description=Retiro de documentos con copia confirmada

[Service]
Type=oneshot
User=receipts
EnvironmentFile=/etc/receipts.env
ExecStart=/usr/bin/python3 /opt/receipts/prune_documents.py
EOF

cat >/etc/systemd/system/receipts-prune.timer <<'EOF'
[Unit]
Description=Retiro de documentos cada hora

[Timer]
OnCalendar=*:30
EOF

systemctl daemon-reload
systemctl restart receipts-server.service
systemctl start receipts-sync@recent.timer receipts-sync@all.timer receipts-prune.timer
