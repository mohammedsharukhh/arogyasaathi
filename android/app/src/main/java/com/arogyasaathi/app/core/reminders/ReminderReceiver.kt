package com.arogyasaathi.app.core.reminders

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import com.arogyasaathi.app.ArogyaApp

/** Alarm fired → show the reminder (and set tomorrow's); "Taken" → tick the dose; "In 10 min" → remind again. */
class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(ctx: Context, intent: Intent) {
        val item = Reminders.itemFrom(intent) ?: return
        when (intent.action) {
            Reminders.ACTION_FIRE -> {
                Reminders.notify(ctx, item)
                if (!Reminders.isOneOff(intent)) Reminders.scheduleNextDay(ctx, item)
            }
            Reminders.ACTION_TAKEN -> {
                item.rx?.let { (ctx.applicationContext as ArogyaApp).container.store.markTaken(item.index, item.time, it) }
                Reminders.cancelNotification(ctx, item)
            }
            Reminders.ACTION_SNOOZE -> {
                Reminders.cancelNotification(ctx, item)
                Reminders.snooze(ctx, item)
            }
        }
    }
}
