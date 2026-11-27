package com.arogyasaathi.app.features.home

import android.app.Activity
import android.content.Context
import android.content.ContextWrapper
import android.net.Uri
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.IntentSenderRequest
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.filled.AutoAwesome
import androidx.compose.material.icons.filled.CameraAlt
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.Checklist
import androidx.compose.material.icons.filled.Description
import androidx.compose.material.icons.filled.DocumentScanner
import androidx.compose.material.icons.filled.Info
import androidx.compose.material.icons.filled.Map
import androidx.compose.material.icons.filled.MedicalServices
import androidx.compose.material.icons.filled.Medication
import androidx.compose.material.icons.filled.Person
import androidx.compose.material.icons.filled.Phone
import androidx.compose.material.icons.filled.PhotoLibrary
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.core.content.FileProvider
import com.arogyasaathi.app.LocalAppContainer
import com.arogyasaathi.app.Tab
import com.arogyasaathi.app.core.data.SavedPrescription
import com.arogyasaathi.app.core.data.loadScaledBitmap
import com.arogyasaathi.app.core.model.DoseSlot
import com.arogyasaathi.app.core.model.Language
import com.arogyasaathi.app.ui.components.ActionTile
import com.arogyasaathi.app.ui.components.AppCard
import com.arogyasaathi.app.ui.components.LanguageMenu
import com.arogyasaathi.app.ui.components.SectionHeader
import com.arogyasaathi.app.ui.components.SpeakButton
import com.arogyasaathi.app.ui.components.open
import com.arogyasaathi.app.ui.theme.Brand
import com.google.mlkit.vision.documentscanner.GmsDocumentScannerOptions
import com.google.mlkit.vision.documentscanner.GmsDocumentScanning
import com.google.mlkit.vision.documentscanner.GmsDocumentScanningResult
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File
import java.time.Instant
import java.time.LocalDate
import java.time.LocalTime
import java.time.ZoneId
import java.time.format.DateTimeFormatter

/** Home: greeting, the big scan card, the next dose, quick actions and the last prescription. */
@Composable
fun HomeScreen(
    onOpenScan: () -> Unit,
    onOpenSaved: (String) -> Unit,
    onOpenSymptoms: () -> Unit,
    onOpenCentres: () -> Unit,
    onOpenIdentify: () -> Unit,
) {
    val c = LocalAppContainer.current
    val ctx = LocalContext.current
    val scope = rememberCoroutineScope()
    val lang = c.prefs.language
    var tempCameraFile by remember { mutableStateOf<File?>(null) }

    fun openBitmapFromUri(uri: Uri, deleteAfter: File? = null) {
        scope.launch {
            val bmp = withContext(Dispatchers.IO) {
                loadScaledBitmap(ctx, uri).also { deleteAfter?.delete() }
            }
            if (bmp != null) {
                c.pendingScan = bmp
                onOpenScan()
            }
        }
    }

    val takePhotoLauncher = rememberLauncherForActivityResult(ActivityResultContracts.TakePicture()) { ok ->
        val file = tempCameraFile
        tempCameraFile = null
        if (ok && file != null) {
            val uri = FileProvider.getUriForFile(ctx, "${ctx.packageName}.files", file)
            openBitmapFromUri(uri, deleteAfter = file)
        } else {
            file?.delete()
        }
    }

    fun launchFallbackCamera() {
        val dir = File(ctx.cacheDir, "photos").apply { mkdirs() }
        val file = File(dir, "rx-${System.currentTimeMillis()}.jpg")
        tempCameraFile = file
        val uri = FileProvider.getUriForFile(ctx, "${ctx.packageName}.files", file)
        runCatching { takePhotoLauncher.launch(uri) }.onFailure { file.delete() }
    }

    val docScannerLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.StartIntentSenderForResult(),
    ) { res ->
        if (res.resultCode == Activity.RESULT_OK) {
            val pageUri = GmsDocumentScanningResult.fromActivityResultIntent(res.data)
                ?.pages?.firstOrNull()?.imageUri
            if (pageUri != null) openBitmapFromUri(pageUri)
        }
    }

    fun launchCamera() {
        val activity = ctx.findActivity()
        if (activity == null) {
            launchFallbackCamera()
            return
        }
        val options = GmsDocumentScannerOptions.Builder()
            .setGalleryImportAllowed(true)
            .setPageLimit(1)
            .setResultFormats(GmsDocumentScannerOptions.RESULT_FORMAT_JPEG)
            .setScannerMode(GmsDocumentScannerOptions.SCANNER_MODE_FULL)
            .build()
        GmsDocumentScanning.getClient(options)
            .getStartScanIntent(activity)
            .addOnSuccessListener { sender ->
                runCatching {
                    docScannerLauncher.launch(IntentSenderRequest.Builder(sender).build())
                }.onFailure { launchFallbackCamera() }
            }
            .addOnFailureListener { launchFallbackCamera() }
    }

    val photoPickerLauncher = rememberLauncherForActivityResult(ActivityResultContracts.PickVisualMedia()) { uri ->
        if (uri != null) openBitmapFromUri(uri)
    }

    Column(
        Modifier
            .fillMaxSize()
            .background(MaterialTheme.colorScheme.background)
            .statusBarsPadding()
            .verticalScroll(rememberScrollState())
            .padding(horizontal = 20.dp, vertical = 12.dp),
        verticalArrangement = Arrangement.spacedBy(20.dp),
    ) {
        HomeHeader(lang)

        HeroScanCard(
            lang = lang,
            onCamera = ::launchCamera,
            onPhotos = {
                photoPickerLauncher.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly))
            },
        )

        NextDoseCard(lang = lang, onClick = { c.selectedTab = Tab.Today })

        QuickActionsSection(
            lang = lang,
            onSymptoms = onOpenSymptoms,
            onCall108 = { ctx.open(Uri.parse("tel:108"), android.content.Intent.ACTION_DIAL) },
            onIdentify = onOpenIdentify,
            onCentres = onOpenCentres,
            onAsha = {
                val uri = c.prefs.ashaCallUri
                if (uri != null) ctx.open(uri, android.content.Intent.ACTION_DIAL)
                else c.selectedTab = Tab.Settings
            },
            onToday = { c.selectedTab = Tab.Today },
        )

        c.store.current?.let { saved ->
            RecentPrescriptionSection(saved = saved, lang = lang, onClick = { onOpenSaved(saved.id) })
        }

        Row(
            Modifier.padding(bottom = 12.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            Icon(
                Icons.Filled.Info,
                contentDescription = null,
                tint = MaterialTheme.colorScheme.onSurfaceVariant,
                modifier = Modifier.size(18.dp),
            )
            Text(
                lang.t(
                    "Guidance only, never a diagnosis. Always follow your doctor.",
                    "ಇದು ಮಾಹಿತಿ ಮಾತ್ರ, ರೋಗನಿರ್ಣಯವಲ್ಲ. ವೈದ್ಯರ ಸಲಹೆ ಪಾಲಿಸಿ.",
                    "यह केवल जानकारी है, निदान नहीं। डॉक्टर की सलाह मानें।",
                ),
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
        }
    }
}

@Composable
private fun HomeHeader(lang: Language) {
    val dateLabel = remember(lang) {
        LocalDate.now().format(DateTimeFormatter.ofPattern("EEEE, d MMMM", lang.locale))
    }
    val greeting = greetingFor(lang)
    val guideText = greeting + ". " + lang.t(
        "To understand your medicines, press the camera button and take a photo of your prescription. Your doses for today are in Today. If you feel unwell, press Feeling unwell.",
        "ನಿಮ್ಮ ಔಷಧಿಗಳನ್ನು ತಿಳಿಯಲು ಕ್ಯಾಮೆರಾ ಬಟನ್ ಒತ್ತಿ ಚೀಟಿಯ ಫೋಟೋ ತೆಗೆಯಿರಿ. ಇಂದಿನ ಡೋಸ್‌ಗಳು ಇಂದು ವಿಭಾಗದಲ್ಲಿವೆ. ಆರೋಗ್ಯ ಸರಿಯಿಲ್ಲದಿದ್ದರೆ ಆರೋಗ್ಯ ತೊಂದರೆ ಬಟನ್ ಒತ್ತಿ.",
        "अपनी दवाइयाँ समझने के लिए कैमरा बटन दबाकर पर्ची की फोटो लें। आज की खुराक आज वाले हिस्से में है। तबीयत ठीक न हो तो तबीयत ठीक नहीं बटन दबाएँ।",
    )

    Row(
        Modifier.fillMaxWidth(),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.SpaceBetween,
    ) {
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(
                dateLabel,
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
            Text(
                greeting,
                style = MaterialTheme.typography.headlineLarge,
                fontWeight = FontWeight.Bold,
            )
        }
        Column(
            horizontalAlignment = Alignment.End,
            verticalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            LanguageMenu()
            Box(Modifier.semantics { contentDescription = "Explain this screen" }) {
                SpeakButton(text = guideText, id = "home-guide", size = 44.dp)
            }
        }
    }
}

@Composable
private fun HeroScanCard(lang: Language, onCamera: () -> Unit, onPhotos: () -> Unit) {
    Surface(
        shape = RoundedCornerShape(30.dp),
        shadowElevation = 8.dp,
        modifier = Modifier.fillMaxWidth(),
    ) {
        Box(
            Modifier
                .fillMaxWidth()
                .background(Brand.hero),
        ) {
            Box(
                Modifier
                    .size(220.dp)
                    .align(Alignment.TopEnd)
                    .offset(x = 90.dp, y = (-80).dp)
                    .clip(CircleShape)
                    .background(Color.White.copy(alpha = 0.08f)),
            )
            Box(
                Modifier
                    .size(140.dp)
                    .align(Alignment.BottomEnd)
                    .offset(x = 60.dp, y = 50.dp)
                    .clip(CircleShape)
                    .background(Brand.Saffron.copy(alpha = 0.18f)),
            )

            Column(
                Modifier.padding(22.dp),
                verticalArrangement = Arrangement.spacedBy(16.dp),
            ) {
                Row(
                    Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.Top,
                ) {
                    Box(
                        Modifier
                            .size(62.dp)
                            .clip(RoundedCornerShape(20.dp))
                            .background(Color.White.copy(alpha = 0.18f)),
                        contentAlignment = Alignment.Center,
                    ) {
                        Icon(
                            Icons.Filled.DocumentScanner,
                            contentDescription = null,
                            tint = Color.White,
                            modifier = Modifier.size(32.dp),
                        )
                    }
                    Surface(
                        shape = RoundedCornerShape(50),
                        color = Color.White.copy(alpha = 0.18f),
                    ) {
                        Row(
                            Modifier.padding(horizontal = 10.dp, vertical = 6.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(4.dp),
                        ) {
                            Icon(
                                Icons.Filled.AutoAwesome,
                                contentDescription = null,
                                tint = Color.White,
                                modifier = Modifier.size(14.dp),
                            )
                            Text(
                                "Gemini 4",
                                style = MaterialTheme.typography.labelMedium,
                                fontWeight = FontWeight.Bold,
                                color = Color.White,
                            )
                        }
                    }
                }

                Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    Text(
                        lang.t(
                            "Scan your prescription",
                            "ನಿಮ್ಮ ಔಷಧಿ ಚೀಟಿಯನ್ನು ಸ್ಕ್ಯಾನ್ ಮಾಡಿ",
                            "अपनी पर्ची स्कैन करें",
                        ),
                        style = MaterialTheme.typography.headlineSmall,
                        fontWeight = FontWeight.Bold,
                        color = Color.White,
                    )
                    Text(
                        lang.t(
                            "Gemini reads it, even handwriting, and explains every medicine aloud.",
                            "ಕೈಬರಹವನ್ನೂ ಜೆಮಿನಿ ಓದಿ, ಪ್ರತಿ ಔಷಧಿಯನ್ನು ಜೋರಾಗಿ ವಿವರಿಸುತ್ತದೆ.",
                            "जेमिनी लिखावट भी पढ़ता है और हर दवा बोलकर समझाता है।",
                        ),
                        style = MaterialTheme.typography.bodyMedium,
                        color = Color.White.copy(alpha = 0.9f),
                    )
                }

                Row(
                    Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(12.dp),
                ) {
                    Surface(
                        onClick = onCamera,
                        shape = RoundedCornerShape(50),
                        color = Color.White,
                        modifier = Modifier
                            .weight(1f)
                            .heightIn(min = 56.dp),
                    ) {
                        Row(
                            Modifier.padding(horizontal = 14.dp, vertical = 12.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.Center,
                        ) {
                            Icon(Icons.Filled.CameraAlt, null, tint = Brand.Deep, modifier = Modifier.size(20.dp))
                            Spacer(Modifier.width(8.dp))
                            Text(
                                lang.t("Camera", "ಕ್ಯಾಮೆರಾ", "कैमरा"),
                                style = MaterialTheme.typography.titleSmall,
                                fontWeight = FontWeight.Bold,
                                color = Brand.Deep,
                                maxLines = 1,
                            )
                        }
                    }

                    Surface(
                        onClick = onPhotos,
                        shape = RoundedCornerShape(50),
                        color = Color.White.copy(alpha = 0.2f),
                        border = BorderStroke(1.dp, Color.White.copy(alpha = 0.5f)),
                        modifier = Modifier
                            .weight(1f)
                            .heightIn(min = 56.dp),
                    ) {
                        Row(
                            Modifier.padding(horizontal = 14.dp, vertical = 12.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.Center,
                        ) {
                            Icon(Icons.Filled.PhotoLibrary, null, tint = Color.White, modifier = Modifier.size(20.dp))
                            Spacer(Modifier.width(8.dp))
                            Text(
                                lang.t("Photos", "ಗ್ಯಾಲರಿ", "गैलरी"),
                                style = MaterialTheme.typography.titleSmall,
                                fontWeight = FontWeight.Bold,
                                color = Color.White,
                                maxLines = 1,
                            )
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun NextDoseCard(lang: Language, onClick: () -> Unit) {
    val store = LocalAppContainer.current.store
    val next = store.nextDoses()
    val allDoses = store.doses()
    val allDone = allDoses.isNotEmpty() && allDoses.all { store.isTaken(it) }

    if (next != null) {
        val (time, doses) = next
        val slot = DoseSlot.of(time)
        Surface(
            onClick = onClick,
            shape = RoundedCornerShape(24.dp),
            color = MaterialTheme.colorScheme.surface,
            shadowElevation = 2.dp,
            modifier = Modifier.fillMaxWidth(),
        ) {
            Row(
                Modifier.padding(18.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(16.dp),
            ) {
                Box(
                    Modifier
                        .size(60.dp)
                        .clip(RoundedCornerShape(18.dp))
                        .background(Brand.Saffron.copy(alpha = 0.16f)),
                    contentAlignment = Alignment.Center,
                ) {
                    Text(slot?.emoji ?: "⏰", style = MaterialTheme.typography.headlineMedium)
                }
                Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    Text(
                        lang.t("Next dose", "ಮುಂದಿನ ಡೋಸ್", "अगली खुराक"),
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                    )
                    Text(
                        "${slot?.label(lang) ?: ""} · $time",
                        style = MaterialTheme.typography.titleLarge,
                        fontWeight = FontWeight.Bold,
                    )
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(6.dp),
                    ) {
                        doses.take(4).forEach { d ->
                            Box(
                                Modifier
                                    .size(10.dp)
                                    .clip(CircleShape)
                                    .background(Brand.medicineColor(d.medicineIndex)),
                            )
                        }
                        Text(
                            doses.joinToString(", ") { it.medicine.name },
                            style = MaterialTheme.typography.bodyMedium,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                        )
                    }
                }
                Icon(
                    Icons.AutoMirrored.Filled.KeyboardArrowRight,
                    contentDescription = null,
                    tint = MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.5f),
                )
            }
        }
    } else if (allDone) {
        AppCard {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(14.dp),
            ) {
                Icon(
                    Icons.Filled.CheckCircle,
                    contentDescription = null,
                    tint = Brand.Green,
                    modifier = Modifier.size(38.dp),
                )
                Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                    Text(
                        lang.t("All doses done today", "ಇಂದಿನ ಎಲ್ಲಾ ಡೋಸ್ ಮುಗಿದಿದೆ", "आज की सारी खुराक हो गई"),
                        style = MaterialTheme.typography.titleMedium,
                        fontWeight = FontWeight.Bold,
                    )
                    Text(
                        lang.t("Well done. See you tomorrow.", "ಬಹಳ ಚೆನ್ನಾಗಿದೆ. ನಾಳೆ ಸಿಗೋಣ.", "शाबाश। कल मिलते हैं।"),
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                    )
                }
            }
        }
    }
}

@Composable
private fun QuickActionsSection(
    lang: Language,
    onSymptoms: () -> Unit,
    onCall108: () -> Unit,
    onIdentify: () -> Unit,
    onCentres: () -> Unit,
    onAsha: () -> Unit,
    onToday: () -> Unit,
) {
    val ashaName = LocalAppContainer.current.prefs.ashaName
    val ashaTitle = if (ashaName.isBlank()) {
        lang.t("My ASHA worker", "ನನ್ನ ಆಶಾ ಕಾರ್ಯಕರ್ತೆ", "मेरी आशा दीदी")
    } else {
        lang.t("Call $ashaName", "$ashaName ಗೆ ಕರೆ", "$ashaName को कॉल")
    }

    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
        SectionHeader(lang.t("Quick help", "ತ್ವರಿತ ಸಹಾಯ", "तुरंत मदद"))
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            ActionTile(
                title = lang.t("Feeling unwell?", "ಆರೋಗ್ಯ ತೊಂದರೆ?", "तबीयत ठीक नहीं?"),
                icon = Icons.Filled.MedicalServices,
                tint = Brand.Danger,
                modifier = Modifier.weight(1f),
                onClick = onSymptoms,
            )
            ActionTile(
                title = lang.t("Call 108", "108 ಕರೆ", "108 कॉल"),
                icon = Icons.Filled.Phone,
                tint = Brand.Danger,
                filled = true,
                modifier = Modifier.weight(1f),
                onClick = onCall108,
            )
        }
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            ActionTile(
                title = lang.t("Which medicine is this?", "ಇದು ಯಾವ ಔಷಧಿ?", "यह कौन सी दवा है?"),
                icon = Icons.Filled.Medication,
                tint = Brand.Teal,
                modifier = Modifier.weight(1f),
                onClick = onIdentify,
            )
            ActionTile(
                title = lang.t("Health centre", "ಆರೋಗ್ಯ ಕೇಂದ್ರ", "स्वास्थ्य केंद्र"),
                icon = Icons.Filled.Map,
                tint = Brand.Blue,
                modifier = Modifier.weight(1f),
                onClick = onCentres,
            )
        }
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            ActionTile(
                title = ashaTitle,
                icon = Icons.Filled.Person,
                tint = Brand.Green,
                modifier = Modifier.weight(1f),
                onClick = onAsha,
            )
            ActionTile(
                title = lang.t("Today's medicines", "ಇಂದಿನ ಔಷಧಿ", "आज की दवाइयाँ"),
                icon = Icons.Filled.Checklist,
                tint = Brand.Purple,
                modifier = Modifier.weight(1f),
                onClick = onToday,
            )
        }
    }
}

@Composable
private fun RecentPrescriptionSection(saved: SavedPrescription, lang: Language, onClick: () -> Unit) {
    val count = saved.prescription.medicines.size
    val dateLabel = remember(saved.dateMillis, lang) {
        Instant.ofEpochMilli(saved.dateMillis)
            .atZone(ZoneId.systemDefault())
            .format(DateTimeFormatter.ofPattern("d MMM, h:mm a", lang.locale))
    }

    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
        SectionHeader(lang.t("Your prescription", "ನಿಮ್ಮ ಚೀಟಿ", "आपकी पर्ची"))
        Surface(
            onClick = onClick,
            shape = RoundedCornerShape(24.dp),
            color = MaterialTheme.colorScheme.surface,
            shadowElevation = 2.dp,
            modifier = Modifier.fillMaxWidth(),
        ) {
            Row(
                Modifier.padding(18.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(14.dp),
            ) {
                Box(
                    Modifier
                        .size(56.dp)
                        .clip(RoundedCornerShape(16.dp))
                        .background(Brand.Teal.copy(alpha = 0.12f)),
                    contentAlignment = Alignment.Center,
                ) {
                    Icon(Icons.Filled.Description, null, tint = Brand.Teal, modifier = Modifier.size(28.dp))
                }
                Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    Text(
                        lang.t("$count medicines", "$count ಔಷಧಿಗಳು", "$count दवाइयाँ"),
                        style = MaterialTheme.typography.titleMedium,
                        fontWeight = FontWeight.Bold,
                    )
                    Text(
                        dateLabel,
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                    )
                    Row(horizontalArrangement = Arrangement.spacedBy(5.dp)) {
                        saved.prescription.medicines.take(6).forEachIndexed { i, _ ->
                            Box(
                                Modifier
                                    .size(9.dp)
                                    .clip(CircleShape)
                                    .background(Brand.medicineColor(i)),
                            )
                        }
                    }
                }
                Icon(
                    Icons.AutoMirrored.Filled.KeyboardArrowRight,
                    contentDescription = null,
                    tint = MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.5f),
                )
            }
        }
    }
}

private fun greetingFor(lang: Language): String = when (LocalTime.now().hour) {
    in 4..11 -> lang.t("Good morning", "ಶುಭೋದಯ", "सुप्रभात")
    in 12..16 -> lang.t("Good afternoon", "ನಮಸ್ಕಾರ", "नमस्ते")
    else -> lang.t("Good evening", "ಶುಭ ಸಂಜೆ", "शुभ संध्या")
}

private tailrec fun Context.findActivity(): Activity? = when (this) {
    is Activity -> this
    is ContextWrapper -> baseContext.findActivity()
    else -> null
}
