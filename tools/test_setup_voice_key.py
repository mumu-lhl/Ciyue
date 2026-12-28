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
                for call, name, value in zip(writes, setup.NAMES, (base64.b64encode(key), password.encode())):
                    self.assertEqual(call.args, ("secret", "set", name, "-R", repo))
                    self.assertTrue(call.kwargs["data"] == value)
                for name in setup.NAMES:
                    gh.side_effect = [b"Example", name.encode()]
                    with self.assertRaisesRegex(SystemExit, "already exists"):
                        setup.main()
                gh.side_effect = [b"Other"]
                with self.assertRaisesRegex(SystemExit, "fork owner"):
                    setup.main()


if __name__ == "__main__":
    unittest.main()
