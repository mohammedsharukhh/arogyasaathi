package com.arogyasaathi.app.core.model

import kotlinx.serialization.Serializable
import java.util.Locale

/** The patient's language: every label, the voice, and the language Gemini answers in. */
@Serializable
enum class Language(val apiName: String, val nativeName: String, val glyph: String, private val tag: String) {
    English("English", "English", "A", "en-IN"),
    Kannada("Kannada", "ಕನ್ನಡ", "ಕ", "kn-IN"),
    Hindi("Hindi", "हिंदी", "हि", "hi-IN");

    val locale: Locale get() = Locale.forLanguageTag(tag)
    val needsEnglishHint: Boolean get() = this != English

    fun t(en: String, kn: String, hi: String): String = when (this) {
        English -> en
        Kannada -> kn
        Hindi -> hi
    }
}
