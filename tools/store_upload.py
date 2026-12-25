#!/usr/bin/env python3
"""Connect IQ Store のベータアプリを、新しい版に更新する。

使い方:
    store_upload.py check                    ログインして、ストアの版を表示するだけ
    store_upload.py upload <版> <フォルダ>   <フォルダ>/<アプリ>-beta.iq をアップロードする

環境変数 GARMIN_USERNAME と GARMIN_PASSWORD でログインする。Garmin に公式の API はなく、
開発者ページと同じ通信を使うため、ページの作りが変わると動かなくなる。
その場合は、GitHub Releases の *-beta.iq を開発者ページから手動で上げる。

- リポジトリもログも公開なので、応答の中身・Cookie・チケットは表示しない
- ログインは 1 回しか試さない。画像認証や二段階認証を求められたら、そのまま失敗させる
- ベータアプリ以外は更新しない

手順は NxT-Solutions/Traceway の connectiq_store.py（MIT）を参考にした。
"""

import http.cookiejar
import json
import os
import re
import sys
import urllib.error
import urllib.parse
import urllib.request
import uuid
from pathlib import Path

STORE = "https://apps.garmin.com"
SSO = "https://sso.garmin.com"
APPS = json.loads((Path(__file__).parent / "store.json").read_text(encoding="utf-8"))

METADATA_FIELDS = (
    "additionalAndroidAppUrls",
    "additionalIosAppUrls",
    "betaApp",
    "shadowApp",
    "selectedActivityTypes",
    "requiringExternalSubscription",
    "requestingTips",
    "category",
    "subCategory",
    "policyUrl",
    "devEmail",
    "sourceUrl",
    "videoUrl",
    "reviewNotificationActive",
    "migrationAllowed",
    "paymentModel",
    "selectedAntPlusProfiles",
    "hardwareProductUrl",
    "selectedCountries",
    "iosAppUrl",
    "androidAppUrl",
)
OPTIONAL_TEXT_FIELDS = frozenset({
    "subCategory",
    "policyUrl",
    "sourceUrl",
    "videoUrl",
    "hardwareProductUrl",
    "iosAppUrl",
    "androidAppUrl",
})


def published_version(details):
    """ストア上の現在の版を返す。ベータ等で externalAppVersion が空のときは newAppVersion を見る"""
    return details.get("externalAppVersion") or (details.get("appIqFileInfoResult") or {}).get("newAppVersion")


def build_publish_metadata(details, temp_file_id, version, countries):
    """現在のメタデータから確定（PUT）用の appMetadata を組み立てる"""
    payload = {}
    for key in METADATA_FIELDS:
        value = details.get(key)
        if key in OPTIONAL_TEXT_FIELDS:
            if value:
                payload[key] = value
        elif key in details and value is not None:
            payload[key] = value
    if not payload.get("selectedCountries") and countries:
        payload["selectedCountries"] = list(countries)
    if isinstance(details.get("localizedAppModel"), list):
        models = []
        for entry in details["localizedAppModel"]:
            if not isinstance(entry, dict):
                continue
            model = {k: v for k, v in entry.items() if k != "heroImageBase64Encoded"}
            if model.get("heroImageUrl"):
                model["deleteHeroImage"] = False
            models.append(model)
        payload["localizedAppModel"] = models
    payload["tempFileId"] = temp_file_id
    payload["externalAppVersion"] = version
    return payload


class StoreError(Exception):
    pass


def describe(page):
    """ログイン後の画面が何だったかを、決まった言葉だけで表す（画面の中身は出さない）"""
    found = []
    status = re.search(r'var\s+status\s*=\s*"([A-Za-z_]{1,40})"', page)
    if status:
        found.append(f"status={status.group(1)}")
    if re.search(r"isRecaptchaEnabled\s*=\s*[\"']?true", page):
        found.append("画像認証を求められました")
    if re.search(r"verifyMFA|mfa-code|MFA_REQUIRED|two-step", page, re.I):
        found.append("二段階認証を求められました")
    if 'id="login-form"' in page:
        found.append("ログイン画面に戻されました")
    title = re.search(r"<title>\s*([^<]{1,60}?)\s*</title>", page)
    if title and "@" not in title.group(1):
        found.append(f"画面名={title.group(1)}")
    return "、".join(found) or f"想定外の応答 {len(page)} 文字"


class Store:
    def __init__(self, store=STORE, sso=SSO):
        self.api = store + "/api/ciq-developerservices"
        self.service = store + "/api/auth/login?returnTo=%2Fen-US%2Fdeveloper%2Fdashboard"
        self.sso = sso
        self.sign_in_url = sso + "/sso/signin?" + urllib.parse.urlencode(
            {"service": self.service, "clientId": "APPS_LIBRARY", "embedWidget": "true"}
        )
        self.opener = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(http.cookiejar.CookieJar()))
        self.developer = None
        self._countries_cache = None

    def request(self, step, method, url, data=None, content_type=None, origin=None):
        """step は失敗したときに出す手順の名前。URL はチケットを含むことがあるので出さない"""
        headers = {"User-Agent": "connect-iq-uploader/1.0", "Accept": "application/json, text/html"}
        if content_type:
            headers["Content-Type"] = content_type
        if origin:
            headers["Origin"] = origin
        try:
            with self.opener.open(urllib.request.Request(url, data, headers, method=method), timeout=60) as response:
                return response.read()
        except urllib.error.HTTPError as error:
            if origin and error.code in (401, 403):  # ログインの拒否。理由は画面に書かれている
                page = error.read().decode(errors="replace")
                raise StoreError(f"ログインを拒否されました（HTTP {error.code}、{describe(page)}）") from None
            raise StoreError(f"{step}: HTTP {error.code}") from None
        except urllib.error.URLError:
            raise StoreError(f"{step}: 接続できません") from None

    def json(self, step, method, url, data=None, content_type=None):
        body = self.request(step, method, url, data, content_type)
        try:
            return json.loads(body) if body.strip() else None
        except ValueError:
            raise StoreError(f"{step}: 応答が JSON ではありません（ページの作りが変わった可能性）") from None

    def sign_in(self, username, password):
        page = self.request("ログイン画面", "GET", self.sign_in_url).decode(errors="replace")
        fields = {}
        for tag in re.findall(r"<input\b[^>]*>", page):
            attributes = dict(re.findall(r'(\w+)="([^"]*)"', tag))
            if attributes.get("type") == "hidden" and "name" in attributes:
                fields[attributes["name"]] = attributes.get("value", "")
        fields.update({"username": username, "password": password, "embed": "true"})
        result = self.request(
            "ログイン", "POST", self.sign_in_url,
            urllib.parse.urlencode(fields).encode(), "application/x-www-form-urlencoded",
            origin=self.sso,  # フォームを取得した場所。ないとログインとして扱われない
        ).decode(errors="replace")
        ticket = re.search(r"ticket=([A-Za-z0-9-]+)", result)
        if not ticket:
            raise StoreError(f"ログインできません（{describe(result)}）")
        self.request("ログイン後の移動", "GET", self.service + "&ticket=" + ticket.group(1))
        user = self.json("開発者情報", "GET", self.api + "/developers")
        if not isinstance(user, dict) or not user.get("userId"):
            raise StoreError("開発者情報: ログインした状態になっていません")
        self.developer = user["userId"]

    def app_url(self, app_id):
        return f"{self.api}/developers/{self.developer}/apps/{app_id}"

    def metadata(self, app_id):
        details = self.json("アプリ情報", "GET", self.app_url(app_id) + "/metadata?isShadowApp=false")
        if not isinstance(details, dict) or details.get("betaApp") is not True:
            raise StoreError("アプリ情報: ベータアプリではないため中止します")
        return details

    def current_version(self, app_id):
        return published_version(self.metadata(app_id))

    def countries(self):
        if self._countries_cache is None:
            items = self.json("配信国一覧", "GET", f"{self.api}/references/countries")
            if not isinstance(items, list):
                raise StoreError("配信国一覧: 応答が配列ではありません")
            self._countries_cache = [item["id"] for item in items if isinstance(item, dict) and "id" in item]
        return self._countries_cache

    def upload(self, app_id, package, version):
        boundary = uuid.uuid4().hex
        body = (
            f'--{boundary}\r\nContent-Disposition: form-data; name="appBinaryFile"; filename="{package.name}"\r\n'
            "Content-Type: application/octet-stream\r\n\r\n"
        ).encode() + package.read_bytes() + f"\r\n--{boundary}--\r\n".encode()
        query = urllib.parse.urlencode({"isNewAppVersion": "true", "appVersion": version, "appId": app_id})
        checked = self.json(
            "ファイルの検証", "POST", f"{self.api}/iqFiles/validate?{query}", body,
            f"multipart/form-data; boundary={boundary}",
        )
        if not isinstance(checked, dict) or not checked.get("tempFileId"):
            raise StoreError("ファイルの検証: 受け付けられませんでした")
        if checked.get("signatureCheckSuccessFul") is False:
            raise StoreError("ファイルの検証: 前の版と署名鍵が違います")
        temp_file_id = checked["tempFileId"]
        query = urllib.parse.urlencode({"locale": "en-US", "juniorAppUpdate": "false"})
        self.request(
            "新しい版の登録", "POST", f"{self.app_url(app_id)}/version?{query}",
            json.dumps({"tempFileId": temp_file_id, "appVersion": version}).encode(), "application/json",
        )
        details = self.metadata(app_id)
        countries = [] if details.get("selectedCountries") else self.countries()
        publish_meta = build_publish_metadata(details, temp_file_id, version, countries)
        put_boundary = uuid.uuid4().hex
        put_body = (
            f'--{put_boundary}\r\nContent-Disposition: form-data; name="appMetadata"; filename="blob"\r\n'
            "Content-Type: application/json\r\n\r\n"
        ).encode() + json.dumps(publish_meta).encode() + f"\r\n--{put_boundary}--\r\n".encode()
        self.request(
            "新しい版の確定", "PUT", self.app_url(app_id),
            put_body, f"multipart/form-data; boundary={put_boundary}",
        )
        if self.current_version(app_id) != version:
            raise StoreError("新しい版の確定: 送信しましたが、ストアの版が変わっていません。開発者ページを確認してください")


def run(store, arguments, environment):
    username = environment.get("GARMIN_USERNAME", "").strip()
    password = environment.get("GARMIN_PASSWORD", "").rstrip("\r\n")
    if not username or not password:
        raise StoreError("GARMIN_USERNAME と GARMIN_PASSWORD が登録されていません")
    packages = {}
    if arguments[0] == "upload":
        version, folder = arguments[1], Path(arguments[2])
        packages = {app: folder / f"{app}-beta.iq" for app in APPS}
        missing = [path.name for path in packages.values() if not path.is_file()]
        if missing:
            raise StoreError("ファイルがありません: " + ", ".join(missing))

    store.sign_in(username, password)
    for app, app_id in APPS.items():
        details = store.metadata(app_id)
        current = published_version(details)
        staged = (details.get("appIqFileInfoResult") or {}).get("newAppVersion")
        if not packages:
            suffix = f"（仮登録: {staged}）" if staged and staged != current else ""
            print(f"{app}: ストアの版は {current}{suffix}")
        elif current == version:
            print(f"{app}: {version} は登録済みです")
        else:
            store.upload(app_id, packages[app], version)
            print(f"{app}: {current} から {version} に更新しました")


def main():
    arguments = sys.argv[1:]
    if arguments != ["check"] and not (len(arguments) == 3 and arguments[0] == "upload"):
        sys.exit(__doc__)
    try:
        run(Store(), arguments, os.environ)
    except StoreError as error:
        sys.exit(f"::error::{error}")


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    sys.stderr.reconfigure(encoding="utf-8")
    main()
