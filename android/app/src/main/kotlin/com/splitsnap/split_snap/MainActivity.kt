package com.splitsnap.split_snap

import android.Manifest
import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.Drawable
import android.net.Uri
import android.provider.Telephony
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File

/** Hosts Flutter, opens the user's own UPI app, and reads bank SMS if allowed. */
class MainActivity : FlutterActivity() {
    private var pendingReturn: MethodChannel.Result? = null
    private var leftForUpiApp = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "splitsnap/upi")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "apps" -> result.success(installedUpiApps())
                    "sendQr" -> leaveFor(
                        shareQr(call.argument<ByteArray>("picture")!!)
                            .setPackage(call.argument<String>("package")!!),
                        result,
                    )
                    "open" -> leaveFor(
                        packageManager.getLaunchIntentForPackage(
                            call.argument<String>("package")!!),
                        result,
                    )
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "splitsnap/sms")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "supported" -> result.success(declaresSmsPermission())
                    "since" -> result.success(smsSince(call.argument<Number>("millis")!!.toLong()))
                    else -> result.notImplemented()
                }
            }
    }

    /** Only the `sms` flavor's manifest asks for READ_SMS. */
    private fun declaresSmsPermission(): Boolean =
        packageManager.getPackageInfo(packageName, PackageManager.GET_PERMISSIONS)
            .requestedPermissions?.contains(Manifest.permission.READ_SMS) == true

    private fun smsSince(millis: Long): List<Map<String, Any?>> {
        if (checkSelfPermission(Manifest.permission.READ_SMS) != PackageManager.PERMISSION_GRANTED) {
            return emptyList()
        }
        val columns = arrayOf(
            Telephony.Sms._ID, Telephony.Sms.ADDRESS, Telephony.Sms.BODY, Telephony.Sms.DATE,
        )
        val messages = mutableListOf<Map<String, Any?>>()
        contentResolver.query(
            Telephony.Sms.Inbox.CONTENT_URI,
            columns,
            "${Telephony.Sms.DATE} >= ?",
            arrayOf(millis.toString()),
            "${Telephony.Sms.DATE} ASC",
        )?.use {
            while (it.moveToNext()) {
                messages += mapOf(
                    "id" to it.getLong(0),
                    "sender" to it.getString(1),
                    "body" to it.getString(2),
                    "date" to it.getLong(3),
                )
            }
        }
        return messages
    }

    @Suppress("DEPRECATION") // The replacement overload needs API 33.
    private fun installedUpiApps(): List<Map<String, Any?>> {
        val intent = Intent(Intent.ACTION_VIEW, Uri.parse("upi://pay"))
        return packageManager.queryIntentActivities(intent, 0)
            .distinctBy { it.activityInfo.packageName }
            .map {
                mapOf(
                    "package" to it.activityInfo.packageName,
                    "name" to it.loadLabel(packageManager).toString(),
                    "icon" to it.loadIcon(packageManager).toPng(),
                    "takesQr" to takesQr(it.activityInfo.packageName),
                )
            }
    }

    @Suppress("DEPRECATION")
    private fun takesQr(app: String): Boolean =
        app !in CHAT_APPS && packageManager.queryIntentActivities(
            Intent(Intent.ACTION_SEND).setType("image/png").setPackage(app), 0,
        ).isNotEmpty()

    private fun shareQr(picture: ByteArray): Intent {
        val folder = File(cacheDir, "qr")
        folder.deleteRecursively()
        folder.mkdirs()
        // Never reuse a name: a UPI app that remembers pictures by address
        // would show the previous shop.
        val file = File(folder, "${System.currentTimeMillis()}.png")
        file.writeBytes(picture)
        return Intent(Intent.ACTION_SEND)
            .setType("image/png")
            .putExtra(Intent.EXTRA_STREAM, FileProvider.getUriForFile(this, "$packageName.qr", file))
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
    }

    /** Opens a UPI app, and answers once the user is back. */
    private fun leaveFor(intent: Intent?, result: MethodChannel.Result) {
        pendingReturn?.success(null)
        pendingReturn = result
        leftForUpiApp = false
        try {
            startActivity(intent ?: throw ActivityNotFoundException())
        } catch (e: ActivityNotFoundException) {
            couldNotOpen(result)
        } catch (e: SecurityException) {
            couldNotOpen(result)
        }
    }

    override fun onPause() {
        super.onPause()
        leftForUpiApp = pendingReturn != null
    }

    override fun onResume() {
        super.onResume()
        if (!leftForUpiApp) return
        leftForUpiApp = false
        pendingReturn?.success(null)
        pendingReturn = null
    }

    private fun couldNotOpen(result: MethodChannel.Result) {
        pendingReturn = null
        result.error("no_app", "This UPI app could not be opened", null)
    }

    private fun Drawable.toPng(): ByteArray {
        val bitmap = Bitmap.createBitmap(ICON_SIZE, ICON_SIZE, Bitmap.Config.ARGB_8888)
        setBounds(0, 0, ICON_SIZE, ICON_SIZE)
        draw(Canvas(bitmap))
        return ByteArrayOutputStream().use {
            bitmap.compress(Bitmap.CompressFormat.PNG, 100, it)
            it.toByteArray()
        }
    }

    private companion object {
        const val ICON_SIZE = 128

        /** They can pay by UPI, but send a shared picture to a chat instead. */
        val CHAT_APPS = setOf("com.whatsapp", "com.whatsapp.w4b")
    }
}
