package com.studyplanner.study_planner

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import androidx.core.app.NotificationCompat

/// Alarm সময়মতো বাজলে notification দেখায়। অ্যাপ বন্ধ থাকলেও কাজ করে।
class AlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.getIntExtra("id", 0)
        val title = intent.getStringExtra("title") ?: "Study Planner"
        val body = intent.getStringExtra("body") ?: ""
        val sound = intent.getStringExtra("sound") ?: "default"

        // প্রতিটি টোনের জন্য আলাদা চ্যানেল (Android চ্যানেলের শব্দ বদলাতে দেয় না)
        var h = 0
        for (c in sound) h = (h * 31 + c.code) and 0x7fffffff
        val channelId = "alerts_$h"

        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val ch = NotificationChannel(channelId, "Study alerts", NotificationManager.IMPORTANCE_HIGH)
            ch.description = "Study reminders and timer alerts"
            ch.lockscreenVisibility = android.app.Notification.VISIBILITY_PUBLIC
            if (sound != "default") ch.setSound(Uri.parse(sound), null)
            nm.createNotificationChannel(ch)
        }

        val builder = NotificationCompat.Builder(context, channelId)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setCategory(NotificationCompat.CATEGORY_REMINDER)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setAutoCancel(true)

        if (sound == "default") {
            builder.setDefaults(NotificationCompat.DEFAULT_SOUND or NotificationCompat.DEFAULT_VIBRATE)
        } else {
            builder.setSound(Uri.parse(sound))
        }
        nm.notify(id, builder.build())
    }
}
