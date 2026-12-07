package org.eu.mumulhl.ciyue.screenocr

/**
 * Tracks whether Ciyue's floating dictionary window is on screen or about to
 * appear.
 *
 * The OCR overlay freezes a bitmap of the whole display, so a capture that
 * starts while the dictionary is visible (or still opening) puts that window
 * into the frozen image. The capture path waits for this gate to clear before
 * it takes the frame.
 *
 * Every transition happens on the main thread, so no locking is needed.
 */
class LookupWindowGate {
    enum class State { NONE, OPENING, VISIBLE }

    var state: State = State.NONE
        private set

    val isBlocking: Boolean get() = state != State.NONE
    val isVisible: Boolean get() = state == State.VISIBLE

    /** A lookup was requested but its window has not reported `onStart` yet. */
    fun markOpening() {
        state = State.OPENING
    }

    /** The activity window is on screen (`onStart` / `onNewIntent`). */
    fun markVisible() {
        state = State.VISIBLE
    }

    /** The activity window left the screen (`onStop` / `onDestroy`). */
    fun markHidden() {
        state = State.NONE
    }

    /** The activity could not be started; stop deferring captures. */
    fun markOpenFailed() {
        if (state == State.OPENING) state = State.NONE
    }
}
