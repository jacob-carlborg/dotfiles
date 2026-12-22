import os
import pathlib
import subprocess
import tempfile
import unittest

HOOKS = pathlib.Path(__file__).resolve().parent.parent


class GitHooksTest(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.root = pathlib.Path(self.directory.name)
        self.repository = self.root / "repository"
        self.patterns = self.root / "private-patterns"
        self.patterns.write_text("acme\nwidget-co\n")
        self.git("init", "--quiet", str(self.repository), cwd=self.root)
        self.write("readme.md", "Mentions Acme already.\nb\nc\n")
        self.commit("Add readme")
        self.git("config", "core.hooksPath", str(HOOKS))

    def tearDown(self):
        self.directory.cleanup()

    def test_allows_clean_commit(self):
        self.write("a.txt", "hello\n")

        self.assertEqual(self.commit("Add greeting").returncode, 0)

    def test_blocks_added_line_with_private_word(self):
        self.write("a.txt", "works at ACME\n")

        result = self.commit("Add employer")

        self.assertNotEqual(result.returncode, 0)
        self.assertIn("a.txt", result.stderr)
        self.assertIn("works at ACME", result.stderr)

    def test_blocks_added_path_with_private_word(self):
        self.write("widget-co/notes.txt", "")

        result = self.commit("Add notes")

        self.assertNotEqual(result.returncode, 0)
        self.assertIn("widget-co/notes.txt", result.stderr)

    def test_allows_edit_next_to_existing_private_word(self):
        self.write("readme.md", "Mentions Acme already.\nb\nC\n")

        self.assertEqual(self.commit("Capitalise").returncode, 0)

    def test_blocks_commit_message_with_private_word(self):
        self.write("a.txt", "hello\n")

        result = self.commit("Add greeting for Acme")

        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Add greeting for Acme", result.stderr)

    def test_refuses_without_patterns_file(self):
        self.patterns.unlink()
        self.write("a.txt", "hello\n")

        result = self.commit("Add greeting")

        self.assertNotEqual(result.returncode, 0)
        self.assertIn(str(self.patterns), result.stderr)

    def write(self, name, text):
        path = self.repository / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text)

    def commit(self, message):
        self.git("add", "--all")
        return self.git("commit", "--quiet", "--message", message, check=False)

    def git(self, *args, cwd=None, check=True):
        env = {
            **os.environ,
            "DOTFILES_PRIVATE_PATTERNS": str(self.patterns),
            "GIT_CONFIG_GLOBAL": os.devnull,
            "GIT_CONFIG_NOSYSTEM": "1",
            "GIT_AUTHOR_NAME": "Test",
            "GIT_AUTHOR_EMAIL": "test@example.com",
            "GIT_COMMITTER_NAME": "Test",
            "GIT_COMMITTER_EMAIL": "test@example.com",
        }
        return subprocess.run(
            ["git", *args],
            cwd=cwd or self.repository,
            env=env,
            capture_output=True,
            text=True,
            check=check,
        )


if __name__ == "__main__":
    unittest.main()
