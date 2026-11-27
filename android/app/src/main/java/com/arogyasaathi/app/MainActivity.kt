package com.arogyasaathi.app

import android.content.Intent
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.runtime.CompositionLocalProvider
import androidx.core.splashscreen.SplashScreen.Companion.installSplashScreen
import com.arogyasaathi.app.features.main.RootScreen
import com.arogyasaathi.app.ui.theme.ArogyaTheme

class MainActivity : ComponentActivity() {
    private val container get() = (application as ArogyaApp).container

    override fun onCreate(savedInstanceState: Bundle?) {
        installSplashScreen()
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        handle(intent)
        setContent {
            CompositionLocalProvider(LocalAppContainer provides container) {
                ArogyaTheme(largeText = container.prefs.largeText) { RootScreen() }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        handle(intent)
    }

    /** Tapping a reminder opens Today and reads that medicine aloud. */
    private fun handle(intent: Intent?) {
        if (intent?.getBooleanExtra(EXTRA_OPEN_TODAY, false) == true) {
            container.selectedTab = Tab.Today
            container.speakOnOpen = intent.getStringExtra(EXTRA_SPEAK)
        }
    }

    companion object {
        const val EXTRA_OPEN_TODAY = "openToday"
        const val EXTRA_SPEAK = "speak"
    }
}
