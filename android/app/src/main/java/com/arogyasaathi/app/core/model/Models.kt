package com.arogyasaathi.app.core.model

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import java.time.LocalDate
import java.time.temporal.ChronoUnit
import java.util.Locale

// Backend models: same JSON as main.py.

@Serializable
data class Medicine(
    val name: String,
    val purpose: String = "",
    val dose: String = "",
    val times: List<String> = emptyList(),            // 24h, e.g. ["08:00", "20:00"]
    @SerialName("with_food") val withFood: String = "unknown",
    @SerialName("duration_days") val durationDays: Int? = null,
    @SerialName("explanation_local") val explanationLocal: String = "",
)

@Serializable
data class Prescription(
    val medicines: List<Medicine> = emptyList(),
    @SerialName("unclear_items") val unclearItems: List<String> = emptyList(),
    val warning: String = "",
)

@Serializable
data class SymptomCheck(
    val risk: String,                                   // high | medium | low
    val confidence: Double = 0.0,
    @SerialName("advice_local") val adviceLocal: String,
    @SerialName("alert_sent") val alertSent: Boolean = false,
    @SerialName("decided_by") val decidedBy: String = "",
    @SerialName("latency_ms") val latencyMs: Int = 0,
)

@Serializable
data class TeachBackItem(val index: Int, val understood: Boolean, val probability: Double = 0.0)

@Serializable
data class TeachBackResult(
    @SerialName("heard_speech") val heardSpeech: Boolean,
    val medicines: List<TeachBackItem>,
    @SerialName("understood_count") val understoodCount: Int,
    val total: Int,
    @SerialName("latency_ms") val latencyMs: Int = 0,
)

@Serializable
data class MedicineMatch(val index: Int, val confidence: Double, @SerialName("latency_ms") val latencyMs: Int = 0)

@Serializable
data class HealthCentre(
    val name: String,
    val address: String = "",
    val lat: Double,
    val lng: Double,
    val phone: String? = null,
    @SerialName("open_now") val openNow: Boolean? = null,
    @SerialName("maps_url") val mapsUrl: String? = null,
    val rating: Double? = null,
    val government: Boolean = false,
    @SerialName("distance_m") val distanceM: Int = 0,
) {
    val distanceText: String
        get() = if (distanceM < 1000) "$distanceM m" else String.format(Locale.US, "%.1f km", distanceM / 1000.0)
}

@Serializable
data class CentresResponse(val centres: List<HealthCentre>)

// Dose times as pictures: emoji are understood without reading.

enum class DoseSlot(val emoji: String) {
    Morning("🌅"), Afternoon("☀️"), Evening("🌇"), Night("🌙");

    fun label(l: Language): String = when (this) {
        Morning -> l.t("Morning", "ಬೆಳಿಗ್ಗೆ", "सुबह")
        Afternoon -> l.t("Afternoon", "ಮಧ್ಯಾಹ್ನ", "दोपहर")
        Evening -> l.t("Evening", "ಸಂಜೆ", "शाम")
        Night -> l.t("Night", "ರಾತ್ರಿ", "रात")
    }

    companion object {
        fun of(time: String): DoseSlot? = when (time.substringBefore(":").toIntOrNull()) {
            in 4..10 -> Morning
            in 11..15 -> Afternoon
            in 16..19 -> Evening
            in 0..3, in 20..23 -> Night
            else -> null
        }
    }
}

// Medicine helpers for the UI.

val Medicine.form: String
    get() {
        val s = "$name $dose".lowercase()
        return when {
            "inj" in s -> "injection"
            "drop" in s -> "drops"
            listOf("syrup", "syp", "susp", " ml").any { it in s } -> "syrup"
            listOf("cream", "oint", "gel").any { it in s } -> "cream"
            "cap" in s -> "capsule"
            else -> "tablet"
        }
    }

fun Medicine.formName(l: Language): String = when (form) {
    "injection" -> l.t("Injection", "ಚುಚ್ಚುಮದ್ದು", "इंजेक्शन")
    "drops" -> l.t("Drops", "ಹನಿಗಳು", "बूँदें")
    "syrup" -> l.t("Syrup", "ಸಿರಪ್", "सिरप")
    "cream" -> l.t("Cream", "ಮುಲಾಮು", "मलहम")
    "capsule" -> l.t("Capsule", "ಕ್ಯಾಪ್ಸೂಲ್", "कैप्सूल")
    else -> l.t("Tablet", "ಮಾತ್ರೆ", "गोली")
}

fun Medicine.timeIn(slot: DoseSlot): String? = times.firstOrNull { DoseSlot.of(it) == slot }
val Medicine.otherTimes: List<String> get() = times.filter { DoseSlot.of(it) == null }

/** Food timing text and emoji. */
fun Medicine.food(l: Language): Pair<String, String> = when (withFood) {
    "before" -> l.t("Before food", "ಊಟದ ಮೊದಲು", "खाने से पहले") to "🍽️"
    "after" -> l.t("After food", "ಊಟದ ನಂತರ", "खाने के बाद") to "🍽️"
    "any" -> l.t("Any time", "ಯಾವಾಗ ಬೇಕಾದರೂ", "कभी भी") to "✅"
    else -> l.t("Ask your doctor about food", "ಊಟದ ಬಗ್ಗೆ ವೈದ್ಯರನ್ನು ಕೇಳಿ", "खाने के बारे में डॉक्टर से पूछें") to "❓"
}

/** False once the course (duration_days from the day it was scanned) is over. */
fun Medicine.isActive(day: LocalDate, since: LocalDate): Boolean {
    val days = durationDays ?: return true
    val elapsed = ChronoUnit.DAYS.between(since, day)
    return elapsed in 0 until days
}

/** "Amoxicillin: morning, night, after food" in the patient's language. */
fun Medicine.spokenSchedule(l: Language): String =
    "$name: " + (times.mapNotNull { DoseSlot.of(it)?.label(l) } + food(l).first).joinToString(", ")
