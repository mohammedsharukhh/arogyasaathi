package com.arogyasaathi.app.features.identify

import android.graphics.Bitmap
import android.net.Uri
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.AutoAwesome
import androidx.compose.material.icons.filled.CameraAlt
import androidx.compose.material.icons.filled.DocumentScanner
import androidx.compose.material.icons.filled.ErrorOutline
import androidx.compose.material.icons.automirrored.filled.Help
import androidx.compose.material.icons.filled.Medication
import androidx.compose.material.icons.filled.PhotoLibrary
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
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.core.content.FileProvider
import com.arogyasaathi.app.LocalAppContainer
import com.arogyasaathi.app.core.data.loadScaledBitmap
import com.arogyasaathi.app.core.data.toJpeg
import com.arogyasaathi.app.core.model.Language
import com.arogyasaathi.app.core.model.Medicine
import com.arogyasaathi.app.core.model.MedicineMatch
import com.arogyasaathi.app.core.model.food
import com.arogyasaathi.app.core.model.spokenSchedule
import com.arogyasaathi.app.features.scan.DoseStrip
import com.arogyasaathi.app.ui.components.AppCard
import com.arogyasaathi.app.ui.components.BigButton
import com.arogyasaathi.app.ui.components.EmptyState
import com.arogyasaathi.app.ui.components.Kind
import com.arogyasaathi.app.ui.components.Pill
import com.arogyasaathi.app.ui.components.ScreenScaffold
import com.arogyasaathi.app.ui.components.SpeakButton
import com.arogyasaathi.app.ui.components.formIcon
import com.arogyasaathi.app.ui.theme.Brand
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File
import java.util.Locale

private sealed interface IdentifyPhase {
    data object Idle : IdentifyPhase
    data class Checking(val photo: Bitmap) : IdentifyPhase
    data class Matched(val index: Int, val match: MedicineMatch) : IdentifyPhase
    data class Unknown(val match: MedicineMatch) : IdentifyPhase
    data object Failed : IdentifyPhase
}

/** Show a medicine strip/bottle to the camera; hear which of your medicines it is and when to take it. */
@Composable
fun IdentifyMedicineScreen(onClose: () -> Unit) {
    val c = LocalAppContainer.current
    val ctx = LocalContext.current
    val lang = c.prefs.language
    val scope = rememberCoroutineScope()
    val medicines = c.store.current?.prescription?.medicines.orEmpty()

    var phase by remember { mutableStateOf<IdentifyPhase>(IdentifyPhase.Idle) }
    var tempFile by remember { mutableStateOf<File?>(null) }

    DisposableEffect(Unit) {
        onDispose { c.speaker.stop() }
    }

    fun identifyUri(uri: Uri, deleteAfter: File? = null) {
        scope.launch {
            c.speaker.stop()
            val bmp = withContext(Dispatchers.IO) {
                loadScaledBitmap(ctx, uri, maxSide = 1280).also { deleteAfter?.delete() }
            }
            if (bmp == null) {
                phase = IdentifyPhase.Failed
                return@launch
            }
            phase = IdentifyPhase.Checking(bmp)
            val jpeg = withContext(Dispatchers.Default) { bmp.toJpeg(70) }
            runCatching { c.api.identifyMedicine(jpeg, medicines) }
                .onSuccess { match ->
                    if (match.index in medicines.indices) {
                        phase = IdentifyPhase.Matched(match.index, match)
                        c.speaker.toggle(spokenMatch(match.index, medicines, lang), "identify", lang)
                    } else {
                        phase = IdentifyPhase.Unknown(match)
                        c.speaker.toggle(notFoundText(lang), "identify", lang)
                    }
                }
                .onFailure { phase = IdentifyPhase.Failed }
        }
    }

    val takePhotoLauncher = rememberLauncherForActivityResult(ActivityResultContracts.TakePicture()) { ok ->
        val file = tempFile
        tempFile = null
        if (ok && file != null) {
            val uri = FileProvider.getUriForFile(ctx, "${ctx.packageName}.files", file)
            identifyUri(uri, deleteAfter = file)
        } else {
            file?.delete()
        }
    }

    val photoPickerLauncher = rememberLauncherForActivityResult(ActivityResultContracts.PickVisualMedia()) { uri ->
        if (uri != null) identifyUri(uri)
    }

    fun launchCamera() {
        val dir = File(ctx.cacheDir, "photos").apply { mkdirs() }
        val file = File(dir, "med-${System.currentTimeMillis()}.jpg")
        tempFile = file
        val uri = FileProvider.getUriForFile(ctx, "${ctx.packageName}.files", file)
        runCatching { takePhotoLauncher.launch(uri) }.onFailure { file.delete() }
    }

    ScreenScaffold(
        title = lang.t("Which medicine is this?", "ಇದು ಯಾವ ಔಷಧಿ?", "यह कौन सी दवा है?"),
        onBack = { c.speaker.stop(); onClose() },
        closeIcon = true,
    ) {
        if (medicines.isEmpty()) {
            AppCard {
                EmptyState(
                    icon = Icons.Filled.DocumentScanner,
                    title = lang.t("Scan your prescription first", "ಮೊದಲು ಚೀಟಿಯನ್ನು ಸ್ಕ್ಯಾನ್ ಮಾಡಿ", "पहले पर्ची स्कैन करें"),
                    message = lang.t(
                        "Then I can tell which strip is which medicine.",
                        "ನಂತರ ಯಾವ ಪಟ್ಟಿ ಯಾವ ಔಷಧಿ ಎಂದು ಹೇಳುತ್ತೇನೆ.",
                        "फिर मैं बताऊँगा कौन सी पट्टी कौन सी दवा है।",
                    ),
                )
            }
            return@ScreenScaffold
        }

        when (val current = phase) {
            IdentifyPhase.Idle, IdentifyPhase.Failed -> {
                Icon(Icons.Filled.Medication, null, tint = Brand.Teal, modifier = Modifier.size(52.dp))
                Text(
                    lang.t("Show me the medicine", "ಔಷಧಿಯನ್ನು ತೋರಿಸಿ", "दवा दिखाइए"),
                    style = MaterialTheme.typography.headlineMedium,
                    fontWeight = FontWeight.Bold,
                )
                Text(
                    lang.t(
                        "Take a photo of the strip, bottle or box with its name visible.",
                        "ಪಟ್ಟಿ, ಬಾಟಲಿ ಅಥವಾ ಡಬ್ಬದ ಹೆಸರು ಕಾಣುವಂತೆ ಫೋಟೋ ತೆಗೆಯಿರಿ.",
                        "पट्टी, बोतल या डिब्बे का नाम दिखते हुए फोटो लें।",
                    ),
                    style = MaterialTheme.typography.bodyLarge,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
                if (current == IdentifyPhase.Failed) {
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        Icon(Icons.Filled.ErrorOutline, null, tint = Brand.Orange)
                        Text(
                            lang.t("Couldn't check. Please try again.", "ಪರೀಕ್ಷಿಸಲು ಆಗಲಿಲ್ಲ. ಮತ್ತೆ ಪ್ರಯತ್ನಿಸಿ.", "जाँच नहीं हो पाई। फिर से कोशिश करें।"),
                            color = Brand.Orange,
                            style = MaterialTheme.typography.bodyMedium,
                        )
                    }
                }
                CaptureButtons(
                    lang = lang,
                    onCamera = ::launchCamera,
                    onPhotos = {
                        photoPickerLauncher.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly))
                    },
                )
            }

            is IdentifyPhase.Checking -> {
                Image(
                    bitmap = current.photo.asImageBitmap(),
                    contentDescription = null,
                    contentScale = ContentScale.Fit,
                    modifier = Modifier
                        .fillMaxWidth()
                        .heightIn(max = 280.dp)
                        .clip(RoundedCornerShape(22.dp)),
                )
                AppCard {
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                        CircularProgressIndicator(Modifier.size(26.dp), color = Brand.Teal)
                        Text(
                            lang.t("Matching with your prescription…", "ನಿಮ್ಮ ಚೀಟಿಯೊಂದಿಗೆ ಹೋಲಿಸುತ್ತಿದ್ದೇವೆ…", "आपकी पर्ची से मिला रहे हैं…"),
                            style = MaterialTheme.typography.titleMedium,
                            fontWeight = FontWeight.SemiBold,
                        )
                    }
                }
            }

            is IdentifyPhase.Matched -> {
                val med = medicines[current.index]
                val tint = Brand.medicineColor(current.index)
                val foodInfo = med.food(lang)

                AppCard(borderColor = tint) {
                    Row(
                        Modifier.fillMaxWidth(),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(14.dp),
                    ) {
                        Box(
                            Modifier
                                .size(62.dp)
                                .clip(RoundedCornerShape(18.dp))
                                .background(tint),
                            contentAlignment = Alignment.Center,
                        ) {
                            Icon(med.formIcon, null, tint = Color.White, modifier = Modifier.size(30.dp))
                        }
                        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                            Text(
                                lang.t("This is your", "ಇದು ನಿಮ್ಮ", "यह आपकी"),
                                style = MaterialTheme.typography.bodyMedium,
                                color = MaterialTheme.colorScheme.onSurfaceVariant,
                            )
                            Text(med.name, style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.Bold)
                            Text(
                                Brand.medicineColorName(current.index, lang).replaceFirstChar { it.uppercase(lang.locale) },
                                style = MaterialTheme.typography.titleSmall,
                                fontWeight = FontWeight.Bold,
                                color = tint,
                            )
                        }
                        SpeakButton(text = spokenMatch(current.index, medicines, lang), id = "identify", tint = tint)
                    }
                    DoseStrip(medicine = med)
                    Pill(foodInfo.first, Brand.Orange, leading = foodInfo.second)
                }

                DecisionSource(current.match)
                CaptureButtons(
                    lang = lang,
                    onCamera = ::launchCamera,
                    onPhotos = {
                        photoPickerLauncher.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly))
                    },
                )
            }

            is IdentifyPhase.Unknown -> {
                Surface(
                    shape = RoundedCornerShape(26.dp),
                    color = Brand.Orange,
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Column(Modifier.padding(22.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                        Icon(Icons.AutoMirrored.Filled.Help, null, tint = Color.White, modifier = Modifier.size(44.dp))
                        Text(
                            lang.t("Not sure", "ಖಚಿತವಿಲ್ಲ", "पक्का नहीं"),
                            style = MaterialTheme.typography.headlineSmall,
                            fontWeight = FontWeight.Bold,
                            color = Color.White,
                        )
                        Text(notFoundText(lang), style = MaterialTheme.typography.titleMedium, color = Color.White)
                    }
                }
                DecisionSource(current.match)
                CaptureButtons(
                    lang = lang,
                    onCamera = ::launchCamera,
                    onPhotos = {
                        photoPickerLauncher.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly))
                    },
                )
            }
        }
    }
}

@Composable
private fun CaptureButtons(lang: Language, onCamera: () -> Unit, onPhotos: () -> Unit) {
    BigButton(
        title = lang.t("Take a photo", "ಫೋಟೋ ತೆಗೆಯಿರಿ", "फोटो लें"),
        hint = "Camera",
        icon = Icons.Filled.CameraAlt,
        onClick = onCamera,
    )
    BigButton(
        title = lang.t("Choose a photo", "ಗ್ಯಾಲರಿಯಿಂದ ಆರಿಸಿ", "गैलरी से चुनें"),
        hint = "Photos",
        icon = Icons.Filled.PhotoLibrary,
        kind = Kind.Outlined,
        onClick = onPhotos,
    )
}

@Composable
private fun DecisionSource(match: MedicineMatch) {
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
        Icon(Icons.Filled.AutoAwesome, null, tint = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.size(16.dp))
        Text(
            "Gemini Decision 1 · ${(match.confidence * 100).toInt()}% sure · ${String.format(Locale.US, "%.1f", match.latencyMs / 1000.0)} s",
            style = MaterialTheme.typography.bodySmall,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
        )
    }
}

private fun spokenMatch(index: Int, medicines: List<Medicine>, lang: Language): String {
    val med = medicines[index]
    val colour = Brand.medicineColorName(index, lang)
    return lang.t("This is your $colour medicine. ", "ಇದು ನಿಮ್ಮ $colour ಬಣ್ಣದ ಔಷಧಿ. ", "यह आपकी $colour रंग वाली दवा है। ") +
        med.spokenSchedule(lang)
}

private fun notFoundText(lang: Language): String = lang.t(
    "I can't match this to your prescription. Please ask your pharmacist before taking it.",
    "ಇದು ನಿಮ್ಮ ಚೀಟಿಯಲ್ಲಿರುವ ಔಷಧಿ ಎಂದು ಖಚಿತವಿಲ್ಲ. ತೆಗೆದುಕೊಳ್ಳುವ ಮೊದಲು ಔಷಧಿ ಅಂಗಡಿಯವರನ್ನು ಕೇಳಿ.",
    "यह आपकी पर्ची की दवा से मेल नहीं खाती। लेने से पहले दवा दुकान वाले से पूछें।",
)
