#!/usr/bin/env python3
"""Argos panel: OpenCode Go limits + local usage.

Reads the OpenCode Go key from the local OpenCode stores, asks the public
usage endpoint for the rolling/weekly/monthly meters, and shows today's local
tokens/cost from `opencode stats`. The key is never printed.
"""

import hashlib
import json
import os
import shutil
import sqlite3
import subprocess
import time
import urllib.request
from datetime import datetime
from pathlib import Path

API = "https://opencode.ai/zen/go/v1/usage"
DATA = Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local" / "share")
CACHE = Path(os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache") / "opencode-go-argos.json"
AUTH = DATA / "opencode" / "auth.json"
DB = DATA / "opencode" / "opencode.db"
OPENCODE = shutil.which("opencode") or str(Path.home() / ".opencode" / "bin" / "opencode")

# False: top bar is always "OC GO", numbers only in the dropdown.
# True: top bar is "OC GO 004%" with a fixed-width weekly number.
SHOW_PERCENT = False


def read_token():
    try:
        data = json.loads(AUTH.read_text())
    except Exception:
        data = {}
    for name in ("opencode-go", "opencode"):
        value = data.get(name)
        if isinstance(value, dict) and value.get("key"):
            return str(value["key"]).strip()
        if isinstance(value, str) and value.strip():
            return value.strip()

    try:
        db = sqlite3.connect(DB.resolve().as_uri() + "?mode=ro", uri=True, timeout=2)
        try:
            rows = db.execute(
                "SELECT value FROM credential WHERE active = 1 "
                "AND integration_id IN ('opencode-go', 'opencode') "
                "ORDER BY integration_id = 'opencode-go' DESC, time_updated DESC"
            )
            for (raw,) in rows:
                try:
                    value = json.loads(raw)
                except Exception:
                    continue
                if value.get("type") == "key" and value.get("key"):
                    return str(value["key"]).strip()
        finally:
            db.close()
    except Exception:
        pass
    return ""


def fetch_limits(token):
    request = urllib.request.Request(
        API,
        headers={
            "Authorization": "Bearer " + token,
            "Accept": "application/json",
            "User-Agent": "opencode-go-argos/1.0",
        },
    )
    with urllib.request.urlopen(request, timeout=10) as response:
        return json.load(response)


def parse_limits(payload):
    usage = payload.get("usage") if isinstance(payload, dict) else {}
    usage = usage if isinstance(usage, dict) else {}
    result = {}
    for name in ("rolling", "weekly", "monthly"):
        window = usage.get(name) if isinstance(usage.get(name), dict) else {}
        try:
            percent = float(window.get("percent", 0))
        except (TypeError, ValueError):
            percent = 0.0
        result[name] = {
            "percent": max(0.0, min(100.0, percent)),
            "resetsAt": window.get("resetsAt") or "",
        }
    return result


def fmt_reset(value, date_only=False):
    if not value:
        return ""
    try:
        moment = datetime.fromisoformat(str(value).replace("Z", "+00:00")).astimezone()
    except ValueError:
        return ""
    return moment.strftime("%d.%m") if date_only else moment.strftime("%H:%M")


def plural(number, one, few, many):
    number = abs(int(number))
    if number % 10 == 1 and number % 100 != 11:
        return one
    if 2 <= number % 10 <= 4 and not 12 <= number % 100 <= 14:
        return few
    return many


def local_stats():
    try:
        proc = subprocess.run(
            [OPENCODE, "stats", "--json", "--days", "0"],
            capture_output=True,
            text=True,
            timeout=20,
        )
        data = json.loads(proc.stdout)
        tokens = data.get("tokens") or {}
        total = sum(int(tokens.get(k, 0) or 0) for k in ("input", "output", "reasoning"))
        return int(data.get("prompts", 0) or 0), total, float(data.get("cost", 0) or 0)
    except Exception:
        return None


def main():
    token = read_token()
    if not token:
        print("OC GO | color=#888888")
        print("---")
        print("OpenCode Go")
        print("Ключ не найден. Выполните `opencode auth login`.")
        return

    token_fp = hashlib.sha256(token.encode()).hexdigest()[:12]
    limits = None
    fetched = 0.0
    try:
        cache = json.loads(CACHE.read_text())
        if cache.get("token_fp") == token_fp:
            limits = cache.get("limits")
            fetched = float(cache.get("fetched", 0) or 0)
    except Exception:
        pass

    error = ""
    if not limits or time.time() - fetched > 240:
        try:
            limits = parse_limits(fetch_limits(token))
            fetched = time.time()
            CACHE.parent.mkdir(parents=True, exist_ok=True)
            CACHE.write_text(json.dumps({"limits": limits, "fetched": fetched, "token_fp": token_fp}))
        except Exception as exc:
            error = type(exc).__name__

    if not limits:
        print("OC GO | color=#888888")
        print("---")
        print("OpenCode Go")
        print("Лимиты недоступны" + (f": {error}" if error else "."))
        print("---")
        print("Обновить | refresh=true")
        return

    rolling = limits.get("rolling", {})
    weekly = limits.get("weekly", {})
    monthly = limits.get("monthly", {})
    maximum = max(rolling.get("percent", 0), weekly.get("percent", 0), monthly.get("percent", 0))
    color = "#8ab4f8" if maximum < 70 else ("#f5a623" if maximum < 90 else "#e74c3c")

    if SHOW_PERCENT:
        print(f"OC GO {weekly.get('percent', 0):03.0f}% | color={color}")
    else:
        print(f"OC GO | color={color}")
    print("---")
    print("OpenCode Go")
    print(f"5 часов: {rolling.get('percent', 0):.0f}% · до {fmt_reset(rolling.get('resetsAt'))}")
    print(f"Неделя: {weekly.get('percent', 0):.0f}% · до {fmt_reset(weekly.get('resetsAt'))}")
    print(f"Месяц: {monthly.get('percent', 0):.0f}% · до {fmt_reset(monthly.get('resetsAt'), True)}")

    stats = local_stats()
    if stats:
        prompts, total, cost = stats
        print("---")
        print(f"Сегодня: {prompts} {plural(prompts, 'запрос', 'запроса', 'запросов')} · {total / 1_000_000:.2f}M токенов · ${cost:.2f}")

    stamp = datetime.fromtimestamp(fetched).strftime("%H:%M")
    print(f"Обновлено: {stamp}" + (" (кэш)" if error else ""))
    print("Обновить | refresh=true")


if __name__ == "__main__":
    main()
