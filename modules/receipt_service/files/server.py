import os
import re
import urllib.parse
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

import bucket

DOCUMENTS_DIR = Path(os.environ["DOCUMENTS_DIR"])
DOCUMENT_PATH = re.compile(
    r"/((?:comprobantes|certificados)"
    r"/[0-9]{4}/(?:0[1-9]|1[0-2])/(?:0[1-9]|[12][0-9]|3[01])"
    r"/[^/\x00-\x1f\x7f]{1,251}\.pdf)"
)


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        path = urllib.parse.unquote(self.path.partition("?")[0])
        if path == "/health":
            self.respond(200, b"ok")
            return

        match = DOCUMENT_PATH.fullmatch(path)
        if match is None:
            self.respond(404, b"not found")
            return
        self.send_document(match.group(1))

    def send_document(self, name):
        source = "disk"
        try:
            content = (DOCUMENTS_DIR / name).read_bytes()
        except OSError:
            source = "bucket"
            try:
                content = bucket.read_document(name)
            except bucket.BucketUnavailable as error:
                self.log_error("%s", error)
                self.respond(503, b"unavailable")
                return

        if content is None:
            self.respond(404, b"not found")
            return
        self.respond(200, content, {"Content-Type": "application/pdf", "X-Document-Source": source})

    def __getattr__(self, name):
        # http.server busca un método do_<MÉTODO> y, si no existe, responde 501 en vez de 405.
        if name.startswith("do_"):
            return self.reject_method
        raise AttributeError(name)

    def reject_method(self):
        self.respond(405, b"method not allowed", {"Allow": "GET"})

    def respond(self, status, body, headers=None):
        self.send_response(status)
        for key, value in {"Content-Type": "text/plain", **(headers or {})}.items():
            self.send_header(key, value)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(body)


if __name__ == "__main__":
    ThreadingHTTPServer(("", 8080), Handler).serve_forever()
