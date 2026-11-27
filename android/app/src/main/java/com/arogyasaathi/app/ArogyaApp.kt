package com.arogyasaathi.app

import android.app.Application
import com.arogyasaathi.app.core.reminders.Reminders

class ArogyaApp : Application() {
    lateinit var container: AppContainer
        private set

    override fun onCreate() {
        super.onCreate()
        container = AppContainer(this)
        Reminders.createChannel(this)
    }
}
