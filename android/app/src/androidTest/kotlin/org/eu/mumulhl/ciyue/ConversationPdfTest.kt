package org.eu.mumulhl.ciyue

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.pdf.PdfRenderer
import android.os.ParcelFileDescriptor
import android.text.Layout
import android.text.StaticLayout
import android.text.TextPaint
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.Assert.*
import org.junit.Test
import java.io.File

class ConversationPdfTest {
    @Test fun preservesBilingualLinesAcrossPageBreaks() {
        val text = (1..80).joinToString("\n") {
            "سلام دنیا $it، " + "آزمایش ترجمهٔ فارسی و انگلیسی ".repeat(5) + "\nEnglish line $it"
        } + "\nآخرین سطر فارسی"
        val paint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply { textSize = 13f }
        val reference = StaticLayout.Builder.obtain(text, 0, text.length, paint, 515)
            .setAlignment(Layout.Alignment.ALIGN_NORMAL).setLineSpacing(4f, 1f).build()
        val file = File.createTempFile("captions", ".pdf",
            InstrumentationRegistry.getInstrumentation().targetContext.cacheDir)
        try {
            file.outputStream().use { writePdf(text, it) }
            PdfRenderer(ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY)).use { pdf ->
                assertTrue(pdf.pageCount > 1)
                var line = 0
                repeat(pdf.pageCount) { index ->
                    val top = reference.getLineTop(line)
                    val bitmap = Bitmap.createBitmap(1190, 1684, Bitmap.Config.ARGB_8888)
                    bitmap.eraseColor(Color.WHITE)
                    pdf.openPage(index).use { page ->
                        page.render(bitmap, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                    }
                    val expected = Bitmap.createBitmap(1190, 1684, Bitmap.Config.ARGB_8888)
                    expected.eraseColor(Color.WHITE)
                    val canvas = Canvas(expected)
                    canvas.scale(2f, 2f)
                    canvas.translate(40f, 40f - top)
                    reference.draw(canvas)
                    val first = line
                    while (line < reference.lineCount && reference.getLineBottom(line) - top <= 762) {
                        // Compare ink against Android's shaped RTL/LTR rendering, allowing
                        // small differences between PDF rasterization and Canvas hinting.
                        val y0 = 2 * (40 + reference.getLineTop(line) - top)
                        val y1 = 2 * (40 + reference.getLineBottom(line) - top)
                        var ink = 0
                        var matched = 0
                        for (y in y0 until y1) for (x in 76..1114) {
                            if (Color.red(expected.getPixel(x, y)) >= 120) continue
                            ink++
                            if ((y-2..y+2).any { row ->
                                (x-2..x+2).any { col -> Color.red(bitmap.getPixel(col, row)) < 190 }
                            }) matched++
                        }
                        assertTrue("page $index line $line", ink > 0 && matched >= ink * 0.85)
                        line++
                    }
                    assertTrue(line > first)
                    bitmap.recycle()
                    expected.recycle()
                }
                assertEquals(reference.lineCount, line)
            }
        } finally {
            file.delete()
        }
    }
}
