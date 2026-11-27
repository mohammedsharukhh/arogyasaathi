package com.arogyasaathi.app.features.symptoms

import android.content.Intent
import android.net.Uri
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Air
import androidx.compose.material.icons.filled.AutoAwesome
import androidx.compose.material.icons.filled.Bedtime
import androidx.compose.material.icons.filled.Bolt
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.DeviceThermostat
import androidx.compose.material.icons.automirrored.filled.DirectionsWalk
import androidx.compose.material.icons.filled.Favorite
import androidx.compose.material.icons.filled.Info
import androidx.compose.material.icons.filled.MarkChatRead
import androidx.compose.material.icons.filled.MedicalServices
import androidx.compose.material.icons.filled.Person
import androidx.compose.material.icons.filled.Phone
import androidx.compose.material.icons.filled.Psychology
import androidx.compose.material.icons.filled.Refresh
import androidx.compose.material.icons.filled.Sick
import androidx.compose.material.icons.filled.Warning
import androidx.compose.material.icons.filled.WaterDrop
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.arogyasaathi.app.LocalAppContainer
import com.arogyasaathi.app.core.model.Language
import com.arogyasaathi.app.core.model.SymptomCheck
import com.arogyasaathi.app.ui.components.AppCard
import com.arogyasaathi.app.ui.components.BigButton
import com.arogyasaathi.app.ui.components.Kind
import com.arogyasaathi.app.ui.components.ScreenScaffold
import com.arogyasaathi.app.ui.components.SpeakButton
import com.arogyasaathi.app.ui.components.open
import com.arogyasaathi.app.ui.theme.Brand
import kotlinx.coroutines.launch
import java.util.Locale

data class Symptom(
    val id: String,
    val kannada: String,
    val hindi: String,
    val icon: ImageVector,
    val danger: Boolean,
) {
    fun label(lang: Language): String = lang.t(
        id.replaceFirstChar { it.uppercase(Locale.US) },
        kannada,
        hindi,
    )

    companion object {
        val all = listOf(
            Symptom("chest pain", "ಎದೆ ನೋವು", "सीने में दर्द", Icons.Filled.Favorite, true),
            Symptom("breathing trouble", "ಉಸಿರಾಟದ ತೊಂದರೆ", "सांस लेने में तकलीफ़", Icons.Filled.Air, true),
            Symptom("heavy bleeding", "ರಕ್ತಸ್ರಾವ", "खून बहना", Icons.Filled.WaterDrop, true),
            Symptom("fainting", "ಮೂರ್ಛೆ", "बेहोशी", Icons.Filled.Warning, true),
            Symptom("fits", "ಸೆಳೆತ", "दौरा", Icons.Filled.Bolt, true),
            Symptom("very high fever", "ತುಂಬಾ ಜ್ವರ", "तेज़ बुखार", Icons.Filled.DeviceThermostat, true),
            Symptom("headache", "ತಲೆನೋವು", "सिरदर्द", Icons.Filled.Psychology, false),
            Symptom("cough", "ಕೆಮ್ಮು", "खांसी", Icons.Filled.Sick, false),
            Symptom("tiredness", "ಸುಸ್ತು", "कमज़ोरी", Icons.Filled.Bedtime, false),
        )

        /** Extra offline safety keywords matching the medical red-flag rules. */
        private val extraDangerWords = listOf(
            "breathless", "seizure", "bleeding", "faint", "unconscious", "pregnant", "pregnancy",
            "severe headache", "high fever", "chest", "ಗರ್ಭಿಣಿ", "गर्भवती", "बेहोश",
        )

        fun hasDangerText(picked: Set<Symptom>, note: String, lang: Language): Boolean {
            if (picked.any { it.danger }) return true
            val low = note.lowercase(Locale.US)
            if (all.filter { it.danger }.any { low.contains(it.id) || note.contains(it.label(lang), ignoreCase = true) }) {
                return true
            }
            return extraDangerWords.any { low.contains(it) || note.contains(it, ignoreCase = true) }
        }
    }
}

/** Tap or say what you feel; danger signs show Call 108, nearest centre, and alert the ASHA worker. */
@Composable
fun SymptomCheckScreen(onBack: () -> Unit, onOpenCentres: () -> Unit) {
    val c = LocalAppContainer.current
    val ctx = LocalContext.current
    val lang = c.prefs.language
    val scope = rememberCoroutineScope()

    var picked by remember { mutableStateOf<Set<Symptom>>(emptySet()) }
    var note by remember { mutableStateOf("") }
    var checking by remember { mutableStateOf(false) }
    var result by remember { mutableStateOf<SymptomCheck?>(null) }

    DisposableEffect(Unit) {
        onDispose { c.speaker.stop() }
    }

    fun combinedText(): String =
        (picked.sortedBy { it.id }.map { "${it.label(lang)} (${it.id})" } + note)
            .filter { it.isNotBlank() }
            .joinToString(", ")

    fun runCheck() {
        val text = combinedText()
        if (text.isBlank() || checking) return
        scope.launch {
            checking = true
            val r = runCatching { c.api.checkSymptoms(text, lang) }.getOrElse {
                // Offline: danger-word list alone forces high; anything else goes to ASHA ("medium"), never "low".
                val danger = Symptom.hasDangerText(picked, note, lang)
                SymptomCheck(
                    risk = if (danger) "high" else "medium",
                    confidence = 1.0,
                    adviceLocal = if (danger) {
                        lang.t(
                            "This is a danger sign. Call 108 now.",
                            "ಇದು ಅಪಾಯದ ಲಕ್ಷಣ. ಈಗಲೇ 108 ಗೆ ಕರೆ ಮಾಡಿ.",
                            "यह खतरे का संकेत है। अभी 108 पर कॉल करें।",
                        )
                    } else {
                        lang.t(
                            "No internet. Please call your ASHA worker.",
                            "ಇಂಟರ್ನೆಟ್ ಇಲ್ಲ. ದಯವಿಟ್ಟು ನಿಮ್ಮ ಆಶಾ ಕಾರ್ಯಕರ್ತೆಗೆ ಕರೆ ಮಾಡಿ.",
                            "इंटरनेट नहीं है। कृपया अपनी आशा दीदी को फ़ोन करें।",
                        )
                    },
                    alertSent = false,
                    decidedBy = "offline",
                    latencyMs = 0,
                )
            }
            checking = false
            result = r
            c.speaker.toggle(r.adviceLocal, "advice", lang)
        }
    }

    ScreenScaffold(
        title = lang.t("Health check", "ಆರೋಗ್ಯ ಪರೀಕ್ಷೆ", "तबीयत जाँच"),
        onBack = { c.speaker.stop(); onBack() },
    ) {
        val current = result
        if (current != null) {
            ResultPanel(
                r = current,
                lang = lang,
                onCall108 = { ctx.open(Uri.parse("tel:108"), Intent.ACTION_DIAL) },
                onOpenCentres = onOpenCentres,
                onReset = {
                    c.speaker.stop()
                    picked = emptySet()
                    note = ""
                    result = null
                },
            )
        } else {
            Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Text(
                    lang.t("What are you feeling?", "ನಿಮಗೆ ಏನಾಗುತ್ತಿದೆ?", "आपको क्या तकलीफ़ है?"),
                    style = MaterialTheme.typography.headlineMedium,
                    fontWeight = FontWeight.Bold,
                )
                Text(
                    lang.t(
                        "Tap what you feel, or type or speak it.",
                        "ನಿಮಗೆ ಆಗುತ್ತಿರುವುದನ್ನು ಒತ್ತಿ, ಅಥವಾ ಬರೆಯಿರಿ/ಹೇಳಿ.",
                        "जो महसूस हो उसे दबाएँ, या लिखें/बोलें।",
                    ),
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }

            val cols = if (c.prefs.largeText) 2 else 3
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Symptom.all.chunked(cols).forEach { row ->
                    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                        row.forEach { s ->
                            val on = s in picked
                            val activeColor = if (s.danger) Brand.Danger else Brand.Teal
                            Surface(
                                onClick = { picked = if (on) picked - s else picked + s },
                                shape = RoundedCornerShape(20.dp),
                                color = if (on) activeColor else MaterialTheme.colorScheme.surface,
                                shadowElevation = 2.dp,
                                modifier = Modifier
                                    .weight(1f)
                                    .heightIn(min = 96.dp)
                                    .semantics { selected = on },
                            ) {
                                Column(
                                    Modifier.padding(10.dp),
                                    horizontalAlignment = Alignment.CenterHorizontally,
                                    verticalArrangement = Arrangement.Center,
                                ) {
                                    Icon(
                                        s.icon,
                                        contentDescription = null,
                                        tint = if (on) Color.White else if (s.danger) Brand.Danger else MaterialTheme.colorScheme.onSurface,
                                        modifier = Modifier.size(26.dp),
                                    )
                                    Spacer(Modifier.size(8.dp))
                                    Text(
                                        s.label(lang),
                                        style = MaterialTheme.typography.labelLarge,
                                        fontWeight = FontWeight.SemiBold,
                                        textAlign = TextAlign.Center,
                                        color = if (on) Color.White else if (s.danger) Brand.Danger else MaterialTheme.colorScheme.onSurface,
                                    )
                                }
                            }
                        }
                        repeat(cols - row.size) { Spacer(Modifier.weight(1f)) }
                    }
                }
            }

            OutlinedTextField(
                value = note,
                onValueChange = { note = it },
                placeholder = {
                    Text(
                        lang.t(
                            "Write here, or tap the keyboard mic and speak",
                            "ಇಲ್ಲಿ ಬರೆಯಿರಿ, ಅಥವಾ ಕೀಬೋರ್ಡ್‌ನ ಮೈಕ್ ಒತ್ತಿ ಮಾತನಾಡಿ",
                            "यहाँ लिखें, या कीबोर्ड का माइक दबाकर बोलें",
                        ),
                    )
                },
                minLines = 2,
                maxLines = 5,
                shape = RoundedCornerShape(18.dp),
                modifier = Modifier.fillMaxWidth(),
            )

            val canCheck = combinedText().isNotBlank() && !checking
            Surface(
                onClick = ::runCheck,
                enabled = canCheck,
                shape = RoundedCornerShape(22.dp),
                shadowElevation = if (canCheck) 6.dp else 0.dp,
                modifier = Modifier
                    .fillMaxWidth()
                    .heightIn(min = 82.dp)
                    .alpha(if (canCheck) 1f else 0.45f),
            ) {
                Row(
                    Modifier
                        .fillMaxWidth()
                        .background(Brand.hero)
                        .padding(16.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(16.dp),
                ) {
                    Box(
                        Modifier
                            .size(50.dp)
                            .clip(CircleShape)
                            .background(Color.White.copy(alpha = 0.2f)),
                        contentAlignment = Alignment.Center,
                    ) {
                        if (checking) {
                            CircularProgressIndicator(Modifier.size(24.dp), color = Color.White, strokeWidth = 3.dp)
                        } else {
                            Icon(Icons.Filled.MedicalServices, null, tint = Color.White)
                        }
                    }
                    Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                        Text(
                            lang.t("Check now", "ಪರೀಕ್ಷಿಸಿ", "जाँचें"),
                            style = MaterialTheme.typography.titleLarge,
                            fontWeight = FontWeight.Bold,
                            color = Color.White,
                        )
                        Text(
                            if (checking) lang.t("Gemini is checking…", "ಜೆಮಿನಿ ಪರಿಶೀಲಿಸುತ್ತಿದೆ…", "जेमिनी जाँच रहा है…")
                            else lang.t("Checks for danger signs in a second", "ಒಂದು ಸೆಕೆಂಡಿನಲ್ಲಿ ಅಪಾಯ ಪರೀಕ್ಷೆ", "एक सेकंड में खतरे की जाँच"),
                            style = MaterialTheme.typography.bodySmall,
                            color = Color.White.copy(alpha = 0.88f),
                        )
                    }
                }
            }

            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                Icon(Icons.Filled.Info, null, tint = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.size(18.dp))
                Text(
                    lang.t(
                        "Not a diagnosis. In danger, call 108 straight away.",
                        "ಇದು ರೋಗನಿರ್ಣಯವಲ್ಲ. ಅಪಾಯವಿದ್ದರೆ ತಕ್ಷಣ 108 ಗೆ ಕರೆ ಮಾಡಿ.",
                        "यह निदान नहीं है। खतरा लगे तो तुरंत 108 पर कॉल करें।",
                    ),
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
        }
    }
}

@Composable
private fun ResultPanel(
    r: SymptomCheck,
    lang: Language,
    onCall108: () -> Unit,
    onOpenCentres: () -> Unit,
    onReset: () -> Unit,
) {
    val c = LocalAppContainer.current
    val ctx = LocalContext.current
    val (color, icon, title) = when (r.risk) {
        "high" -> Triple(Brand.Danger, Icons.Filled.Warning, lang.t("Danger sign: get help now", "ತುರ್ತು! ತಕ್ಷಣ ಸಹಾಯ ಪಡೆಯಿರಿ", "खतरा! तुरंत मदद लें"))
        "medium" -> Triple(Brand.Orange, Icons.AutoMirrored.Filled.DirectionsWalk, lang.t("Needs a check today", "ಇಂದೇ ಪರೀಕ್ಷೆ ಬೇಕು", "आज ही जाँच ज़रूरी"))
        else -> Triple(Brand.Green, Icons.Filled.CheckCircle, lang.t("No danger signs found", "ಚಿಂತೆ ಬೇಡ", "घबराएँ नहीं"))
    }

    Surface(
        shape = RoundedCornerShape(28.dp),
        color = color,
        shadowElevation = 8.dp,
        modifier = Modifier.fillMaxWidth(),
    ) {
        Column(Modifier.padding(22.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
            Row(
                Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.Top,
            ) {
                Icon(icon, null, tint = Color.White, modifier = Modifier.size(40.dp))
                SpeakButton(text = r.adviceLocal, id = "advice", tint = Color.Black.copy(alpha = 0.25f))
            }
            Text(title, style = MaterialTheme.typography.headlineSmall, fontWeight = FontWeight.Bold, color = Color.White)
            Text(r.adviceLocal, style = MaterialTheme.typography.titleMedium, color = Color.White)
        }
    }

    if (r.risk == "high") {
        BigButton(
            title = lang.t("Call 108", "108 ಗೆ ಕರೆ ಮಾಡಿ", "108 पर कॉल करें"),
            hint = "Call ambulance",
            icon = Icons.Filled.Phone,
            color = Brand.Danger,
            kind = Kind.Filled,
            onClick = onCall108,
        )
    }

    if (r.risk != "low") {
        BigButton(
            title = lang.t("Nearest health centre", "ಹತ್ತಿರದ ಆರೋಗ್ಯ ಕೇಂದ್ರ", "पास का स्वास्थ्य केंद्र"),
            hint = "Map, directions and call",
            icon = Icons.Filled.MedicalServices,
            color = Brand.Blue,
            kind = Kind.Filled,
            onClick = onOpenCentres,
        )

        c.prefs.ashaCallUri?.let { ashaUri ->
            val ashaName = c.prefs.ashaName
            BigButton(
                title = lang.t(
                    "Call ${ashaName.ifBlank { "your ASHA" }}",
                    "${ashaName.ifBlank { "ಆಶಾ ಕಾರ್ಯಕರ್ತೆ" }} ಗೆ ಕರೆ ಮಾಡಿ",
                    "${ashaName.ifBlank { "आशा दीदी" }} को कॉल करें",
                ),
                hint = "Call your ASHA worker",
                icon = Icons.Filled.Person,
                color = Brand.Green,
                kind = Kind.Filled,
                onClick = { ctx.open(ashaUri, Intent.ACTION_DIAL) },
            )
        }
    }

    if (r.alertSent) {
        AppCard {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(14.dp),
            ) {
                Icon(Icons.Filled.MarkChatRead, null, tint = Brand.Green, modifier = Modifier.size(32.dp))
                Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                    Text(
                        lang.t("Your ASHA worker has been told", "ಆಶಾ ಕಾರ್ಯಕರ್ತೆಗೆ ಸಂದೇಶ ಹೋಗಿದೆ", "आशा दीदी को खबर भेज दी गई है"),
                        style = MaterialTheme.typography.titleMedium,
                        fontWeight = FontWeight.Bold,
                    )
                    if (lang.needsEnglishHint) {
                        Text(
                            "Alert sent to your ASHA health worker",
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                        )
                    }
                }
            }
        }
    }

    val sourceText = when (r.decidedBy) {
        "gemini-decision-1" -> "Gemini Decision 1 · ${(r.confidence * 100).toInt()}% sure · ${String.format(Locale.US, "%.1f", r.latencyMs / 1000.0)} s"
        "keywords" -> "Safety word list (Gemini unavailable)"
        else -> "Offline safety check"
    }
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
        Icon(Icons.Filled.AutoAwesome, null, tint = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.size(16.dp))
        Text(sourceText, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
    }

    OutlinedButton(
        onClick = onReset,
        shape = RoundedCornerShape(16.dp),
        modifier = Modifier
            .fillMaxWidth()
            .heightIn(min = 50.dp),
    ) {
        Icon(Icons.Filled.Refresh, null)
        Spacer(Modifier.width(8.dp))
        Text(lang.t("Check again", "ಮತ್ತೆ ಪರೀಕ್ಷಿಸಿ", "फिर से जाँचें"), fontWeight = FontWeight.SemiBold)
    }
}
