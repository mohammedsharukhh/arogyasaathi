package com.arogyasaathi.app.features.today

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.Canvas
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
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.Send
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.Event
import androidx.compose.material.icons.filled.Medication
import androidx.compose.material.icons.filled.RadioButtonUnchecked
import androidx.compose.material.icons.filled.Share
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.arogyasaathi.app.LocalAppContainer
import com.arogyasaathi.app.Tab
import com.arogyasaathi.app.core.data.Dose
import com.arogyasaathi.app.core.data.whatsAppUri
import com.arogyasaathi.app.core.model.DoseSlot
import com.arogyasaathi.app.core.model.Language
import com.arogyasaathi.app.core.model.food
import com.arogyasaathi.app.ui.components.AppCard
import com.arogyasaathi.app.ui.components.EmptyState
import com.arogyasaathi.app.ui.components.LanguageMenu
import com.arogyasaathi.app.ui.components.formIcon
import com.arogyasaathi.app.ui.components.open
import com.arogyasaathi.app.ui.components.share
import com.arogyasaathi.app.ui.theme.Brand
import java.time.LocalDate
import java.time.format.DateTimeFormatter

/** Today's doses by time of day; tick each one when taken. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun TodayScreen(onOpenIdentify: () -> Unit) {
    val c = LocalAppContainer.current
    val ctx = LocalContext.current
    val lang = c.prefs.language
    val doses = c.store.doses()
    val takenCount = doses.count { c.store.isTaken(it) }
    val totalCount = doses.size
    val grouped = remember(doses) {
        DoseSlot.entries.mapNotNull { slot ->
            val list = doses.filter { it.slot == slot }
            if (list.isEmpty()) null else slot to list
        }
    }

    Scaffold(
        containerColor = MaterialTheme.colorScheme.background,
        topBar = {
            TopAppBar(
                title = { Text(lang.t("Today", "ಇಂದು", "आज"), fontWeight = FontWeight.Bold) },
                navigationIcon = {
                    IconButton(onClick = onOpenIdentify) {
                        Icon(Icons.Filled.Medication, contentDescription = "Which medicine is this?", tint = Brand.Teal)
                    }
                },
                actions = {
                    Box(Modifier.padding(end = 12.dp)) { LanguageMenu() }
                },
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
            if (totalCount == 0) {
                AppCard {
                    EmptyState(
                        icon = Icons.Filled.Event,
                        title = lang.t("No doses yet", "ಇನ್ನೂ ಯಾವುದೇ ಡೋಸ್ ಇಲ್ಲ", "अभी कोई खुराक नहीं"),
                        message = lang.t(
                            "Scan a prescription and your daily doses will appear here.",
                            "ಚೀಟಿಯನ್ನು ಸ್ಕ್ಯಾನ್ ಮಾಡಿ, ನಿಮ್ಮ ದಿನದ ಡೋಸ್‌ಗಳು ಇಲ್ಲಿ ಕಾಣುತ್ತವೆ.",
                            "पर्ची स्कैन करें, आपकी रोज़ की खुराक यहाँ दिखेगी।",
                        ),
                        actionTitle = lang.t("Scan a prescription", "ಚೀಟಿ ಸ್ಕ್ಯಾನ್ ಮಾಡಿ", "पर्ची स्कैन करें"),
                        onAction = { c.selectedTab = Tab.Home },
                    )
                }
            } else {
                ProgressHeader(taken = takenCount, total = totalCount, lang = lang)

                val missed = doses.filter { !c.store.isTaken(it) }.map { "${it.time} ${it.medicine.name}" }
                val shareText = lang.t(
                    "ArogyaSaathi: today $takenCount of $totalCount doses taken ✓",
                    "ಆರೋಗ್ಯಸಾಥಿ: ಇಂದು $totalCount ರಲ್ಲಿ $takenCount ಡೋಸ್ ತೆಗೆದುಕೊಂಡಿದ್ದಾರೆ ✓",
                    "आरोग्यसाथी: आज $totalCount में से $takenCount खुराक ली गई ✓",
                ) + if (missed.isEmpty()) "" else "\n" + lang.t("Still to take: ", "ಇನ್ನೂ ಬಾಕಿ: ", "अभी बाकी: ") + missed.joinToString(", ")

                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    whatsAppUri(c.prefs.familyPhone, shareText)?.let { wa ->
                        val family = c.prefs.familyName
                        Button(
                            onClick = { ctx.open(wa) },
                            colors = ButtonDefaults.buttonColors(containerColor = Brand.Green),
                            shape = RoundedCornerShape(16.dp),
                            modifier = Modifier
                                .weight(1f)
                                .heightIn(min = 48.dp),
                        ) {
                            Icon(Icons.AutoMirrored.Filled.Send, null, modifier = Modifier.size(18.dp))
                            Spacer(Modifier.width(6.dp))
                            Text(
                                lang.t(
                                    "Send to ${family.ifBlank { "family" }}",
                                    "${family.ifBlank { "ಮನೆಯವರಿಗೆ" }} ಕಳುಹಿಸಿ",
                                    "${family.ifBlank { "परिवार को" }} भेजें",
                                ),
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis,
                            )
                        }
                    }
                    OutlinedButton(
                        onClick = { ctx.share(shareText) },
                        shape = RoundedCornerShape(16.dp),
                        modifier = Modifier
                            .weight(1f)
                            .heightIn(min = 48.dp),
                    ) {
                        Icon(Icons.Filled.Share, null, modifier = Modifier.size(18.dp))
                        Spacer(Modifier.width(6.dp))
                        Text(lang.t("Share", "ಹಂಚಿಕೊಳ್ಳಿ", "शेयर करें"), maxLines = 1)
                    }
                }

                grouped.forEach { (slot, slotDoses) ->
                    Row(
                        Modifier
                            .fillMaxWidth()
                            .padding(top = 6.dp)
                            .semantics { heading() },
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(10.dp),
                    ) {
                        Text(slot.emoji, style = MaterialTheme.typography.titleLarge)
                        Text(slot.label(lang), style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.Bold)
                        Spacer(Modifier.weight(1f))
                        Text(
                            slotDoses.firstOrNull()?.time.orEmpty(),
                            style = MaterialTheme.typography.bodyMedium,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                        )
                    }

                    slotDoses.forEach { dose ->
                        DoseRow(
                            dose = dose,
                            taken = c.store.isTaken(dose),
                            lang = lang,
                            onToggle = { c.store.toggle(dose) },
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun ProgressHeader(taken: Int, total: Int, lang: Language) {
    val fraction by animateFloatAsState(
        targetValue = taken.toFloat() / maxOf(total, 1).toFloat(),
        label = "doseProgress",
    )
    val done = taken == total
    val dateLabel = remember(lang) {
        LocalDate.now().format(DateTimeFormatter.ofPattern("EEEE, d MMMM", lang.locale))
    }

    Surface(
        shape = RoundedCornerShape(28.dp),
        shadowElevation = 6.dp,
        modifier = Modifier.fillMaxWidth(),
    ) {
        Row(
            Modifier
                .fillMaxWidth()
                .background(
                    if (done) Brush.linearGradient(listOf(Brand.Green, Brand.Teal))
                    else Brand.hero,
                )
                .padding(20.dp)
                .semantics(mergeDescendants = true) {},
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(20.dp),
        ) {
            Box(Modifier.size(100.dp), contentAlignment = Alignment.Center) {
                Canvas(Modifier.fillMaxSize().padding(6.dp)) {
                    val stroke = Stroke(width = 11.dp.toPx(), cap = StrokeCap.Round)
                    drawArc(Color.White.copy(alpha = 0.25f), 0f, 360f, false, style = stroke)
                    drawArc(Color.White, -90f, 360f * fraction, false, style = stroke)
                }
                Column(horizontalAlignment = Alignment.CenterHorizontally) {
                    Text(
                        "$taken/$total",
                        style = MaterialTheme.typography.titleLarge,
                        fontWeight = FontWeight.Bold,
                        color = Color.White,
                    )
                    Text(
                        lang.t("doses", "ಡೋಸ್", "खुराक"),
                        style = MaterialTheme.typography.labelSmall,
                        color = Color.White.copy(alpha = 0.9f),
                    )
                }
            }

            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(5.dp)) {
                Text(dateLabel, style = MaterialTheme.typography.bodyMedium, color = Color.White.copy(alpha = 0.85f))
                Text(
                    if (done) lang.t("All done today!", "ಇಂದಿನ ಎಲ್ಲಾ ಡೋಸ್ ಮುಗಿದಿದೆ!", "आज की सारी खुराक हो गई!")
                    else lang.t("Keep going", "ಮುಂದುವರಿಸಿ", "ऐसे ही जारी रखें"),
                    style = MaterialTheme.typography.titleLarge,
                    fontWeight = FontWeight.Bold,
                    color = Color.White,
                )
                Text(
                    lang.t(
                        "Tick each medicine after you take it.",
                        "ಔಷಧಿ ತೆಗೆದುಕೊಂಡ ನಂತರ ಗುರುತು ಹಾಕಿ.",
                        "दवा लेने के बाद निशान लगाएँ।",
                    ),
                    style = MaterialTheme.typography.bodySmall,
                    color = Color.White.copy(alpha = 0.88f),
                )
            }
        }
    }
}

@Composable
private fun DoseRow(dose: Dose, taken: Boolean, lang: Language, onToggle: () -> Unit) {
    val tint = Brand.medicineColor(dose.medicineIndex)
    Surface(
        onClick = onToggle,
        shape = RoundedCornerShape(20.dp),
        color = MaterialTheme.colorScheme.surface,
        shadowElevation = 2.dp,
        modifier = Modifier
            .fillMaxWidth()
            .alpha(if (taken) 0.75f else 1f)
            .semantics {
                contentDescription = "${dose.medicine.name}, ${dose.time}"
                stateDescription = if (taken) "Taken" else "Not taken"
            },
    ) {
        Row(
            Modifier.padding(14.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            Box(
                Modifier
                    .size(50.dp)
                    .clip(RoundedCornerShape(15.dp))
                    .background(tint),
                contentAlignment = Alignment.Center,
            ) {
                Icon(dose.medicine.formIcon, null, tint = Color.White, modifier = Modifier.size(24.dp))
            }
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                Text(
                    dose.medicine.name,
                    style = MaterialTheme.typography.titleMedium,
                    fontWeight = FontWeight.Bold,
                    textDecoration = if (taken) TextDecoration.LineThrough else TextDecoration.None,
                )
                Text(
                    "${dose.medicine.dose} · ${dose.medicine.food(lang).first}",
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    maxLines = 2,
                    overflow = TextOverflow.Ellipsis,
                )
            }
            Icon(
                if (taken) Icons.Filled.CheckCircle else Icons.Filled.RadioButtonUnchecked,
                contentDescription = null,
                tint = if (taken) Brand.Green else MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.45f),
                modifier = Modifier.size(34.dp),
            )
        }
    }
}
