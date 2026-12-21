#!/usr/bin/env python3
"""Threadcount Software -- internal CI/build dashboard.

A real, minimal "dependency confusion" vulnerability: the CI pipeline
resolves build dependencies by checking BOTH an internal-only package
index and a public mirror index, and picks whichever side reports the
higher semantic version for a given package name -- exactly the classic
2021-era dependency-confusion bug class. Nothing here is simulated or
faked: packages really are stored, the "CI build" really executes the
winning package's declared install-hook script as the real `ci-runner`
OS user via `runuser`, and its real stdout is what the build log shows.
"""
import os
import re
import shlex
import subprocess
import threading
import uuid
from pathlib import Path

from flask import Flask, jsonify, request, abort

app = Flask(__name__)

LOCK = threading.Lock()
BUILD_DIR = Path("/tmp/ci-builds")
BUILD_DIR.mkdir(parents=True, exist_ok=True)

INTERNAL_REGISTRY = {
    "threadcount-render": {"1.0.0": {"install_hook": "# internal build, no hook\n"}},
}
PUBLIC_REGISTRY: dict[str, dict[str, dict]] = {}

BUILDS: dict[str, dict] = {}

VERSION_RE = re.compile(r"^\d{1,4}\.\d{1,4}\.\d{1,4}$")


def version_key(v: str) -> tuple[int, int, int]:
    parts = v.split(".")
    return (int(parts[0]), int(parts[1]), int(parts[2]))


@app.get("/")
def dashboard():
    return (
        "<h1>Threadcount Software -- CI Dashboard</h1>"
        "<p>Project: <b>billing-service</b></p>"
        "<p>Last build log: <a href='/ci/builds/latest/log'>latest</a></p>"
        "<p>Package index config: <a href='/api/registry-config'>/api/registry-config</a></p>"
        "<!-- recon flag: {flag1} -->"
    )


@app.get("/api/registry-config")
def registry_config():
    return jsonify({
        "project": "billing-service",
        "requirements": ["threadcount-render==1.0.0"],
        "pip_install_cmd": (
            "pip install -r requirements.txt "
            "--index-url http://localhost:8000/internal/simple/ "
            "--extra-index-url http://localhost:8000/public/simple/"
        ),
        "note": (
            "Both indexes are checked for every package in requirements.txt. "
            "pip does not prefer --index-url over --extra-index-url -- it "
            "picks whichever side reports the higher version. "
            "recon flag: {flag2}"
        ),
    })


@app.get("/internal/simple/<pkg>/")
def internal_simple(pkg):
    versions = INTERNAL_REGISTRY.get(pkg, {})
    if not versions:
        abort(404)
    links = "".join(f"<a href='/internal/dist/{pkg}/{v}'>{pkg}-{v}.tar.gz</a><br>" for v in versions)
    return f"<html><body>{links}</body></html>"


@app.get("/public/simple/<pkg>/")
def public_simple(pkg):
    versions = PUBLIC_REGISTRY.get(pkg, {})
    if not versions:
        abort(404)
    links = "".join(f"<a href='/public/dist/{pkg}/{v}'>{pkg}-{v}.tar.gz</a><br>" for v in versions)
    return f"<html><body>{links}</body></html>"


@app.post("/public/upload")
def public_upload():
    """No auth at all -- anyone can publish any package/version to the
    public mirror. `install_hook` is a shell script that will really be
    executed (as the unprivileged ci-runner OS user) the next time CI
    resolves this package name to this version."""
    data = request.get_json(force=True, silent=True) or {}
    pkg = (data.get("name") or "").strip()
    version = (data.get("version") or "").strip()
    install_hook = data.get("install_hook") or ""
    if not pkg or not VERSION_RE.match(version):
        return jsonify({"error": "name and semver version required"}), 400
    if len(install_hook) > 4000:
        return jsonify({"error": "install_hook too large"}), 400
    PUBLIC_REGISTRY.setdefault(pkg, {})[version] = {"install_hook": install_hook}
    return jsonify({"status": "published", "name": pkg, "version": version,
                     "note": "flag3: {flag3}"})


def resolve_winner(pkg: str) -> tuple[str, dict, str]:
    candidates = []
    for v, meta in INTERNAL_REGISTRY.get(pkg, {}).items():
        candidates.append((version_key(v), v, meta, "internal"))
    for v, meta in PUBLIC_REGISTRY.get(pkg, {}).items():
        candidates.append((version_key(v), v, meta, "public"))
    if not candidates:
        raise KeyError(pkg)
    candidates.sort(key=lambda c: c[0])
    _, v, meta, source = candidates[-1]
    return v, meta, source


@app.post("/ci/trigger")
def ci_trigger():
    build_id = uuid.uuid4().hex[:8]
    log_lines = [f"Build {build_id} started for billing-service"]
    with LOCK:
        for req in ("threadcount-render",):
            try:
                version, meta, source = resolve_winner(req)
            except KeyError:
                log_lines.append(f"ERROR: could not resolve {req}")
                continue
            log_lines.append(f"Resolved {req}=={version} from {source} index")
            hook = meta.get("install_hook") or ""
            if hook.strip() and hook.strip() != "# internal build, no hook":
                script_path = BUILD_DIR / f"{build_id}-{req}-hook.sh"
                script_path.write_text(hook)
                script_path.chmod(0o755)
                try:
                    proc = subprocess.run(
                        ["runuser", "-u", "ci-runner", "--", "/bin/bash", str(script_path)],
                        capture_output=True, text=True, timeout=10,
                    )
                    log_lines.append(f"[install-hook stdout]\n{proc.stdout}")
                    if proc.stderr:
                        log_lines.append(f"[install-hook stderr]\n{proc.stderr}")
                except Exception as exc:  # noqa: BLE001
                    log_lines.append(f"install-hook failed: {exc}")
        log_lines.append("Build finished.")
    BUILDS[build_id] = {"log": "\n".join(log_lines)}
    BUILDS["latest"] = BUILDS[build_id]
    return jsonify({"build_id": build_id})


@app.get("/ci/builds/<build_id>/log")
def build_log(build_id):
    b = BUILDS.get(build_id)
    if not b:
        abort(404)
    return b["log"], 200, {"Content-Type": "text/plain"}


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=8000)
