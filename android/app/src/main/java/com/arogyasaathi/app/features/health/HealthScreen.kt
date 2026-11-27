package com.arogyasaathi.app.features.health

import android.content.Intent
import android.net.Uri
import androidx.compose.foundation.background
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
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Emergency
import androidx.compose.material.icons.filled.Map
import androidx.compose.material.icons.filled.MedicalServices
import androidx.compose.material.icons.filled.Phone
import androidx.compose.material.icons.filled.Warning
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.arogyasaathi.app.LocalAppContainer
import com.arogyasaathi.app.core.model.Language
import com.arogyasaathi.app.features.symptoms.Symptom
import com.arogyasaathi.app.ui.components.BigButton
import com.arogyasaathi.app.ui.components.Kind
import com.arogyasaathi.app.ui.components.SectionHeader
import com.arogyasaathi.app.ui.components.open
import com.arogyasaathi.app.ui.theme.Brand

/** Health tab: emergency first, then symptom check, nearest centres and a danger-signs guide. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun HealthScreen(onOpenSymptoms: () -> Unit, onOpenCentres: () -> Unit) {
    val c = LocalAppContainer.current
    val ctx = LocalContext.current
    val lang = c.prefs.language

    Scaffold(
        containerColor = MaterialTheme.colorScheme.background,
        topBar = {
            TopAppBar(
                title = { Text(lang.t("Health", "ಆರೋಗ್ಯ", "सेहत"), fontWeight = FontWeight.Bold) },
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
            verticalArrangement = Arrangement.spacedBy(18.dp),
        ) {
            EmergencyCard(lang) { ctx.open(Uri.parse("tel:108"), Intent.ACTION_DIAL) }

            BigButton(
                title = lang.t("Feeling unwell?", "ಆರೋಗ್ಯ ತೊಂದರೆ ಇದೆಯೇ?", "तबीयत ठीक नहीं है?"),
                hint = "Check danger signs with Gemini",
                icon = Icons.Filled.MedicalServices,
                color = Brand.Danger,
                kind = Kind.Outlined,
                onClick = onOpenSymptoms,
            )

            BigButton(
                title = lang.t("Nearest health centre", "ಹತ್ತಿರದ ಆರೋಗ್ಯ ಕೇಂದ್ರ", "पास का स्वास्थ्य केंद्र"),
                hint = "Map, directions and call",
                icon = Icons.Filled.Map,
                color = Brand.Blue,
                kind = Kind.Outlined,
                onClick = onOpenCentres,
            )

            Row(
                Modifier.padding(top = 6.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                Icon(Icons.Filled.Warning, null, tint = Brand.Danger, modifier = Modifier.size(22.dp))
                Text(
                    lang.t("Danger signs", "ಅಪಾಯದ ಲಕ್ಷಣಗಳು", "खतरे के संकेत"),
                    style = MaterialTheme.typography.titleLarge,
                    fontWeight = FontWeight.Bold,
                )
            }

            DangerSignsGrid(lang)
        }
    }
}

@Composable
private fun EmergencyCard(lang: Language, onCall108: () -> Unit) {
    Surface(
        shape = RoundedCornerShape(28.dp),
        shadowElevation = 8.dp,
        modifier = Modifier.fillMaxWidth(),
    ) {
        Column(
            Modifier
                .fillMaxWidth()
                .background(Brand.danger)
                .padding(22.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            Row(
                Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Icon(Icons.Filled.Emergency, null, tint = Color.White, modifier = Modifier.size(34.dp))
                Text("108", fontSize = 34.sp, fontWeight = FontWeight.ExtraBold, color = Color.White)
            }
            Text(
                lang.t("Emergency?", "ತುರ್ತು ಪರಿಸ್ಥಿತಿಯೇ?", "आपातकाल?"),
                style = MaterialTheme.typography.headlineSmall,
                fontWeight = FontWeight.Bold,
                color = Color.White,
            )
            Text(
                lang.t(
                    "Chest pain, trouble breathing, heavy bleeding or fainting: call now. It's free.",
                    "ಎದೆ ನೋವು, ಉಸಿರಾಟದ ತೊಂದರೆ, ಹೆಚ್ಚು ರಕ್ತಸ್ರಾವ ಅಥವಾ ಮೂರ್ಛೆ: ಈಗಲೇ ಕರೆ ಮಾಡಿ. ಉಚಿತ.",
                    "सीने में दर्द, सांस की तकलीफ़, ज़्यादा खून या बेहोशी: अभी कॉल करें। मुफ़्त है।",
                ),
                style = MaterialTheme.typography.bodyMedium,
                color = Color.White.copy(alpha = 0.92f),
            )
            Surface(
                onClick = onCall108,
                shape = RoundedCornerShape(50),
                color = Color.White,
                modifier = Modifier
                    .fillMaxWidth()
                    .heightIn(min = 56.dp),
            ) {
                Row(
                    Modifier.padding(horizontal = 16.dp, vertical = 14.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.Center,
                ) {
                    Icon(Icons.Filled.Phone, null, tint = Brand.Danger)
                    Spacer(Modifier.width(10.dp))
                    Text(
                        lang.t("Call 108 now", "ಈಗ 108 ಗೆ ಕರೆ ಮಾಡಿ", "अभी 108 पर कॉल करें"),
                        style = MaterialTheme.typography.titleMedium,
                        fontWeight = FontWeight.Bold,
                        color = Brand.Danger,
                    )
                }
            }
        }
    }
}

@Composable
private fun DangerSignsGrid(lang: Language) {
    val signs = Symptom.all.filter { it.danger }
    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        signs.chunked(2).forEach { pair ->
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                pair.forEach { s ->
                    Surface(
                        shape = RoundedCornerShape(18.dp),
                        color = MaterialTheme.colorScheme.surface,
                        shadowElevation = 1.dp,
                        modifier = Modifier.weight(1f),
                    ) {
                        Row(
                            Modifier.padding(12.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(10.dp),
                        ) {
                            Box(
                                Modifier
                                    .size(40.dp)
                                    .clip(CircleShape)
                                    .background(Brand.Danger.copy(alpha = 0.12f)),
                                contentAlignment = Alignment.Center,
                            ) {
                                Icon(s.icon, null, tint = Brand.Danger, modifier = Modifier.size(20.dp))
                            }
                            Text(
                                s.label(lang),
                                style = MaterialTheme.typography.titleSmall,
                                fontWeight = FontWeight.SemiBold,
                            )
                        }
                    }
                }
                if (pair.size == 1) Spacer(Modifier.weight(1f))
            }
        }
    }
}
