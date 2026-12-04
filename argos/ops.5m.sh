#!/usr/bin/env python3
"""Argos: minimal OPS panel (failed units, disk, load, RAM, updates)."""

import json
import os
import shutil
import subprocess
import time
from pathlib import Path

CACHE = Path(os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache") / "argos" / "ops.json"
UPDATE_TTL = 3600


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


def failed_units():
    try:
        proc = subprocess.run(
            ["systemctl", "--failed", "--no-legend", "--plain"],
            capture_output=True, text=True, timeout=5,
        )
        names = []
        for line in proc.stdout.splitlines():
            line = line.strip()
            if not line:
                continue
            unit = line.split()[0]
            if unit.endswith(".service") or "." in unit:
                names.append(unit)
        return names
    except Exception:
        return []


def disk_state():
    usage = shutil.disk_usage("/")
    percent = usage.used * 100.0 / usage.total if usage.total else 0
    return percent, usage.free


def memory_state():
    info = {}
    try:
        for line in Path("/proc/meminfo").read_text().splitlines():
            key, value = line.split(":", 1)
            info[key] = int(value.strip().split()[0])
        total = info.get("MemTotal", 0) / 1024 / 1024
        available = info.get("MemAvailable", info.get("MemFree", 0)) / 1024 / 1024
        return total, total - available
    except Exception:
        return 0.0, 0.0


def updates_state(cache):
    now = time.time()
    previous = cache.get("updates") or {}
    if now - float(previous.get("checked", 0) or 0) < UPDATE_TTL:
        return previous

    result = {"checked": now, "count": None, "error": ""}
    try:
        proc = subprocess.run(
            ["dnf", "-C", "-q", "check-update"],
            capture_output=True, text=True, timeout=12,
        )
        count = 0
        for line in proc.stdout.splitlines():
            line = line.strip()
            if not line:
                continue
            if line.lower().startswith(("upgrades", "obsoleting", "security")):
                continue
            if len(line.split()) >= 3:
                count += 1
        result["count"] = count
    except Exception as exc:
        result["error"] = type(exc).__name__
    return result


def reboot_required():
    for path in ("/run/reboot-required", "/var/run/reboot-required"):
        if Path(path).exists():
            return True
    return False


def main():
    cache = load_cache()
    failed = failed_units()
    disk_percent, disk_free = disk_state()
    mem_total, mem_used = memory_state()
    load = os.getloadavg()[0]
    cpus = os.cpu_count() or 0
    updates = updates_state(cache)
    cache["updates"] = updates
    save_cache(cache)
    reboot = reboot_required()

    count = updates.get("count")
    issues = 0
    warnings = 0
    if failed:
        issues += 1
    if disk_percent >= 90:
        issues += 1
    elif disk_percent >= 80:
        warnings += 1
    if count:
        warnings += 1
    if reboot:
        warnings += 1

    color = "#e74c3c" if issues else ("#f5a623" if warnings else "#8ab4f8")

    print(f"OPS | color={color}")
    print("---")
    print("Система")
    print(f"Failed units: {len(failed)}")
    for unit in failed[:3]:
        print(unit)
    print(f"Диск /: {disk_percent:.0f}% · {disk_free / 1024**3:.0f} GB свободно")
    print(f"Load: {load:.2f} / {cpus} CPU")
    if mem_total:
        print(f"RAM: {mem_used:.1f} / {mem_total:.1f} GB")
    print("---")
    print("Обновления")
    if count is None:
        print("Пакеты: н/д" + (f" ({updates.get('error')})" if updates.get("error") else ""))
    else:
        print(f"Пакеты: {count}")
    print(f"Reboot: {'да' if reboot else 'нет'}")
    print("---")
    print("Обновить | refresh=true")


if __name__ == "__main__":
    main()
