#!/usr/bin/env python3
"""Downloads the universal APK that Google Play signed for a version code.

    PLAY_SERVICE_ACCOUNT_JSON='{...}' python3 tools/release/play_apk.py 2 app.apk

The APK carries Play's app signing key, so it updates an install from Play and
the other way round (docs/releasing.md). Play needs some minutes after an upload
to make it, so this waits.
"""

import base64
import json
import os
import shutil
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request

PACKAGE = "com.wanas.elmuslim"
API = "https://androidpublisher.googleapis.com/androidpublisher/v3/applications"
SCOPE = "https://www.googleapis.com/auth/androidpublisher"


def _b64(data):
    return base64.urlsafe_b64encode(data).rstrip(b"=")


def access_token(account):
    """Signs a service account's JWT with openssl and exchanges it."""
    now = int(time.time())
    header = {"alg": "RS256", "typ": "JWT"}
    claims = {
        "iss": account["client_email"],
        "scope": SCOPE,
        "aud": account["token_uri"],
        "iat": now,
        "exp": now + 3600,
    }
    unsigned = b".".join(_b64(json.dumps(part).encode()) for part in (header, claims))
    # Readable by this user only, and removed on leaving the block.
    with tempfile.NamedTemporaryFile("w") as key:
        key.write(account["private_key"])
        key.flush()
        signature = subprocess.run(
            ["openssl", "dgst", "-sha256", "-sign", key.name],
            input=unsigned,
            capture_output=True,
            check=True,
        ).stdout
    form = urllib.parse.urlencode(
        {
            "grant_type": "urn:ietf:params:oauth:grant-type:jwt-bearer",
            "assertion": (unsigned + b"." + _b64(signature)).decode(),
        }
    ).encode()
    with urllib.request.urlopen(account["token_uri"], form, timeout=60) as response:
        return json.load(response)["access_token"]


def download(account, version_code, out, attempts=30, pause=60, api=API):
    base = f"{api}/{PACKAGE}/generatedApks/{int(version_code)}"
    headers = {"Authorization": f"Bearer {access_token(account)}"}

    def get(url, timeout):
        request = urllib.request.Request(url, headers=headers)
        return urllib.request.urlopen(request, timeout=timeout)

    for attempt in range(attempts):
        if attempt:
            time.sleep(pause)
        try:
            with get(base, 60) as response:
                keys = json.load(response).get("generatedApks", [])
        except urllib.error.HTTPError as error:
            # Not processed yet.
            if error.code != 404:
                raise
            continue
        ids = [
            k["generatedUniversalApk"]["downloadId"]
            for k in keys
            if "generatedUniversalApk" in k
        ]
        if ids:
            break
    else:
        raise SystemExit(f"Play has no universal APK for version code {version_code}")

    apk = urllib.parse.quote(ids[0], safe="")
    with get(f"{base}/downloads/{apk}:download?alt=media", 600) as response:
        with open(out, "wb") as file:
            shutil.copyfileobj(response, file)


if __name__ == "__main__":
    if len(sys.argv) != 3:
        raise SystemExit(__doc__)
    download(json.loads(os.environ["PLAY_SERVICE_ACCOUNT_JSON"]), *sys.argv[1:])
