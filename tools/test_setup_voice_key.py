"""Use a disposable keystore and replace all GitHub requests."""
import base64
from pathlib import Path
import secrets
import sys
import tempfile
import unittest
from unittest.mock import patch

import setup_voice_key as setup


class SigningTest(unittest.TestCase):
    def test_failed_generation_allows_retry_only_when_empty(self):
        with tempfile.TemporaryDirectory() as temp, \
                patch.object(Path, "home", return_value=Path(temp)), \
                patch.object(sys, "argv", ["setup", "--local-only"]), \
                patch.object(setup.getpass, "getpass", return_value="x" * 20), \
                patch.object(setup.subprocess, "run", side_effect=OSError("failed")) as run:
            home = Path(temp) / ".ciyue-voice-signing"
            with self.assertRaises(OSError):
                setup.main()
            self.assertFalse(home.exists())

            def partial(*args, **kwargs):
                (home / "voice.p12").write_bytes(b"partial")
                raise OSError("failed")

            run.side_effect = partial
            with self.assertRaises(OSError):
                setup.main()
            self.assertEqual((home / "voice.p12").read_bytes(), b"partial")

    def test_generate_and_resume(self):
        password = secrets.token_hex(20)
        with tempfile.TemporaryDirectory() as temp, \
                patch.object(Path, "home", return_value=Path(temp)), \
                patch.object(setup.getpass, "getpass", return_value=password), \
                patch.object(setup, "github") as gh:
            with patch.object(sys, "argv", ["setup", "--local-only"]):
                setup.main()
                gh.assert_not_called()
                with self.assertRaisesRegex(SystemExit, "already exists"):
                    setup.main()
            key = (Path(temp) / ".ciyue-voice-signing" / "voice.p12").read_bytes()
            repo = "Example/Ciyue"
            with patch.object(sys, "argv", ["setup", "--repo", repo, "--upload-existing"]):
                gh.side_effect = [b"Example", b"", b"", b"", b""]
                setup.main()
                writes = gh.call_args_list[-2:]
                names = ("VOICE_KEYSTORE_B64", "VOICE_STORE_PASSWORD")
                for call, name, value in zip(writes, names, (base64.b64encode(key), password.encode())):
                    self.assertEqual(call.args, ("secret", "set", name, "-R", repo))
                    self.assertTrue(call.kwargs["data"] == value)
                for name in names:
                    gh.side_effect = [b"Example", name.encode()]
                    with self.assertRaisesRegex(SystemExit, "already exists"):
                        setup.main()
                gh.side_effect = [b"Other"]
                with self.assertRaisesRegex(SystemExit, "fork owner"):
                    setup.main()


if __name__ == "__main__":
    unittest.main()
