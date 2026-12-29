package org.eu.mumulhl.ciyue;

import android.content.Context;
import android.content.pm.PackageManager;
import android.net.Uri;
import android.os.Bundle;
import android.os.SharedMemory;
import android.system.OsConstants;
import java.nio.ByteBuffer;

final class TinyClient {
    private static final String APP = "io.ciyue.tiny";
    private static final Uri URI = Uri.parse("content://" + APP + ".asr");

    static boolean available(Context context) {
        PackageManager pm = context.getPackageManager();
        var provider = pm.resolveContentProvider(URI.getAuthority(), 0);
        return android.os.Build.VERSION.SDK_INT >= 31 && provider != null &&
            APP.equals(provider.packageName) &&
            pm.checkPermission(android.Manifest.permission.INTERNET, APP)
                == PackageManager.PERMISSION_DENIED;
    }

    static boolean install(Context context, Uri uri) throws Exception {
        if (!available(context)) return false;
        try (var fd = context.getContentResolver().openFileDescriptor(uri, "r")) {
            Bundle args = new Bundle();
            args.putParcelable("model", fd);
            Bundle reply = context.getContentResolver().call(URI, "install", null, args);
            return reply != null && reply.getBoolean("installed");
        }
    }

    static String decode(Context context, byte[] pcm, String lang) throws Exception {
        return decode(context, pcm, lang, null);
    }

    static String decode(Context context, byte[] pcm, String lang,
                         android.os.ParcelFileDescriptor cancellation) throws Exception {
        if (!available(context) || pcm.length < 2 || pcm.length > 960000 || pcm.length % 2 != 0)
            throw new IllegalArgumentException();
        try (SharedMemory memory = SharedMemory.create("speech", pcm.length)) {
            ByteBuffer data = memory.mapReadWrite();
            try { data.put(pcm); } finally { SharedMemory.unmap(data); }
            if (!memory.setProtect(OsConstants.PROT_READ)) throw new IllegalStateException();
            Bundle args = new Bundle();
            args.putParcelable("audio", memory);
            if (cancellation != null) args.putParcelable("cancel", cancellation);
            Bundle reply = context.getContentResolver().call(URI, "decode", lang, args);
            if (reply == null || reply.getString("result") == null) throw new IllegalStateException();
            return reply.getString("result");
        }
    }
}
