"""Baseline tests for maclink-hotspot scripts and sources.

Python 3 standard library only; no external dependencies.
"""

import py_compile
import re
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent


class TestMacLinkHotspot(unittest.TestCase):
    def test_patch_inject_compiles(self):
        patch_inject = REPO_ROOT / "patch_inject.py"
        self.assertTrue(patch_inject.is_file(), "patch_inject.py is missing")
        with tempfile.TemporaryDirectory() as tmpdir:
            cfile = Path(tmpdir) / "patch_inject.pyc"
            py_compile.compile(str(patch_inject), cfile=str(cfile), doraise=True)

    def test_patch_inject_kbuild_fixture(self):
        patch_inject = REPO_ROOT / "patch_inject.py"
        self.assertTrue(patch_inject.is_file(), "patch_inject.py is missing")
        with tempfile.TemporaryDirectory() as tmpdir:
            kbuild = Path(tmpdir) / "Kbuild"
            original = 'obj-m += foo.o\nccflags-y += -Wall\n'
            kbuild.write_text(original, encoding="utf-8")

            for _ in range(2):
                result = subprocess.run(
                    [sys.executable, str(patch_inject), tmpdir],
                    cwd=str(REPO_ROOT),
                    capture_output=True,
                    text=True,
                )
                # The patcher exits non-zero when no kernel tree is present,
                # but the Kbuild edit happens first and must be idempotent.
                self.assertIn(result.returncode, (0, 1))

            content = kbuild.read_text(encoding="utf-8")
            self.assertTrue(content.startswith(original))
            self.assertEqual(
                content.count("CONFIG_FEATURE_MONITOR_MODE_SUPPORT := y"),
                1,
            )

    def test_shell_scripts_syntax(self):
        bash = shutil.which("bash")
        if bash is None:
            self.skipTest("bash not available")
        scripts = sorted(REPO_ROOT.glob("*.sh"))
        self.assertTrue(scripts, "no root *.sh scripts found")
        for script in scripts:
            with self.subTest(script=script.name):
                result = subprocess.run(
                    [bash, "-n", str(script)],
                    capture_output=True,
                    text=True,
                )
                self.assertEqual(
                    result.returncode,
                    0,
                    f"bash -n failed for {script.name}:\n{result.stderr}",
                )

    def test_c_proxy_syntax(self):
        cc = shutil.which("cc")
        if cc is None:
            self.skipTest("cc not available")
        source = REPO_ROOT / "mac_wifi_bridge.c"
        self.assertTrue(source.is_file(), "mac_wifi_bridge.c is missing")
        result = subprocess.run(
            [cc, "-fsyntax-only", str(source)],
            cwd=str(REPO_ROOT),
            capture_output=True,
            text=True,
        )
        self.assertEqual(
            result.returncode,
            0,
            "cc -fsyntax-only failed:\n" + result.stderr,
        )

    def test_no_hardcoded_secrets(self):
        patterns = re.compile(r"sk-|ghp_|AKIA")
        files = []
        for ext in ("*.sh", "*.py", "*.c"):
            files.extend(sorted(REPO_ROOT.glob(ext)))
        self.assertTrue(files, "no root source files found")
        findings = []
        for path in files:
            text = path.read_text(encoding="utf-8", errors="ignore")
            for lineno, line in enumerate(text.splitlines(), start=1):
                if patterns.search(line):
                    findings.append(f"{path.name}:{lineno}: {line.strip()}")
        self.assertEqual(findings, [], "possible hardcoded secrets found:\n" + "\n".join(findings))


if __name__ == "__main__":
    unittest.main()
