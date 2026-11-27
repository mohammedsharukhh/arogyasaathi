package com.arogyasaathi.app.features.onboarding

import androidx.compose.animation.AnimatedContent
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
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.automirrored.filled.VolumeUp
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.DocumentScanner
import androidx.compose.material.icons.filled.MedicalServices
import androidx.compose.material.icons.filled.NotificationsActive
import androidx.compose.material.icons.filled.RadioButtonUnchecked
import androidx.compose.material.icons.filled.Translate
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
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
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.arogyasaathi.app.LocalAppContainer
import com.arogyasaathi.app.core.model.Language
import com.arogyasaathi.app.ui.components.SpeakButton
import com.arogyasaathi.app.ui.theme.Brand
import kotlinx.coroutines.delay

/** First launch: pick a language (it is spoken aloud), then a short "how it works". */
@Composable
fun OnboardingScreen() {
    val c = LocalAppContainer.current
    var step by remember { mutableIntStateOf(0) }
    var picked by remember { mutableStateOf(false) }

    DisposableEffect(Unit) {
        onDispose { c.speaker.stop() }
    }

    Box(
        Modifier
            .fillMaxSize()
            .background(
                Brush.verticalGradient(
                    0f to Brand.Teal.copy(alpha = 0.18f),
                    0.45f to MaterialTheme.colorScheme.background,
                    1f to MaterialTheme.colorScheme.background,
                ),
            )
            .statusBarsPadding()
            .navigationBarsPadding(),
    ) {
        AnimatedContent(targetState = step, label = "onboardingStep") { currentStep ->
            if (currentStep == 0) {
                LanguageStep(
                    picked = picked,
                    onPick = { lang ->
                        c.prefs.language = lang
                        picked = true
                        c.speaker.toggle(welcome(lang), "welcome", lang)
                    },
                    onContinue = {
                        c.speaker.stop()
                        step = 1
                    },
                )
            } else {
                HowItWorksStep(
                    onBack = {
                        c.speaker.stop()
                        step = 0
                    },
                    onDone = {
                        c.speaker.stop()
                        c.prefs.onboarded = true
                    },
                )
            }
        }
    }
}

@Composable
private fun LanguageStep(
    picked: Boolean,
    onPick: (Language) -> Unit,
    onContinue: () -> Unit,
) {
    val c = LocalAppContainer.current
    val current = c.prefs.language

    LaunchedEffect(Unit) {
        delay(600)
        if (!picked) {
            c.speaker.toggle(
                "ನಿಮ್ಮ ಭಾಷೆಯನ್ನು ಆಯ್ಕೆ ಮಾಡಿ. अपनी भाषा चुनें. Please choose your language.",
                "choose",
                Language.Kannada,
            )
        }
    }

    Column(
        Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(24.dp),
        verticalArrangement = Arrangement.spacedBy(20.dp),
    ) {
        Column(Modifier.padding(top = 24.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Icon(
                Icons.Filled.Translate,
                contentDescription = null,
                tint = Brand.Teal,
                modifier = Modifier.size(38.dp),
            )
            Text(
                "Choose your language",
                style = MaterialTheme.typography.headlineLarge,
                fontWeight = FontWeight.Bold,
            )
            Text(
                "ಭಾಷೆ ಆಯ್ಕೆಮಾಡಿ  ·  अपनी भाषा चुनें",
                style = MaterialTheme.typography.titleMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
        }

        Column(verticalArrangement = Arrangement.spacedBy(14.dp)) {
            Language.entries.forEach { lang ->
                LanguageCard(
                    language = lang,
                    selected = picked && lang == current,
                    onClick = { onPick(lang) },
                )
            }
        }

        Spacer(Modifier.weight(1f))

        Button(
            onClick = onContinue,
            enabled = picked,
            shape = RoundedCornerShape(20.dp),
            colors = ButtonDefaults.buttonColors(containerColor = Brand.Teal),
            modifier = Modifier
                .fillMaxWidth()
                .heightIn(min = 60.dp),
        ) {
            Text(
                current.t("Continue", "ಮುಂದುವರಿಸಿ", "आगे बढ़ें"),
                style = MaterialTheme.typography.titleMedium,
                fontWeight = FontWeight.Bold,
            )
        }
    }
}

@Composable
private fun HowItWorksStep(
    onBack: () -> Unit,
    onDone: () -> Unit,
) {
    val lang = LocalAppContainer.current.prefs.language
    Column(
        Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(24.dp),
        verticalArrangement = Arrangement.spacedBy(20.dp),
    ) {
        TextButton(onClick = onBack) {
            Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = null)
            Text(
                lang.t("Back", "ಹಿಂದೆ", "पीछे"),
                Modifier.padding(start = 6.dp),
                style = MaterialTheme.typography.titleSmall,
                fontWeight = FontWeight.SemiBold,
            )
        }

        Row(
            Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.Top,
            horizontalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            Text(
                lang.t("How ArogyaSaathi helps", "ಆರೋಗ್ಯಸಾಥಿ ಹೇಗೆ ಸಹಾಯ ಮಾಡುತ್ತದೆ", "आरोग्यसाथी कैसे मदद करता है"),
                Modifier.weight(1f),
                style = MaterialTheme.typography.headlineMedium,
                fontWeight = FontWeight.Bold,
            )
            SpeakButton(
                text = lang.t(
                    "Take a photo of your prescription. I will read every medicine to you, remind you at every dose, and help you when something is serious.",
                    "ನಿಮ್ಮ ಚೀಟಿಯ ಫೋಟೋ ತೆಗೆಯಿರಿ. ಪ್ರತಿ ಔಷಧಿಯನ್ನು ನಾನು ಓದಿ ಹೇಳುತ್ತೇನೆ, ಪ್ರತಿ ಡೋಸ್‌ಗೆ ನೆನಪಿಸುತ್ತೇನೆ, ಅಪಾಯವಿದ್ದಾಗ ಸಹಾಯ ಮಾಡುತ್ತೇನೆ.",
                    "अपनी पर्ची की फोटो लें। मैं हर दवा पढ़कर सुनाऊँगा, हर खुराक पर याद दिलाऊँगा, और खतरे में मदद करूँगा।",
                ),
                id = "how",
                size = 52.dp,
            )
        }

        Column(verticalArrangement = Arrangement.spacedBy(16.dp)) {
            FeatureRow(
                icon = Icons.Filled.DocumentScanner,
                tint = Brand.Teal,
                title = lang.t("Snap your prescription", "ಚೀಟಿಯ ಫೋಟೋ ತೆಗೆಯಿರಿ", "पर्ची की फोटो लें"),
                detail = lang.t(
                    "Gemini reads even handwritten prescriptions.",
                    "ಕೈಬರಹದ ಚೀಟಿಯನ್ನೂ ಜೆಮಿನಿ ಓದುತ್ತದೆ.",
                    "जेमिनी हाथ से लिखी पर्ची भी पढ़ लेता है।",
                ),
            )
            FeatureRow(
                icon = Icons.AutoMirrored.Filled.VolumeUp,
                tint = Brand.Green,
                title = lang.t("Hear every medicine", "ಪ್ರತಿ ಔಷಧಿಯನ್ನು ಕೇಳಿ", "हर दवा सुनें"),
                detail = lang.t(
                    "Simple words, in your language, read aloud.",
                    "ಸರಳ ಪದಗಳಲ್ಲಿ, ನಿಮ್ಮ ಭಾಷೆಯಲ್ಲಿ, ಜೋರಾಗಿ.",
                    "आसान शब्दों में, आपकी भाषा में, बोलकर।",
                ),
            )
            FeatureRow(
                icon = Icons.Filled.NotificationsActive,
                tint = Brand.Indigo,
                title = lang.t("Never miss a dose", "ಡೋಸ್ ತಪ್ಪಿಸಬೇಡಿ", "कोई खुराक न छूटे"),
                detail = lang.t(
                    "Spoken reminders at every dose time.",
                    "ಪ್ರತಿ ಡೋಸ್ ಸಮಯಕ್ಕೆ ಧ್ವನಿ ಜ್ಞಾಪನೆ.",
                    "हर खुराक के समय बोलकर याद दिलाएँ।",
                ),
            )
            FeatureRow(
                icon = Icons.Filled.MedicalServices,
                tint = Brand.Danger,
                title = lang.t("Help when it's serious", "ಅಪಾಯವಿದ್ದಾಗ ಸಹಾಯ", "खतरे में तुरंत मदद"),
                detail = lang.t(
                    "Danger signs alert your ASHA worker and show Call 108.",
                    "ಅಪಾಯದ ಲಕ್ಷಣಗಳಿಗೆ ಆಶಾ ಕಾರ್ಯಕರ್ತೆಗೆ ಸಂದೇಶ, 108 ಕರೆ.",
                    "खतरे के संकेत पर आशा दीदी को खबर और 108 कॉल।",
                ),
            )
        }

        Spacer(Modifier.weight(1f))

        Text(
            lang.t(
                "Guidance only, never a diagnosis. Always follow your doctor.",
                "ಇದು ಮಾಹಿತಿ ಮಾತ್ರ, ರೋಗನಿರ್ಣಯವಲ್ಲ. ವೈದ್ಯರ ಸಲಹೆ ಪಾಲಿಸಿ.",
                "यह केवल जानकारी है, निदान नहीं। डॉक्टर की सलाह मानें।",
            ),
            style = MaterialTheme.typography.bodySmall,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
        )

        Button(
            onClick = onDone,
            shape = RoundedCornerShape(20.dp),
            colors = ButtonDefaults.buttonColors(containerColor = Brand.Teal),
            modifier = Modifier
                .fillMaxWidth()
                .heightIn(min = 60.dp),
        ) {
            Text(
                lang.t("Get started", "ಪ್ರಾರಂಭಿಸಿ", "शुरू करें"),
                style = MaterialTheme.typography.titleMedium,
                fontWeight = FontWeight.Bold,
            )
        }
    }
}

@Composable
private fun LanguageCard(language: Language, selected: Boolean, onClick: () -> Unit) {
    Surface(
        onClick = onClick,
        shape = RoundedCornerShape(22.dp),
        color = MaterialTheme.colorScheme.surface,
        border = if (selected) BorderStroke(2.dp, Brand.Teal) else null,
        shadowElevation = if (selected) 6.dp else 2.dp,
        modifier = Modifier
            .fillMaxWidth()
            .semantics { this.selected = selected },
    ) {
        Row(
            Modifier.padding(16.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            Box(
                Modifier
                    .size(60.dp)
                    .clip(CircleShape)
                    .then(
                        if (selected) Modifier.background(Brand.hero)
                        else Modifier.background(Brand.Teal.copy(alpha = 0.12f)),
                    ),
                contentAlignment = Alignment.Center,
            ) {
                Text(
                    language.glyph,
                    style = MaterialTheme.typography.headlineSmall,
                    fontWeight = FontWeight.Bold,
                    color = if (selected) Color.White else Brand.Teal,
                )
            }
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Text(
                    language.nativeName,
                    style = MaterialTheme.typography.titleLarge,
                    fontWeight = FontWeight.Bold,
                )
                Text(
                    language.t("Your medicines, explained", "ನಿಮ್ಮ ಔಷಧಿ, ನಿಮ್ಮ ಭಾಷೆಯಲ್ಲಿ", "आपकी दवा, आपकी भाषा में"),
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
            Icon(
                if (selected) Icons.Filled.CheckCircle else Icons.Filled.RadioButtonUnchecked,
                contentDescription = null,
                tint = if (selected) Brand.Teal else MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.5f),
                modifier = Modifier.size(28.dp),
            )
        }
    }
}

@Composable
private fun FeatureRow(icon: ImageVector, tint: Color, title: String, detail: String) {
    Row(
        Modifier
            .fillMaxWidth()
            .semantics(mergeDescendants = true) {},
        verticalAlignment = Alignment.Top,
        horizontalArrangement = Arrangement.spacedBy(16.dp),
    ) {
        Box(
            Modifier
                .size(52.dp)
                .clip(RoundedCornerShape(15.dp))
                .background(tint),
            contentAlignment = Alignment.Center,
        ) {
            Icon(icon, contentDescription = null, tint = Color.White, modifier = Modifier.size(26.dp))
        }
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
            Text(title, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
            Text(detail, style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
    }
}

private fun welcome(lang: Language): String = lang.t(
    "Welcome to ArogyaSaathi. I will explain your medicines in English.",
    "ಆರೋಗ್ಯಸಾಥಿಗೆ ಸ್ವಾಗತ. ನಿಮ್ಮ ಔಷಧಿಗಳನ್ನು ಕನ್ನಡದಲ್ಲಿ ವಿವರಿಸುತ್ತೇನೆ.",
    "आरोग्यसाथी में आपका स्वागत है। मैं आपकी दवाइयाँ हिंदी में समझाऊँगा।",
)
