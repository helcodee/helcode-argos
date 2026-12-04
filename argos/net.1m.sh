#!/usr/bin/env python3
"""Argos: minimal NET panel (Tailscale, Deb, site certificate)."""

import json
import os
import socket
import ssl
import subprocess
import time
import urllib.request
from datetime import datetime, timezone
from pathlib import Path

CACHE = Path(os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache") / "argos" / "net.json"
CONFIG = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config") / "helcode" / "argos.env"
TAILSCALE = "tailscale"


def setting(name, default):
    if os.environ.get(name):
        return os.environ[name]
    try:
        for line in CONFIG.read_text(encoding="utf-8").splitlines():
            line = line.strip()
            if not line or line.startswith("#") or "=" not in line:
                continue
            key, value = line.split("=", 1)
            if key.strip() == name:
                return value.strip().strip('"').strip("'")
    except Exception:
        pass
    return default


DEB_HOST = setting("HELCODE_DEB_HOST", "100.64.0.1")
try:
    DEB_PORT = int(setting("HELCODE_DEB_PORT", "22"))
except ValueError:
    DEB_PORT = 22
SITE = setting("HELCODE_SITE", "example.com")
SITE_TTL = 6 * 3600
SITE_ERROR_TTL = 10 * 60


def load_cache():
    try:
        return json.loads(CACHE.read_text())
    except Exception:
        return {}


def save_cache(data):
    try:
        CACHE.parent.mkdir(parents=True, exist_ok=True)
        CACHE.write_text(json.dumps(data))
    except Exception:
        pass


def tailscale_state():
    try:
        proc = subprocess.run(
            [TAILSCALE, "status", "--json"],
            capture_output=True, text=True, timeout=8,
        )
        data = json.loads(proc.stdout)
    except Exception:
        return {"state": "down", "deb": None}

    deb = None
    for peer in (data.get("Peer") or {}).values():
        name = str(peer.get("HostName") or "").lower()
        dns = str(peer.get("DNSName") or "").lower()
        if name == "debserver" or dns.startswith("debserver."):
            deb = {
                "online": bool(peer.get("Online")),
                "relay": peer.get("Relay") or "",
                "direct": bool(peer.get("CurAddr")),
            }
            break
    return {"state": data.get("BackendState") or "unknown", "deb": deb}


def tcp_ok(host, port, timeout=3):
    try:
        with socket.create_connection((host, port), timeout=timeout):
            return True
    except Exception:
        return False


def site_state(cache):
    now = time.time()
    previous = cache.get("site") or {}
    if now - float(previous.get("checked", 0) or 0) < float(previous.get("ttl", 0) or 0):
        return previous

    result = {"checked": now, "ttl": SITE_ERROR_TTL, "code": 0, "days": None, "error": ""}
    try:
        context = ssl.create_default_context()
        with socket.create_connection((SITE, 443), timeout=6) as raw:
            with context.wrap_socket(raw, server_hostname=SITE) as tls:
                cert = tls.getpeercert()
        expires = ssl.cert_time_to_seconds(cert["notAfter"])
        result["days"] = int((expires - now) / 86400)

        opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
        request = urllib.request.Request(
            "https://" + SITE + "/",
            headers={"User-Agent": "argos-net/1.0"},
        )
        with opener.open(request, timeout=6) as response:
            result["code"] = response.status
        result["ttl"] = SITE_TTL
    except Exception as exc:
        result["error"] = type(exc).__name__
    return result


def main():
    cache = load_cache()
    ts = tailscale_state()
    deb = ts.get("deb")
    site = site_state(cache)
    cache["site"] = site
    save_cache(cache)

    deb_ok = bool(deb and deb.get("online") and tcp_ok(DEB_HOST, DEB_PORT))
    site_ok = site.get("code") == 200
    cert_days = site.get("days")

    issues = 0
    warnings = 0
    if ts.get("state") != "Running":
        issues += 1
    if not deb_ok:
        issues += 1
    elif deb and not deb.get("direct"):
        warnings += 1
    if not site_ok:
        issues += 1
    if cert_days is not None:
        if cert_days < 14:
            issues += 1
        elif cert_days < 30:
            warnings += 1

    color = "#e74c3c" if issues else ("#f5a623" if warnings else "#8ab4f8")

    print(f"NET | color={color}")
    print("---")
    print("Tailscale")
    print(f"Состояние: {ts.get('state', 'unknown')}")
    if deb:
        route = "direct" if deb.get("direct") else f"relay {deb.get('relay') or '?'}"
        print(f"Deb: {'online' if deb.get('online') else 'offline'} · {route}")
    else:
        print("Deb: не найден в tailnet")
    print("---")
    print("Связь")
    print(f"Deb SSH: {'ok' if deb_ok else 'fail'} · {DEB_HOST}:{DEB_PORT}")
    if site_ok:
        days = f"{cert_days} дн." if cert_days is not None else "?"
        print(f"{SITE}: {site.get('code')} · сертификат {days}")
    else:
        reason = site.get("error") or "недоступен"
        print(f"{SITE}: {reason}")
    print("---")
    print("Обновить | refresh=true")


if __name__ == "__main__":
    main()
