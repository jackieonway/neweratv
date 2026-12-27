import io
import os
import subprocess
import tarfile
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import source


class ReleaseTests(unittest.TestCase):
    def test_version(self):
        for tag in ("v1.2.4", "v2.0.0-rc.1"):
            source.validate(tag, "a" * 40)
        for tag in ("v1", "v1.02.3", "refs/tags/v1.2.3", "v1.2.3\n", "v1.2.3;echo", "v1.0.0-" + "a"*128):
            with self.assertRaises(ValueError):
                source.validate(tag, "a"*40)
        with self.assertRaises(ValueError):
            source.validate("v1.2.4", "main")

    def test_archive(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            item = tarfile.TarInfo("repo/backend/src/main.rs")
            item.size = 3
            class Archive(list):
                def extractfile(self, entry):
                    return io.BytesIO(b"abc")
            source.extract(Archive([item, tarfile.TarInfo("repo/.env")]), root, "v1.2.3")
            self.assertEqual((root / "backend/src/main.rs").read_bytes(), b"abc")
            self.assertFalse((root / ".env").exists())
            for name in ("repo/../escape", "/etc/passwd", "repo/frontend/src/a.map"):
                with self.assertRaises(ValueError):
                    source.extract(Archive([tarfile.TarInfo(name)]), root, "v1.2.3")
            item.type = tarfile.SYMTYPE
            with self.assertRaises(ValueError):
                source.extract(Archive([item]), root, "v1.2.3")

    def test_wrong_commit_revokes_token(self):
        with patch.dict(os.environ, SOURCE_REPO="jackieonway/example"), \
             patch("subprocess.check_output", return_value=b'{"sha":"bad"}'), patch("subprocess.run") as run:
            with self.assertRaises(ValueError):
                source.fetch(Path("."), "v1.2.4", "a"*40, True)
            run.assert_called_once_with(["gh", "api", "-X", "DELETE", "installation/token"], check=True)

    def test_extra_file_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            for name in ("LICENSE", "neweratv-server", "unexpected.rs"):
                (Path(tmp) / name).write_text("test")
            result = subprocess.run(["bash", Path(__file__).with_name("check.sh"), tmp])
            self.assertNotEqual(result.returncode, 0)


if __name__ == "__main__":
    unittest.main()
