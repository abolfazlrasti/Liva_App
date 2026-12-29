package com.example.liva

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private var smsResult: MethodChannel.Result? = null
    private var voice: VoiceChannel? = null

    private fun smsGranted() =
        checkSelfPermission(android.Manifest.permission.READ_SMS) == android.content.pm.PackageManager.PERMISSION_GRANTED

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        voice?.onPermission(requestCode)
        if (requestCode == 71) {
            smsResult?.success(smsGranted())
            smsResult = null
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        voice = VoiceChannel(this, flutterEngine.dartExecutor.binaryMessenger)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.example.liva/sms")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "granted" -> result.success(smsGranted())
                    "request" ->
                        if (smsGranted()) {
                            result.success(true)
                        } else {
                            smsResult?.success(false)
                            smsResult = result
                            requestPermissions(arrayOf(android.Manifest.permission.READ_SMS), 71)
                        }
                    "inbox" -> {
                        val since = call.argument<Number>("since")!!.toLong()
                        val list = mutableListOf<Map<String, Any>>()
                        contentResolver.query(
                            android.provider.Telephony.Sms.Inbox.CONTENT_URI,
                            arrayOf("address", "body", "date"),
                            "date > ?",
                            arrayOf(since.toString()),
                            "date DESC",
                        )?.use { c ->
                            while (c.moveToNext()) {
                                list.add(mapOf("sender" to (c.getString(0) ?: ""), "body" to (c.getString(1) ?: ""), "date" to c.getLong(2)))
                            }
                        }
                        result.success(list)
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.example.liva/update")
            .setMethodCallHandler { call, result ->
                if (call.method == "receiptsDir") {
                    result.success(File(filesDir, "receipts").apply { mkdirs() }.path)
                    return@setMethodCallHandler
                }
                if (call.method == "updateDir") {
                    result.success(File(cacheDir, "liva_updates").path)
                    return@setMethodCallHandler
                }
                if (call.method != "installApk") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val path = call.argument<String>("path")
                if (path.isNullOrBlank()) {
                    result.error("INVALID_PATH", "APK path is missing", null)
                    return@setMethodCallHandler
                }
                val apk = File(path)
                if (!apk.exists() || !apk.isFile) {
                    result.error("APK_NOT_FOUND", "Downloaded APK was not found", null)
                    return@setMethodCallHandler
                }
                try {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !packageManager.canRequestPackageInstalls()) {
                        val permissionIntent = Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:$packageName"))
                        startActivity(permissionIntent)
                        result.success("permission_required")
                        return@setMethodCallHandler
                    }
                    val uri = FileProvider.getUriForFile(this, "$packageName.updateprovider", apk)
                    val installIntent = Intent(Intent.ACTION_VIEW).apply {
                        setDataAndType(uri, "application/vnd.android.package-archive")
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                    startActivity(installIntent)
                    result.success(null)
                } catch (error: Exception) {
                    result.error("INSTALL_FAILED", error.message, null)
                }
            }
    }
}
