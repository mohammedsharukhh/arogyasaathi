package com.arogyasaathi.app

import android.app.Application
import android.graphics.Bitmap
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.runtime.staticCompositionLocalOf
import com.arogyasaathi.app.core.audio.Speaker
import com.arogyasaathi.app.core.data.AppPrefs
import com.arogyasaathi.app.core.data.PrescriptionStore
import com.arogyasaathi.app.core.network.ApiClient
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import java.io.File

enum class Tab { Home, Today, Health, Settings }

/** App-wide services and state shared by every screen (same role as AppModel on iOS). */
class AppContainer(app: Application) {
    val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    val api = ApiClient()
    val prefs = AppPrefs(app)
    val store = PrescriptionStore(File(app.filesDir, "arogyasaathi-store.json"))
    val speaker = Speaker(app, api, scope)

    var selectedTab by mutableStateOf(Tab.Home)
    /** Text to speak once the app opens from a reminder ("tap to hear"). */
    var speakOnOpen by mutableStateOf<String?>(null)
    /** Photo handed from Home to the scan screen (bitmaps are too big for navigation arguments). */
    var pendingScan: Bitmap? = null
}

val LocalAppContainer = staticCompositionLocalOf<AppContainer> { error("AppContainer not provided") }
