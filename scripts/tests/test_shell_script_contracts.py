import os
import re
import subprocess
import unittest
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
SCRIPTS = REPO_ROOT / "scripts"
# macOS ships bash 3.2, whose locale-aware name scanner folds a multibyte
# character that directly follows $name into the variable name. With `set -u`
# that reports "status?: unbound variable" and aborts the script.
UNBRACED_VAR_BEFORE_MULTIBYTE = re.compile(r"\$[A-Za-z_][A-Za-z0-9_]*[^\x00-\x7f]")


class ShellScriptContractTests(unittest.TestCase):
    def test_shell_variables_adjacent_to_non_ascii_are_braced(self) -> None:
        offenders = []
        for path in sorted(SCRIPTS.rglob("*.sh")):
            for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
                if line.lstrip().startswith("#"):
                    continue
                if UNBRACED_VAR_BEFORE_MULTIBYTE.search(line):
                    offenders.append(f"{path.relative_to(REPO_ROOT)}:{number}: {line.strip()}")
        self.assertEqual(offenders, [])

    def test_ui_smoke_script_prints_both_outcomes_under_set_u(self) -> None:
        script = SCRIPTS / "run-ui-smoke.sh"
        messages = [
            line.strip()
            for line in script.read_text(encoding="utf-8").splitlines()
            if line.strip().startswith('echo "PASS: UI smoke') or line.strip().startswith('echo "FAIL: UI smoke')
        ]
        self.assertEqual(len(messages), 2)
        probe = "\n".join(
            [
                "set -uo pipefail",
                "status=65",
                "RESULT_BUNDLE=/tmp/Smoke.xcresult",
                "LOG=/tmp/ui-smoke.log",
                *messages,
            ]
        )
        completed = subprocess.run(
            ["/bin/bash", "-c", probe],
            capture_output=True,
            text=True,
            env={**os.environ, "LC_ALL": "en_US.UTF-8"},
        )
        self.assertEqual(completed.returncode, 0, completed.stderr)
        self.assertIn("PASS: UI smoke 通过", completed.stdout)
        self.assertIn("FAIL: UI smoke 失败（exit 65", completed.stdout)
        self.assertIn("结果包: /tmp/Smoke.xcresult）", completed.stdout)

    def test_ui_smoke_script_supports_the_full_suite_mode(self) -> None:
        script = SCRIPTS / "run-ui-smoke.sh"
        source = script.read_text(encoding="utf-8")
        self.assertIn("--suite) SUITE=1 ;;", source)
        self.assertIn("Suite.xcresult", source)
        self.assertIn("ui-suite.log", source)
        self.assertIn('${ONLY_FLAGS[@]+"${ONLY_FLAGS[@]}"}', source)
        messages = [
            line.strip()
            for line in source.splitlines()
            if line.strip().startswith('echo "PASS: UI suite') or line.strip().startswith('echo "FAIL: UI suite')
        ]
        self.assertEqual(len(messages), 2)
        probe = "\n".join(
            [
                "set -uo pipefail",
                "status=65",
                "RESULT_BUNDLE=/tmp/Suite.xcresult",
                "LOG=/tmp/ui-suite.log",
                *messages,
            ]
        )
        completed = subprocess.run(
            ["/bin/bash", "-c", probe],
            capture_output=True,
            text=True,
            env={**os.environ, "LC_ALL": "en_US.UTF-8"},
        )
        self.assertEqual(completed.returncode, 0, completed.stderr)
        self.assertIn("PASS: UI suite 通过", completed.stdout)
        self.assertIn("FAIL: UI suite 失败（exit 65", completed.stdout)
        self.assertIn("结果包: /tmp/Suite.xcresult）", completed.stdout)


if __name__ == "__main__":
    unittest.main()
