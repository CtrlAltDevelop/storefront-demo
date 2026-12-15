"""Serve the built Flutter demo without retaining stale application code in browsers."""

from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlsplit


class Handler(SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(
            *args, directory=str(Path(__file__).resolve().parents[1] / "app/build/web"), **kwargs
        )

    def do_GET(self):
        # Editorial URLs belong to Flutter's router. Missing static assets must
        # still return 404, so only the explicit story route uses the SPA shell.
        if urlsplit(self.path).path.startswith("/stories/"):
            self.path = "/index.html"
        super().do_GET()

    def end_headers(self):
        self.send_header("Cache-Control", "no-store, max-age=0")
        super().end_headers()


if __name__ == "__main__":
    ThreadingHTTPServer(("0.0.0.0", 5173), Handler).serve_forever()
