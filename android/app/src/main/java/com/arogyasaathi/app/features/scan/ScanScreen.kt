package com.arogyasaathi.app.features.scan

import android.graphics.Bitmap
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.VolumeUp
import androidx.compose.material.icons.filled.AutoAwesome
import androidx.compose.material.icons.filled.CameraAlt
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.Description
import androidx.compose.material.icons.filled.DocumentScanner
import androidx.compose.material.icons.filled.GraphicEq
import androidx.compose.material.icons.filled.HealthAndSafety
import androidx.compose.material.icons.automirrored.filled.Help
import androidx.compose.material.icons.filled.MedicalServices
import androidx.compose.material.icons.filled.Medication
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material.icons.filled.Refresh
import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.filled.Verified
import androidx.compose.material.icons.filled.VerifiedUser
import androidx.compose.material.icons.filled.Warning
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.arogyasaathi.app.LocalAppContainer
import com.arogyasaathi.app.core.data.toJpeg
import com.arogyasaathi.app.core.model.DoseSlot
import com.arogyasaathi.app.core.model.Language
import com.arogyasaathi.app.core.model.Medicine
import com.arogyasaathi.app.core.model.Prescription
import com.arogyasaathi.app.core.model.food
import com.arogyasaathi.app.core.model.formName
import com.arogyasaathi.app.core.model.otherTimes
import com.arogyasaathi.app.core.model.timeIn
import com.arogyasaathi.app.features.reminders.ReminderCard
import com.arogyasaathi.app.features.teachback.TeachBackCard
import com.arogyasaathi.app.ui.components.AppCard
import com.arogyasaathi.app.ui.components.Badge
import com.arogyasaathi.app.ui.components.BigButton
import com.arogyasaathi.app.ui.components.EmptyState
import com.arogyasaathi.app.ui.components.Kind
import com.arogyasaathi.app.ui.components.LanguageMenu
import com.arogyasaathi.app.ui.components.Pill
import com.arogyasaathi.app.ui.components.ScreenScaffold
import com.arogyasaathi.app.ui.components.SpeakButton
import com.arogyasaathi.app.ui.components.formIcon
import com.arogyasaathi.app.ui.theme.Brand
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.withContext
import java.time.Instant
import java.time.ZoneId
import java.time.format.DateTimeFormatter

private sealed interface ScanPhase {
    data object Reading : ScanPhase
    data class Result(val rx: Prescription, val language: Language) : ScanPhase
    data class Failed(val message: String) : ScanPhase
}

/** Full-screen flow for one photo: reading → result (or a friendly retry). */
@Composable
fun ScanFlowScreen(onClose: () -> Unit, onOpenSymptoms: () -> Unit) {
    val c = LocalAppContainer.current
    val lang = c.prefs.language
    val image = remember { c.pendingScan.also { c.pendingScan = null } }
    var phase by remember { mutableStateOf<ScanPhase>(ScanPhase.Reading) }
    var attempt by remember { mutableIntStateOf(0) }
    var savedId by remember { mutableStateOf<String?>(null) }

    DisposableEffect(Unit) {
        onDispose { c.speaker.stop() }
    }

    LaunchedEffect(image, lang, attempt) {
        if (image == null) {
            phase = ScanPhase.Failed("No photo received")
            return@LaunchedEffect
        }
        c.speaker.stop()
        phase = ScanPhase.Reading
        if (attempt == 0 && savedId == null) {
            c.speaker.toggle(
                lang.t(
                    "I am reading your prescription. Please wait a moment.",
                    "ನಿಮ್ಮ ಚೀಟಿಯನ್ನು ಓದುತ್ತಿದ್ದೇನೆ. ಸ್ವಲ್ಪ ಕಾಯಿರಿ.",
                    "मैं आपकी पर्ची पढ़ रहा हूँ। थोड़ा रुकिए।",
                ),
                "wait",
                lang,
            )
        }
        val jpeg = withContext(Dispatchers.Default) { image.toJpeg(60) }
        runCatching { c.api.readPrescription(jpeg, lang) }
            .onSuccess { rx ->
                savedId = c.store.save(rx, lang, replacing = savedId)
                phase = ScanPhase.Result(rx, lang)
                val n = rx.medicines.size
                val summary = if (n == 0) {
                    lang.t(
                        "I could not find any medicines. Please take the photo again.",
                        "ಯಾವುದೇ ಔಷಧಿ ಸಿಗಲಿಲ್ಲ. ಮತ್ತೆ ಫೋಟೋ ತೆಗೆಯಿರಿ.",
                        "कोई दवा नहीं मिली। फिर से फोटो लें।",
                    )
                } else {
                    lang.t(
                        "You have $n medicines. Press the play button on each one to hear it.",
                        "ನಿಮಗೆ $n ಔಷಧಿಗಳಿವೆ. ಪ್ರತಿಯೊಂದನ್ನು ಕೇಳಲು ಅದರ ಪ್ಲೇ ಬಟನ್ ಒತ್ತಿ.",
                        "आपकी $n दवाइयाँ हैं। हर दवा सुनने के लिए उसका प्ले बटन दबाएँ।",
                    )
                }
                c.speaker.toggle(summary, "summary", lang)
            }
            .onFailure { err ->
                phase = ScanPhase.Failed(err.message ?: "Request failed")
            }
    }

    ScreenScaffold(
        title = lang.t("Your medicines", "ನಿಮ್ಮ ಔಷಧಿಗಳು", "आपकी दवाइयाँ"),
        onBack = { c.speaker.stop(); onClose() },
        closeIcon = true,
        actions = { LanguageMenu() },
    ) {
        when (val current = phase) {
            ScanPhase.Reading -> {
                if (image != null) ScanningView(image = image)
            }
            is ScanPhase.Result -> {
                PrescriptionResultContent(
                    prescription = current.rx,
                    image = image,
                    explanationLanguage = current.language,
                    dateMillis = System.currentTimeMillis(),
                    prescriptionId = savedId,
                    onOpenSymptoms = onOpenSymptoms,
                )
            }
            is ScanPhase.Failed -> {
                ScanFailureView(
                    message = current.message,
                    onRetry = { attempt += 1 },
                    onNewPhoto = { c.speaker.stop(); onClose() },
                )
            }
        }
    }
}

/** Reopening a saved prescription from Home. */
@Composable
fun SavedPrescriptionScreen(savedId: String, onBack: () -> Unit, onOpenSymptoms: () -> Unit) {
    val c = LocalAppContainer.current
    val lang = c.prefs.language
    val saved = c.store.history.firstOrNull { it.id == savedId } ?: c.store.current

    DisposableEffect(Unit) {
        onDispose { c.speaker.stop() }
    }

    ScreenScaffold(
        title = lang.t("Your medicines", "ನಿಮ್ಮ ಔಷಧಿಗಳು", "आपकी दवाइयाँ"),
        onBack = { c.speaker.stop(); onBack() },
    ) {
        if (saved == null) {
            AppCard {
                EmptyState(
                    icon = Icons.Filled.Description,
                    title = lang.t("Prescription not found", "ಚೀಟಿ ಸಿಗಲಿಲ್ಲ", "पर्ची नहीं मिली"),
                    message = lang.t("Scan a new prescription from Home.", "ಮುಖಪುಟದಿಂದ ಹೊಸ ಚೀಟಿ ಸ್ಕ್ಯಾನ್ ಮಾಡಿ.", "होम से नई पर्ची स्कैन करें।"),
                )
            }
        } else {
            PrescriptionResultContent(
                prescription = saved.prescription,
                image = null,
                explanationLanguage = saved.language,
                dateMillis = saved.dateMillis,
                prescriptionId = saved.id,
                onOpenSymptoms = onOpenSymptoms,
            )
        }
    }
}

@Composable
private fun ScanningView(image: Bitmap) {
    val lang = LocalAppContainer.current.prefs.language
    val steps = remember(lang) {
        listOf(
            Icons.Filled.DocumentScanner to lang.t("Reading the handwriting…", "ಕೈಬರಹ ಓದುತ್ತಿದ್ದೇವೆ…", "लिखावट पढ़ रहे हैं…"),
            Icons.Filled.Medication to lang.t("Finding each medicine…", "ಔಷಧಿಗಳನ್ನು ಹುಡುಕುತ್ತಿದ್ದೇವೆ…", "दवाइयाँ ढूँढ रहे हैं…"),
            Icons.Filled.VerifiedUser to lang.t("Checking for anything unusual…", "ಅಸಾಮಾನ್ಯವಾದುದನ್ನು ಪರಿಶೀಲಿಸುತ್ತಿದ್ದೇವೆ…", "कुछ असामान्य तो नहीं, जाँच रहे हैं…"),
            Icons.AutoMirrored.Filled.VolumeUp to lang.t("Writing it in simple words…", "ಸರಳ ಪದಗಳಲ್ಲಿ ಬರೆಯುತ್ತಿದ್ದೇವೆ…", "आसान शब्दों में लिख रहे हैं…"),
        )
    }
    var step by remember { mutableIntStateOf(0) }
    LaunchedEffect(Unit) {
        while (step < steps.lastIndex) {
            delay(3500)
            step += 1
        }
    }

    val sweep by rememberInfiniteTransition(label = "scanSweep").animateFloat(
        initialValue = 0f,
        targetValue = 1f,
        animationSpec = infiniteRepeatable(tween(1600), RepeatMode.Reverse),
        label = "sweepFraction",
    )

    Surface(
        shape = RoundedCornerShape(24.dp),
        border = BorderStroke(2.dp, Brand.Teal.copy(alpha = 0.4f)),
        shadowElevation = 6.dp,
        modifier = Modifier
            .fillMaxWidth()
            .height(320.dp),
    ) {
        BoxWithConstraints(Modifier.fillMaxSize()) {
            val sweepHeight = 84.dp
            Image(
                bitmap = image.asImageBitmap(),
                contentDescription = null,
                contentScale = ContentScale.Crop,
                modifier = Modifier.fillMaxSize(),
            )
            Box(
                Modifier
                    .fillMaxWidth()
                    .height(sweepHeight)
                    .offset(y = (maxHeight - sweepHeight) * sweep)
                    .background(
                        Brush.verticalGradient(
                            listOf(Color.Transparent, Brand.Teal.copy(alpha = 0.55f), Color.Transparent),
                        ),
                    ),
            )
        }
    }

    AppCard {
        steps.forEachIndexed { i, (icon, label) ->
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(14.dp),
            ) {
                Box(Modifier.size(28.dp), contentAlignment = Alignment.Center) {
                    when {
                        i < step -> Icon(Icons.Filled.CheckCircle, null, tint = Brand.Green)
                        i == step -> CircularProgressIndicator(Modifier.size(22.dp), strokeWidth = 2.5.dp, color = Brand.Teal)
                        else -> Icon(icon, null, tint = MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.4f))
                    }
                }
                Text(
                    label,
                    style = if (i == step) MaterialTheme.typography.titleMedium else MaterialTheme.typography.bodyMedium,
                    fontWeight = if (i == step) FontWeight.Bold else FontWeight.Normal,
                    color = if (i <= step) MaterialTheme.colorScheme.onSurface else MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
        }
        Row(
            Modifier.padding(top = 4.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(6.dp),
        ) {
            Icon(Icons.Filled.AutoAwesome, null, tint = Brand.Teal, modifier = Modifier.size(16.dp))
            Text("Gemini 4 Neon", style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.SemiBold, color = Brand.Teal)
        }
    }
}

@Composable
private fun ScanFailureView(message: String, onRetry: () -> Unit, onNewPhoto: () -> Unit) {
    val lang = LocalAppContainer.current.prefs.language
    Column(
        Modifier
            .fillMaxWidth()
            .padding(top = 24.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(16.dp),
    ) {
        Box(
            Modifier
                .size(104.dp)
                .clip(CircleShape)
                .background(Brand.Orange.copy(alpha = 0.14f)),
            contentAlignment = Alignment.Center,
        ) {
            Icon(Icons.Filled.Search, null, tint = Brand.Orange, modifier = Modifier.size(50.dp))
        }
        Text(
            lang.t("We couldn't read it", "ಓದಲು ಆಗಲಿಲ್ಲ", "पढ़ नहीं पाए"),
            style = MaterialTheme.typography.headlineSmall,
            fontWeight = FontWeight.Bold,
            textAlign = TextAlign.Center,
        )
        Text(
            lang.t(
                "Check the internet, then try again in good light with the whole prescription in view.",
                "ಇಂಟರ್ನೆಟ್ ಪರಿಶೀಲಿಸಿ, ಬೆಳಕಿನಲ್ಲಿ ಪೂರ್ತಿ ಚೀಟಿ ಕಾಣುವಂತೆ ಮತ್ತೆ ಫೋಟೋ ತೆಗೆಯಿರಿ.",
                "इंटरनेट जाँचें, फिर रोशनी में पूरी पर्ची दिखाते हुए दोबारा फोटो लें।",
            ),
            style = MaterialTheme.typography.bodyLarge,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            textAlign = TextAlign.Center,
        )
        Text(
            message.take(160),
            style = MaterialTheme.typography.bodySmall,
            color = MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.7f),
            textAlign = TextAlign.Center,
        )
        BigButton(
            title = lang.t("Try again", "ಮತ್ತೆ ಪ್ರಯತ್ನಿಸಿ", "फिर से कोशिश करें"),
            hint = "Try again",
            icon = Icons.Filled.Refresh,
            onClick = onRetry,
        )
        BigButton(
            title = lang.t("New photo", "ಹೊಸ ಫೋಟೋ", "नई फोटो"),
            hint = "New photo",
            icon = Icons.Filled.CameraAlt,
            kind = Kind.Outlined,
            onClick = onNewPhoto,
        )
    }
}

@Composable
private fun PrescriptionResultContent(
    prescription: Prescription,
    image: Bitmap?,
    explanationLanguage: Language,
    dateMillis: Long,
    prescriptionId: String?,
    onOpenSymptoms: () -> Unit,
) {
    val lang = LocalAppContainer.current.prefs.language
    val dateLabel = remember(dateMillis, lang) {
        Instant.ofEpochMilli(dateMillis)
            .atZone(ZoneId.systemDefault())
            .format(DateTimeFormatter.ofPattern("d MMM yyyy", lang.locale))
    }

    Row(
        Modifier.fillMaxWidth(),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(16.dp),
    ) {
        Box(
            Modifier
                .size(72.dp)
                .clip(RoundedCornerShape(18.dp))
                .background(Brand.Teal.copy(alpha = 0.12f)),
            contentAlignment = Alignment.Center,
        ) {
            if (image != null) {
                Image(
                    bitmap = image.asImageBitmap(),
                    contentDescription = null,
                    contentScale = ContentScale.Crop,
                    modifier = Modifier.fillMaxSize(),
                )
            } else {
                Icon(Icons.Filled.Description, null, tint = Brand.Teal, modifier = Modifier.size(34.dp))
            }
        }
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
            val count = prescription.medicines.size
            Text(
                lang.t("$count medicines", "$count ಔಷಧಿಗಳು", "$count दवाइयाँ"),
                style = MaterialTheme.typography.headlineMedium,
                fontWeight = FontWeight.Bold,
            )
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                Icon(Icons.Filled.Verified, null, tint = Brand.Green, modifier = Modifier.size(18.dp))
                Text(
                    lang.t("Read by Gemini", "ಜೆಮಿನಿ ಓದಿದೆ", "जेमिनी ने पढ़ा") + " · $dateLabel",
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
        }
    }

    if (prescription.unclearItems.isNotEmpty()) {
        UnclearBox(items = prescription.unclearItems, voiceLanguage = explanationLanguage)
    }

    if (prescription.medicines.isEmpty()) {
        AppCard {
            EmptyState(
                icon = Icons.Filled.Medication,
                title = lang.t("No medicines found", "ಔಷಧಿ ಸಿಗಲಿಲ್ಲ", "कोई दवा नहीं मिली"),
                message = lang.t(
                    "Take the photo again, closer and in good light.",
                    "ಹತ್ತಿರದಿಂದ, ಬೆಳಕಿನಲ್ಲಿ ಮತ್ತೆ ಫೋಟೋ ತೆಗೆಯಿರಿ.",
                    "पास से और रोशनी में फिर से फोटो लें।",
                ),
            )
        }
    } else {
        ListenAllButton(prescription = prescription, voiceLanguage = explanationLanguage)

        prescription.medicines.forEachIndexed { index, med ->
            MedicineCard(medicine = med, index = index, voiceLanguage = explanationLanguage)
        }

        ReminderCard(medicines = prescription.medicines, prescriptionId = prescriptionId)

        TeachBackCard(medicines = prescription.medicines)
    }

    if (prescription.warning.isNotBlank()) {
        Row(
            Modifier.padding(horizontal = 4.dp),
            verticalAlignment = Alignment.Top,
            horizontalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            Icon(
                Icons.Filled.HealthAndSafety,
                contentDescription = null,
                tint = MaterialTheme.colorScheme.onSurfaceVariant,
                modifier = Modifier.size(18.dp),
            )
            Text(
                prescription.warning,
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
        }
    }

    BigButton(
        title = lang.t("Feeling unwell?", "ಆರೋಗ್ಯ ತೊಂದರೆ ಇದೆಯೇ?", "तबीयत ठीक नहीं है?"),
        hint = "Feeling unwell? Check danger signs",
        icon = Icons.Filled.MedicalServices,
        color = Brand.Danger,
        kind = Kind.Outlined,
        onClick = onOpenSymptoms,
    )
}

@Composable
private fun ListenAllButton(prescription: Prescription, voiceLanguage: Language) {
    val c = LocalAppContainer.current
    val lang = c.prefs.language
    val text = remember(prescription) {
        prescription.medicines.joinToString(" ") { "${it.name}. ${it.explanationLocal}" }
    }
    val playing = c.speaker.playingId == "all"
    val loading = c.speaker.loadingId == "all"

    Surface(
        onClick = { c.speaker.toggle(text, "all", voiceLanguage) },
        shape = RoundedCornerShape(22.dp),
        shadowElevation = 6.dp,
        modifier = Modifier
            .fillMaxWidth()
            .heightIn(min = 82.dp)
            .semantics { contentDescription = if (playing) "Stop" else "Listen to all medicines" },
    ) {
        Row(
            Modifier
                .fillMaxWidth()
                .background(Brush.horizontalGradient(listOf(Brand.Green, Brand.Teal)))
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
                when {
                    loading -> CircularProgressIndicator(Modifier.size(24.dp), color = Color.White, strokeWidth = 3.dp)
                    playing -> Icon(Icons.AutoMirrored.Filled.VolumeUp, null, tint = Color.White)
                    else -> Icon(Icons.Filled.PlayArrow, null, tint = Color.White, modifier = Modifier.size(28.dp))
                }
            }
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                Text(
                    if (playing) lang.t("Stop", "ನಿಲ್ಲಿಸಿ", "रोकें")
                    else lang.t("Listen to all", "ಎಲ್ಲವನ್ನೂ ಕೇಳಿ", "सब सुनें"),
                    style = MaterialTheme.typography.titleLarge,
                    fontWeight = FontWeight.Bold,
                    color = Color.White,
                )
                Text(
                    lang.t("Every medicine, read aloud", "ಎಲ್ಲ ಔಷಧಿಗಳನ್ನು ಜೋರಾಗಿ ಓದುತ್ತದೆ", "हर दवा, बोलकर"),
                    style = MaterialTheme.typography.bodySmall,
                    color = Color.White.copy(alpha = 0.88f),
                )
            }
            Icon(Icons.Filled.GraphicEq, null, tint = Color.White.copy(alpha = 0.75f))
        }
    }
}

/** Orange box for anything Gemini could not read or that looks wrong. A feature, not an error. */
@Composable
private fun UnclearBox(items: List<String>, voiceLanguage: Language) {
    val lang = LocalAppContainer.current.prefs.language
    val heading = lang.t(
        "Please check these with your doctor or pharmacist",
        "ಇವುಗಳನ್ನು ವೈದ್ಯರು ಅಥವಾ ಔಷಧಿ ಅಂಗಡಿಯವರ ಬಳಿ ಖಚಿತಪಡಿಸಿಕೊಳ್ಳಿ",
        "इन्हें डॉक्टर या दवा दुकान वाले से पक्का करें",
    )
    Surface(
        shape = RoundedCornerShape(22.dp),
        color = Brand.Orange.copy(alpha = 0.12f),
        border = BorderStroke(1.5.dp, Brand.Orange.copy(alpha = 0.5f)),
        modifier = Modifier.fillMaxWidth(),
    ) {
        Column(Modifier.padding(18.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
            Row(
                Modifier.fillMaxWidth(),
                verticalAlignment = Alignment.Top,
                horizontalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                Icon(Icons.Filled.Warning, null, tint = Brand.Orange, modifier = Modifier.size(26.dp))
                Text(
                    heading,
                    Modifier.weight(1f),
                    style = MaterialTheme.typography.titleMedium,
                    fontWeight = FontWeight.Bold,
                )
                SpeakButton(
                    text = items.joinToString(". "),
                    id = "unclear",
                    language = voiceLanguage,
                    tint = Brand.Orange,
                    size = 44.dp,
                )
            }
            items.forEach { item ->
                Row(
                    verticalAlignment = Alignment.Top,
                    horizontalArrangement = Arrangement.spacedBy(10.dp),
                ) {
                    Icon(Icons.AutoMirrored.Filled.Help, null, tint = Brand.Orange, modifier = Modifier.size(20.dp))
                    Text(item, style = MaterialTheme.typography.bodyMedium)
                }
            }
        }
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
fun MedicineCard(medicine: Medicine, index: Int, voiceLanguage: Language) {
    val lang = LocalAppContainer.current.prefs.language
    val tint = Brand.medicineColor(index)
    val foodInfo = medicine.food(lang)

    AppCard(borderColor = tint.copy(alpha = 0.25f)) {
        Row(
            Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.Top,
            horizontalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            Box(Modifier.size(58.dp)) {
                Box(
                    Modifier
                        .size(54.dp)
                        .clip(RoundedCornerShape(16.dp))
                        .background(tint),
                    contentAlignment = Alignment.Center,
                ) {
                    Icon(medicine.formIcon, null, tint = Color.White, modifier = Modifier.size(26.dp))
                }
                Surface(
                    shape = CircleShape,
                    color = MaterialTheme.colorScheme.surface,
                    shadowElevation = 2.dp,
                    modifier = Modifier
                        .size(22.dp)
                        .align(Alignment.BottomEnd),
                ) {
                    Box(contentAlignment = Alignment.Center) {
                        Text(
                            "${index + 1}",
                            style = MaterialTheme.typography.labelSmall,
                            fontWeight = FontWeight.Bold,
                            color = tint,
                        )
                    }
                }
            }
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(5.dp)) {
                Text(
                    medicine.name,
                    style = MaterialTheme.typography.titleLarge,
                    fontWeight = FontWeight.Bold,
                )
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    Badge(medicine.formName(lang), tint)
                    if (medicine.purpose.isNotBlank()) {
                        Text(
                            medicine.purpose,
                            style = MaterialTheme.typography.bodyMedium,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                            maxLines = 2,
                            overflow = TextOverflow.Ellipsis,
                        )
                    }
                }
            }
        }

        Surface(
            shape = RoundedCornerShape(18.dp),
            color = tint.copy(alpha = 0.08f),
            modifier = Modifier.fillMaxWidth(),
        ) {
            Row(
                Modifier.padding(14.dp),
                verticalAlignment = Alignment.Top,
                horizontalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                Text(
                    medicine.explanationLocal,
                    Modifier.weight(1f),
                    style = MaterialTheme.typography.bodyLarge,
                )
                SpeakButton(
                    text = medicine.explanationLocal,
                    id = "med-$index",
                    language = voiceLanguage,
                    tint = tint,
                )
            }
        }

        DoseStrip(medicine = medicine)

        FlowRow(
            horizontalArrangement = Arrangement.spacedBy(8.dp),
            verticalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            if (medicine.dose.isNotBlank()) Pill(medicine.dose, tint, leading = "💊")
            Pill(foodInfo.first, Brand.Orange, leading = foodInfo.second)
            medicine.durationDays?.let { days ->
                Pill(lang.t("$days days", "$days ದಿನ", "$days दिन"), Brand.Blue, leading = "📅")
            }
            medicine.otherTimes.forEach { t ->
                Pill(t, MaterialTheme.colorScheme.onSurfaceVariant, leading = "⏰")
            }
        }
    }
}

/** Four picture tiles (morning, afternoon, evening, night); lit ones are when to take the medicine. */
@Composable
fun DoseStrip(medicine: Medicine) {
    val c = LocalAppContainer.current
    val lang = c.prefs.language
    val slots = DoseSlot.entries

    if (c.prefs.largeText) {
        Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
            slots.chunked(2).forEach { pair ->
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    pair.forEach { slot -> DoseTile(medicine, slot, lang, Modifier.weight(1f)) }
                }
            }
        }
    } else {
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            slots.forEach { slot -> DoseTile(medicine, slot, lang, Modifier.weight(1f)) }
        }
    }
}

@Composable
private fun DoseTile(medicine: Medicine, slot: DoseSlot, lang: Language, modifier: Modifier) {
    val time = medicine.timeIn(slot)
    val active = time != null
    val slotColor = when (slot) {
        DoseSlot.Morning -> Brand.Saffron
        DoseSlot.Afternoon -> Brand.Orange
        DoseSlot.Evening -> Brand.Purple
        DoseSlot.Night -> Brand.Indigo
    }
    Surface(
        shape = RoundedCornerShape(14.dp),
        color = if (active) slotColor.copy(alpha = 0.16f) else MaterialTheme.colorScheme.surfaceVariant,
        border = if (active) BorderStroke(1.5.dp, slotColor) else null,
        modifier = modifier
            .alpha(if (active) 1f else 0.45f)
            .semantics(mergeDescendants = true) {
                contentDescription = if (active) "${slot.label(Language.English)}, take at $time"
                else "${slot.label(Language.English)}, not needed"
            },
    ) {
        Box(Modifier.padding(vertical = 10.dp, horizontal = 4.dp)) {
            if (active) {
                Icon(
                    Icons.Filled.CheckCircle,
                    contentDescription = null,
                    tint = Brand.Green,
                    modifier = Modifier
                        .size(16.dp)
                        .align(Alignment.TopEnd),
                )
            }
            Column(
                Modifier.fillMaxWidth(),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(3.dp),
            ) {
                Text(slot.emoji, style = MaterialTheme.typography.titleLarge)
                Text(
                    slot.label(lang),
                    style = MaterialTheme.typography.labelMedium,
                    fontWeight = FontWeight.Bold,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                )
                Text(
                    time ?: "—",
                    style = MaterialTheme.typography.labelSmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
        }
    }
}
