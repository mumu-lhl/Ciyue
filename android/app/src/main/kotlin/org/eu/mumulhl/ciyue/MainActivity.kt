package org.eu.mumulhl.ciyue

import android.content.pm.PackageInstaller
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
    private var conversation: ConversationAudio? = null
    private var conversationExport: ConversationExport? = null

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

    private var stagedVoice: File? = null

    private var updateReceiver: android.content.BroadcastReceiver? = null

    private var pendingVoicePrompt: Intent? = null

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) showVoicePrompt()
    }

    private fun showVoicePrompt() {
        val prompt = pendingVoicePrompt ?: return
        if (!hasWindowFocus() || isFinishing || isDestroyed) return
        pendingVoicePrompt = null
        runCatching { startActivity(prompt) }.onFailure { finishVoice(false) }
    }

    private fun finishVoice(ok: Boolean?) {
        pendingVoicePrompt = null
        updateReceiver?.let { runCatching { unregisterReceiver(it) } }
        updateReceiver = null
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

    private val voicePackage = "org.woheller69.ttsengine.ciyue"
    private val voiceFeed = "https://github.com/Graveyard9988/Ciyue/releases/download/"
    private var onlineVoice = false

    private fun remoteStream(name: String): java.io.InputStream {
        val connection = java.net.URL(voiceFeed + name).openConnection() as javax.net.ssl.HttpsURLConnection
        connection.useCaches = false
        connection.connectTimeout = 15000
        connection.readTimeout = 45000
        require(connection.responseCode == 200 && connection.url.protocol == "https")
        return connection.inputStream
    }

    private fun digestHex(bytes: ByteArray) = bytes.joinToString("") { "%02x".format(it) }

    @Suppress("DEPRECATION")
    private fun installedVoice() = try {
        packageManager.getPackageInfo(voicePackage, android.content.pm.PackageManager.GET_SIGNATURES)
    } catch (_: android.content.pm.PackageManager.NameNotFoundException) {
        null
    }

    @Suppress("DEPRECATION")
    private fun checkVoice(apk: File, version: Int?) {
        val flags = if (Build.VERSION.SDK_INT >= 28)
            android.content.pm.PackageManager.GET_SIGNING_CERTIFICATES
        else android.content.pm.PackageManager.GET_SIGNATURES
        val info = requireNotNull(packageManager.getPackageArchiveInfo(apk.path, flags))
        require(info.packageName == voicePackage)
        val installed = installedVoice()
        val signers = if (Build.VERSION.SDK_INT >= 28) {
            val signing = requireNotNull(info.signingInfo)
            require(!signing.hasMultipleSigners())
            signing.signingCertificateHistory
        } else info.signatures
        require(!signers.isNullOrEmpty())
        if (installed != null) {
            val current = if (Build.VERSION.SDK_INT >= 28) {
                packageManager.getPackageInfo(voicePackage, flags).signingInfo?.apkContentsSigners
            } else installed.signatures
            if (current?.size != 1 || !signers.contains(current.first())) {
                throw SecurityException("voice signer mismatch")
            }
            require(info.versionCode > installed.versionCode)
        }
        if (version != null) {
            require(info.versionCode == version)
            require(signers.any {
                digestHex(java.security.MessageDigest.getInstance("SHA-256").digest(it.toByteArray())) ==
                    "b405bd540867b971f17ca78da1a85d8fc818f41e956fee4f80cf4514ce3727c1"
            })
        }
    }

    private fun beginVoiceInstall() {
        if (onlineVoice) stageVoiceApk(null) else pickVoiceApk()
    }

    // Only request unattended updates when Android records Ciyue as installer.
    // PackageInstaller remains authoritative and can still require confirmation.
    @android.annotation.TargetApi(31)
    private fun updateVoice(apk: File) {
        val installer = packageManager.packageInstaller
        val params = PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL)
        params.setAppPackageName(voicePackage)
        params.setSize(apk.length())
        params.setRequireUserAction(PackageInstaller.SessionParams.USER_ACTION_NOT_REQUIRED)
        val id = installer.createSession(params)
        try {
            installer.openSession(id).use { session ->
                session.openWrite("base.apk", 0, apk.length()).use { output ->
                    apk.inputStream().use { it.copyTo(output) }
                    session.fsync(output)
                }
                val action = "$packageName.VOICE_UPDATE.${java.util.UUID.randomUUID()}"
                val receiver = object : android.content.BroadcastReceiver() {
                    override fun onReceive(context: android.content.Context, intent: Intent) {
                        if (intent.action != action || updateReceiver !== this) return
                        when (intent.getIntExtra(PackageInstaller.EXTRA_STATUS, -1)) {
                            PackageInstaller.STATUS_PENDING_USER_ACTION -> {
                                @Suppress("DEPRECATION")
                                val prompt = intent.getParcelableExtra<Intent>(Intent.EXTRA_INTENT)
                                if (prompt == null || isDestroyed || isFinishing) {
                                    finishVoice(false)
                                } else {
                                    pendingVoicePrompt = prompt
                                    showVoicePrompt()
                                }
                            }
                            PackageInstaller.STATUS_SUCCESS -> finishVoice(true)
                            PackageInstaller.STATUS_FAILURE_ABORTED -> finishVoice(null)
                            else -> finishVoice(false)
                        }
                    }
                }
                val callback = android.app.PendingIntent.getBroadcast(
                    this, id, Intent(action).setPackage(packageName),
                    android.app.PendingIntent.FLAG_MUTABLE
                )
                runOnUiThread {
                    if (!isDestroyed && !isFinishing && voiceResult != null) {
                        runCatching {
                            androidx.core.content.ContextCompat.registerReceiver(
                                this, receiver, android.content.IntentFilter(action),
                                androidx.core.content.ContextCompat.RECEIVER_NOT_EXPORTED
                            )
                            updateReceiver = receiver
                            installer.openSession(id).use { it.commit(callback.intentSender) }
                        }.onFailure {
                            runCatching { installer.abandonSession(id) }
                            finishVoice(false)
                        }
                    } else runCatching { installer.abandonSession(id) }
                }
            }
        } catch (error: Exception) {
            runCatching { installer.abandonSession(id) }
            throw error
        }
    }

    private fun stageVoiceApk(uri: Uri?) {
        Thread {
            val directory = File(cacheDir, "voice-installer")
            val apk = File(directory, "voice-${java.util.UUID.randomUUID()}.apk")
            val request = runCatching {
                directory.mkdirs()
                directory.listFiles()?.filter {
                    it.extension == "apk" && System.currentTimeMillis() - it.lastModified() > 86400000L
                }?.forEach { it.delete() }
                val metadata = if (uri == null) {
                    remoteStream("voice-channel/voice.json").use {
                        val buffer = ByteArray(4097)
                        var count = 0
                        while (count < buffer.size) {
                            val n = it.read(buffer, count, buffer.size - count)
                            if (n < 0) break
                            count += n
                        }
                        require(count in 1..4096)
                        org.json.JSONObject(String(buffer, 0, count))
                    }
                } else null
                val version = metadata?.getInt("version")
                if (version != null && (installedVoice()?.versionCode ?: 0) >= version) {
                    runOnUiThread { finishVoice(true) }
                    return@Thread
                }
                val hash = java.security.MessageDigest.getInstance("SHA-256")
                val stream = if (uri == null) remoteStream("voice-preview-$version/sherpa.apk") else {
                    require(uri.scheme == "content")
                    requireNotNull(contentResolver.openInputStream(uri))
                }
                stream.use { input ->
                    apk.outputStream().use { output ->
                        val buffer = ByteArray(65536)
                        var total = 0L
                        while (true) {
                            val n = input.read(buffer)
                            if (n < 0) break
                            total += n
                            require(total <= 256L * 1024 * 1024)
                            hash.update(buffer, 0, n)
                            output.write(buffer, 0, n)
                        }
                    }
                }
                if (metadata != null) require(digestHex(hash.digest()) == metadata.getString("sha256"))
                checkVoice(apk, version)
                if (version != null && Build.VERSION.SDK_INT >= 31 && installedVoice() != null &&
                    packageManager.getInstallSourceInfo(voicePackage).installingPackageName == packageName
                ) {
                    updateVoice(apk)
                    apk.delete()
                    return@Thread
                }
                val source = androidx.core.content.FileProvider.getUriForFile(
                    this, "$packageName.voiceinstaller", apk
                )
                Intent(Intent.ACTION_VIEW)
                    .setDataAndType(source, "application/vnd.android.package-archive")
                    .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    .putExtra(Intent.EXTRA_RETURN_RESULT, true)
            }.onFailure { error ->
                apk.delete()
                if (error is SecurityException && error.message == "voice signer mismatch") {
                    runOnUiThread {
                        voiceResult?.error("signature", "Incompatible companion", null)
                        voiceResult = null
                    }
                    return@Thread
                }
            }.getOrNull()
            runOnUiThread {
                if (request == null || isFinishing || isDestroyed ||
                    runCatching { startActivityForResult(request, 7304) }.isFailure
                ) {
                    apk.delete()
                    finishVoice(false)
                } else {
                    stagedVoice = apk
                }
            }
        }.start()
    }

    override fun onActivityResult(
        requestCode: Int, resultCode: Int, data: Intent?
    ) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == ConversationExport.REQUEST) {
            conversationExport?.complete(resultCode, data)
            return
        }
        if (requestCode in 7302..7304 && voiceResult == null) return
        when (requestCode) {
            7304 -> {
                stagedVoice?.delete()
                stagedVoice = null
                return finishVoice(if (resultCode == RESULT_CANCELED) null else resultCode == RESULT_OK)
            }
            7302 -> {
                if (Build.VERSION.SDK_INT >= 26 && packageManager.canRequestPackageInstalls()) {
                    runCatching { beginVoiceInstall() }.onFailure { finishVoice(false) }
                } else finishVoice(false)
                return
            }
            7303 -> {
                val source = data?.data
                if (resultCode == RESULT_OK && source != null) stageVoiceApk(source)
                else finishVoice(if (resultCode == RESULT_CANCELED) null else false)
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
        conversation?.dispose()
        conversationExport?.dispose()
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
        conversation?.dispose()
        conversationExport?.dispose()
        conversation = ConversationAudio(this, flutterEngine.dartExecutor.binaryMessenger)
        conversationExport = ConversationExport(this, flutterEngine.dartExecutor.binaryMessenger)
        io.flutter.plugin.common.MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ciyue/voiceInstall")
            .setMethodCallHandler { call, result ->
                val supported = packageManager.resolveContentProvider(
                    "$packageName.voiceinstaller", 0
                ) != null
                if (call.method == "language") {
                    val text = (call.arguments as? String).orEmpty().take(2048)
                    Thread {
                        val code = runCatching {
                            if (Build.VERSION.SDK_INT < 29 || text.isBlank()) return@runCatching null
                            val manager = getSystemService(android.view.textclassifier.TextClassificationManager::class.java)
                            val query = android.view.textclassifier.TextLanguage.Request.Builder(text).build()
                            val answer = manager?.textClassifier?.detectLanguage(query) ?: return@runCatching null
                            if (answer.localeHypothesisCount == 0) return@runCatching null
                            val locale = answer.getLocale(0)
                            locale.language.takeIf { answer.getConfidenceScore(locale) >= 0.75f }
                        }.getOrNull()
                        runOnUiThread { result.success(code) }
                    }.start()
                    return@setMethodCallHandler
                }
                if (call.method == "supported") {
                    result.success(supported)
                    return@setMethodCallHandler
                }
                if (voiceResult != null || voiceInstall != null) {
                    result.error("busy", "Installation in progress", null)
                    return@setMethodCallHandler
                }
                if ((call.method == "apk" || call.method == "online") && supported) {
                    onlineVoice = call.method == "online"
                    voiceResult = result
                    runCatching {
                        if (Build.VERSION.SDK_INT >= 26 && !packageManager.canRequestPackageInstalls()) {
                            startActivityForResult(Intent(
                                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                Uri.parse("package:$packageName")
                            ), 7302)
                        } else beginVoiceInstall()
                    }.onFailure { finishVoice(false) }
                    return@setMethodCallHandler
                }
                val stable = call.method == "installStable" || call.method == "replaceStable"
                val replacing = call.method == "replace" || call.method == "replaceStable"
                if (!stable && !replacing && call.method != "install") {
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
                    if (stable) "$voicePackage.stable" else voicePackage,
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
