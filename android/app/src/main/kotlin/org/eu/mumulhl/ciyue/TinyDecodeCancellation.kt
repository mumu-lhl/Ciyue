package org.eu.mumulhl.ciyue

import android.os.ParcelFileDescriptor

/** Owns the write ends of TinyASR cancellation pipes on the main thread. */
internal class TinyDecodeCancellation {
    private val regularWriters = mutableSetOf<ParcelFileDescriptor>()
    private var searchWriter: ParcelFileDescriptor? = null

    class Request(val reader: ParcelFileDescriptor, val release: Runnable)

    fun open(search: Boolean): Request {
        if (search) cancelSearch()
        val (reader, writer) = ParcelFileDescriptor.createPipe()
        if (search) searchWriter = writer else regularWriters.add(writer)
        // Both completion and deadline release only this request's descriptor.
        return Request(reader, Runnable {
            if (searchWriter === writer) cancelSearch()
            else if (regularWriters.remove(writer)) runCatching { writer.close() }
        })
    }

    fun cancelSearch() {
        val writer = searchWriter
        searchWriter = null
        runCatching { writer?.close() }
    }

    fun cancelRegular() {
        regularWriters.forEach { runCatching { it.close() } }
        regularWriters.clear()
    }
}
