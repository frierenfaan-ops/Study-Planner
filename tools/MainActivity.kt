package com.studyplanner.study_planner

import android.app.Activity
import android.content.Intent
import android.media.RingtoneManager
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var pending: MethodChannel.Result? = null
    private val pickRequest = 4242

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        // রিংটোন পিকার
        MethodChannel(messenger, "study/ringtone").setMethodCallHandler { call, result ->
            if (call.method == "pickNotificationSound") {
                if (pending != null) {
                    result.error("busy", "Picker already open", null)
                    return@setMethodCallHandler
                }
                pending = result
                val intent = Intent(RingtoneManager.ACTION_RINGTONE_PICKER).apply {
                    putExtra(RingtoneManager.EXTRA_RINGTONE_TYPE, RingtoneManager.TYPE_NOTIFICATION)
                    putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_DEFAULT, true)
                    putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_SILENT, false)
                    putExtra(RingtoneManager.EXTRA_RINGTONE_TITLE, "Study alert sound")
                }
                startActivityForResult(intent, pickRequest)
            } else {
                result.notImplemented()
            }
        }

        // নেটিভ AlarmManager শিডিউল
        MethodChannel(messenger, "study/alarms").setMethodCallHandler { call, result ->
            when (call.method) {
                "schedule" -> {
                    val id = call.argument<Int>("id") ?: 0
                    val title = call.argument<String>("title") ?: ""
                    val body = call.argument<String>("body") ?: ""
                    val at = call.argument<Number>("at")?.toLong() ?: 0L
                    val sound = call.argument<String>("sound") ?: "default"
                    Alarms.schedule(this, id, title, body, at, sound)
                    result.success(true)
                }
                "cancel" -> {
                    Alarms.cancel(this, call.argument<Int>("id") ?: 0)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(reqCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(reqCode, resultCode, data)
        if (reqCode != pickRequest) return
        val r = pending
        pending = null
        if (resultCode != Activity.RESULT_OK) {
            r?.success(null)
            return
        }
        val picked = data?.getParcelableExtra(RingtoneManager.EXTRA_RINGTONE_PICKED_URI) as Uri?
        r?.success(picked?.toString() ?: "default")
    }
}
