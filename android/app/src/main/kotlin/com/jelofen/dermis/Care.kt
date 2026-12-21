package com.jelofen.dermis

import android.app.*
import android.content.*
import android.os.*
import java.util.Calendar

private fun Context.notification(channel: String, label: String, title: String): Notification {
    val manager = getSystemService(NotificationManager::class.java)
    manager.createNotificationChannel(NotificationChannel(channel, label,
        if (channel == "care") NotificationManager.IMPORTANCE_DEFAULT else NotificationManager.IMPORTANCE_LOW))
    val open = PendingIntent.getActivity(this, 0, Intent(this, MainActivity::class.java),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
    return Notification.Builder(this, channel)
        .setSmallIcon(android.R.drawable.ic_menu_today)
        .setContentTitle(title).setContentIntent(open)
        .setVisibility(Notification.VISIBILITY_PRIVATE)
        .setAutoCancel(channel == "care").build()
}

// The UI owns the scan. Keep its process eligible while the user switches apps.
class ScanService : Service() {
    private val timer = Handler(Looper.getMainLooper())
    private var lock: PowerManager.WakeLock? = null
    override fun onCreate() {
        super.onCreate()
        startForeground(11, notification("scan", "بررسی", "درمیس در حال بررسی عکس شماست"))
        lock = getSystemService(PowerManager::class.java)
            .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "Dermis:scan").apply { acquire(150000L) }
        timer.postDelayed({ stopSelf() }, 150000L)
    }
    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int) = START_NOT_STICKY
    override fun onBind(intent: Intent?) = null
    override fun onDestroy() {
        timer.removeCallbacksAndMessages(null)
        lock?.let { if (it.isHeld) it.release() }
        super.onDestroy()
    }
}

class CareAlarm : BroadcastReceiver() {
    companion object {
        fun schedule(context: Context, slot: Int, minute: Int) {
            require(slot in 0..1 && minute in -1..1439)
            val alarm = context.getSystemService(AlarmManager::class.java)
            val intent = Intent(context, CareAlarm::class.java).putExtra("slot", slot)
            val pending = PendingIntent.getBroadcast(context, slot, intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
            alarm.cancel(pending)
            if (minute < 0) {
                context.getSystemService(NotificationManager::class.java).cancel(30 + slot)
                return
            }
            val next = Calendar.getInstance().apply {
                set(Calendar.HOUR_OF_DAY, minute / 60)
                set(Calendar.MINUTE, minute % 60)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
                if (timeInMillis <= System.currentTimeMillis()) add(Calendar.DAY_OF_YEAR, 1)
            }
            alarm.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next.timeInMillis, pending)
        }
    }
    override fun onReceive(context: Context, intent: Intent) {
        val prefs = context.getSharedPreferences("alarms", Context.MODE_PRIVATE)
        val fired = intent.getIntExtra("slot", -1)
        for (slot in 0..1) {
            if (fired != -1 && slot != fired) continue
            val minute = prefs.getInt(slot.toString(), -1)
            if (minute < 0) continue
            if (slot == fired) {
                val title = if (slot == 0) "چند دقیقه برای مراقبت صبح" else "چند دقیقه برای مراقبت شب"
                val manager = context.getSystemService(NotificationManager::class.java)
                if (manager.areNotificationsEnabled()) manager.notify(30 + slot,
                    context.notification("care", "مراقبت روزانه", title))
            }
            schedule(context, slot, minute)
        }
    }
}
