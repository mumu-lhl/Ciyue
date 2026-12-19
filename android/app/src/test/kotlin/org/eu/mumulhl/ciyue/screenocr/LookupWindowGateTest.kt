package org.eu.mumulhl.ciyue.screenocr

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class LookupWindowGateTest {
    @Test
    fun `opening and visible lookups block a capture until the window is hidden`() {
        val gate = LookupWindowGate()
        assertFalse(gate.isBlocking)

        gate.markOpening()
        assertTrue(gate.isBlocking)

        gate.markVisible()
        assertTrue(gate.isBlocking)
        assertTrue(gate.isVisible)

        gate.markHidden()
        assertFalse(gate.isBlocking)
    }

    @Test
    fun `a failed start clears an opening lookup but never a visible one`() {
        val gate = LookupWindowGate()
        gate.markOpening()
        gate.markOpenFailed()
        assertFalse(gate.isBlocking)

        gate.markVisible()
        gate.markOpenFailed()
        assertTrue(gate.isVisible)
    }
}
