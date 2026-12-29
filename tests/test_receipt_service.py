"""Pruebas locales del servidor, la copia y el retiro, con gcloud y bucket simulados.

Uso: python3 -m unittest discover -s tests -v
"""

import base64
import hashlib
import http.client
import json
import os
import shutil
import socket
import subprocess
import sys
import tempfile
import threading
import time
import unittest
import urllib.parse
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from unittest import mock

FILES = Path(__file__).resolve().parent.parent / "modules/receipt_service/files"
DAY = 24 * 60 * 60
PDF = b"%PDF-1.7 contenido de prueba\n" * 2000

os.environ.setdefault("DOCUMENTS_BUCKET", "bucket-de-prueba")
os.environ.setdefault("DOCUMENTS_DIR", "/ruta/sin/usar")
sys.dont_write_bytecode = True
sys.path.insert(0, str(FILES))

import bucket  # noqa: E402
import server  # noqa: E402

FAKE_GCLOUD = r"""#!/usr/bin/env python3
import os, shutil, sys
from pathlib import Path

args = sys.argv[1:]
with open(os.environ["FAKE_LOG"], "a") as log:
    log.write(" ".join(args) + "\n")
assert args[:2] == ["storage", "rsync"], args
assert "--no-clobber" in args and "--no-ignore-symlinks" in args, args
assert "--delete-unmatched-destination-objects" not in args, args
source, destination = [a for a in args[2:] if not a.startswith("--")]
if os.environ.get("FAKE_DOWN") and os.environ["FAKE_DOWN"] in destination:
    sys.exit("bucket sin respuesta (simulado)")
if os.environ.get("FAKE_NEW_FILE"):
    Path(os.environ["FAKE_NEW_FILE"]).write_bytes(b"%PDF a medias")
target = Path(os.environ["FAKE_BUCKET"]) / destination.split("/", 3)[3]
for path in Path(source).iterdir():
    if path.is_file() and not (target / path.name).exists():
        target.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(path, target / path.name)
"""


class FakeCloud(BaseHTTPRequestHandler):
    """Servidor de metadatos y API del bucket."""

    def do_GET(self):
        cloud = self.server
        cloud.requests.append(self.path)
        if self.path == "/token":
            self.reply(200, json.dumps({"access_token": "ficticio"}).encode())
            return
        if self.headers["Authorization"] != "Bearer ficticio":
            self.reply(401, b"")
            return
        if cloud.mode == "error":
            self.reply(500, b"")
            return
        if cloud.mode == "forbidden":
            self.reply(403, b"")
            return
        if cloud.mode == "hang":
            time.sleep(2)
            return
        name, _, query = self.path[len("/o/"):].partition("?")
        if len(urllib.parse.unquote_to_bytes(name)) > 1024:
            self.reply(400, b"")
            return
        path = cloud.root / urllib.parse.unquote(name)
        if not path.is_file():
            self.reply(404, b"")
            return
        content = path.read_bytes()
        if query != "alt=media":
            md5 = base64.b64encode(hashlib.md5(content).digest()).decode()
            self.reply(200, json.dumps({"md5Hash": md5}).encode())
        elif cloud.mode == "truncated":
            self.reply(200, content[:100], length=len(content))
        else:
            self.reply(200, content)

    def reply(self, status, body, length=None):
        self.send_response(status)
        self.send_header("Content-Length", str(len(body) if length is None else length))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):
        pass


class Case(unittest.TestCase):
    def setUp(self):
        self.root = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.root)
        self.documents = self.root / "documents"
        self.bucket = self.root / "bucket"
        for folder in ("comprobantes", "certificados"):
            (self.documents / folder).mkdir(parents=True)
        self.bucket.mkdir()

        self.cloud = self.serve(FakeCloud)
        self.cloud.root, self.cloud.mode, self.cloud.requests = self.bucket, "ok", []
        self.base = f"http://127.0.0.1:{self.cloud.server_port}"
        self.patch(bucket, "TOKEN_URL", f"{self.base}/token")
        self.patch(bucket, "OBJECTS_URL", f"{self.base}/o/")
        self.patch(bucket, "TIMEOUT_SECONDS", 1)

    def patch(self, target, name, value):
        patcher = mock.patch.object(target, name, value)
        patcher.start()
        self.addCleanup(patcher.stop)

    def serve(self, handler):
        httpd = ThreadingHTTPServer(("127.0.0.1", 0), handler)
        threading.Thread(target=httpd.serve_forever, kwargs={"poll_interval": 0.01}, daemon=True).start()
        self.addCleanup(httpd.server_close)
        self.addCleanup(httpd.shutdown)
        return httpd

    def write(self, name, content=PDF, age=120, root=None):
        path = (root or self.documents) / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(content)
        os.utime(path, (time.time() - age,) * 2)
        return path


class ServerTest(Case):
    def setUp(self):
        super().setUp()
        self.patch(server, "DOCUMENTS_DIR", self.documents)
        self.patch(server.Handler, "log_message", lambda *args: None)
        self.httpd = self.serve(server.Handler)

    def request(self, path, method="GET", body=None):
        connection = http.client.HTTPConnection("127.0.0.1", self.httpd.server_port, timeout=10)
        self.addCleanup(connection.close)
        connection.request(method, path, body=body)
        response = connection.getresponse()
        return response, response.read()

    def test_health_does_not_use_the_bucket(self):
        self.cloud.mode = "error"
        response, body = self.request("/health")
        self.assertEqual((response.status, body), (200, b"ok"))
        self.assertEqual(self.cloud.requests, [])

    def test_document_on_disk(self):
        self.write("comprobantes/2026/12/28/recibo 1, ñ.pdf")
        response, body = self.request("/" + urllib.parse.quote("comprobantes/2026/12/28/recibo 1, ñ.pdf"))
        self.assertEqual((response.status, body), (200, PDF))
        self.assertEqual(response.headers["Content-Type"], "application/pdf")
        self.assertEqual(response.headers["X-Document-Source"], "disk")
        self.assertEqual(self.cloud.requests, [])

    def test_document_only_in_the_bucket(self):
        self.write("certificados/2026/09/28/recibo 1, ñ.pdf", root=self.bucket)
        response, body = self.request("/" + urllib.parse.quote("certificados/2026/09/28/recibo 1, ñ.pdf"))
        self.assertEqual((response.status, body), (200, PDF))
        self.assertEqual(response.headers["Content-Type"], "application/pdf")
        self.assertEqual(response.headers["X-Document-Source"], "bucket")

    def test_document_in_neither(self):
        response, _ = self.request("/comprobantes/2026/12/28/no-existe.pdf")
        self.assertEqual(response.status, 404)
        self.assertEqual(len(self.cloud.requests), 2)

    def test_bucket_down(self):
        self.write("comprobantes/2026/12/28/local.pdf")
        self.write("comprobantes/2026/09/28/remoto.pdf", root=self.bucket)
        for mode in ("error", "forbidden", "hang", "truncated"):
            with self.subTest(mode):
                self.cloud.mode = mode
                self.assertEqual(self.request("/comprobantes/2026/09/28/remoto.pdf")[0].status, 503)
                self.assertEqual(self.request("/comprobantes/2026/12/28/local.pdf")[0].status, 200)

    def test_bucket_or_identity_unreachable(self):
        with socket.socket() as unused:
            unused.bind(("127.0.0.1", 0))
            closed = f"http://127.0.0.1:{unused.getsockname()[1]}/"
        for name, value in (("OBJECTS_URL", closed), ("TOKEN_URL", closed), ("TOKEN_URL", f"{self.base}/o/nada")):
            with self.subTest(name, value=value), mock.patch.object(bucket, name, value):
                self.assertEqual(self.request("/comprobantes/2026/12/28/a.pdf")[0].status, 503)

    def test_invalid_paths(self):
        self.write("comprobantes/2026/12/28/a.pdf")
        self.write("secreto.pdf", root=self.root)
        self.write("comprobantes/2026/12/28/nota.txt")
        for path in (
            "/",
            "/comprobantes",
            "/comprobantes/",
            "/comprobantes/2026/12/28",
            "/comprobantes/2026/12/28/",
            "/comprobantes/2026/12/28/.pdf",
            "/comprobantes/2026/12/28/nota.txt",
            "/comprobantes/2026/12/28/a.pdf/",
            "/comprobantes/2026/12/28/a.PDF",
            "/comprobantes/2026/12/28/a.pdf%0A",
            "/comprobantes/2026/12/28/a%00.pdf",
            "/comprobantes/2026/12/28/sub/a.pdf",
            "/comprobantes/2026/13/28/a.pdf",
            "/comprobantes/2026/00/28/a.pdf",
            "/comprobantes/2026/12/32/a.pdf",
            "/comprobantes/26/12/28/a.pdf",
            "/comprobantes/2026/1/2/a.pdf",
            "/facturas/2026/12/28/a.pdf",
            "/Comprobantes/2026/12/28/a.pdf",
            "/x/comprobantes/2026/12/28/a.pdf",
            "/../secreto.pdf",
            "/comprobantes/2026/12/28/../../../../../secreto.pdf",
            "/comprobantes/2026/12/28/..%2F..%2F..%2F..%2F..%2Fsecreto.pdf",
            "/comprobantes/2026/12/28/%2e%2e/a.pdf",
            "/comprobantes/2026/12/28/%252e%252e%252fa.pdf%252f",
            "/health/",
        ):
            with self.subTest(path):
                self.assertEqual(self.request(path)[0].status, 404)
        self.assertEqual(self.cloud.requests, [])

    def test_name_with_encoded_twice_dots_stays_in_its_folder(self):
        response, _ = self.request("/comprobantes/2026/12/28/..%255csecreto.pdf")
        self.assertEqual(response.status, 404)

    def test_name_too_long(self):
        for length in (251, 252, 5000):
            with self.subTest(length):
                self.assertEqual(self.request(f"/comprobantes/2026/12/28/{'a' * length}.pdf")[0].status, 404)

    def test_other_methods(self):
        self.write("comprobantes/2026/12/28/a.pdf")
        for method in ("HEAD", "POST", "PUT", "PATCH", "DELETE", "OPTIONS", "PROPFIND"):
            with self.subTest(method):
                body = b"x" if method in ("POST", "PUT", "PATCH") else None
                response, _ = self.request("/comprobantes/2026/12/28/a.pdf", method, body)
                self.assertEqual(response.status, 405)
                self.assertEqual(response.headers["Allow"], "GET")
        self.assertTrue((self.documents / "comprobantes/2026/12/28/a.pdf").exists())


class SyncTest(Case):
    def setUp(self):
        super().setUp()
        tools = self.root / "bin"
        tools.mkdir()
        (tools / "gcloud").write_text(FAKE_GCLOUD)
        (tools / "gcloud").chmod(0o755)
        self.log = self.root / "gcloud.log"
        self.log.touch()
        self.env = {
            **os.environ,
            "PATH": f"{tools}:{os.environ['PATH']}",
            "DOCUMENTS_DIR": str(self.documents),
            "DOCUMENTS_BUCKET": "bucket-de-prueba",
            "FAKE_BUCKET": str(self.bucket),
            "FAKE_LOG": str(self.log),
            "TMPDIR": str(self.root),
        }

    def sync(self, mode="recent", script=FILES / "sync_documents.sh", **env):
        return subprocess.run(
            ["bash", str(script), mode], env={**self.env, **env}, capture_output=True, text=True
        )

    def copied(self):
        return {str(p.relative_to(self.bucket)): p.read_bytes() for p in self.bucket.rglob("*") if p.is_file()}

    def test_copies_new_documents_in_any_folder(self):
        names = [
            "comprobantes/2026/12/28/uno.pdf",
            "comprobantes/2026/12/28/con espacio, coma y ñ.pdf",
            "comprobantes/2026/12/28/-guion.pdf",
            "certificados/2025/01/02/regenerado.pdf",
        ]
        for name in names:
            self.write(name)
        result = self.sync()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.copied(), {name: PDF for name in names})
        self.assertEqual(list(self.root.glob("tmp*")), [])

    def test_no_documents(self):
        result = self.sync("all")
        self.assertEqual((result.returncode, self.log.read_text()), (0, ""), result.stderr)

    def test_ignores_files_outside_the_layout(self):
        self.write("comprobantes/suelto.pdf")
        self.write("comprobantes/2026/12/28/nota.txt")
        self.assertEqual(self.sync("all").returncode, 0)
        self.assertEqual(self.copied(), {})

    def test_document_being_written(self):
        name = "comprobantes/2026/12/28/a-medias.pdf"
        self.write("comprobantes/2026/12/28/completo.pdf")
        self.write(name, PDF[:500], age=0)
        for mode in ("recent", "all"):
            self.assertEqual(self.sync(mode).returncode, 0)
            self.assertNotIn(name, self.copied())
        self.write(name)
        self.assertEqual(self.sync().returncode, 0)
        self.assertEqual(self.copied()[name], PDF)

    def test_document_started_during_the_copy(self):
        self.write("comprobantes/2026/12/28/completo.pdf")
        late = self.documents / "comprobantes/2026/12/28/tardio.pdf"
        self.assertEqual(self.sync(FAKE_NEW_FILE=str(late)).returncode, 0)
        self.assertTrue(late.exists())
        self.assertEqual(list(self.copied()), ["comprobantes/2026/12/28/completo.pdf"])

    def test_document_moved_with_its_original_date(self):
        self.write("comprobantes/2026/12/28/movido.pdf", age=30 * DAY)
        self.assertEqual(self.sync("recent").returncode, 0)
        self.assertEqual(len(self.copied()), 1)

    def test_recent_skips_old_changes_and_all_does_not(self):
        script = self.root / "sync.sh"
        script.write_text((FILES / "sync_documents.sh").read_text().replace("1 hour ago", "1 second ago"))
        self.write("comprobantes/2026/12/28/anterior.pdf")
        time.sleep(2.1)
        self.assertEqual(self.sync("recent", script).returncode, 0)
        self.assertEqual(self.copied(), {})
        self.assertEqual(self.sync("all", script).returncode, 0)
        self.assertEqual(len(self.copied()), 1)

    def test_keeps_the_original_and_never_deletes(self):
        name = "comprobantes/2026/12/28/a.pdf"
        path = self.write(name)
        self.sync()
        self.write(name, b"%PDF otro contenido")
        self.assertEqual(self.sync().returncode, 0)
        self.assertEqual(self.copied()[name], PDF)
        path.unlink()
        self.write("comprobantes/2026/12/28/b.pdf")
        self.assertEqual(self.sync("all").returncode, 0)
        self.assertEqual(self.copied()[name], PDF)

    def test_bucket_down_and_recovery(self):
        self.write("certificados/2026/12/28/a.pdf")
        self.write("comprobantes/2026/12/28/b.pdf")
        self.assertNotEqual(self.sync(FAKE_DOWN="certificados").returncode, 0)
        self.assertEqual(list(self.copied()), ["comprobantes/2026/12/28/b.pdf"])
        self.assertEqual(self.sync().returncode, 0)
        self.assertEqual(len(self.copied()), 2)

    def test_unknown_mode(self):
        self.assertEqual(self.sync("otro").returncode, 1)


class PruneTest(Case):
    OLD = "comprobantes/2026/12/01/viejo.pdf"

    def prune(self, objects_url=None):
        code = (
            "import sys; sys.dont_write_bytecode = True; sys.path.insert(0, sys.argv[1]);"
            "import bucket, runpy; bucket.TOKEN_URL, bucket.OBJECTS_URL = sys.argv[2:4];"
            "bucket.TIMEOUT_SECONDS = 1; runpy.run_path(sys.argv[1] + '/prune_documents.py', run_name='__main__')"
        )
        return subprocess.run(
            [sys.executable, "-c", code, str(FILES), f"{self.base}/token", objects_url or f"{self.base}/o/"],
            env={**os.environ, "DOCUMENTS_DIR": str(self.documents), "LOCAL_RETENTION_DAYS": "7"},
            capture_output=True,
            text=True,
        )

    def test_removes_only_old_documents_with_a_confirmed_copy(self):
        retired = self.write(self.OLD, age=8 * DAY)
        self.write(self.OLD, root=self.bucket)
        recent = self.write("comprobantes/2026/12/27/reciente.pdf", age=6 * DAY)
        self.write("comprobantes/2026/12/27/reciente.pdf", root=self.bucket)
        different = self.write("comprobantes/2026/12/01/distinto.pdf", age=8 * DAY)
        self.write("comprobantes/2026/12/01/distinto.pdf", b"%PDF otro", root=self.bucket)
        uncopied = self.write("certificados/2026/12/01/sin copia, ñ.pdf", age=8 * DAY)
        result = self.prune()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual([p.exists() for p in (retired, recent, different, uncopied)], [False, True, True, True])
        self.assertTrue((self.bucket / self.OLD).exists())

    def test_bucket_down_removes_nothing(self):
        path = self.write(self.OLD, age=8 * DAY)
        self.write(self.OLD, root=self.bucket)
        for mode in ("error", "forbidden", "hang"):
            with self.subTest(mode):
                self.cloud.mode = mode
                self.assertNotEqual(self.prune().returncode, 0)
                self.assertTrue(path.exists())

    def test_retired_document_is_served_from_the_bucket(self):
        self.write(self.OLD, age=8 * DAY)
        self.write(self.OLD, root=self.bucket)
        self.assertEqual(self.prune().returncode, 0)
        self.assertEqual(bucket.read_document(self.OLD), PDF)


if __name__ == "__main__":
    unittest.main()
