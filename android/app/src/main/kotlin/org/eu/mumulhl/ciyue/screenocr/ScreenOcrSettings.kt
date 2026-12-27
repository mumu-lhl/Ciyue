package org.eu.mumulhl.ciyue.screenocr

import android.content.Context
import android.content.res.AssetManager
import io.flutter.util.PathUtils
import java.io.File
import org.json.JSONArray

/**
 * Configuration shared with the Dart settings page.
 *
 * The two sides run in different isolates and the service has to know the
 * setting before Flutter exists (a boot restart), so the values live in plain
 * files in the app data directory, like the floating-window settings.
 */
object ScreenOcrSettings {
    const val ENABLED_FILE = "screen_ocr_enabled"
    const val SCRIPT_FILE = "screen_ocr_script"
    const val PINNED_FILE = "screen_ocr_pinned"
    const val MODEL_DIR_FILE = "screen_ocr_model"
    const val MODEL_SCRIPTS_FILE = "screen_ocr_model_scripts"
    const val MODELS_FILE = "screen_ocr_models"
    const val OPEN_STORE_FILE = "screen_ocr_open_store"

    /** Preferred writing system for word splitting; AUTO follows the text. */
    enum class Script(val value: String) {
        AUTO("auto"),
        LATIN("latin"),
        CYRILLIC("cyrillic"),
        CHINESE("chinese"),
        JAPANESE("japanese"),
        KOREAN("korean"),
        PERSIAN("persian"),
        DEVANAGARI("devanagari");

        companion object {
            fun parse(value: String?): Script =
                values().firstOrNull { it.value == value } ?: AUTO
        }
    }

    data class ActiveModel(
        val directory: File,
        val scripts: Set<String>,
        val assets: AssetManager? = null,
    ) {
        fun open(name: String) = assets?.open("ketab/$name") ?: File(directory, name).inputStream()
    }

    private val REQUIRED_MODEL_FILES = listOf("det.onnx", "rec.onnx", "keys.txt")

    /** The last activated model, or null when its files are gone. */
    fun activeModel(context: Context): ActiveModel? = activeModels(context).lastOrNull()

    /**
     * Every enabled model. All of them are used for recognition, so models for
     * different writing systems can run on the same screenshot independently
     * of the device language.
     */
    fun activeModels(context: Context): List<ActiveModel> {
        val raw = read(context, MODELS_FILE)
        val selected = raw?.let(::parseActiveModels) ?: listOfNotNull(legacyActiveModel(context))
        // Respect installed models. Explicit Persian selection can also use
        // the bundled reader alongside a different installed script.
        if (selected.isNotEmpty() && (script(context) != Script.PERSIAN ||
                selected.any { Script.PERSIAN.value in it.scripts })) return selected
        val bundled = ActiveModel(File("ketab"), setOf(Script.PERSIAN.value), context.assets)
        return selected + bundled
    }

    fun hasActiveModel(context: Context): Boolean = activeModels(context).isNotEmpty()

    /**
     * Identifies the active model set and script so a cached [OcrEngine] can
     * be reused until a model file or the preferred script changes.
     */
    fun modelSignature(
        models: List<ActiveModel>,
        preferredScript: Script?,
    ): String = buildString {
        append(preferredScript?.value ?: "auto")
        for (model in models) {
            append('|')
            append(model.directory.path)
            append(':')
            append(model.scripts.sorted().joinToString(","))
            if (model.assets != null) continue
            for (name in REQUIRED_MODEL_FILES) {
                val file = File(model.directory, name)
                append(':')
                append(file.length())
                append('@')
                append(file.lastModified())
            }
        }
    }

    private fun parseActiveModels(raw: String): List<ActiveModel>? = runCatching {
        val array = JSONArray(raw)
        val models = mutableListOf<ActiveModel>()
        val seen = mutableSetOf<String>()
        for (index in 0 until array.length()) {
            val entry = array.optJSONObject(index) ?: continue
            val scripts = mutableSetOf<String>()
            entry.optJSONArray("scripts")?.let { values ->
                for (scriptIndex in 0 until values.length()) {
                    values.optString(scriptIndex)
                        .trim()
                        .takeIf { it.isNotEmpty() }
                        ?.let(scripts::add)
                }
            }
            val model = validModel(entry.optString("directory").trim(), scripts) ?: continue
            if (seen.add(model.directory.path)) models += model
        }
        models
    }.getOrNull()

    private fun legacyActiveModel(context: Context): ActiveModel? = runCatching {
        val scripts = read(context, MODEL_SCRIPTS_FILE)
            ?.split(",")
            ?.map { it.trim() }
            ?.filter { it.isNotEmpty() }
            ?.toSet()
            .orEmpty()
        validModel(read(context, MODEL_DIR_FILE), scripts)
    }.getOrNull()

    private fun validModel(directoryPath: String?, scripts: Set<String>): ActiveModel? {
        if (directoryPath.isNullOrBlank() || scripts.isEmpty()) return null
        val directory = File(directoryPath)
        if (REQUIRED_MODEL_FILES.any { !File(directory, it).isFile }) return null
        return ActiveModel(directory, scripts)
    }

    /** Asks the Flutter app to open the OCR model section of the store. */
    fun requestModelStore(context: Context) {
        runCatching {
            File(
                PathUtils.getDataDirectory(context.applicationContext),
                OPEN_STORE_FILE,
            ).writeText("true")
        }
    }

    fun isEnabled(context: Context): Boolean =
        read(context, ENABLED_FILE)?.equals("true", ignoreCase = true) == true

    /** Persists the switch so the notification's stop action survives a restart. */
    fun setEnabled(context: Context, enabled: Boolean) {
        runCatching {
            File(
                PathUtils.getDataDirectory(context.applicationContext),
                ENABLED_FILE,
            ).writeText(if (enabled) "true" else "false")
        }
    }

    /** Preferred word-splitting script; AUTO lets the recognized text decide. */
    fun script(context: Context): Script =
        Script.parse(read(context, SCRIPT_FILE))

    /**
     * Whether the word selection stays on screen after a lookup opens.
     *
     * Pinned sessions let the user pick several words from the same frozen
     * screenshot instead of re-running recognition for every lookup.
     */
    fun isPinned(context: Context): Boolean =
        read(context, PINNED_FILE)?.equals("true", ignoreCase = true) == true

    fun setPinned(context: Context, pinned: Boolean) {
        runCatching {
            File(
                PathUtils.getDataDirectory(context.applicationContext),
                PINNED_FILE,
            ).writeText(if (pinned) "true" else "false")
        }
    }

    private fun read(context: Context, name: String): String? =
        runCatching {
            val file = File(PathUtils.getDataDirectory(context.applicationContext), name)
            if (file.exists()) file.readText().trim() else null
        }.getOrNull()
}
