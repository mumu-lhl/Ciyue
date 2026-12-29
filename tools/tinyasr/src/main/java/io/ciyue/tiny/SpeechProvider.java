package io.ciyue.tiny;

import android.content.ContentProvider;
import android.content.ContentValues;
import android.database.Cursor;
import android.net.Uri;
import android.os.Bundle;
import android.os.SharedMemory;
import java.io.IOException;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import android.os.ParcelFileDescriptor;
import java.security.MessageDigest;
import java.nio.ByteBuffer;
import java.util.Set;
import java.util.zip.GZIPInputStream;

public final class SpeechProvider extends ContentProvider {
    private static final Set<String> CLIENTS = Set.of("org.eu.mumulhl.ciyue",
        "org.eu.mumulhl.ciyue.dev", "org.eu.mumulhl.ciyue.full", "org.eu.mumulhl.ciyue.full.dev");
    private static native byte[] transcribe(ByteBuffer data, int language, ByteBuffer model,
                                            ByteBuffer vad, ByteBuffer lid, int cancelFd);
    private static native boolean modelsLoaded();
    private boolean libraryLoaded;

    @Override public boolean onCreate() { return true; }

    private File pack() { return new File(getContext().getFilesDir(), "en-fa.tzf.gz"); }

    // Only the exact model used by the pinned native library may reach its parser.
    private Bundle install(Bundle args) {
        var pending = new File(getContext().getFilesDir(), "en-fa.part");
        try (ParcelFileDescriptor fd = args.getParcelable("model");
             var in = new ParcelFileDescriptor.AutoCloseInputStream(fd)) {
            var hash = MessageDigest.getInstance("SHA-256");
            try (var out = new FileOutputStream(pending)) {
                byte[] buffer = new byte[65536];
                int n, total = 0;
                while ((n = in.read(buffer)) != -1) {
                    total += n;
                    if (total > (40 << 20)) return null;
                    hash.update(buffer, 0, n);
                    out.write(buffer, 0, n);
                }
                out.getFD().sync();
            }
            String digest = String.format("%064x", new java.math.BigInteger(1, hash.digest()));
            if (!"026ec5da9f9eede7619f2c18e1fe2766a389dd6368f998572d2edc7cb9e36411".equals(digest)) return null;
            if (!pending.renameTo(pack())) return null;
            Bundle reply = new Bundle();
            reply.putBoolean("installed", true);
            return reply;
        } catch (Exception e) { return null; }
        finally { pending.delete(); }
    }

    private ByteBuffer asset(String name, int capacity) throws IOException {
        ByteBuffer data = ByteBuffer.allocateDirect(capacity);
        try (var stream = new GZIPInputStream(name.equals("en-fa.tzf.gz") && pack().isFile()
                ? new FileInputStream(pack()) : getContext().getAssets().open(name))) {
            byte[] chunk = new byte[65536];
            int count;
            while ((count = stream.read(chunk)) != -1) data.put(chunk, 0, count);
        }
        data.flip();
        return data.slice();
    }

    @Override public synchronized Bundle call(String method, String lang, Bundle args) {
        String caller = getCallingPackage();
        if (caller == null || !CLIENTS.contains(caller)) throw new SecurityException();
        if ("install".equals(method) && args != null) return install(args);
        if (!"decode".equals(method) || args == null || lang == null) return null;
        int language = java.util.List.of("auto", "fa", "en").indexOf(lang);
        try (SharedMemory memory = args.getParcelable("audio");
             android.os.ParcelFileDescriptor cancel = args.getParcelable("cancel")) {
            if (language < 0 || memory == null || memory.getSize() < 2 ||
                memory.getSize() > 960000 || memory.getSize() % 2 != 0) return null;
            ByteBuffer audio = memory.mapReadOnly();
            try {
                if (!libraryLoaded) {
                    System.loadLibrary("speech");
                    libraryLoaded = true;
                }
                // A cancelled first decode may already have initialized the native models.
                boolean ready = modelsLoaded();
                byte[] result = transcribe(audio, language,
                    ready ? null : asset("en-fa.tzf.gz", 64 << 20),
                    ready ? null : asset("silero_vad.onnx.gz", 5 << 20),
                    ready ? null : asset("tinylid.bin.gz", 10 << 20),
                    cancel == null ? -1 : cancel.getFd());
                if (result == null) return null;
                Bundle reply = new Bundle();
                reply.putString("result", new String(result, java.nio.charset.StandardCharsets.UTF_8));
                return reply;
            } finally { SharedMemory.unmap(audio); }
        } catch (Exception | LinkageError error) { return null; }
    }

    @Override public Cursor query(Uri u, String[] p, String s, String[] a, String o) { return null; }
    @Override public Uri insert(Uri u, ContentValues v) { return null; }
    @Override public int delete(Uri u, String s, String[] a) { return 0; }
    @Override public int update(Uri u, ContentValues v, String s, String[] a) { return 0; }
    @Override public String getType(Uri u) { return null; }
}
