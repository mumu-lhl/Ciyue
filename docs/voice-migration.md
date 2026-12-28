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
