package com.arogyasaathi.app.features.settings

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.VolumeUp
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.Cloud
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.DocumentScanner
import androidx.compose.material.icons.filled.FormatSize
import androidx.compose.material.icons.filled.GraphicEq
import androidx.compose.material.icons.filled.MicOff
import androidx.compose.material.icons.filled.NotificationsOff
import androidx.compose.material.icons.filled.PhotoLibrary
import androidx.compose.material.icons.filled.RadioButtonUnchecked
import androidx.compose.material.icons.filled.Shield
import androidx.compose.material.icons.filled.VerifiedUser
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import com.arogyasaathi.app.LocalAppContainer
import com.arogyasaathi.app.core.model.Language
import com.arogyasaathi.app.core.reminders.Reminders
import com.arogyasaathi.app.ui.components.AppCard
import com.arogyasaathi.app.ui.components.SectionHeader
import com.arogyasaathi.app.ui.theme.Brand

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SettingsScreen() {
    val c = LocalAppContainer.current
    val ctx = LocalContext.current
    val lang = c.prefs.language
    var reminderCount by remember { mutableIntStateOf(0) }
    var confirmDelete by remember { mutableStateOf(false) }

    LaunchedEffect(Unit) {
        reminderCount = Reminders.count(ctx)
    }

    Scaffold(
        containerColor = MaterialTheme.colorScheme.background,
        topBar = {
            TopAppBar(
                title = { Text(lang.t("Settings", "ಸೆಟ್ಟಿಂಗ್ಸ್", "सेटिंग्स"), fontWeight = FontWeight.Bold) },
                colors = TopAppBarDefaults.topAppBarColors(containerColor = MaterialTheme.colorScheme.background),
            )
        },
    ) { pad ->
        Column(
            Modifier
                .fillMaxSize()
                .padding(pad)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp, vertical = 12.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            SectionHeader(lang.t("Language", "ಭಾಷೆ", "भाषा"))
            AppCard {
                Language.entries.forEachIndexed { idx, l ->
                    val selected = l == lang
                    Row(
                        Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(14.dp))
                            .clickable { c.prefs.language = l }
                            .padding(vertical = 8.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(12.dp),
                    ) {
                        Box(
                            Modifier
                                .size(38.dp)
                                .clip(CircleShape)
                                .background(Brand.Teal.copy(alpha = 0.14f)),
                            contentAlignment = Alignment.Center,
                        ) {
                            Text(l.glyph, fontWeight = FontWeight.Bold, color = Brand.Teal)
                        }
                        Column(Modifier.weight(1f)) {
                            Text(l.nativeName, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.SemiBold)
                            Text(l.apiName, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                        }
                        Icon(
                            if (selected) Icons.Filled.CheckCircle else Icons.Filled.RadioButtonUnchecked,
                            contentDescription = null,
                            tint = if (selected) Brand.Teal else MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.5f),
                        )
                    }
                    if (idx < Language.entries.lastIndex) HorizontalDivider()
                }
                OutlinedButton(
                    onClick = {
                        c.speaker.toggle(
                            lang.t(
                                "Hello! This is how I will read your medicines.",
                                "ನಮಸ್ಕಾರ! ನಿಮ್ಮ ಔಷಧಿಗಳನ್ನು ನಾನು ಹೀಗೆ ಓದುತ್ತೇನೆ.",
                                "नमस्ते! मैं आपकी दवाइयाँ ऐसे पढ़ूँगा।",
                            ),
                            "voice-test",
                            lang,
                        )
                    },
                    shape = RoundedCornerShape(14.dp),
                    modifier = Modifier
                        .fillMaxWidth()
                        .heightIn(min = 48.dp),
                ) {
                    Icon(Icons.AutoMirrored.Filled.VolumeUp, null, tint = Brand.Teal)
                    Spacer(Modifier.width(8.dp))
                    Text(lang.t("Hear the voice", "ಧ್ವನಿಯನ್ನು ಕೇಳಿ", "आवाज़ सुनें"), color = Brand.Teal, fontWeight = FontWeight.SemiBold)
                }
            }

            SectionHeader(lang.t("My ASHA worker", "ನನ್ನ ಆಶಾ ಕಾರ್ಯಕರ್ತೆ", "मेरी आशा दीदी"))
            AppCard {
                OutlinedTextField(
                    value = c.prefs.ashaName,
                    onValueChange = { c.prefs.ashaName = it },
                    label = { Text(lang.t("Her name", "ಅವರ ಹೆಸರು", "उनका नाम")) },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth(),
                )
                OutlinedTextField(
                    value = c.prefs.ashaPhone,
                    onValueChange = { c.prefs.ashaPhone = it },
                    label = { Text(lang.t("Phone number", "ಫೋನ್ ಸಂಖ್ಯೆ", "फ़ोन नंबर")) },
                    singleLine = true,
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Phone),
                    modifier = Modifier.fillMaxWidth(),
                )
                Text(
                    lang.t(
                        "Adds a Call button on Home and in the health check.",
                        "ಮುಖಪುಟ ಮತ್ತು ಆರೋಗ್ಯ ಪರೀಕ್ಷೆಯಲ್ಲಿ ಕರೆ ಬಟನ್ ಬರುತ್ತದೆ.",
                        "होम और तबीयत जाँच में कॉल बटन आएगा।",
                    ),
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }

            SectionHeader(lang.t("Family member", "ಮನೆಯವರು", "परिवार का सदस्य"))
            AppCard {
                OutlinedTextField(
                    value = c.prefs.familyName,
                    onValueChange = { c.prefs.familyName = it },
                    label = { Text(lang.t("Name (e.g. son, daughter)", "ಹೆಸರು (ಮಗ, ಮಗಳು)", "नाम (बेटा, बेटी)")) },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth(),
                )
                OutlinedTextField(
                    value = c.prefs.familyPhone,
                    onValueChange = { c.prefs.familyPhone = it },
                    label = { Text(lang.t("WhatsApp number", "ವಾಟ್ಸಾಪ್ ಸಂಖ್ಯೆ", "व्हाट्सऐप नंबर")) },
                    singleLine = true,
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Phone),
                    modifier = Modifier.fillMaxWidth(),
                )
                Text(
                    lang.t(
                        "Send them today's doses from the Today tab. Saved only on this phone.",
                        "ಇಂದು ವಿಭಾಗದಿಂದ ಇಂದಿನ ಡೋಸ್ ಕಳುಹಿಸಿ. ಈ ಫೋನ್‌ನಲ್ಲಿ ಮಾತ್ರ ಉಳಿಯುತ್ತದೆ.",
                        "आज वाले हिस्से से आज की खुराक भेजें। सिर्फ़ इसी फ़ोन में सेव।",
                    ),
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }

            SectionHeader(lang.t("Display", "ಪ್ರದರ್ಶನ", "डिस्प्ले"))
            AppCard {
                Row(
                    Modifier.fillMaxWidth(),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.SpaceBetween,
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                        Icon(Icons.Filled.FormatSize, null, tint = Brand.Teal)
                        Text(lang.t("Bigger text", "ದೊಡ್ಡ ಅಕ್ಷರ", "बड़े अक्षर"), style = MaterialTheme.typography.titleMedium)
                    }
                    Switch(
                        checked = c.prefs.largeText,
                        onCheckedChange = { c.prefs.largeText = it },
                        colors = SwitchDefaults.colors(checkedTrackColor = Brand.Teal),
                    )
                }
            }

            SectionHeader(lang.t("Reminders", "ಜ್ಞಾಪನೆಗಳು", "रिमाइंडर"))
            AppCard {
                Row(
                    Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Text(
                        lang.t("Active daily reminders", "ಸಕ್ರಿಯ ದೈನಂದಿನ ಜ್ಞಾಪನೆಗಳು", "चालू रोज़ के रिमाइंडर"),
                        style = MaterialTheme.typography.bodyLarge,
                    )
                    Text(
                        "$reminderCount",
                        style = MaterialTheme.typography.titleMedium,
                        fontWeight = FontWeight.Bold,
                        color = Brand.Teal,
                    )
                }
                if (reminderCount > 0) {
                    OutlinedButton(
                        onClick = {
                            Reminders.cancelAll(ctx)
                            reminderCount = 0
                        },
                        shape = RoundedCornerShape(14.dp),
                        modifier = Modifier
                            .fillMaxWidth()
                            .heightIn(min = 48.dp),
                    ) {
                        Icon(Icons.Filled.NotificationsOff, null, tint = Brand.Danger)
                        Spacer(Modifier.width(8.dp))
                        Text(
                            lang.t("Turn off all reminders", "ಎಲ್ಲಾ ಜ್ಞಾಪನೆಗಳನ್ನು ಆಫ್ ಮಾಡಿ", "सारे रिमाइंडर बंद करें"),
                            color = Brand.Danger,
                            fontWeight = FontWeight.SemiBold,
                        )
                    }
                }
            }

            SectionHeader(lang.t("Your privacy", "ನಿಮ್ಮ ಗೌಪ್ಯತೆ", "आपकी निजता"))
            AppCard {
                InfoRow(
                    Icons.Filled.PhotoLibrary,
                    lang.t("Prescription photos are never stored", "ಚೀಟಿಯ ಫೋಟೋಗಳನ್ನು ಉಳಿಸುವುದಿಲ್ಲ", "पर्ची की फोटो कभी सेव नहीं होती"),
                )
                InfoRow(
                    Icons.Filled.MicOff,
                    lang.t("Voice answers are deleted right after checking", "ಧ್ವನಿಯನ್ನು ಪರಿಶೀಲನೆಯ ನಂತರ ಅಳಿಸಲಾಗುತ್ತದೆ", "आवाज़ जाँच के तुरंत बाद मिटा दी जाती है"),
                )
                InfoRow(
                    Icons.Filled.Shield,
                    lang.t("Only danger alerts reach your ASHA worker", "ಅಪಾಯದ ಸಂದೇಶ ಮಾತ್ರ ಆಶಾ ಕಾರ್ಯಕರ್ತೆಗೆ", "सिर्फ़ खतरे की खबर आशा दीदी तक जाती है"),
                )
                OutlinedButton(
                    onClick = { confirmDelete = true },
                    enabled = c.store.history.isNotEmpty(),
                    shape = RoundedCornerShape(14.dp),
                    modifier = Modifier
                        .fillMaxWidth()
                        .heightIn(min = 48.dp),
                ) {
                    Icon(Icons.Filled.Delete, null, tint = Brand.Danger)
                    Spacer(Modifier.width(8.dp))
                    Text(
                        lang.t("Delete my saved medicines", "ಉಳಿಸಿದ ಔಷಧಿಗಳನ್ನು ಅಳಿಸಿ", "सेव की गई दवाइयाँ मिटाएँ"),
                        color = Brand.Danger,
                        fontWeight = FontWeight.SemiBold,
                    )
                }
            }

            SectionHeader(lang.t("About", "ಬಗ್ಗೆ", "जानकारी"))
            AppCard {
                InfoRow(Icons.Filled.DocumentScanner, "Gemini 4 Neon reads prescriptions")
                InfoRow(Icons.Filled.VerifiedUser, "Gemini Decision 1 checks danger signs and teach-back")
                InfoRow(Icons.Filled.GraphicEq, "Gemini TTS speaks Kannada, Hindi and English")
                InfoRow(Icons.Filled.Cloud, "Cloud Run · Firebase · Google Maps")
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                    Text("Version", style = MaterialTheme.typography.bodyMedium)
                    Text("1.0", style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
                }
                Text(
                    lang.t(
                        "ArogyaSaathi gives guidance only, never a diagnosis. Always follow your doctor. In an emergency call 108.",
                        "ಆರೋಗ್ಯಸಾಥಿ ಮಾಹಿತಿ ಮಾತ್ರ ನೀಡುತ್ತದೆ, ರೋಗನಿರ್ಣಯವಲ್ಲ. ವೈದ್ಯರ ಸಲಹೆ ಪಾಲಿಸಿ. ತುರ್ತು ಸಂದರ್ಭದಲ್ಲಿ 108 ಗೆ ಕರೆ ಮಾಡಿ.",
                        "आरोग्यसाथी सिर्फ़ जानकारी देता है, निदान नहीं। डॉक्टर की सलाह मानें। आपात स्थिति में 108 पर कॉल करें।",
                    ),
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
        }
    }

    if (confirmDelete) {
        AlertDialog(
            onDismissRequest = { confirmDelete = false },
            title = { Text(lang.t("Delete saved medicines?", "ಉಳಿಸಿದ ಔಷಧಿಗಳನ್ನು ಅಳಿಸುವುದೇ?", "सेव की गई दवाइयाँ मिटाएँ?")) },
            text = {
                Text(
                    lang.t(
                        "Delete all saved medicines and dose ticks from this phone?",
                        "ಈ ಫೋನ್‌ನಲ್ಲಿ ಉಳಿಸಿದ ಎಲ್ಲಾ ಔಷಧಿಗಳನ್ನು ಅಳಿಸುವುದೇ?",
                        "इस फ़ोन से सेव की गई सारी दवाइयाँ मिटाएँ?",
                    ),
                )
            },
            confirmButton = {
                TextButton(
                    onClick = {
                        c.store.clearAll()
                        Reminders.cancelAll(ctx)
                        reminderCount = 0
                        confirmDelete = false
                    },
                ) {
                    Text(lang.t("Delete", "ಅಳಿಸಿ", "मिटाएँ"), color = Brand.Danger, fontWeight = FontWeight.Bold)
                }
            },
            dismissButton = {
                TextButton(onClick = { confirmDelete = false }) {
                    Text(lang.t("Cancel", "ರದ್ದು", "रद्द करें"))
                }
            },
        )
    }
}

@Composable
private fun InfoRow(icon: ImageVector, text: String) {
    Row(
        Modifier.fillMaxWidth(),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Icon(icon, null, tint = Brand.Teal, modifier = Modifier.size(22.dp))
        Text(text, style = MaterialTheme.typography.bodyMedium)
    }
}
