"""Run locally with Python 3.10+, a JDK and authenticated GitHub CLI."""
import argparse
import base64
import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import sys
import getpass
import warnings


NAMES = ("VOICE_KEYSTORE_B64", "VOICE_STORE_PASSWORD")


def github(*args, data=b""):
    env = dict(os.environ, GH_HOST="github.com", GH_PROMPT_DISABLED="1")
    env.pop("GH_DEBUG", None)
    return subprocess.check_output(["gh", *args], input=data, env=env)


def check_secrets(repo):
    names = github("api", "--paginate", f"repos/{repo}/actions/secrets",
                   "--jq", ".secrets[].name").decode().upper().splitlines()
    if set(names).intersection(NAMES):
        sys.exit("Signing secret already exists. No automatic overwrite. See docs/voice-migration.md.")


def upload(repo, key, password):
    github("secret", "set", NAMES[0], "-R", repo, data=base64.b64encode(key.read_bytes()))
    github("secret", "set", NAMES[1], "-R", repo, data=password.encode())
    print("Uploaded both Actions secrets to", repo)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--local-only", action="store_true", help="Skip GitHub upload")
    parser.add_argument("--upload-existing", action="store_true", help="Resume using the same key")
    parser.add_argument("--repo", help="Target GitHub fork (owner/Ciyue)")
    args = parser.parse_args()
    os.umask(0o077)
    home = Path.home() / ".ciyue-voice-signing"
    key = home / "voice.p12"
    if not shutil.which("keytool"):
        sys.exit("Install a JDK and add keytool to PATH.")
    if not args.local_only:
        if not shutil.which("gh") or not args.repo:
            sys.exit("Install GitHub CLI and specify --repo OWNER/Ciyue.")
        owner, _, name = args.repo.partition("/")
        if not owner.replace("-", "").isalnum() or not owner.isascii():
            sys.exit("Invalid GitHub owner")
        if name.lower() != "ciyue":
            sys.exit("Expected OWNER/Ciyue")
        if github("api", "user", "--jq", ".login").decode().strip().lower() != owner.lower():
            sys.exit("Sign in to GitHub CLI as the fork owner.")
        check_secrets(args.repo)
        print("Actions secrets destination:", args.repo)
    if not args.upload_existing:
        if home.exists():
            sys.exit("Key folder already exists. Use --upload-existing to reuse it.")
    elif not key.is_file():
        sys.exit("No existing key found.")
    warnings.simplefilter("error", getpass.GetPassWarning)
    password = getpass.getpass("Keystore password (save in a password manager): ")
    if len(password) < 16 or not password.isascii() or not password.isprintable() or password.strip() != password:
        sys.exit("Use at least 16 ASCII characters without leading/trailing spaces.")
    if not args.upload_existing and getpass.getpass("Repeat password: ") != password:
        sys.exit("Passwords differ. No key was written.")
    env = dict(os.environ, VOICE_PASSWORD=password)
    common = ["-alias", "voice", "-keystore", str(key), "-storetype", "PKCS12",
              "-storepass:env", "VOICE_PASSWORD"]
    if not args.upload_existing:
        home.mkdir(mode=0o700)
        try:
            subprocess.run(["keytool", "-genkeypair", *common, "-keyalg", "RSA", "-keysize",
                            "4096", "-validity", "12000", "-dname", "CN=Ciyue Voice Companion"],
                           env=env, check=True)
        except (OSError, subprocess.CalledProcessError, KeyboardInterrupt):
            try:
                home.rmdir()  # Never remove a key or other partial output.
            except OSError:
                pass
            raise
    cert = subprocess.check_output(["keytool", "-exportcert", *common], env=env)
    (home / "voice.cer").write_bytes(cert)
    print("Public SHA-256:", hashlib.sha256(cert).hexdigest())
    print("Keep an encrypted offline backup of", key, "and store the password separately.")
    if not args.local_only:
        check_secrets(args.repo)
        upload(args.repo, key, password)


if __name__ == "__main__":
    try:
        main()
    except (subprocess.CalledProcessError, OSError, getpass.GetPassWarning, EOFError) as error:
        sys.exit(f"Setup stopped: {error}. Keep any existing key and check the secret names before retrying.")
