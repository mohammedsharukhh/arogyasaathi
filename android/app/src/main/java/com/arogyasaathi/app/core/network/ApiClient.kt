package com.arogyasaathi.app.core.network

import com.arogyasaathi.app.core.model.CentresResponse
import com.arogyasaathi.app.core.model.HealthCentre
import com.arogyasaathi.app.core.model.Language
import com.arogyasaathi.app.core.model.Medicine
import com.arogyasaathi.app.core.model.MedicineMatch
import com.arogyasaathi.app.core.model.Prescription
import com.arogyasaathi.app.core.model.SymptomCheck
import com.arogyasaathi.app.core.model.TeachBackResult
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.add
import kotlinx.serialization.json.buildJsonArray
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import kotlinx.serialization.json.putJsonArray
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.MultipartBody
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import java.util.Locale
import java.util.concurrent.TimeUnit

class ApiException(val status: Int, message: String) : Exception(message)

/** Thin client for the ArogyaSaathi backend. The app never calls Gemini directly. */
class ApiClient {
    private val http = OkHttpClient.Builder()
        .connectTimeout(20, TimeUnit.SECONDS)
        .readTimeout(90, TimeUnit.SECONDS)
        .callTimeout(100, TimeUnit.SECONDS)
        .build()
    private val json = Json { ignoreUnknownKeys = true; explicitNulls = false }

    private class FilePart(val field: String, val filename: String, val bytes: ByteArray, val mime: String)

    suspend fun readPrescription(jpeg: ByteArray, lang: Language): Prescription =
        json.decodeFromString(post("read-prescription", mapOf("lang" to lang.apiName),
            FilePart("image", "rx.jpg", jpeg, "image/jpeg")).decodeToString())

    /** WAV audio of the text in a warm, natural Gemini voice. */
    suspend fun speak(text: String, lang: Language): ByteArray =
        post("speak", mapOf("text" to text, "lang" to lang.apiName))

    suspend fun checkSymptoms(text: String, lang: Language): SymptomCheck =
        json.decodeFromString(post("check-symptoms", mapOf(
            "symptoms" to text, "lang" to lang.apiName, "household" to Config.HOUSEHOLD)).decodeToString())

    suspend fun teachBack(audio: ByteArray, mime: String, medicines: List<Medicine>, lang: Language): TeachBackResult {
        val meds = buildJsonArray {
            medicines.forEach { m ->
                add(buildJsonObject {
                    put("name", m.name)
                    put("with_food", m.withFood)
                    putJsonArray("times") { m.times.forEach { add(it) } }
                })
            }
        }
        return json.decodeFromString(post("teach-back", mapOf("medicines" to meds.toString(), "lang" to lang.apiName),
            FilePart("audio", "answer.m4a", audio, mime)).decodeToString())
    }

    suspend fun identifyMedicine(jpeg: ByteArray, medicines: List<Medicine>): MedicineMatch {
        val meds = buildJsonArray { medicines.forEach { m -> add(buildJsonObject { put("name", m.name); put("dose", m.dose) }) } }
        return json.decodeFromString(post("identify-medicine", mapOf("medicines" to meds.toString()),
            FilePart("image", "medicine.jpg", jpeg, "image/jpeg")).decodeToString())
    }

    /** Location is rounded to ~100 m and sent in the body, so it never lands in request logs. */
    suspend fun nearbyCentres(lat: Double, lng: Double): List<HealthCentre> =
        json.decodeFromString<CentresResponse>(post("nearby-centres", mapOf(
            "lat" to String.format(Locale.US, "%.3f", lat), "lng" to String.format(Locale.US, "%.3f", lng))).decodeToString()).centres

    private suspend fun post(path: String, fields: Map<String, String>, file: FilePart? = null): ByteArray =
        withContext(Dispatchers.IO) {
            val body = MultipartBody.Builder().setType(MultipartBody.FORM).apply {
                fields.forEach { (k, v) -> addFormDataPart(k, v) }
                file?.let { addFormDataPart(it.field, it.filename, it.bytes.toRequestBody(it.mime.toMediaType())) }
            }.build()
            http.newCall(Request.Builder().url(Config.BASE_URL + path).post(body).build()).execute().use { response ->
                val bytes = response.body.bytes()
                if (!response.isSuccessful) throw ApiException(response.code, bytes.decodeToString().take(300))
                bytes
            }
        }
}
