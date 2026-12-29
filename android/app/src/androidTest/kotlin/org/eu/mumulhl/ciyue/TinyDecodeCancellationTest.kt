package org.eu.mumulhl.ciyue

import android.os.ParcelFileDescriptor
import android.system.Os
import android.system.OsConstants
import android.system.StructPollfd
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class TinyDecodeCancellationTest {
    private fun cancelled(reader: ParcelFileDescriptor): Boolean {
        val poll = StructPollfd().apply {
            fd = reader.fileDescriptor
            events = OsConstants.POLLIN.toShort()
        }
        Os.poll(arrayOf(poll), 0)
        return poll.revents.toInt() and OsConstants.POLLHUP != 0
    }

    @Test fun stopCancelsRegularDecodesButNotSearch() {
        val cancellation = TinyDecodeCancellation()
        val regular = cancellation.open(false)
        val another = cancellation.open(false)
        val search = cancellation.open(true)
        try {
            assertFalse(cancelled(regular.reader))
            assertFalse(cancelled(another.reader))
            assertFalse(cancelled(search.reader))
            cancellation.cancelRegular()
            assertTrue(cancelled(regular.reader))
            assertTrue(cancelled(another.reader))
            assertFalse(cancelled(search.reader))
            cancellation.cancelSearch()
            assertTrue(cancelled(search.reader))
        } finally {
            cancellation.cancelRegular()
            cancellation.cancelSearch()
            regular.reader.close()
            another.reader.close()
            search.reader.close()
        }
    }

    @Test fun staleSearchCompletionOrDeadlineCannotCancelReplacement() {
        val cancellation = TinyDecodeCancellation()
        val old = cancellation.open(true)
        val replacement = cancellation.open(true)
        val regular = cancellation.open(false)
        try {
            assertTrue(cancelled(old.reader))
            assertFalse(cancelled(replacement.reader))
            old.release.run() // Completion after replacement.
            old.release.run() // The stale deadline callback is also harmless.
            assertFalse(cancelled(replacement.reader))
            assertFalse(cancelled(regular.reader))
            replacement.release.run()
            assertTrue(cancelled(replacement.reader))
            assertFalse(cancelled(regular.reader))
            regular.release.run()
            assertTrue(cancelled(regular.reader))
        } finally {
            cancellation.cancelRegular()
            cancellation.cancelSearch()
            old.reader.close()
            replacement.reader.close()
            regular.reader.close()
        }
    }
}
