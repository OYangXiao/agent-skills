#!/usr/bin/env python3
"""Synchronize versioned, standalone Harness Agent skills.

Local install/update compares version.json. It never infers versions from file mtimes:
Git and ZIP transports do not preserve those timestamps reliably.
"""
import argparse, hashlib, json, os, shutil, stat, subprocess, tempfile
from datetime import datetime, timezone
from pathlib import Path
from urllib.request import Request, urlopen

def read_version(root):
    p=Path(root)/"version.json"
    return json.loads(p.read_text()) if p.exists() else None

def files(root):
    return sorted(str(p.relative_to(root)) for p in root.rglob("*") if p.is_file() and "__pycache__" not in p.parts and p.name != "version.json")

def digest(root):
    h=hashlib.sha256()
    for rel in files(root):
        h.update(rel.encode()); h.update(b"\0"); h.update((root/rel).read_bytes()); h.update(b"\0")
    return h.hexdigest()

def install_local(source, target):
    source=Path(source).resolve(); target=Path(target).resolve()
    incoming=read_version(source)
    if not incoming: raise SystemExit("source must contain version.json")
    existing=read_version(target)
    if existing:
        print(f"Installed: {existing['version']} ({existing['id']})")
    if existing and existing.get("id")!=incoming.get("id"):
        raise SystemExit("refusing to replace a different agent id")
    if existing and existing.get("version")==incoming.get("version") and existing.get("contentSha256")==digest(source):
        print("Already up to date"); return
    if target.exists():
        backup=target.with_name(target.name+".backup")
        if backup.exists(): shutil.rmtree(backup)
        shutil.copytree(target,backup)
    if target.exists(): shutil.rmtree(target)
    shutil.copytree(source,target)
    print(f"Installed {incoming['id']} {incoming['version']} → {target}")

def github_install(repo, target, ref="main"):
    if not shutil.which("git"): raise SystemExit("git is required for GitHub synchronization")
    url=repo if "://" in repo else f"https://github.com/{repo}.git"
    with tempfile.TemporaryDirectory(prefix="harness-agent-sync-") as tmp:
        p=Path(tmp)/"source"
        r=subprocess.run(["git","clone","--depth","1","--branch",ref,url,str(p)],capture_output=True,text=True)
        if r.returncode: raise SystemExit(r.stderr)
        install_local(p,target)

def check_github(repo, target, ref="main"):
    current=read_version(target)
    if not current: raise SystemExit("target must contain version.json")
    url=f"https://raw.githubusercontent.com/{repo}/{ref}/version.json"
    try:
        with urlopen(Request(url,headers={"Accept":"application/json"}),timeout=20) as r: remote=json.load(r)
    except Exception as e: raise SystemExit(f"unable to read remote version: {e}")
    print(json.dumps({"id":current["id"],"installed":current["version"],
                      "available":remote.get("version"),
                      "updateAvailable":remote.get("version")!=current["version"]},indent=2))

def main():
    p=argparse.ArgumentParser(description="Install/check standalone versioned agent skills")
    p.add_argument("command",choices=["install-local","install-github","check-github","fingerprint"])
    p.add_argument("source")
    p.add_argument("--target",type=Path)
    p.add_argument("--ref",default="main")
    a=p.parse_args()
    if a.command=="fingerprint": print(digest(Path(a.source))); return
    if not a.target: p.error("--target is required")
    if a.command=="install-local": install_local(a.source,a.target)
    elif a.command=="install-github": github_install(a.source,a.target,a.ref)
    else: check_github(a.source,a.target,a.ref)

if __name__=="__main__": main()