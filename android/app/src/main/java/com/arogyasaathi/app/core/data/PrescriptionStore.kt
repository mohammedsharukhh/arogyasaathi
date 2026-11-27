package com.arogyasaathi.app.core.data

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.arogyasaathi.app.core.model.DoseSlot
import com.arogyasaathi.app.core.model.Language
import com.arogyasaathi.app.core.model.Medicine
import com.arogyasaathi.app.core.model.Prescription
import com.arogyasaathi.app.core.model.isActive
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import java.io.File
import java.time.Instant
import java.time.LocalDate
import java.time.LocalTime
import java.time.ZoneId
import java.util.Locale
import java.util.UUID

@Serializable
data class SavedPrescription(val id: String, val dateMillis: Long, val language: Language, val prescription: Prescription) {
    val date: LocalDate get() = Instant.ofEpochMilli(dateMillis).atZone(ZoneId.systemDefault()).toLocalDate()
}

/** One dose of one medicine on one day; [key] is what "taken" is stored under. */
data class Dose(val medicineIndex: Int, val medicine: Medicine, val time: String, val slot: DoseSlot, val key: String)

/**
 * Saved prescriptions and which doses were taken, kept on this phone only (app-private storage, no backup).
 * Photos are never stored, only what Gemini read from them.
 */
class PrescriptionStore(private val file: File) {
    @Serializable
    private data class Snapshot(val history: List<SavedPrescription> = emptyList(), val taken: Set<String> = emptySet())

    private val json = Json { ignoreUnknownKeys = true }

    var history by mutableStateOf<List<SavedPrescription>>(emptyList())
        private set
    var taken by mutableStateOf<Set<String>>(emptySet())
        private set
    val current: SavedPrescription? get() = history.firstOrNull()

    init {
        runCatching { json.decodeFromString<Snapshot>(file.readText()) }.getOrNull()?.let {
            history = it.history
            taken = it.taken
        }
    }

    /** Re-reading the same photo (e.g. in another language) replaces the earlier copy. */
    fun save(rx: Prescription, language: Language, replacing: String? = null): String {
        val saved = SavedPrescription(UUID.randomUUID().toString(), System.currentTimeMillis(), language, rx)
        history = (listOf(saved) + history.filter { it.id != replacing }).take(10)
        persist()
        return saved.id
    }

    fun clearAll() {
        history = emptyList()
        taken = emptySet()
        persist()
    }

    /** The day's doses from the current prescription, in time order. */
    fun doses(day: LocalDate = LocalDate.now()): List<Dose> {
        val cur = current ?: return emptyList()
        return cur.prescription.medicines.flatMapIndexed { i, med ->
            if (!med.isActive(day, cur.date)) emptyList()
            else med.times.mapNotNull { time -> DoseSlot.of(time)?.let { Dose(i, med, time, it, "$day|${cur.id}|$i|$time") } }
        }.sortedWith(compareBy({ it.time }, { it.medicineIndex }))
    }

    fun isTaken(dose: Dose): Boolean = dose.key in taken

    fun toggle(dose: Dose) {
        taken = if (dose.key in taken) taken - dose.key else taken + dose.key
        persist()
    }

    /** From the "Taken" button on a reminder notification. */
    fun markTaken(medicineIndex: Int, time: String, prescriptionId: String) {
        taken = taken + "${LocalDate.now()}|$prescriptionId|$medicineIndex|$time"
        persist()
    }

    /** The earliest time today that still has untaken doses, with those doses. */
    fun nextDoses(now: LocalTime = LocalTime.now()): Pair<String, List<Dose>>? {
        val clock = String.format(Locale.US, "%02d:%02d", now.hour, now.minute)
        val pending = doses().filter { !isTaken(it) && it.time >= clock }
        val first = pending.firstOrNull() ?: return null
        return first.time to pending.filter { it.time == first.time }
    }

    private fun persist() {
        runCatching { file.writeText(json.encodeToString(Snapshot.serializer(), Snapshot(history, taken))) }
    }
}
