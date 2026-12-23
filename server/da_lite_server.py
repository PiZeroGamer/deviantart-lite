#!/usr/bin/env python3
"""DA Lite (DeviantArt for Wear OS) OAuth2 & Wi-Fi Sync Server.

Zero-dependency Python 3 server designed to run on Raspberry Pi 5 (your-server)
alongside watch-ytm (8765) and ig-lite-server (8766). Default port: 8767.
"""

from __future__ import annotations

import base64
import hashlib
import html
import json
import os
import secrets
import time
import urllib.error
import urllib.parse
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from typing import Any

HOST = os.environ.get("DA_LITE_HOST", "0.0.0.0")
PORT = int(os.environ.get("DA_LITE_PORT", "8767"))
PUBLIC_BASE = os.environ.get("DA_LITE_PUBLIC_BASE", "").rstrip("/")
DATA_DIR = Path(os.environ.get("DA_LITE_DATA_DIR", Path(__file__).resolve().parent))
CONFIG_PATH = DATA_DIR / "config.json"

OAUTH_AUTHORIZE_URL = "https://www.deviantart.com/oauth2/authorize"
OAUTH_TOKEN_URL = "https://www.deviantart.com/oauth2/token"
API_BASE = "https://www.deviantart.com/api/v1/oauth2"

# One-time OAuth2 PKCE sessions initiated only from local network: {state: (expires_at_ts, code_verifier)}
PENDING_OAUTH_STATES: dict[str, tuple[float, str]] = {}


def load_config() -> dict[str, Any]:
    if not CONFIG_PATH.exists():
        return {}
    try:
        data = json.loads(CONFIG_PATH.read_text(encoding="utf-8"))
        return data if isinstance(data, dict) else {}
    except Exception:
        return {}


def save_config(cfg: dict[str, Any]) -> None:
    DATA_DIR.mkdir(parents=True, exist_ok=True)
    tmp = CONFIG_PATH.with_suffix(".tmp")
    tmp.write_text(json.dumps(cfg, indent=2, ensure_ascii=False), encoding="utf-8")
    os.chmod(tmp, 0o600)
    tmp.replace(CONFIG_PATH)


def _post_form(url: str, fields: dict[str, str], timeout: int = 15) -> dict[str, Any]:
    encoded = urllib.parse.urlencode(fields).encode("utf-8")
    req = urllib.request.Request(
        url,
        data=encoded,
        headers={"Content-Type": "application/x-www-form-urlencoded"},
        method="POST",
    )
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            return json.loads(resp.read().decode("utf-8"))
    except urllib.error.HTTPError as e:
        raw = e.read().decode("utf-8", errors="replace")
        try:
            err = json.loads(raw)
        except Exception:
            err = {"error": f"http_{e.code}", "error_description": raw[:300]}
        raise RuntimeError(err.get("error_description") or err.get("error") or str(e)) from e


def _get_json(url: str, timeout: int = 15) -> dict[str, Any]:
    req = urllib.request.Request(url, method="GET")
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            return json.loads(resp.read().decode("utf-8"))
    except urllib.error.HTTPError as e:
        raw = e.read().decode("utf-8", errors="replace")
        raise RuntimeError(f"HTTP {e.code}: {raw[:300]}") from e


def authenticate_client_credentials(cfg: dict[str, Any]) -> dict[str, Any]:
    cid = str(cfg.get("clientId") or "").strip()
    csec = str(cfg.get("clientSecret") or "").strip()
    if not cid or not csec:
        raise RuntimeError("Client ID ve Client Secret gerekli.")

    data = _post_form(
        OAUTH_TOKEN_URL,
        {
            "grant_type": "client_credentials",
            "client_id": cid,
            "client_secret": csec,
        },
    )
    access = str(data.get("access_token") or "")
    if not access:
        raise RuntimeError("OAuth2 yanitinda access_token yok.")
    expires_in = int(data.get("expires_in") or 3600)
    cfg["accessToken"] = access
    cfg["refreshToken"] = ""
    cfg["expiresAtMs"] = int((time.time() + expires_in) * 1000)
    cfg["isUserAuth"] = False
    cfg["username"] = ""
    save_config(cfg)
    return cfg


def refresh_token_if_possible(cfg: dict[str, Any]) -> dict[str, Any]:
    cid = str(cfg.get("clientId") or "").strip()
    csec = str(cfg.get("clientSecret") or "").strip()
    rtok = str(cfg.get("refreshToken") or "").strip()
    if cfg.get("isUserAuth") and rtok and cid and csec:
        data = _post_form(
            OAUTH_TOKEN_URL,
            {
                "grant_type": "refresh_token",
                "client_id": cid,
                "client_secret": csec,
                "refresh_token": rtok,
            },
        )
        expires_in = int(data.get("expires_in") or 3600)
        cfg["accessToken"] = str(data.get("access_token") or "")
        cfg["refreshToken"] = str(data.get("refresh_token") or rtok)
        cfg["expiresAtMs"] = int((time.time() + expires_in) * 1000)
        cfg["isUserAuth"] = True
        save_config(cfg)
        return cfg
    return authenticate_client_credentials(cfg)


def exchange_code(
    cfg: dict[str, Any],
    code: str,
    redirect_uri: str,
    code_verifier: str = "",
) -> dict[str, Any]:
    cid = str(cfg.get("clientId") or "").strip()
    csec = str(cfg.get("clientSecret") or "").strip()
    if not cid or not csec:
        raise RuntimeError("Client ID ve Client Secret kayitli degil.")

    fields = {
        "grant_type": "authorization_code",
        "client_id": cid,
        "client_secret": csec,
        "code": code.strip(),
        "redirect_uri": redirect_uri,
    }
    if code_verifier:
        fields["code_verifier"] = code_verifier

    data = _post_form(OAUTH_TOKEN_URL, fields)
    expires_in = int(data.get("expires_in") or 3600)
    access = str(data.get("access_token") or "")
    refresh = str(data.get("refresh_token") or "")
    cfg["accessToken"] = access
    cfg["refreshToken"] = refresh
    cfg["expiresAtMs"] = int((time.time() + expires_in) * 1000)
    cfg["isUserAuth"] = True
    try:
        who = _get_json(f"{API_BASE}/user/whoami?access_token={urllib.parse.quote(access)}")
        cfg["username"] = str(who.get("username") or "")
    except Exception:
        cfg["username"] = ""
    save_config(cfg)
    return cfg


def build_status(cfg: dict[str, Any]) -> dict[str, Any]:
    exp_ms = int(cfg.get("expiresAtMs") or 0)
    now_ms = int(time.time() * 1000)
    has_token = bool(cfg.get("accessToken"))
    return {
        "ok": True,
        "server": "da-lite-server",
        "port": PORT,
        "hasClientKeys": bool(cfg.get("clientId") and cfg.get("clientSecret")),
        "hasToken": has_token,
        "tokenValid": has_token and exp_ms > (now_ms + 60_000),
        "isUserAuth": bool(cfg.get("isUserAuth")),
        "expiresAtMs": exp_ms,
        "username": str(cfg.get("username") or ""),
    }


def render_dashboard(cfg: dict[str, Any], base_url: str, message: str = "", error: str = "") -> str:
    st = build_status(cfg)
    cid = html.escape(str(cfg.get("clientId") or ""))
    has_secret = bool(cfg.get("clientSecret"))
    redirect_uri = html.escape(f"{PUBLIC_BASE or base_url}/oauth/callback")
    badge_color = "#05CC47" if st["tokenValid"] else "#f59e0b" if st["hasToken"] else "#6b7280"
    badge_text = (
        f"Bağlı ({'Kullanıcı: ' + html.escape(st['username']) if st['isUserAuth'] and st['username'] else 'Kullanıcı OAuth2' if st['isUserAuth'] else 'App-only Client Credentials'})"
        if st["tokenValid"]
        else "Token süresi doldu"
        if st["hasToken"]
        else "Yapılandırılmadı"
    )
    msg_html = f'<div class="alert ok">{html.escape(message)}</div>' if message else ""
    err_html = f'<div class="alert err">{html.escape(error)}</div>' if error else ""

    return f"""<!doctype html>
<html lang="tr">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>DA Lite Server</title>
<style>
  :root {{ --bg:#080a09; --card:#111613; --border:#232e27; --green:#05cc47; --text:#eef4f0; --muted:#8fa096; --err:#ff5a5f; }}
  * {{ box-sizing:border-box; }}
  body {{ margin:0; font-family:system-ui,-apple-system,sans-serif; background:var(--bg); color:var(--text); display:flex; justify-content:center; padding:24px 16px; }}
  .wrap {{ width:100%; max-width:520px; }}
  .card {{ background:var(--card); border:1px solid var(--border); border-radius:16px; padding:20px; margin-bottom:14px; }}
  h1 {{ margin:0 0 6px; font-size:22px; display:flex; align-items:center; gap:8px; }}
  .dot {{ width:10px; height:10px; border-radius:50%; background:{badge_color}; display:inline-block; }}
  .sub {{ color:var(--muted); font-size:13px; margin:0 0 12px; }}
  label {{ display:block; font-size:12px; color:var(--muted); margin:10px 0 4px; }}
  input {{ width:100%; padding:10px 12px; border-radius:10px; border:1px solid var(--border); background:#0b0f0d; color:var(--text); font-size:14px; }}
  button, a.btn {{ display:inline-flex; align-items:center; justify-content:center; padding:10px 14px; border-radius:999px; border:1px solid var(--border); background:#18201b; color:var(--text); text-decoration:none; font-size:13px; font-weight:600; cursor:pointer; }}
  button.primary, a.btn.primary {{ background:var(--green); color:#000; border-color:var(--green); }}
  .row {{ display:flex; flex-wrap:wrap; gap:8px; margin-top:14px; }}
  code {{ background:#0b0f0d; padding:2px 6px; border-radius:6px; font-size:12px; color:#8ef5ae; word-break:break-all; }}
  .alert {{ padding:10px 12px; border-radius:10px; font-size:13px; margin-bottom:12px; }}
  .alert.ok {{ background:#0c2d18; border:1px solid #1f6b39; color:#a4f9be; }}
  .alert.err {{ background:#2e1214; border:1px solid #6e2328; color:#ffb3b5; }}
</style>
</head>
<body>
<div class="wrap">
  <div class="card">
    <h1><span class="dot"></span> DA Lite Server</h1>
    <p class="sub">{badge_text}</p>
    {msg_html}{err_html}
    <p class="sub" style="margin-bottom:4px">Wear OS Sync API: <code>{html.escape(base_url)}/api/auth</code></p>
    <p class="sub" style="margin-bottom:0">OAuth2 Redirect URI: <code>{redirect_uri}</code></p>
  </div>

  <div class="card">
    <form method="post" action="/ui/save">
      <label>Client ID</label>
      <input name="clientId" value="{cid}" placeholder="DeviantArt App Client ID" required>
      <label>Client Secret {'(kayıtlı — değiştirmek için yeni yaz)' if has_secret else ''}</label>
      <input name="clientSecret" type="password" placeholder="{'••••••••' if has_secret else 'DeviantArt App Client Secret'}">
      <div class="row">
        <button class="primary" type="submit">Kaydet &amp; Bağlan</button>
        <a class="btn" href="/oauth/start">DeviantArt ile Kullanıcı Girişi</a>
      </div>
    </form>
  </div>

  <div class="card">
    <p class="sub" style="margin-top:0">Hızlı İşlemler</p>
    <div class="row" style="margin-top:0">
      <form method="post" action="/ui/refresh" style="margin:0"><button type="submit">Token Yenile</button></form>
      <a class="btn" href="/api/status">API Status JSON</a>
    </div>
  </div>
</div>
</body>
</html>"""


class DaLiteHandler(BaseHTTPRequestHandler):
    def log_message(self, format: str, *args: Any) -> None:
        print(f"[da-lite] {self.address_string()} - {format % args}", flush=True)

    def _is_external_request(self) -> bool:
        """True when request arrived through Cloudflare Tunnel or a public proxy."""
        if self.headers.get("CF-Connecting-IP") or self.headers.get("CF-Ray"):
            return True
        xff = (self.headers.get("X-Forwarded-For") or "").split(",")[0].strip()
        if xff and not (
            xff.startswith("127.")
            or xff.startswith("192.168.")
            or xff.startswith("10.")
            or xff.startswith("172.")
            or xff == "::1"
        ):
            return True
        return False

    def _deny_external_login(self) -> bool:
        if self._is_external_request():
            self._send_json(
                {
                    "ok": False,
                    "error": "local_only",
                    "message": "Login ve ayarlar sadece yerel agdan (http://YOUR_SERVER_IP:8767) erisilebilir.",
                },
                status=403,
            )
            return True
        return False

    def _base_url(self) -> str:
        if PUBLIC_BASE and self._is_external_request():
            return PUBLIC_BASE
        host = self.headers.get("Host") or f"127.0.0.1:{PORT}"
        return f"http://{host}"

    def _send_json(self, payload: dict[str, Any], status: int = 200) -> None:
        body = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Access-Control-Allow-Headers", "Content-Type")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def _send_html(self, body_str: str, status: int = 200) -> None:
        body = body_str.encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def _read_body(self) -> str:
        length = int(self.headers.get("Content-Length") or "0")
        if length <= 0:
            return ""
        return self.rfile.read(length).decode("utf-8", errors="replace")

    def do_OPTIONS(self) -> None:
        self.send_response(204)
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
        self.send_header("Access-Control-Allow-Headers", "Content-Type")
        self.end_headers()

    def do_GET(self) -> None:
        parsed = urllib.parse.urlparse(self.path)
        path = parsed.path
        qs = urllib.parse.parse_qs(parsed.query)
        cfg = load_config()

        if path == "/" or path == "/index.html":
            if self._deny_external_login():
                return
            self._send_html(render_dashboard(cfg, self._base_url()))
            return

        if path == "/health" or path == "/api/status":
            self._send_json(build_status(cfg))
            return

        if path == "/api/auth":
            if cfg.get("clientId") and cfg.get("clientSecret") and not build_status(cfg)["tokenValid"]:
                try:
                    cfg = refresh_token_if_possible(cfg)
                except Exception as e:
                    self._send_json({"ok": False, "error": str(e)}, status=502)
                    return
            self._send_json({
                "ok": True,
                "clientId": str(cfg.get("clientId") or ""),
                "clientSecret": str(cfg.get("clientSecret") or ""),
                "accessToken": str(cfg.get("accessToken") or ""),
                "refreshToken": str(cfg.get("refreshToken") or ""),
                "expiresAtMs": int(cfg.get("expiresAtMs") or 0),
                "isUserAuth": bool(cfg.get("isUserAuth")),
                "username": str(cfg.get("username") or ""),
            })
            return

        if path == "/oauth/start":
            if self._deny_external_login():
                return
            cid = str(cfg.get("clientId") or "").strip()
            if not cid:
                self._send_html(render_dashboard(cfg, self._base_url(), error="Önce Client ID ve Client Secret kaydet."), status=400)
                return
            # Always use PUBLIC_BASE HTTPS redirect_uri (DeviantArt requires HTTPS)
            cb_base = PUBLIC_BASE if PUBLIC_BASE else self._base_url()
            redirect_uri = f"{cb_base}/oauth/callback"
            now = time.time()
            for k in [k for k, v in PENDING_OAUTH_STATES.items() if v[0] < now]:
                PENDING_OAUTH_STATES.pop(k, None)
            state = secrets.token_urlsafe(18)
            code_verifier = secrets.token_urlsafe(48)
            digest = hashlib.sha256(code_verifier.encode("ascii")).digest()
            code_challenge = base64.urlsafe_b64encode(digest).rstrip(b"=").decode("ascii")
            PENDING_OAUTH_STATES[state] = (now + 600, code_verifier)
            params = urllib.parse.urlencode({
                "response_type": "code",
                "client_id": cid,
                "redirect_uri": redirect_uri,
                "scope": "browse user collection",
                "state": state,
                "code_challenge": code_challenge,
                "code_challenge_method": "S256",
            })
            self.send_response(302)
            self.send_header("Location", f"{OAUTH_AUTHORIZE_URL}?{params}")
            self.end_headers()
            return

        if path == "/oauth/callback":
            err = (qs.get("error_description") or qs.get("error") or [""])[0]
            if err:
                self._send_json({"ok": False, "error": err}, status=400)
                return
            code = (qs.get("code") or [""])[0]
            state = (qs.get("state") or [""])[0]
            pending = PENDING_OAUTH_STATES.pop(state, None) if state else None
            if not state or pending is None or pending[0] < time.time():
                self._send_json(
                    {
                        "ok": False,
                        "error": "invalid_state",
                        "message": "OAuth2 girisini once yerel panelden (http://YOUR_SERVER_IP:8767) baslatin.",
                    },
                    status=403,
                )
                return
            if not code:
                self._send_json({"ok": False, "error": "missing_code"}, status=400)
                return
            cb_base = PUBLIC_BASE if PUBLIC_BASE else self._base_url()
            try:
                cfg = exchange_code(cfg, code, f"{cb_base}/oauth/callback", code_verifier=pending[1])
                if self._is_external_request():
                    self._send_html(
                        "<!doctype html><meta charset=utf-8><body style='background:#080a09;color:#eef4f0;font-family:system-ui;padding:32px;text-align:center'>"
                        "<h2 style='color:#05cc47'>Bağlandı ✓</h2>"
                        "<p>DeviantArt hesabı kaydedildi. Bu sekmeyi kapatıp yerel panele (YOUR_SERVER_IP:8767) veya saate dönebilirsin.</p></body>"
                    )
                else:
                    self._send_html(render_dashboard(cfg, self._base_url(), message="DeviantArt kullanıcı hesabı bağlandı!"))
            except Exception as e:
                self._send_json({"ok": False, "error": str(e)}, status=502)
            return

        self._send_json({"ok": False, "error": "not_found"}, status=404)

    def do_POST(self) -> None:
        parsed = urllib.parse.urlparse(self.path)
        path = parsed.path
        cfg = load_config()
        raw = self._read_body()

        if path == "/ui/save":
            if self._deny_external_login():
                return
            form = urllib.parse.parse_qs(raw)
            cid = (form.get("clientId") or [""])[0].strip()
            csec = (form.get("clientSecret") or [""])[0].strip()
            if cid:
                cfg["clientId"] = cid
            if csec:
                cfg["clientSecret"] = csec
            save_config(cfg)
            try:
                cfg = authenticate_client_credentials(cfg)
                self._send_html(render_dashboard(cfg, self._base_url(), message="Kaydedildi ve OAuth2 token alındı."))
            except Exception as e:
                self._send_html(render_dashboard(cfg, self._base_url(), error=str(e)), status=400)
            return

        if path == "/ui/refresh":
            if self._deny_external_login():
                return
            try:
                cfg = refresh_token_if_possible(cfg)
                self._send_html(render_dashboard(cfg, self._base_url(), message="Token yenilendi."))
            except Exception as e:
                self._send_html(render_dashboard(cfg, self._base_url(), error=str(e)), status=502)
            return

        if path == "/api/config":
            if self._deny_external_login():
                return
            try:
                payload = json.loads(raw or "{}")
            except Exception:
                self._send_json({"ok": False, "error": "invalid_json"}, status=400)
                return
            for k in ("clientId", "clientSecret", "accessToken", "refreshToken"):
                if k in payload and str(payload[k]).strip():
                    cfg[k] = str(payload[k]).strip()
            if "expiresAtMs" in payload:
                cfg["expiresAtMs"] = int(payload["expiresAtMs"])
            if "isUserAuth" in payload:
                cfg["isUserAuth"] = bool(payload["isUserAuth"])
            save_config(cfg)
            if not cfg.get("accessToken") and cfg.get("clientId") and cfg.get("clientSecret"):
                try:
                    cfg = authenticate_client_credentials(cfg)
                except Exception as e:
                    self._send_json({"ok": False, "error": str(e)}, status=502)
                    return
            self._send_json(build_status(cfg))
            return

        if path == "/api/token/refresh":
            try:
                cfg = refresh_token_if_possible(cfg)
                self._send_json(build_status(cfg))
            except Exception as e:
                self._send_json({"ok": False, "error": str(e)}, status=502)
            return

        self._send_json({"ok": False, "error": "not_found"}, status=404)


def main() -> None:
    DATA_DIR.mkdir(parents=True, exist_ok=True)
    server = ThreadingHTTPServer((HOST, PORT), DaLiteHandler)
    print(f"[da-lite] Listening on http://{HOST}:{PORT}", flush=True)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()


if __name__ == "__main__":
    main()
