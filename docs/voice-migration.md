# Moving Ciyue voices to a persistent signing key

Keep the debug preview installed. Uninstalling it can erase your models.
The stable companion uses a separate Android package and can coexist with
the preview. Ciyue keeps its own settings and your existing engine selection.

Follow the [USB backup and restore guide](https://github.com/Graveyard9988/Ciyue/blob/c37ba0739fb95a2431bfeaf283223c33814c6757/migration/README.md)
with a trusted computer and a fresh stable installation. Verify the signing
certificate before transferring private data. The helper requires a debuggable
preview and refuses an existing stable installation.

After verification, refresh Audio Settings and select **SherpaTTS (Stable)**.
Try both languages offline and check your speed and volume. To roll back,
select **SherpaTTS (Ciyue)**. Keep the backup. Install future stable updates
using the same signing key through Android's package installer.

## Set up the signing key on Windows

Install Python 3.10+, JDK 21 and GitHub CLI. Download both setup_voice_key
files from tools into the same trusted local folder. From the repository
root in PowerShell, sign in as the fork owner, then run

```powershell
gh auth login --hostname github.com
.\tools\setup_voice_key.cmd --repo Graveyard9988/Ciyue
```

Use a unique password of at least 16 printable ASCII characters. Enter it
only at the hidden prompts. Save it separately in a password manager.
Back up `%USERPROFILE%\.ciyue-voice-signing\voice.p12` offline. Keep the
public SHA-256 fingerprint for comparison with the APK signing log.
The helper uploads VOICE_KEYSTORE_B64 and VOICE_STORE_PASSWORD to Actions
via GitHub CLI. Only use a fork whose workflows and maintainers you trust.

Use `--local-only` to generate without uploading. To upload the existing
key, repeat the command with `--upload-existing`. If an upload was interrupted,
check Settings > Secrets and variables > Actions. The helper refuses to
overwrite either name. If only the first secret was created by this attempt,
remove just that incomplete entry before retrying with the same local key.
Never delete an established signing secret or regenerate a published key.

For this fork, update migration/build-request.txt on ci/voice-migration-994
to start the stable companion build after both secrets are present.
