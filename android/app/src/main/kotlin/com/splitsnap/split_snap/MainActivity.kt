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
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream

/** Hosts Flutter, opens the user's own UPI app, and reads bank SMS if allowed. */
class MainActivity : FlutterActivity() {
    private var pendingPayment: MethodChannel.Result? = null
    private var pendingReturn: MethodChannel.Result? = null
    private var leftForUpiApp = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "splitsnap/upi")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "apps" -> result.success(installedUpiApps())
                    "pay" -> pay(
                        call.argument<String>("uri")!!,
                        call.argument<String>("package")!!,
                        result,
                    )
                    "open" -> open(call.argument<String>("package")!!, result)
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
                )
            }
    }

    private fun pay(uri: String, packageName: String, result: MethodChannel.Result) {
        pendingPayment?.success(null)
        pendingPayment = result
        val intent = Intent(Intent.ACTION_VIEW, Uri.parse(uri)).setPackage(packageName)
        try {
            startActivityForResult(intent, UPI_REQUEST)
        } catch (e: ActivityNotFoundException) {
            couldNotOpen(result)
        } catch (e: SecurityException) {
            couldNotOpen(result)
        }
    }

    /** Opens the app like its own icon does, and answers once the user is back. */
    private fun open(packageName: String, result: MethodChannel.Result) {
        val intent = packageManager.getLaunchIntentForPackage(packageName)
        if (intent == null) {
            couldNotOpen(result)
            return
        }
        pendingReturn?.success(null)
        pendingReturn = result
        leftForUpiApp = false
        try {
            startActivity(intent)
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
        pendingPayment = null
        pendingReturn = null
        result.error("no_app", "This UPI app could not be opened", null)
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != UPI_REQUEST) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        // Null when the app reports nothing; the user is then asked instead.
        pendingPayment?.success(data?.getStringExtra("response"))
        pendingPayment = null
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
        const val UPI_REQUEST = 7421
        const val ICON_SIZE = 128
    }
}
