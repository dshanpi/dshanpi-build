#!/usr/bin/env python3
"""Assemble the original-A1 OV13850 package maintenance release."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
PRODUCT = "dshanpi-a1"
BSP = "armbian-bsp-cli-dshanpi-a1-vendor"

def sha(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()

def main():
    os.umask(0o022)
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("version")
    parser.add_argument("repository", type=Path)
    args = parser.parse_args()
    repo = args.repository.resolve()
    lockfile = ROOT / "products" / PRODUCT / "releases" / (args.version + ".lock.json")
    lock = json.loads(lockfile.read_text())
    if (lock["product"], lock["version"], lock["maintenance_adapter"]) != (PRODUCT, args.version, "ov13850"):
        raise ValueError("Invalid camera release plan")
    run = lambda *argv: subprocess.run(argv, check=True)
    scripts = ROOT / "scripts"
    run(scripts / "validate-config.sh", PRODUCT, lockfile)
    run("python3", scripts / "verify-repository.py", "--snapshot", repo, ROOT / "keys/dshanpi-archive.asc", repo)
    base = repo / "catalog/releases" / PRODUCT / (lock["base_release"] + ".json")
    if sha(base) != lock["base_manifest_sha256"]:
        raise ValueError("Base manifest differs from the release plan")
    output = ROOT / "output" / PRODUCT / args.version / "packages"
    output.mkdir(parents=True, exist_ok=True)
    if any(output.iterdir()):
        raise ValueError("Use a clean package output directory")
    for item in json.loads(base.read_text())["packages"]:
        path = (repo / item["filename"]).resolve()
        if not path.is_relative_to(repo) or sha(path) != item["sha256"]:
            raise ValueError(f"Invalid baseline package {item['package']}")
        if item["package"] == BSP:
            old_bsp = path
        elif item["package"] not in ("dshanpi-a1-release-core", "dshanpi-a1-release-desktop"):
            shutil.copyfile(path, output / path.name)
    with tempfile.TemporaryDirectory() as checkout:
        rev = lock["sources"]["armbianos"]["commit"]
        run("git", "-C", checkout, "init", "--quiet")
        run("git", "-C", checkout, "fetch", "--depth=1", "https://github.com/dshanpi/ArmBianOS.git", rev)
        run("git", "-C", checkout, "checkout", "--quiet", "--detach", rev)
        run(ROOT / "packages/a1-ov13850/build.sh", old_bsp, checkout, output)
    for name, expected in lock["camera_debs"].items():
        if sha(output / name) != expected:
            raise ValueError(f"Candidate checksum mismatch: {name}")
    run(scripts / "build-release-meta.sh", PRODUCT, args.version, output)
    run(scripts / "audit-packages.sh", output)
    (output / "SHA256SUMS").write_text("".join(f"{sha(p)}  {p.name}\n" for p in sorted(output.glob("*.deb"))))

if __name__ == "__main__":
    main()
