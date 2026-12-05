"""Local same-origin web server and API proxy for PRO Z Flutter Web.

Default mode (same-origin, zero CORS issues, no backend changes required):
  python scripts/dev_proxy.py --port 3000 --api http://127.0.0.1:8000 --web-dir frontend/build/web

CORS proxy mode (for `flutter run -d chrome --web-hostname=localhost --web-port=3000 --dart-define=API_BASE_URL=http://127.0.0.1:8010`):
  python scripts/dev_proxy.py --port 8010 --api http://127.0.0.1:8000 --cors-origin http://localhost:3000
"""

from __future__ import annotations

import argparse
import http.client
import mimetypes
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlsplit

PROXY_PREFIXES = (
    "/v1/",
    "/v1",
    "/health",
    "/openapi.json",
    "/docs",
    "/redoc",
    "/admin",
    "/demo-assets/",
)
HOP_BY_HOP_HEADERS = {
    "connection",
    "keep-alive",
    "proxy-authenticate",
    "proxy-authorization",
    "te",
    "trailers",
    "transfer-encoding",
    "upgrade",
    "host",
}


def should_proxy(path: str, cors_only: bool) -> bool:
    if cors_only:
        return True
    clean = path.split("?", 1)[0]
    return any(
        clean == prefix or clean.startswith(prefix)
        for prefix in PROXY_PREFIXES
    )


def make_handler(api_base: str, web_dir: Path | None, cors_origin: str | None):
    parsed_api = urlsplit(api_base)
    api_host = parsed_api.hostname or "127.0.0.1"
    api_port = parsed_api.port or (443 if parsed_api.scheme == "https" else 80)
    use_https = parsed_api.scheme == "https"
    cors_only = web_dir is None

    class ProxyHandler(BaseHTTPRequestHandler):
        protocol_version = "HTTP/1.1"

        def log_message(self, format: str, *args) -> None:  # noqa: A002
            print(f"[dev_proxy] {self.address_string()} - {format % args}")

        def _send_cors_headers(self) -> None:
            if cors_origin:
                self.send_header("Access-Control-Allow-Origin", cors_origin)
                self.send_header("Vary", "Origin")
                self.send_header(
                    "Access-Control-Allow-Methods",
                    "GET, POST, PUT, PATCH, DELETE, OPTIONS",
                )
                self.send_header(
                    "Access-Control-Allow-Headers",
                    "Authorization, Content-Type",
                )

        def _proxy_request(self) -> None:
            length = int(self.headers.get("Content-Length", "0") or "0")
            body = self.rfile.read(length) if length > 0 else None

            forward_headers = {}
            for key, value in self.headers.items():
                if key.lower() not in HOP_BY_HOP_HEADERS:
                    forward_headers[key] = value
            forward_headers["Host"] = f"{api_host}:{api_port}"

            conn_cls = (
                http.client.HTTPSConnection if use_https else http.client.HTTPConnection
            )
            conn = conn_cls(api_host, api_port, timeout=60)
            try:
                conn.request(self.command, self.path, body=body, headers=forward_headers)
                resp = conn.getresponse()
                resp_body = resp.read()

                self.send_response(resp.status, resp.reason)
                for key, value in resp.getheaders():
                    if key.lower() in HOP_BY_HOP_HEADERS or key.lower() == "content-length":
                        continue
                    self.send_header(key, value)
                self._send_cors_headers()
                self.send_header("Content-Length", str(len(resp_body)))
                self.end_headers()
                if self.command != "HEAD" and resp_body:
                    self.wfile.write(resp_body)
            except Exception as exc:  # noqa: BLE001
                err_body = f'{{"detail":"proxy_upstream_error","error":"{exc}"}}'.encode("utf-8")
                self.send_response(502, "Bad Gateway")
                self.send_header("Content-Type", "application/json; charset=utf-8")
                self._send_cors_headers()
                self.send_header("Content-Length", str(len(err_body)))
                self.end_headers()
                if self.command != "HEAD":
                    self.wfile.write(err_body)
            finally:
                conn.close()

        def _serve_static(self) -> None:
            assert web_dir is not None
            rel_path = urlsplit(self.path).path.lstrip("/")
            candidate = (web_dir / rel_path).resolve()
            root = web_dir.resolve()
            if not str(candidate).startswith(str(root)):
                self.send_error(403, "Forbidden")
                return
            if candidate.is_dir():
                candidate = candidate / "index.html"
            if not candidate.exists():
                candidate = root / "index.html"
            if not candidate.exists():
                self.send_error(404, "Not Found")
                return

            data = candidate.read_bytes()
            mime, _ = mimetypes.guess_type(str(candidate))
            self.send_response(200)
            self.send_header("Content-Type", mime or "application/octet-stream")
            self.send_header("Cache-Control", "no-cache")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            if self.command != "HEAD":
                self.wfile.write(data)

        def do_OPTIONS(self) -> None:  # noqa: N802
            if cors_origin:
                self.send_response(204)
                self._send_cors_headers()
                self.send_header("Content-Length", "0")
                self.end_headers()
            else:
                self._proxy_request()

        def do_GET(self) -> None:  # noqa: N802
            if should_proxy(self.path, cors_only):
                self._proxy_request()
            else:
                self._serve_static()

        def do_HEAD(self) -> None:  # noqa: N802
            if should_proxy(self.path, cors_only):
                self._proxy_request()
            else:
                self._serve_static()

        def do_POST(self) -> None:  # noqa: N802
            self._proxy_request()

        def do_PUT(self) -> None:  # noqa: N802
            self._proxy_request()

        def do_PATCH(self) -> None:  # noqa: N802
            self._proxy_request()

        def do_DELETE(self) -> None:  # noqa: N802
            self._proxy_request()

    return ProxyHandler


def main() -> None:
    parser = argparse.ArgumentParser(description="PRO Z Flutter Web local dev proxy")
    parser.add_argument("--host", default="127.0.0.1")
    parser.add_argument("--port", type=int, default=3000)
    parser.add_argument("--api", default="http://127.0.0.1:8000")
    parser.add_argument("--web-dir", type=Path, default=None)
    parser.add_argument("--cors-origin", default=None)
    args = parser.parse_args()

    handler = make_handler(args.api, args.web_dir, args.cors_origin)
    server = ThreadingHTTPServer((args.host, args.port), handler)
    mode = f"static={args.web_dir} + proxy={args.api}" if args.web_dir else f"cors-proxy={args.api}"
    print(f"PRO Z dev_proxy listening on http://{args.host}:{args.port} ({mode})")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()


if __name__ == "__main__":
    main()
