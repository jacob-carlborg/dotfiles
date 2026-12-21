"""Tests for require-install-wrapper.py, run as Claude Code runs it: JSON on stdin.

Run with: python3 -m unittest discover dot-claude/hooks/tests
"""

import json
import pathlib
import subprocess
import sys
import unittest

HOOK = pathlib.Path(__file__).resolve().parent.parent / "require-install-wrapper.py"
WRAPPERS = ["bundle", "bundle-install", "yarn", "yarn-install"]
BLOCKED = 2


def run_hook_on(payload):
    return subprocess.run(
        [sys.executable, str(HOOK), *WRAPPERS],
        input=payload,
        capture_output=True,
        text=True,
        timeout=10,
    )


def run_hook(command):
    return run_hook_on(json.dumps({"tool_input": {"command": command}}))


class RequireInstallWrapperTest(unittest.TestCase):
    def assert_blocked(self, *commands, wrapper="yarn-install"):
        for command in commands:
            with self.subTest(command=command):
                result = run_hook(command)
                self.assertEqual(BLOCKED, result.returncode, result.stderr)
                self.assertIn(f"Run `{wrapper}` instead", result.stderr)

    def assert_allowed(self, *commands):
        for command in commands:
            with self.subTest(command=command):
                result = run_hook(command)
                self.assertEqual(0, result.returncode, result.stderr)

    def test_blocks_install(self):
        self.assert_blocked("yarn install", "yarn install --frozen-lockfile", "yarn i")
        self.assert_blocked("bundle install", wrapper="bundle-install")

    def test_blocks_bare_tool(self):
        self.assert_blocked("yarn", "yarn && yarn test")

    def test_blocks_options_before_install(self):
        self.assert_blocked("yarn --silent install")
        self.assert_blocked("bundle _2.4.1_ install", wrapper="bundle-install")

    def test_blocks_install_after_another_command(self):
        self.assert_blocked(
            "cd app && yarn install",
            "cd app; yarn install",
            "cd app\nyarn install",
            "false || yarn install",
            "(cd app && yarn install)",
            "{ yarn install; }",
            "echo $(yarn install)",
            "if true; then yarn install; fi",
        )

    def test_blocks_install_after_comment(self):
        self.assert_blocked("echo hi # a note\nyarn install", "echo hi # don't\nyarn install")

    def test_blocks_install_after_here_document(self):
        self.assert_blocked("cat > a <<'E'\ntext\nE\nyarn install")

    def test_blocks_install_behind_prefix(self):
        self.assert_blocked("CI=1 yarn install", "env CI=1 yarn install", "sudo time yarn install")

    def test_blocks_install_by_path(self):
        self.assert_blocked("./bin/bundle install", wrapper="bundle-install")

    def test_allows_the_wrapper(self):
        self.assert_allowed("yarn-install --frozen-lockfile")

    def test_allows_other_subcommands(self):
        self.assert_allowed("yarn test", "yarn --version", "bundle exec rspec")

    def test_allows_help(self):
        self.assert_allowed("yarn install --help", "yarn install -h", "bundle install --help")

    def test_allows_mentions_outside_command_position(self):
        self.assert_allowed("which yarn", "ls vendor/bundle", "echo hi # yarn install")

    def test_allows_quoted_mentions(self):
        self.assert_allowed(
            'grep -E "(yarn|npm)" README.md',
            'grep -E "package|yarn|bun" README.md',
            "git commit -m 'Explain setup\n\nyarn install\n'",
        )

    def test_allows_mentions_in_here_document(self):
        self.assert_allowed(
            "cat > README.md <<'E'\nyarn install\nE",
            "cat > README.md <<-END\n\tyarn install\n\tEND\necho done",
            "git commit -F - <<E\nIt's documented:\n\nyarn install\nE",
        )

    def test_allows_unreadable_input(self):
        self.assertEqual(0, run_hook_on("not json").returncode)


if __name__ == "__main__":
    unittest.main()
