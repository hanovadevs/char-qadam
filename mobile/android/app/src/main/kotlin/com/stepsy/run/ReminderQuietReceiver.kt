package com.stepsy.run

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class ReminderQuietReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        ReminderScheduler.quietToday(context, intent.getStringExtra("scope"))
    }
}
