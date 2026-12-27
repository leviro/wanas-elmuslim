"""play_apk against a local stand-in for Google's token and publisher APIs."""

import base64
import json
import subprocess
import tempfile
import threading
import unittest
import urllib.parse
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

import play_apk


class _Play(BaseHTTPRequestHandler):
    seen = []
    lists = 0

    def log_message(self, *args):
        pass

    def _send(self, status, body):
        self.send_response(status)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_POST(self):
        length = int(self.headers["Content-Length"])
        form = urllib.parse.parse_qs(self.rfile.read(length).decode())
        _Play.assertion = form["assertion"][0]
        self._send(200, b'{"access_token": "token-1"}')

    def do_GET(self):
        _Play.seen.append((self.path, self.headers["Authorization"]))
        if "/downloads/" in self.path:
            return self._send(200, b"APK bytes")
        _Play.lists += 1
        if _Play.lists == 1:
            return self._send(404, b"{}")
        if _Play.lists == 2:
            return self._send(200, b'{"generatedApks": [{}]}')
        apks = {"generatedApks": [{"generatedUniversalApk": {"downloadId": "a/b"}}]}
        self._send(200, json.dumps(apks).encode())


class PlayApkTest(unittest.TestCase):
    def test_waits_for_the_apk_and_downloads_it(self):
        server = ThreadingHTTPServer(("127.0.0.1", 0), _Play)
        threading.Thread(target=server.serve_forever, daemon=True).start()
        self.addCleanup(server.server_close)
        self.addCleanup(server.shutdown)
        root = f"http://127.0.0.1:{server.server_port}"
        with tempfile.TemporaryDirectory() as folder:
            key, public = Path(folder, "key.pem"), Path(folder, "public.pem")
            subprocess.run(
                ["openssl", "genrsa", "-out", key, "2048"],
                check=True,
                capture_output=True,
            )
            subprocess.run(
                ["openssl", "rsa", "-in", key, "-pubout", "-out", public],
                check=True,
                capture_output=True,
            )
            account = {
                "client_email": "release@example.iam.gserviceaccount.com",
                "private_key": key.read_text(),
                "token_uri": f"{root}/token",
            }
            out = Path(folder, "app.apk")
            play_apk.download(account, 7, out, pause=0, api=root)
            self.assertEqual(out.read_bytes(), b"APK bytes")

            signed, signature = _Play.assertion.rsplit(".", 1)
            sig = Path(folder, "sig")
            sig.write_bytes(base64.urlsafe_b64decode(signature + "=="))
            subprocess.run(
                ["openssl", "dgst", "-sha256", "-verify", public, "-signature", sig],
                input=signed.encode(),
                check=True,
                capture_output=True,
            )

        base = "/com.wanas.elmuslim/generatedApks/7"
        self.assertEqual(
            [path for path, _ in _Play.seen],
            [base, base, base, f"{base}/downloads/a%2Fb:download?alt=media"],
        )
        self.assertEqual({auth for _, auth in _Play.seen}, {"Bearer token-1"})


if __name__ == "__main__":
    unittest.main()
