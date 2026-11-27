package com.arogyasaathi.app.features.teachback

import android.Manifest
import android.content.pm.PackageManager
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.AutoAwesome
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.ErrorOutline
import androidx.compose.material.icons.filled.Hearing
import androidx.compose.material.icons.filled.Mic
import androidx.compose.material.icons.filled.RecordVoiceOver
import androidx.compose.material.icons.filled.Replay
import androidx.compose.material.icons.filled.StopCircle
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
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
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.core.content.ContextCompat
import com.arogyasaathi.app.LocalAppContainer
import com.arogyasaathi.app.core.audio.Recorder
import com.arogyasaathi.app.core.model.Language
import com.arogyasaathi.app.core.model.Medicine
import com.arogyasaathi.app.core.model.TeachBackResult
import com.arogyasaathi.app.core.model.spokenSchedule
import com.arogyasaathi.app.ui.components.AppCard
import com.arogyasaathi.app.ui.components.BigButton
import com.arogyasaathi.app.ui.components.Kind
import com.arogyasaathi.app.ui.components.SpeakButton
import com.arogyasaathi.app.ui.theme.Brand
import kotlinx.coroutines.launch
import java.util.Locale

private sealed interface TeachBackPhase {
    data object Idle : TeachBackPhase
    data object Recording : TeachBackPhase
    data object Checking : TeachBackPhase
    data class Done(val result: TeachBackResult) : TeachBackPhase
    data class Failed(val message: String) : TeachBackPhase
}

/** "Now you tell us": the patient explains how she'll take her medicines; Gemini checks each one. */
@Composable
fun TeachBackCard(medicines: List<Medicine>) {
    val c = LocalAppContainer.current
    val ctx = LocalContext.current
    val lang = c.prefs.language
    val scope = rememberCoroutineScope()
    val recorder = remember { Recorder(ctx) }
    var phase by remember { mutableStateOf<TeachBackPhase>(TeachBackPhase.Idle) }

    DisposableEffect(Unit) {
        onDispose { recorder.stop() }
    }

    fun startRecording() {
        c.speaker.stop()
        phase = if (recorder.start()) {
            TeachBackPhase.Recording
        } else {
            TeachBackPhase.Failed(
                lang.t(
                    "Please allow the microphone in Settings.",
                    "ಸೆಟ್ಟಿಂಗ್ಸ್‌ನಲ್ಲಿ ಮೈಕ್ ಅನುಮತಿ ನೀಡಿ.",
                    "सेटिंग्स में माइक की अनुमति दें।",
                ),
            )
        }
    }

    val micPermLauncher = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        if (granted) startRecording() else {
            phase = TeachBackPhase.Failed(
                lang.t(
                    "Please allow the microphone in Settings.",
                    "ಸೆಟ್ಟಿಂಗ್ಸ್‌ನಲ್ಲಿ ಮೈಕ್ ಅನುಮತಿ ನೀಡಿ.",
                    "सेटिंग्स में माइक की अनुमति दें।",
                ),
            )
        }
    }

    fun requestAndRecord() {
        val granted = ContextCompat.checkSelfPermission(ctx, Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED
        if (granted) startRecording() else micPermLauncher.launch(Manifest.permission.RECORD_AUDIO)
    }

    fun stopAndCheck() {
        val audio = recorder.stop()
        if (audio == null || audio.isEmpty()) {
            phase = TeachBackPhase.Failed(
                lang.t("Recording failed. Please try again.", "ರೆಕಾರ್ಡಿಂಗ್ ಆಗಲಿಲ್ಲ. ಮತ್ತೆ ಪ್ರಯತ್ನಿಸಿ.", "रिकॉर्डिंग नहीं हुई। फिर से कोशिश करें।"),
            )
            return
        }
        scope.launch {
            phase = TeachBackPhase.Checking
            runCatching { c.api.teachBack(audio, "audio/mp4", medicines, lang) }
                .onSuccess { res ->
                    phase = TeachBackPhase.Done(res)
                    c.speaker.toggle(summaryText(res, medicines, lang), "tb-summary", lang)
                }
                .onFailure {
                    phase = TeachBackPhase.Failed(
                        lang.t("Couldn't check. Please try again.", "ಪರೀಕ್ಷಿಸಲು ಆಗಲಿಲ್ಲ. ಮತ್ತೆ ಪ್ರಯತ್ನಿಸಿ.", "जाँच नहीं हो पाई। फिर से कोशिश करें।"),
                    )
                }
        }
    }

    AppCard(borderColor = Brand.Purple.copy(alpha = 0.3f)) {
        Row(
            Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.Top,
            horizontalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            Box(
                Modifier
                    .size(54.dp)
                    .clip(RoundedCornerShape(16.dp))
                    .background(Brand.Purple),
                contentAlignment = Alignment.Center,
            ) {
                Icon(Icons.Filled.RecordVoiceOver, null, tint = Color.White, modifier = Modifier.size(28.dp))
            }
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                Text(
                    lang.t("Now you tell us", "ಈಗ ನೀವೇ ಹೇಳಿ", "अब आप बताइए"),
                    style = MaterialTheme.typography.titleLarge,
                    fontWeight = FontWeight.Bold,
                )
                Text(
                    lang.t(
                        "Say how you will take your medicines. Gemini checks you understood.",
                        "ನಿಮ್ಮ ಔಷಧಿಗಳನ್ನು ಹೇಗೆ ತೆಗೆದುಕೊಳ್ಳುತ್ತೀರಿ ಎಂದು ಹೇಳಿ. ಜೆಮಿನಿ ಪರಿಶೀಲಿಸುತ್ತದೆ.",
                        "बताइए आप दवाइयाँ कैसे लेंगे। जेमिनी जाँचेगा कि आप समझ गए।",
                    ),
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
        }

        when (val current = phase) {
            TeachBackPhase.Idle -> MicButton(lang, ::requestAndRecord)

            is TeachBackPhase.Failed -> {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    Icon(Icons.Filled.ErrorOutline, null, tint = Brand.Orange)
                    Text(current.message, style = MaterialTheme.typography.bodyMedium, color = Brand.Orange)
                }
                MicButton(lang, ::requestAndRecord)
            }

            TeachBackPhase.Recording -> {
                Surface(
                    onClick = ::stopAndCheck,
                    shape = RoundedCornerShape(22.dp),
                    modifier = Modifier
                        .fillMaxWidth()
                        .heightIn(min = 80.dp),
                ) {
                    Row(
                        Modifier
                            .fillMaxWidth()
                            .background(Brand.danger)
                            .padding(16.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(14.dp),
                    ) {
                        Icon(Icons.Filled.StopCircle, null, tint = Color.White, modifier = Modifier.size(38.dp))
                        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                            Text(
                                lang.t("I'm done", "ಮುಗಿಯಿತು", "हो गया"),
                                style = MaterialTheme.typography.titleLarge,
                                fontWeight = FontWeight.Bold,
                                color = Color.White,
                            )
                            Text(
                                lang.t("Listening… tap when you finish", "ಕೇಳುತ್ತಿದ್ದೇವೆ… ಮುಗಿದ ಮೇಲೆ ಒತ್ತಿ", "सुन रहे हैं… पूरा होने पर दबाएँ"),
                                style = MaterialTheme.typography.bodySmall,
                                color = Color.White.copy(alpha = 0.88f),
                            )
                        }
                    }
                }
            }

            TeachBackPhase.Checking -> {
                Row(
                    Modifier
                        .fillMaxWidth()
                        .heightIn(min = 60.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.Center,
                ) {
                    CircularProgressIndicator(Modifier.size(26.dp), color = Brand.Purple)
                    Text(
                        lang.t("Gemini is checking…", "ಜೆಮಿನಿ ಪರಿಶೀಲಿಸುತ್ತಿದೆ…", "जेमिनी जाँच रहा है…"),
                        Modifier.padding(start = 12.dp),
                        style = MaterialTheme.typography.titleMedium,
                        fontWeight = FontWeight.SemiBold,
                    )
                }
            }

            is TeachBackPhase.Done -> {
                val r = current.result
                if (r.heardSpeech) {
                    val allGood = r.understoodCount == r.total
                    val ringColor = if (allGood) Brand.Green else Brand.Orange
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(18.dp),
                    ) {
                        Box(Modifier.size(76.dp), contentAlignment = Alignment.Center) {
                            Canvas(Modifier.fillMaxSize().padding(5.dp)) {
                                val stroke = Stroke(width = 9.dp.toPx(), cap = StrokeCap.Round)
                                drawArc(Color.Gray.copy(alpha = 0.2f), 0f, 360f, false, style = stroke)
                                drawArc(ringColor, -90f, 360f * r.understoodCount / maxOf(r.total, 1), false, style = stroke)
                            }
                            Text(
                                "${r.understoodCount}/${r.total}",
                                style = MaterialTheme.typography.titleMedium,
                                fontWeight = FontWeight.Bold,
                            )
                        }
                        Column(verticalArrangement = Arrangement.spacedBy(3.dp)) {
                            Text(
                                if (allGood) lang.t("Very good!", "ಬಹಳ ಚೆನ್ನಾಗಿದೆ!", "बहुत बढ़िया!")
                                else lang.t("Almost there", "ಇನ್ನೂ ಸ್ವಲ್ಪ", "बस थोड़ा और"),
                                style = MaterialTheme.typography.titleLarge,
                                fontWeight = FontWeight.Bold,
                            )
                            Text(
                                lang.t(
                                    "${r.understoodCount} of ${r.total} medicines understood",
                                    "${r.total} ರಲ್ಲಿ ${r.understoodCount} ಔಷಧಿಗಳು ಸರಿ",
                                    "${r.total} में से ${r.understoodCount} दवाइयाँ सही",
                                ),
                                style = MaterialTheme.typography.bodySmall,
                                color = MaterialTheme.colorScheme.onSurfaceVariant,
                            )
                        }
                    }

                    r.medicines.forEach { item ->
                        if (item.index in medicines.indices) {
                            val med = medicines[item.index]
                            Row(
                                Modifier.fillMaxWidth(),
                                verticalAlignment = Alignment.Top,
                                horizontalArrangement = Arrangement.spacedBy(12.dp),
                            ) {
                                Icon(
                                    if (item.understood) Icons.Filled.CheckCircle else Icons.Filled.Replay,
                                    contentDescription = null,
                                    tint = if (item.understood) Brand.Green else Brand.Orange,
                                    modifier = Modifier.size(26.dp),
                                )
                                Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                                    Text(med.name, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.SemiBold)
                                    if (!item.understood) {
                                        Text(
                                            med.spokenSchedule(lang),
                                            style = MaterialTheme.typography.bodyMedium,
                                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                                        )
                                    }
                                }
                                if (!item.understood) {
                                    SpeakButton(
                                        text = med.spokenSchedule(lang),
                                        id = "tb-${item.index}",
                                        tint = Brand.Orange,
                                        size = 44.dp,
                                    )
                                }
                            }
                        }
                    }
                } else {
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                        Icon(Icons.Filled.Hearing, null, tint = Brand.Orange)
                        Text(
                            lang.t("We couldn't hear you. Please say it again.", "ನಮಗೆ ಕೇಳಿಸಲಿಲ್ಲ. ದಯವಿಟ್ಟು ಮತ್ತೆ ಹೇಳಿ.", "आवाज़ नहीं आई। कृपया फिर से बोलें।"),
                            style = MaterialTheme.typography.titleMedium,
                            fontWeight = FontWeight.SemiBold,
                        )
                    }
                }

                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    Icon(Icons.Filled.AutoAwesome, null, tint = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.size(16.dp))
                    Text(
                        "Gemini Decision 1 · ${String.format(Locale.US, "%.1f", r.latencyMs / 1000.0)} s",
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                    )
                }

                MicButton(lang, ::requestAndRecord)
            }
        }
    }
}

@Composable
private fun MicButton(lang: Language, onClick: () -> Unit) {
    BigButton(
        title = lang.t("Speak", "ಮಾತನಾಡಿ", "बोलिए"),
        hint = "Tap and speak",
        icon = Icons.Filled.Mic,
        color = Brand.Purple,
        kind = Kind.Filled,
        chevron = false,
        onClick = onClick,
    )
}

private fun summaryText(r: TeachBackResult, medicines: List<Medicine>, lang: Language): String {
    if (!r.heardSpeech) {
        return lang.t("We couldn't hear you. Please say it again.", "ನಮಗೆ ಕೇಳಿಸಲಿಲ್ಲ. ದಯವಿಟ್ಟು ಮತ್ತೆ ಹೇಳಿ.", "आवाज़ नहीं आई। कृपया फिर से बोलें।")
    }
    val missed = r.medicines.filter { !it.understood && it.index in medicines.indices }
        .map { medicines[it.index].spokenSchedule(lang) }
    if (missed.isEmpty()) {
        return lang.t("Very good! You said everything correctly.", "ಬಹಳ ಚೆನ್ನಾಗಿದೆ! ನೀವು ಎಲ್ಲವನ್ನೂ ಸರಿಯಾಗಿ ಹೇಳಿದ್ದೀರಿ.", "बहुत बढ़िया! आपने सब सही बताया।")
    }
    return lang.t("Please remember these. ", "ಇವುಗಳನ್ನು ನೆನಪಿಡಿ. ", "इन्हें याद रखें। ") + missed.joinToString(". ")
}
