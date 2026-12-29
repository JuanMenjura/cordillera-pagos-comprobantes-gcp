import base64
import hashlib
import os
import sys
import time
from pathlib import Path

import bucket

DOCUMENTS_DIR = Path(os.environ["DOCUMENTS_DIR"])
RETENTION_SECONDS = int(os.environ["LOCAL_RETENTION_DAYS"]) * 24 * 60 * 60


def main():
    oldest_allowed = time.time() - RETENTION_SECONDS
    for path in DOCUMENTS_DIR.glob("*/*/*/*/*.pdf"):
        if path.stat().st_mtime >= oldest_allowed:
            continue

        name = path.relative_to(DOCUMENTS_DIR).as_posix()
        local_md5 = base64.b64encode(hashlib.md5(path.read_bytes()).digest()).decode()
        if bucket.read_md5(name) == local_md5:
            path.unlink()
            print(f"Retirado: {name}")
        else:
            print(f"Se conserva, sin copia confirmada: {name}", file=sys.stderr)


if __name__ == "__main__":
    try:
        main()
    except bucket.BucketUnavailable as error:
        sys.exit(f"Bucket sin respuesta, no se retira nada más: {error}")
