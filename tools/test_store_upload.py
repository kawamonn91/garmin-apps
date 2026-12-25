"""模擬サーバーを相手に、store_upload.py の流れを確かめる（本物の Garmin には接続しない）"""

import contextlib
import io
import json
import tempfile
import threading
import unittest
import urllib.parse
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path

import store_upload

LOGIN = {"GARMIN_USERNAME": "user@example.com", "GARMIN_PASSWORD": "p&ss word"}


class FakeGarmin(BaseHTTPRequestHandler):
    def log_message(self, *_):
        pass

    def reply(self, body, cookie=None, status=200):
        data = body.encode() if isinstance(body, str) else json.dumps(body).encode()
        self.send_response(status)
        if cookie:
            self.send_header("Set-Cookie", cookie)
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        state = self.server.state
        if self.path.startswith("/sso/signin"):
            return self.reply('<input type="hidden" name="_csrf" value="abc"/>', "sso=1; Path=/")
        if self.path.startswith("/api/auth/login"):
            return self.reply("ok", "session=1; Path=/") if "ticket=ST-1-x" in self.path else self.reply("", status=401)
        if "session=1" not in self.headers.get("Cookie", ""):
            return self.reply("", status=401)
        if self.path.endswith("/developers"):
            return self.reply({"userId": "me"})
        if self.path.endswith("/references/countries"):
            return self.reply([{"id": "JP"}, {"id": "US"}])
        app = self.path.split("/apps/")[1].split("/")[0]
        self.reply({
            "betaApp": state["beta"],
            "externalAppVersion": state["versions"][app],
            "appIqFileInfoResult": {"newAppVersion": state["staged"][app]},
            "category": "sports",
            "devEmail": "dev@example.com",
            "selectedCountries": [],
            "localizedAppModel": [
                {
                    "appLocale": "en-US",
                    "appTitle": "App",
                    "appDescription": "Desc",
                    "heroImageUrl": "/hero.png",
                    "heroImageBase64Encoded": "AAAA",
                }
            ],
        })

    def do_POST(self):
        state = self.server.state
        body = self.rfile.read(int(self.headers["Content-Length"]))
        url = urllib.parse.urlparse(self.path)
        if url.path == "/sso/signin":
            form = dict(urllib.parse.parse_qsl(body.decode()))
            state["logins"] += 1
            if not self.headers.get("Origin"):
                return self.reply('<form id="login-form">')
            good = form.get("_csrf") == "abc" and form.get("password") == LOGIN["GARMIN_PASSWORD"]
            if not good:
                return self.reply('var status = "FAIL";', status=401)
            return self.reply('url = "https://x?ticket=ST-1-x"')
        if url.path.endswith("/iqFiles/validate"):
            state["files"].append(b"IQDATA" in body)
            return self.reply({"tempFileId": "t1", "signatureCheckSuccessFul": state["signature"]})
        if state["accepts"]:
            state["staged"][url.path.split("/apps/")[1].split("/")[0]] = json.loads(body)["appVersion"]
        self.reply("")

    def do_PUT(self):
        state = self.server.state
        body = self.rfile.read(int(self.headers["Content-Length"]))
        app = urllib.parse.urlparse(self.path).path.split("/apps/")[1].split("/")[0]
        raw_json = body.split(b"\r\n\r\n", 1)[1].rsplit(b"\r\n--", 1)[0]
        meta = json.loads(raw_json.decode("utf-8"))
        state["published"][app] = meta
        if state["accepts"]:
            state["versions"][app] = meta["externalAppVersion"]
        self.reply("")


class StoreUploadTest(unittest.TestCase):
    def setUp(self):
        self.server = HTTPServer(("127.0.0.1", 0), FakeGarmin)
        self.server.state = self.state = {
            "beta": True, "signature": True, "accepts": True, "logins": 0, "files": [],
            "versions": {app_id: "0.2.0" for app_id in store_upload.APPS.values()},
            "staged": {app_id: "0.2.0" for app_id in store_upload.APPS.values()},
            "published": {},
        }
        threading.Thread(target=self.server.serve_forever, daemon=True).start()
        self.addCleanup(self.server.server_close)
        self.addCleanup(self.server.shutdown)
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.folder = folder.name
        for app in store_upload.APPS:
            Path(self.folder, f"{app}-beta.iq").write_bytes(b"IQDATA")

    def run_tool(self, *arguments, environment=LOGIN):
        address = f"http://127.0.0.1:{self.server.server_port}"
        output = io.StringIO()
        with contextlib.redirect_stdout(output):
            store_upload.run(store_upload.Store(address, address), arguments, environment)
        return output.getvalue()

    def test_uploads_every_app(self):
        self.run_tool("upload", "0.3.0", self.folder)
        self.assertEqual(set(self.state["versions"].values()), {"0.3.0"})
        self.assertEqual(set(self.state["staged"].values()), {"0.3.0"})
        self.assertEqual(self.state["files"], [True, True])
        self.assertEqual(set(self.state["published"].keys()), set(store_upload.APPS.values()))
        for meta in self.state["published"].values():
            self.assertEqual(meta["tempFileId"], "t1")
            self.assertEqual(meta["externalAppVersion"], "0.3.0")
            self.assertEqual(meta["selectedCountries"], ["JP", "US"])
            self.assertNotIn("heroImageBase64Encoded", meta["localizedAppModel"][0])
            self.assertIs(meta["localizedAppModel"][0]["deleteHeroImage"], False)

    def test_uploads_even_when_only_staged_differs(self):
        for app_id in store_upload.APPS.values():
            self.state["versions"][app_id] = "0.2.0"
            self.state["staged"][app_id] = "0.2.2"
        check_out = self.run_tool("check")
        self.assertIn("仮登録: 0.2.2", check_out)
        self.run_tool("upload", "0.2.3", self.folder)
        self.assertEqual(set(self.state["versions"].values()), {"0.2.3"})

    def test_falls_back_to_new_app_version_when_external_version_missing(self):
        for app_id in store_upload.APPS.values():
            self.state["versions"][app_id] = None
            self.state["staged"][app_id] = "0.2.2"
        self.assertIn("ストアの版は 0.2.2", self.run_tool("check"))
        self.run_tool("upload", "0.2.3", self.folder)
        self.assertEqual(set(self.state["staged"].values()), {"0.2.3"})
        self.assertIn("登録済み", self.run_tool("upload", "0.2.3", self.folder))

    def test_skips_uploaded_version(self):
        self.assertIn("登録済み", self.run_tool("upload", "0.2.0", self.folder))
        self.assertEqual(self.state["files"], [])

    def test_check_changes_nothing(self):
        pasted = {**LOGIN, "GARMIN_PASSWORD": LOGIN["GARMIN_PASSWORD"] + "\n"}
        self.assertIn("0.2.0", self.run_tool("check", environment=pasted))
        self.assertEqual(self.state["files"], [])

    def test_wrong_password_is_tried_once(self):
        with self.assertRaisesRegex(store_upload.StoreError, "FAIL") as caught:
            self.run_tool("check", environment={**LOGIN, "GARMIN_PASSWORD": "secret-value"})
        self.assertNotIn("secret-value", str(caught.exception))
        self.assertEqual(self.state["logins"], 1)

    def test_describes_page_without_leaking(self):
        page = '<title>user@example.com</title> isRecaptchaEnabled = "true"; <form id="login-form">user@example.com'
        text = store_upload.describe(page)
        self.assertIn("画像認証", text)
        self.assertNotIn("@", text)

    def test_refuses_public_app(self):
        self.state["beta"] = False
        with self.assertRaisesRegex(store_upload.StoreError, "ベータアプリではない"):
            self.run_tool("upload", "0.3.0", self.folder)
        self.assertEqual(self.state["files"], [])

    def test_stops_on_wrong_signature(self):
        self.state["signature"] = False
        with self.assertRaisesRegex(store_upload.StoreError, "署名鍵"):
            self.run_tool("upload", "0.3.0", self.folder)
        self.assertEqual(set(self.state["versions"].values()), {"0.2.0"})

    def test_reports_when_version_did_not_change(self):
        self.state["accepts"] = False
        with self.assertRaisesRegex(store_upload.StoreError, "変わっていません"):
            self.run_tool("upload", "0.3.0", self.folder)

    def test_missing_secrets(self):
        with self.assertRaisesRegex(store_upload.StoreError, "登録されていません"):
            self.run_tool("check", environment={})


if __name__ == "__main__":
    unittest.main()
