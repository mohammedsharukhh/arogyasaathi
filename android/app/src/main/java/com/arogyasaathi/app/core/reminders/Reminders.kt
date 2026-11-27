package com.arogyasaathi.app.core.reminders

import android.annotation.SuppressLint
import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.edit
import com.arogyasaathi.app.MainActivity
import com.arogyasaathi.app.core.model.Language
import com.arogyasaathi.app.core.model.Medicine
import com.arogyasaathi.app.core.model.food
import com.arogyasaathi.app.core.model.spokenSchedule
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import java.time.LocalDate
import java.time.ZoneId

/** One daily reminder. Labels are fixed in the patient's language when scheduled. */
@Serializable
data class ReminderItem(
    val index: Int,
    val time: String,
    val rx: String?,
    val title: String,
    val body: String,
    val speak: String,
    val takenLabel: String,
    val snoozeLabel: String,
    val endMillis: Long?,
) {
    val requestCode: Int get() = (rx + index + time).hashCode() and 0x0FFFFFF0
}

/**
 * Daily dose reminders with "Taken ✓" and "In 10 min" buttons. Tapping one opens Today and reads the medicine aloud.
 * Uses inexact alarms (within ~1 minute), which need no special permission.
 */
object Reminders {
    const val CHANNEL = "doses"
    const val ACTION_FIRE = "com.arogyasaathi.app.reminder.FIRE"
    const val ACTION_TAKEN = "com.arogyasaathi.app.reminder.TAKEN"
    const val ACTION_SNOOZE = "com.arogyasaathi.app.reminder.SNOOZE"
    private const val EXTRA_ITEM = "item"
    private const val EXTRA_ONE_OFF = "oneOff"
    private val json = Json { ignoreUnknownKeys = true }

    fun createChannel(ctx: Context) {
        ctx.getSystemService(NotificationManager::class.java).createNotificationChannel(
            NotificationChannel(CHANNEL, "Medicine reminders", NotificationManager.IMPORTANCE_HIGH)
                .apply { description = "A reminder at every dose time" })
    }

    /** Replaces earlier reminders with this prescription's. Returns how many were scheduled. */
    fun schedule(ctx: Context, medicines: List<Medicine>, prescriptionId: String?, lang: Language): Int {
        cancelAll(ctx)
        val items = medicines.flatMapIndexed { i, m ->
            val end = m.durationDays?.let { System.currentTimeMillis() + it * 86_400_000L }
            m.times.filter { parse(it) != null }.map { t ->
                ReminderItem(
                    index = i, time = t, rx = prescriptionId,
                    title = lang.t("Medicine time", "ಔಷಧಿ ಸಮಯ", "दवा का समय") + " · " + m.name,
                    body = "${m.dose} · ${m.food(lang).first}",
                    speak = lang.t("Medicine time. ", "ಔಷಧಿ ಸಮಯ. ", "दवा का समय। ") + m.spokenSchedule(lang),
                    takenLabel = lang.t("Taken ✓", "ತೆಗೆದುಕೊಂಡೆ ✓", "ले ली ✓"),
                    snoozeLabel = lang.t("In 10 min", "10 ನಿಮಿಷದಲ್ಲಿ", "10 मिनट में"),
                    endMillis = end,
                )
            }
        }
        items.forEach { setAlarm(ctx, it, nextTrigger(it.time), oneOff = false) }
        prefs(ctx).edit { putString("items", json.encodeToString(items)) }
        return items.size
    }

    fun count(ctx: Context): Int = load(ctx).size

    /** Demo and reassurance: the first reminder in 10 seconds. */
    fun tryOneNow(ctx: Context) {
        load(ctx).firstOrNull()?.let { setAlarm(ctx, it, System.currentTimeMillis() + 10_000, oneOff = true) }
    }

    fun cancelAll(ctx: Context) {
        val am = ctx.getSystemService(AlarmManager::class.java)
        load(ctx).forEach { am.cancel(firePending(ctx, it, oneOff = false)) }
        prefs(ctx).edit { remove("items") }
    }

    fun scheduleNextDay(ctx: Context, item: ReminderItem) {
        val next = nextTrigger(item.time, after = System.currentTimeMillis() + 60_000)
        if (item.endMillis == null || next <= item.endMillis) setAlarm(ctx, item, next, oneOff = false)
    }

    fun snooze(ctx: Context, item: ReminderItem) = setAlarm(ctx, item, System.currentTimeMillis() + 600_000, oneOff = true)

    fun itemFrom(intent: Intent): ReminderItem? =
        intent.getStringExtra(EXTRA_ITEM)?.let { runCatching { json.decodeFromString<ReminderItem>(it) }.getOrNull() }

    fun isOneOff(intent: Intent) = intent.getBooleanExtra(EXTRA_ONE_OFF, false)

    @SuppressLint("MissingPermission")   // checked with areNotificationsEnabled
    fun notify(ctx: Context, item: ReminderItem) {
        val manager = NotificationManagerCompat.from(ctx)
        if (!manager.areNotificationsEnabled()) return
        val open = PendingIntent.getActivity(
            ctx, item.requestCode,
            Intent(ctx, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                .putExtra(MainActivity.EXTRA_OPEN_TODAY, true)
                .putExtra(MainActivity.EXTRA_SPEAK, item.speak),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val notification = NotificationCompat.Builder(ctx, CHANNEL)
            .setSmallIcon(android.R.drawable.ic_popup_reminder)
            .setColor(0xFF087F70.toInt())
            .setContentTitle(item.title)
            .setContentText(item.body)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setCategory(NotificationCompat.CATEGORY_REMINDER)
            .setAutoCancel(true)
            .setContentIntent(open)
            .addAction(0, item.takenLabel, actionPending(ctx, item, ACTION_TAKEN, 2))
            .addAction(0, item.snoozeLabel, actionPending(ctx, item, ACTION_SNOOZE, 3))
            .build()
        runCatching { manager.notify(item.requestCode, notification) }
    }

    fun cancelNotification(ctx: Context, item: ReminderItem) = NotificationManagerCompat.from(ctx).cancel(item.requestCode)

    // Plumbing

    private fun prefs(ctx: Context) = ctx.getSharedPreferences("reminders", Context.MODE_PRIVATE)

    private fun load(ctx: Context): List<ReminderItem> =
        prefs(ctx).getString("items", null)?.let { runCatching { json.decodeFromString<List<ReminderItem>>(it) }.getOrNull() }
            ?: emptyList()

    private fun setAlarm(ctx: Context, item: ReminderItem, at: Long, oneOff: Boolean) {
        ctx.getSystemService(AlarmManager::class.java)
            .setWindow(AlarmManager.RTC_WAKEUP, at, 60_000L, firePending(ctx, item, oneOff))
    }

    private fun firePending(ctx: Context, item: ReminderItem, oneOff: Boolean): PendingIntent =
        PendingIntent.getBroadcast(
            ctx, item.requestCode + if (oneOff) 1 else 0,
            Intent(ctx, ReminderReceiver::class.java).setAction(ACTION_FIRE)
                .putExtra(EXTRA_ITEM, json.encodeToString(item)).putExtra(EXTRA_ONE_OFF, oneOff),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)

    private fun actionPending(ctx: Context, item: ReminderItem, action: String, offset: Int): PendingIntent =
        PendingIntent.getBroadcast(
            ctx, item.requestCode + offset,
            Intent(ctx, ReminderReceiver::class.java).setAction(action).putExtra(EXTRA_ITEM, json.encodeToString(item)),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)

    private fun parse(time: String): Pair<Int, Int>? {
        val p = time.split(":").mapNotNull { it.toIntOrNull() }
        return if (p.size == 2 && p[0] in 0..23 && p[1] in 0..59) p[0] to p[1] else null
    }

    private fun nextTrigger(time: String, after: Long = System.currentTimeMillis()): Long {
        val (h, m) = parse(time) ?: return after + 86_400_000L
        var at = LocalDate.now().atTime(h, m).atZone(ZoneId.systemDefault())
        while (at.toInstant().toEpochMilli() <= after) at = at.plusDays(1)
        return at.toInstant().toEpochMilli()
    }
}
