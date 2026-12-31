#!/usr/bin/env python3
"""护栏 Demo 的验收测试：命令行为 + 检测器正负例。"""

import json
import subprocess
import sys
import unittest
from pathlib import Path

from test_global_context import has_secret

DEMO = Path.home() / ".agents" / "demo" / "guard_demo.py"


def run_cli(*args: str) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        [sys.executable, str(DEMO), *args],
        capture_output=True,
        text=True,
        check=False,
        timeout=30,
    )


class GuardDemoTests(unittest.TestCase):
    def test_01_check_real_rules_passes(self):
        done = run_cli("check", "--json")
        self.assertEqual(done.returncode, 0, done.stderr)
        payload = json.loads(done.stdout)
        self.assertTrue(payload["ok"])
        self.assertEqual(payload["problems"], [])

    def test_02_check_secret_is_blocked_with_actionable_fix(self):
        done = run_cli("check", "--text", 'token = "ghp_abcdefghijklmnop"\n', "--json")
        self.assertEqual(done.returncode, 1)
        payload = json.loads(done.stdout)
        rules = [item["rule"] for item in payload["problems"]]
        self.assertIn("no-plaintext-credentials", rules)
        secret_fix = next(p["fix"] for p in payload["problems"] if p["rule"] == "no-plaintext-credentials")
        self.assertIn(chr(123) * 2 + "占位符" + chr(125) * 2, secret_fix)

    def test_03_check_missing_sections_is_blocked(self):
        done = run_cli("check", "--text", "# 临时规则\n", "--json")
        self.assertEqual(done.returncode, 1)
        payload = json.loads(done.stdout)
        section_fix = next(p["fix"] for p in payload["problems"] if p["rule"] == "required-sections")
        self.assertIn("安全红线", section_fix)

    def test_04_dry_run_reports_without_failing(self):
        done = run_cli("check", "--text", 'token = "ghp_abcdefghijklmnop"\n', "--dry-run", "--json")
        self.assertEqual(done.returncode, 0, done.stderr)
        payload = json.loads(done.stdout)
        self.assertTrue(payload["would_block"])
        self.assertEqual(payload["mode"], "dry-run")

    def test_05_demo_runs_all_three_scenarios(self):
        done = run_cli("demo", "--json")
        self.assertEqual(done.returncode, 0, done.stderr)
        payload = json.loads(done.stdout)
        self.assertTrue(payload["real-rules"]["ok"])
        self.assertFalse(payload["unsafe-sample"]["ok"])
        self.assertTrue(payload["dry-run"]["would_block"])

    def test_06_help_lists_subcommands(self):
        done = run_cli("--help")
        self.assertEqual(done.returncode, 0, done.stderr)
        self.assertIn("check", done.stdout)
        self.assertIn("demo", done.stdout)

    def test_07_env_placeholder_not_false_positive(self):
        self.assertFalse(has_secret("token = $MY_TOKEN"))

    def test_08_injected_secret_is_detected(self):
        self.assertTrue(has_secret('token = "ghp_abcdefghijklmnop"\n'))

    def test_09_quoted_placeholder_not_false_positive(self):
        placeholder = chr(123) * 2 + "PLACEHOLDER_0001" + chr(125) * 2
        self.assertFalse(has_secret("token = " + chr(34) + placeholder + chr(34)))

    def test_10_chinese_labeled_secret_is_detected(self):
        self.assertTrue(has_secret("密码: abc12"))


if __name__ == "__main__":
    unittest.main(verbosity=2)
