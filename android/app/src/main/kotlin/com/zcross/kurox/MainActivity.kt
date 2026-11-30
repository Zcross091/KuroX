package com.zcross.kurox

import android.content.Intent
import android.net.Uri
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private var installerChannel: MethodChannel? = null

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
                                    // Required so the system installer can read the APK
                                    // exposed by our FileProvider.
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
                else -> result.notImplemented()
            }
        }
    }
}
