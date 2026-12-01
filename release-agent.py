#!/usr/bin/env python3
"""Release helper: explicit version + content hash; no mtime reliance."""
import argparse, hashlib, json, subprocess
from datetime import datetime, timezone
from pathlib import Path

def digest(root):
    h=hashlib.sha256()
    for p in sorted(root.rglob("*")):
        if not p.is_file() or "__pycache__" in p.parts or ".git" in p.parts or p.name=="version.json": continue
        h.update(str(p.relative_to(root)).encode()); h.update(b"\0"); h.update(p.read_bytes()); h.update(b"\0")
    return h.hexdigest()

def main():
    p=argparse.ArgumentParser()
    p.add_argument("root",type=Path)
    p.add_argument("--version",required=True)
    a=p.parse_args()
    v=json.loads((a.root/"version.json").read_text())
    v["version"]=a.version
    v["releasedAt"]=datetime.now(timezone.utc).isoformat()
    v["contentSha256"]=digest(a.root)
    (a.root/"version.json").write_text(json.dumps(v,ensure_ascii=False,indent=2)+"\n")
    print(f"{v['id']} {v['version']} {v['contentSha256']}")

if __name__=="__main__": main()