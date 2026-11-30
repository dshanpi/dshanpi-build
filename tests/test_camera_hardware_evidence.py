#!/usr/bin/env python3
"""Bind camera evidence to the changed and retained members of its signed cohort."""
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().parents[1] / "scripts" / "validate-hardware-evidence.py"
spec = importlib.util.spec_from_file_location("acceptance", SCRIPT)
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)

class CameraAcceptance(unittest.TestCase):
    def test_camera_and_retained_cohort(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            directory = root / "catalog/releases/dshanpi-a1"
            directory.mkdir(parents=True)
            previous = directory / "old.json"
            current = directory / "new.json"
            def row(name):
                return dict(package=name, architecture="arm64", version="1", sha256=name)
            retained = row("unrelated-runtime")
            previous.write_text(json.dumps({"packages": [retained]}))
            names = ("armbian-bsp-cli-dshanpi-a1-vendor", "dshanpi-a1-ov13850",
                     "dshanpi-a1-release-core", "dshanpi-a1-release-desktop")
            changed = [row(name) for name in names]
            current.write_text(json.dumps({"packages": [retained, *changed]}))
            plan = dict(product="dshanpi-a1", base_release="old", base_manifest_sha256=module.digest(previous))
            checks = {"ov13850": {key: "passed" for key in ("sensor_probe", "isp_active", "full_resolution_jpeg",
                      "preview_recovery", "iq_rollback", "boot_options_rollback", "reinstall")}}
            evidence = {"package_hashes": {r["package"]:r["sha256"] for r in changed}}
            def verify():
                module.validate_camera_maintenance(plan, current, evidence, checks, root)
            verify()
            checks["ov13850"]["iq_rollback"] = "not-run"
            with self.assertRaisesRegex(ValueError, "iq_rollback"):
                verify()
            checks["ov13850"]["iq_rollback"] = "passed"
            retained["sha256"] = "different"
            current.write_text(json.dumps({"packages": [retained, *changed]}))
            with self.assertRaisesRegex(ValueError, "unrelated"):
                verify()
