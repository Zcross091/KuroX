package com.zcross.kurox

import android.app.PictureInPictureParams
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.util.Rational
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private var installerChannel: MethodChannel? = null
    private var pipChannel: MethodChannel? = null
    private var autoPipEnabled: Boolean = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        installerChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "kurox/installer",
        )
        installerChannel?.setMethodCallHandler { call: MethodCall, result: MethodChannel.Result ->
            when (call.method) {
                "installPackage" -> {
                    val path = call.arguments as? String
                    if (path == null) {
                        result.error("INVALID_ARGUMENT", "installPackage requires a file path", null)
                    } else {
                        val context = this@MainActivity
                        val file = File(path)
                        if (!file.exists()) {
                            result.error("FILE_NOT_FOUND", "File not found: $path", null)
                        } else {
                            try {
                                val contentUri: Uri =
                                    FileProvider.getUriForFile(context, "${context.packageName}.fileProvider", file)
                                val intent = Intent(Intent.ACTION_INSTALL_PACKAGE).apply {
                                    data = contentUri
                                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                }
                                context.startActivity(intent)
                                result.success(true)
                            } catch (e: Exception) {
                                result.error(
                                    "INSTALL_FAILED",
                                    e.message ?: "Failed to launch installer",
                                    null,
                                )
                            }
                        }
                    }
                }
                "setAutoPipEnabled" -> {
                    autoPipEnabled = call.arguments as? Boolean ?: false
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }

        pipChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "shonenx/pip",
        )
        pipChannel?.setMethodCallHandler { call: MethodCall, result: MethodChannel.Result ->
            when (call.method) {
                "enterPictureInPicture" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                        if (!packageManager.hasSystemFeature(PackageManager.FEATURE_PICTURE_IN_PICTURE)) {
                            result.error("UNSUPPORTED", "Device does not support PiP", null)
                            return@setMethodCallHandler
                        }
                        val args = call.arguments as? Map<*, *> ?: emptyMap<Any?, Any?>()
                        val aspectRatio = args["aspectRatio"] as? Double ?: 16.0 / 9.0
                        try {
                            val entered = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                val params = PictureInPictureParams.Builder()
                                    .setAspectRatio(Rational((aspectRatio * 1000).toInt(), 1000))
                                    .build()
                                enterPictureInPictureMode(params)
                            } else {
                                enterPictureInPictureMode()
                                true
                            }
                            if (entered) {
                                result.success(true)
                            } else {
                                result.error("PIP_FAILED", "Android declined PiP entry", null)
                            }
                        } catch (e: Exception) {
                            result.error("PIP_FAILED", e.message ?: "Failed to enter PiP", null)
                        }
                    } else {
                        result.error("UNSUPPORTED", "PiP requires API level 24+", null)
                    }
                }
                "setAutoPipEnabled" -> {
                    autoPipEnabled = call.arguments as? Boolean ?: false
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        // Auto-enter PiP only while active video playback is running on supported devices.
        if (
            autoPipEnabled &&
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            packageManager.hasSystemFeature(PackageManager.FEATURE_PICTURE_IN_PICTURE)
        ) {
            try {
                val params = PictureInPictureParams.Builder()
                    .setAspectRatio(Rational(16, 9))
                    .build()
                enterPictureInPictureMode(params)
            } catch (_: Exception) {
                // Ignore PiP entry failures on devices that disallow auto-entry.
            }
        }
    }
}
