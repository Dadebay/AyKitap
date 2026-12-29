package com.aykitap.aykitap

import android.content.ActivityNotFoundException
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.database.Cursor
import android.graphics.drawable.ColorDrawable
import android.net.Uri
import android.os.Bundle
import android.provider.OpenableColumns
import android.view.KeyEvent
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream

/// Backs the "Open with" flow: a book file tapped in another app (Telegram,
/// Files, mail, ...) arrives here as an ACTION_VIEW intent (see the
/// intent-filter in AndroidManifest.xml). MethodChannel hands the resolved
/// local file path to IncomingFileService on the Dart side, which imports it
/// into OwnBooksStore and opens the matching reader — the same path a
/// manually-picked file already takes.
///
/// Also backs the `aykitap://book/<id>` deep link (same ACTION_VIEW intent,
/// distinguished by scheme): the raw URI is handed to DeepLinkService on the
/// Dart side, which parses it and pushes the matching book detail screen.
class AppActivity : FlutterFragmentActivity() {
    private val fileChannelName = "com.aykitap.aykitap/incoming_file"
    private val deepLinkChannelName = "com.aykitap.aykitap/deep_link"
    private val translateChannelName = "com.aykitap.aykitap/translate"
    private val readerVolumeChannelName = "com.aykitap.aykitap/reader_volume"
    private var fileChannel: MethodChannel? = null
    private var deepLinkChannel: MethodChannel? = null
    private var readerVolumeChannel: MethodChannel? = null
    private var readerActive = false
    private var readerHasChapters = false
    private var activeVolumeKey = KeyEvent.KEYCODE_UNKNOWN
    private var volumeLongTriggered = false
    private var newYearIcon: Boolean? = null
    private var openedAnotherScreen = false
    private var pendingPath: String? = null
    private var pendingLink: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        // The app has a *manual* light/dark switch (AppTheme, stored by
        // Flutter's shared_preferences under "flutter.is_dark_theme") that is
        // independent of the OS dark-mode setting. The native launch window
        // would otherwise show a colour chosen by the OS theme, so in the
        // app's light mode users saw a dark flash before Flutter's themed
        // splash drew. Reading the stored preference here lets the native
        // window match the app's own theme right away — no dark shadow.
        val prefs = getSharedPreferences("FlutterSharedPreferences", MODE_PRIVATE)
        val isDark = prefs.getBoolean("flutter.is_dark_theme", true) // AppTheme defaults to dark
        val bg = if (isDark) 0xFF13131A.toInt() else 0xFFF6F6F9.toInt()
        window.setBackgroundDrawable(ColorDrawable(bg))
        super.onCreate(savedInstanceState)
        pendingPath = resolveIncomingFile(intent)
        pendingLink = resolveDeepLink(intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        fileChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, fileChannelName).apply {
            setMethodCallHandler { call, result ->
                if (call.method == "getInitialFile") {
                    result.success(pendingPath)
                    pendingPath = null
                } else {
                    result.notImplemented()
                }
            }
        }
        deepLinkChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, deepLinkChannelName).apply {
            setMethodCallHandler { call, result ->
                if (call.method == "getInitialLink") {
                    result.success(pendingLink)
                    pendingLink = null
                } else {
                    result.notImplemented()
                }
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, translateChannelName).setMethodCallHandler { call, result ->
            when (call.method) {
                "openSelectedText" -> {
                    val text = (call.arguments as? String)?.trim().orEmpty()
                    result.success(text.isNotEmpty() && openSelectedTextInTranslate(text))
                }
                "openInChrome" -> {
                    val url = call.arguments as? String
                    result.success(url != null && openInChrome(url))
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.aykitap.aykitap/app_icon").setMethodCallHandler { call, result ->
            if (call.method == "setNewYear") {
                newYearIcon = call.arguments as? Boolean
                result.success(null)
            } else {
                result.notImplemented()
            }
        }
        readerVolumeChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, readerVolumeChannelName).apply {
            setMethodCallHandler { call, result ->
                if (call.method == "setReaderActive") {
                    val options = call.arguments as? Map<*, *>
                    readerActive = options?.get("active") == true
                    readerHasChapters = options?.get("chapters") == true
                    activeVolumeKey = KeyEvent.KEYCODE_UNKNOWN
                    volumeLongTriggered = false
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
        }
    }

    override fun onStart() {
        super.onStart()
        openedAnotherScreen = false
    }

    // Every startActivity variant ends up here.
    override fun startActivityForResult(intent: Intent, requestCode: Int, options: Bundle?) {
        openedAnotherScreen = true
        super.startActivityForResult(intent, requestCode, options)
    }

    // Some launchers close the app when its icon changes, so that waits until
    // the user has left, and not for a payment page or file picker.
    override fun onStop() {
        super.onStop()
        val newYear = newYearIcon ?: return
        if (!openedAnotherScreen && !isChangingConfigurations) applyLauncherIcon(newYear)
    }

    private fun applyLauncherIcon(newYear: Boolean) {
        val wanted = if (newYear) "NewYearIcon" else "MainActivity"
        val other = if (newYear) "MainActivity" else "NewYearIcon"
        try {
            // Wanted first: there must never be a moment without an icon.
            setIconEnabled(wanted, PackageManager.COMPONENT_ENABLED_STATE_ENABLED)
            setIconEnabled(other, PackageManager.COMPONENT_ENABLED_STATE_DISABLED)
        } catch (_: IllegalArgumentException) {
            // Debug builds have no icon aliases (see src/debug/AndroidManifest.xml).
        }
    }

    private fun setIconEnabled(alias: String, state: Int) {
        val component = ComponentName(packageName, "com.aykitap.aykitap.$alias")
        if (packageManager.getComponentEnabledSetting(component) != state) {
            packageManager.setComponentEnabledSetting(component, state, PackageManager.DONT_KILL_APP)
        }
    }

    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        val isVolume = event.keyCode == KeyEvent.KEYCODE_VOLUME_UP ||
            event.keyCode == KeyEvent.KEYCODE_VOLUME_DOWN
        if (readerActive && isVolume) {
            val forward = event.keyCode == KeyEvent.KEYCODE_VOLUME_DOWN
            if (!readerHasChapters) {
                if (event.action == KeyEvent.ACTION_DOWN && event.repeatCount == 0) {
                    readerVolumeChannel?.invokeMethod("onVolumeKey", if (forward) "next" else "previous")
                }
                return true
            }
            if (event.action == KeyEvent.ACTION_DOWN) {
                if (event.repeatCount == 0) {
                    activeVolumeKey = event.keyCode
                    volumeLongTriggered = false
                } else if (activeVolumeKey == event.keyCode && !volumeLongTriggered) {
                    volumeLongTriggered = true
                    readerVolumeChannel?.invokeMethod(
                        "onVolumeKey", if (forward) "nextChapter" else "previousChapter")
                }
            } else if (event.action == KeyEvent.ACTION_UP) {
                if (activeVolumeKey == event.keyCode && !volumeLongTriggered) {
                    readerVolumeChannel?.invokeMethod("onVolumeKey", if (forward) "next" else "previous")
                }
                activeVolumeKey = KeyEvent.KEYCODE_UNKNOWN
                volumeLongTriggered = false
            }
            return true
        }
        return super.dispatchKeyEvent(event)
    }

    // launchMode="singleTop" means a repeat "Open with"/deep link while the
    // app is already running redelivers here instead of spawning a new
    // instance.
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        resolveIncomingFile(intent)?.let { fileChannel?.invokeMethod("onIncomingFile", it) }
        resolveDeepLink(intent)?.let { deepLinkChannel?.invokeMethod("onDeepLink", it) }
    }

    private fun resolveIncomingFile(intent: Intent?): String? {
        if (intent == null || intent.action != Intent.ACTION_VIEW) return null
        val uri = intent.data ?: return null
        return try {
            when (uri.scheme) {
                "file" -> uri.path
                "content" -> copyContentUriToCache(uri)
                else -> null
            }
        } catch (e: Exception) {
            null
        }
    }

    private fun resolveDeepLink(intent: Intent?): String? {
        if (intent == null || intent.action != Intent.ACTION_VIEW) return null
        val uri = intent.data ?: return null
        return if (uri.scheme == "aykitap") uri.toString() else null
    }

    private fun openSelectedTextInTranslate(text: String): Boolean {
        // PROCESS_TEXT is the Android selection-menu contract. Some Translate
        // versions accept only shared text, so try that before the Dart web
        // fallback. Both intents target Google Translate explicitly.
        val process = Intent(Intent.ACTION_PROCESS_TEXT).apply {
            type = "text/plain"
            `package` = "com.google.android.apps.translate"
            putExtra(Intent.EXTRA_PROCESS_TEXT, text)
            putExtra(Intent.EXTRA_PROCESS_TEXT_READONLY, true)
        }
        val share = Intent(Intent.ACTION_SEND).apply {
            type = "text/plain"
            `package` = "com.google.android.apps.translate"
            putExtra(Intent.EXTRA_TEXT, text)
        }
        for (candidate in listOf(process, share)) {
            try {
                startActivity(candidate)
                return true
            } catch (_: ActivityNotFoundException) {
                // Try the next route.
            } catch (_: SecurityException) {
                // The installed app rejected this intent.
            }
        }
        return false
    }

    private fun openInChrome(url: String): Boolean {
        val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url)).apply {
            `package` = "com.android.chrome"
        }
        return try {
            startActivity(intent)
            true
        } catch (_: ActivityNotFoundException) {
            false
        } catch (_: SecurityException) {
            false
        }
    }

    // content:// URIs (what Telegram/Files/Gmail hand us) aren't usable as
    // dart:io File paths and can vanish once the sending app's process dies,
    // so the bytes are copied into our own cache right away.
    private fun copyContentUriToCache(uri: Uri): String? {
        val resolver = contentResolver
        var displayName = "shared_${System.currentTimeMillis()}"
        val cursor: Cursor? = resolver.query(uri, null, null, null, null)
        cursor?.use {
            if (it.moveToFirst()) {
                val idx = it.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (idx >= 0) it.getString(idx)?.let { name -> displayName = name }
            }
        }
        val incomingDir = File(cacheDir, "incoming").apply { mkdirs() }
        val destFile = File(incomingDir, displayName)
        val input = resolver.openInputStream(uri) ?: return null
        input.use { stream ->
            FileOutputStream(destFile).use { output -> stream.copyTo(output) }
        }
        return destFile.absolutePath
    }
}
