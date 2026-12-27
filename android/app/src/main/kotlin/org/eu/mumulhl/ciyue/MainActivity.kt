package org.eu.mumulhl.ciyue

import android.content.Intent
import android.graphics.Color
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.view.KeyEvent
import android.view.WindowManager
import androidx.core.net.toUri
import androidx.core.view.WindowCompat
import androidx.documentfile.provider.DocumentFile
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import org.eu.mumulhl.ciyue.screenocr.ScreenOcrPermissions
import org.eu.mumulhl.ciyue.screenocr.ScreenOcrService
import org.eu.mumulhl.ciyue.screenocr.ScreenOcrSettings
import java.io.BufferedInputStream
import java.io.BufferedOutputStream
import java.io.File

class MainActivity : FlutterActivity() {
    companion object {
        const val OPEN_DICTIONARY_DOCUMENT_TREE = 0
        const val CREATE_FILE = 1
        const val GET_DIRECTORY = 2
        const val REQUEST_OVERLAY_PERMISSION = 3
        const val OPEN_AUDIO_DOCUMENT_TREE = 4
        const val OPEN_HUNSPELL_DOCUMENT_TREE = 5
        const val PICK_DICTIONARY_DIRECTORY_PATH = 6
        const val OPEN_OCR_MODEL_DOCUMENT_TREE = 7
        const val OPEN_OCR_MODEL_ZIP = 8
    }

    private lateinit var configurator: EngineConfigurator

    private fun enableEdgeToEdge() {
        WindowCompat.setDecorFitsSystemWindows(window, false)
        window.statusBarColor = Color.TRANSPARENT
        window.navigationBarColor = Color.TRANSPARENT
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            window.isNavigationBarContrastEnforced = false
        }
    }

    private fun openDirectory() {
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE)
        startActivityForResult(intent, OPEN_DICTIONARY_DOCUMENT_TREE)
    }

    private fun openAudioDirectory() {
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE)
        startActivityForResult(intent, OPEN_AUDIO_DOCUMENT_TREE)
    }

    private fun openHunspellDirectory() {
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE)
        startActivityForResult(intent, OPEN_HUNSPELL_DOCUMENT_TREE)
    }

    private fun openOcrModelDirectory() {
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE)
        startActivityForResult(intent, OPEN_OCR_MODEL_DOCUMENT_TREE)
    }

    private fun openOcrModelZip() {
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            type = "application/zip"
            addCategory(Intent.CATEGORY_OPENABLE)
        }
        startActivityForResult(intent, OPEN_OCR_MODEL_ZIP)
    }

    // Full flavor (#800): same picker as the copy flows above, but the
    // result is resolved to a filesystem path by the configurator instead
    // of being copied, so Dart can scan the picked tree directly.
    private fun pickDictionaryDirectoryPath() {
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE)
        startActivityForResult(intent, PICK_DICTIONARY_DIRECTORY_PATH)
    }

    private fun createFile() {
        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
            setType("application/json")
            putExtra(Intent.EXTRA_TITLE, "ciyue.json")
        }
        startActivityForResult(intent, CREATE_FILE)
    }

    private fun getDirectory() {
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE)
        startActivityForResult(intent, GET_DIRECTORY)
    }

    private fun openOverlaySettings() {
        try {
            startActivityForResult(
                Intent(
                    Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                    "package:$packageName".toUri(),
                ),
                REQUEST_OVERLAY_PERMISSION,
            )
        } catch (error: Exception) {
            // Some devices do not expose the screen; the settings page
            // re-checks the permission when the app resumes.
        }
    }

    private fun openAccessibilitySettings() {
        try {
            startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS))
        } catch (error: Exception) {
            // The list screen is missing on a few OEM builds; the settings
            // page re-checks the service state when the app resumes.
        }
    }

    private fun setSecureFlag(secure: Boolean) {
        if (secure) {
            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        } else {
            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
    }

    private var voiceInstall: io.flutter.plugin.common.MethodChannel.Result? = null

    private fun finishVoiceInstall(status: String) {
        val callback = voiceInstall
        voiceInstall = null
        callback?.success(status)
    }

    private var voiceResult: io.flutter.plugin.common.MethodChannel.Result? = null

    private fun finishVoice(ok: Boolean) {
        val callback = voiceResult
        voiceResult = null
        callback?.success(ok)
    }

    private fun pickVoiceApk() {
        val picker = Intent(Intent.ACTION_OPEN_DOCUMENT)
            .addCategory(Intent.CATEGORY_OPENABLE)
            .setType("application/vnd.android.package-archive")
        startActivityForResult(picker, 7303)
    }

    private fun stageVoiceApk(uri: Uri) {
        Thread {
            val directory = File(cacheDir, "voice-installer").apply { mkdirs() }
            val apk = File(directory, "companion.apk")
            val request = runCatching {
                require(uri.scheme == "content")
                contentResolver.openInputStream(uri)!!.use { input ->
                    apk.outputStream().use { output ->
                        val buffer = ByteArray(65536)
                        var total = 0L
                        while (true) {
                            val n = input.read(buffer)
                            if (n < 0) break
                            total += n
                            require(total <= 256L * 1024 * 1024)
                            output.write(buffer, 0, n)
                        }
                    }
                }
                val info = packageManager.getPackageArchiveInfo(apk.path, 0)
                require(info?.packageName == "org.woheller69.ttsengine.ciyue")
                val source = androidx.core.content.FileProvider.getUriForFile(
                    this, "$packageName.voiceinstaller", apk
                )
                Intent(Intent.ACTION_VIEW)
                    .setDataAndType(source, "application/vnd.android.package-archive")
                    .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    .putExtra(Intent.EXTRA_RETURN_RESULT, true)
            }.getOrNull()
            runOnUiThread {
                if (request == null || isFinishing || isDestroyed ||
                    runCatching { startActivityForResult(request, 7304) }.isFailure
                ) finishVoice(false)
            }
        }.start()
    }

    override fun onActivityResult(
        requestCode: Int, resultCode: Int, data: Intent?
    ) {
        super.onActivityResult(requestCode, resultCode, data)
        when (requestCode) {
            7304 -> return finishVoice(resultCode == RESULT_OK)
            7302 -> {
                if (Build.VERSION.SDK_INT >= 26 && packageManager.canRequestPackageInstalls()) {
                    runCatching { pickVoiceApk() }.onFailure { finishVoice(false) }
                } else finishVoice(false)
                return
            }
            7303 -> {
                val source = data?.data
                if (resultCode == RESULT_OK && source != null) stageVoiceApk(source)
                else finishVoice(false)
                return
            }
        }
        if (requestCode == 7301) {
            finishVoiceInstall(when (resultCode) {
                RESULT_OK -> "installed"
                RESULT_FIRST_USER -> data?.getStringExtra("ciyue.previous")
                    ?.let { "conflict:$it" } ?: "unsupported"
                RESULT_CANCELED -> "cancelled"
                else -> "failed"
            })
            return
        }

        // Handled separately from the copy flows below: cancellation must
        // also complete the pending MethodChannel result (with null), so
        // this branch runs for every result code, not just RESULT_OK.
        if (requestCode == PICK_DICTIONARY_DIRECTORY_PATH) {
            if (::configurator.isInitialized) {
                configurator.handleDirectoryPathPickResult(resultCode, data)
            }
            return
        }

        // The overlay settings screen reports RESULT_CANCELED even when the
        // user granted the permission, so the result code is ignored and the
        // permission is checked directly.
        if (requestCode == REQUEST_OVERLAY_PERMISSION) {
            if (ScreenOcrSettings.isEnabled(this) && ScreenOcrPermissions.canDrawOverlays(this)) {
                ScreenOcrService.start(this)
            }
            return
        }

        if (resultCode == RESULT_OK) {
            when (requestCode) {
                OPEN_DICTIONARY_DOCUMENT_TREE -> openDocumentTree(data, "dictionaries")
                OPEN_AUDIO_DOCUMENT_TREE -> openDocumentTree(data, "audios")
                OPEN_HUNSPELL_DOCUMENT_TREE -> openDocumentTree(data, "hunspell")
                OPEN_OCR_MODEL_DOCUMENT_TREE -> data?.data?.also {
                    configurator.copyOcrModelDirectory(it)
                }
                OPEN_OCR_MODEL_ZIP -> data?.data?.also {
                    configurator.copyOcrModelZip(it)
                }
                CREATE_FILE -> createFileHandler(data)
                GET_DIRECTORY -> getDirectoryHandler(data)
            }
        }
    }

    private fun getDirectoryHandler(data: Intent?) {
        data?.data?.also { uri ->
            contentResolver.takePersistableUriPermission(
                uri, Intent.FLAG_GRANT_READ_URI_PERMISSION
            )
            contentResolver.takePersistableUriPermission(
                uri, Intent.FLAG_GRANT_WRITE_URI_PERMISSION
            )
            configurator.methodChannel!!.invokeMethod("getDirectory", uri.toString())
        }
    }

    private fun createFileHandler(data: Intent?) {
        data?.data?.also { uri ->
            contentResolver.openOutputStream(uri)?.use { outputStream ->
                outputStream.write(configurator.exportContent.toByteArray())
                configurator.exportContent = ""
            }
        }
    }

    private fun openDocumentTree(data: Intent?, destination: String) {
        data?.data?.also { uri ->
            val takeFlags: Int = Intent.FLAG_GRANT_READ_URI_PERMISSION
            contentResolver.takePersistableUriPermission(
                uri, takeFlags
            )
            configurator.copyDirectory(uri, destination)
        }
    }

    private fun ensureConfigurator() {
        if (!::configurator.isInitialized) {
            configurator = EngineConfigurator(this)
            configurator.callback = object : EngineConfigurator.Callback {
                override fun onOpenDirectory() = openDirectory()
                override fun onOpenAudioDirectory() = openAudioDirectory()
                override fun onOpenHunspellDirectory() = openHunspellDirectory()
                override fun onOpenOcrModelDirectory() = openOcrModelDirectory()
                override fun onOpenOcrModelZip() = openOcrModelZip()
                override fun onPickDictionaryDirectoryPath() =
                    pickDictionaryDirectoryPath()
                override fun onCreateFile() = createFile()
                override fun onGetDirectory() = getDirectory()
                override fun onSetSecureFlag(secure: Boolean) = setSecureFlag(secure)
                override fun onOpenOverlaySettings() = openOverlaySettings()
                override fun onOpenAccessibilitySettings() =
                    openAccessibilitySettings()
            }
        }
    }

    /**
     * Takes the paging keys for the app while the e-ink mode is on.
     *
     * The volume rocker and the page keys of an e-ink device are dispatched
     * here before the engine sees them, and a WebView holding the focus would
     * swallow them anyway. When Dart has not asked for the keys, they are
     * handed back unchanged so the volume keeps working as a volume key.
     */
    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        if (::configurator.isInitialized && configurator.pagingEnabled) {
            val direction = when (event.keyCode) {
                KeyEvent.KEYCODE_VOLUME_UP, KeyEvent.KEYCODE_PAGE_UP -> -1
                KeyEvent.KEYCODE_VOLUME_DOWN, KeyEvent.KEYCODE_PAGE_DOWN -> 1
                else -> 0
            }
            if (direction != 0) {
                // Repeats are forwarded on purpose: holding the key must keep
                // stepping through the entry.
                if (event.action == KeyEvent.ACTION_DOWN) {
                    configurator.page(direction)
                }
                return true
            }
        }
        return super.dispatchKeyEvent(event)
    }

    override fun onDestroy() {
        finishVoice(false)
        finishVoiceInstall("cancelled")
        if (::configurator.isInitialized) {
            configurator.dispose()
        }
        super.onDestroy()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        ensureConfigurator()
        configurator.configure(flutterEngine)
        io.flutter.plugin.common.MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ciyue/voiceInstall")
            .setMethodCallHandler { call, result ->
                val supported = packageManager.resolveContentProvider(
                    "$packageName.voiceinstaller", 0
                ) != null
                if (call.method == "supported") {
                    result.success(supported)
                    return@setMethodCallHandler
                }
                if (voiceResult != null || voiceInstall != null) {
                    result.error("busy", "Installation in progress", null)
                    return@setMethodCallHandler
                }
                if (call.method == "apk" && supported) {
                    voiceResult = result
                    runCatching {
                        if (Build.VERSION.SDK_INT >= 26 && !packageManager.canRequestPackageInstalls()) {
                            startActivityForResult(Intent(
                                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                Uri.parse("package:$packageName")
                            ), 7302)
                        } else pickVoiceApk()
                    }.onFailure { finishVoice(false) }
                    return@setMethodCallHandler
                }
                val replacing = call.method == "replace"
                if (!replacing && call.method != "install") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val model = if (replacing) call.argument<String>("model") else call.arguments as? String
                val previous = if (replacing) call.argument<String>("previous") else null
                if (replacing && previous.isNullOrBlank()) {
                    result.success("failed")
                    return@setMethodCallHandler
                }
                if (voiceInstall != null || model !in setOf("fa_IR-gyro-medium", "en_US-ryan-medium")) {
                    result.success("failed")
                    return@setMethodCallHandler
                }
                val request = Intent().setClassName(
                    "org.woheller69.ttsengine.ciyue",
                    "com.k2fsa.sherpa.onnx.tts.engine.ManageLanguagesActivity"
                ).putExtra("ciyue.model", model)
                if (replacing) request.putExtra("ciyue.previous", previous)
                voiceInstall = result
                runCatching {
                    // The engine verifies callingPackage before starting a download.
                    startActivityForResult(request, 7301)
                }.onFailure { finishVoiceInstall("failed") }
            }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        ensureConfigurator()
        // If the user enabled the floating lookup and the service was killed
        // (for example by a low-memory kill), opening the app brings it back.
        ScreenOcrService.startIfEnabled(this)
        handleProcessTextIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleProcessTextIntent(intent)
    }

    private fun handleProcessTextIntent(intent: Intent?) {
        if (intent?.action == Intent.ACTION_PROCESS_TEXT) {
            val text = TextIntentUtils.extractText(intent)
            configurator.handleProcessText(text)
        }
    }
}
