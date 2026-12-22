package org.eu.mumulhl.ciyue

import org.junit.Assert.assertEquals
import org.junit.Test

class TextIntentUtilsTest {
    @Test
    fun skipsEmptyOrUnsupportedExtrasInPriorityOrder() {
        assertEquals("سلام", TextIntentUtils.firstText("  ", 42, " سلام "))
        assertEquals("first", TextIntentUtils.firstText("first", "second"))
        assertEquals("", TextIntentUtils.firstText(null, listOf(1, " ")))
    }

    @Test
    fun preservesSharedWordsFromArraysAndLists() {
        assertEquals("یک دو", TextIntentUtils.firstText(arrayOf(" یک ", null, "دو")))
        assertEquals("one two", TextIntentUtils.firstText(listOf("one", "", 1, "two")))
    }
}
