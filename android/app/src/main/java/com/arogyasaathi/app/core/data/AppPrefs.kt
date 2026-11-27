package com.arogyasaathi.app.core.data

import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import androidx.compose.runtime.mutableStateOf
import androidx.core.content.edit
import com.arogyasaathi.app.core.model.Language
import kotlin.properties.ReadWriteProperty
import kotlin.reflect.KProperty

/** Settings kept on this phone only. Each value is observable by Compose. */
class AppPrefs(ctx: Context) {
    private val p: SharedPreferences = ctx.getSharedPreferences("arogyasaathi", Context.MODE_PRIVATE)

    private fun <T> pref(initial: T, write: SharedPreferences.Editor.(T) -> Unit) = object : ReadWriteProperty<Any?, T> {
        private val state = mutableStateOf(initial)
        override fun getValue(thisRef: Any?, property: KProperty<*>): T = state.value
        override fun setValue(thisRef: Any?, property: KProperty<*>, value: T) {
            state.value = value
            p.edit { write(value) }
        }
    }

    var language: Language by pref(runCatching { Language.valueOf(p.getString("language", null) ?: "English") }
        .getOrDefault(Language.English)) { putString("language", it.name) }
    var onboarded: Boolean by pref(p.getBoolean("onboarded", false)) { putBoolean("onboarded", it) }
    var ashaName: String by pref(p.getString("ashaName", "") ?: "") { putString("ashaName", it) }
    var ashaPhone: String by pref(p.getString("ashaPhone", "") ?: "") { putString("ashaPhone", it) }
    var familyName: String by pref(p.getString("familyName", "") ?: "") { putString("familyName", it) }
    var familyPhone: String by pref(p.getString("familyPhone", "") ?: "") { putString("familyPhone", it) }
    var largeText: Boolean by pref(p.getBoolean("largeText", false)) { putBoolean("largeText", it) }

    val ashaCallUri: Uri? get() = telUri(ashaPhone)
}

fun telUri(phone: String): Uri? {
    val digits = phone.filter { it.isDigit() || it == '+' }
    return if (digits.length >= 6) Uri.parse("tel:$digits") else null
}

/** WhatsApp needs the country code; Indian 10-digit numbers get 91. */
fun whatsAppUri(phone: String, text: String): Uri? {
    var digits = phone.filter { it.isDigit() }
    if (digits.length == 10) digits = "91$digits"
    if (digits.length < 11) return null
    return Uri.parse("https://wa.me/$digits?text=${Uri.encode(text)}")
}
