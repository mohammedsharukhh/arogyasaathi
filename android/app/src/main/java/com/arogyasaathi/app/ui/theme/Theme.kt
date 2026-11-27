package com.arogyasaathi.app.ui.theme

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.Density
import com.arogyasaathi.app.core.model.Language

/** Calm medical teal with a warm saffron accent, same as the iOS app. */
object Brand {
    val Teal = Color(0xFF087F70)
    val Deep = Color(0xFF034A4C)
    val Saffron = Color(0xFFFA9421)
    val Danger = Color(0xFFC8202A)
    val Green = Color(0xFF1E8E4E)
    val Orange = Color(0xFFB35C00)
    val Blue = Color(0xFF1E63C8)
    val Purple = Color(0xFF7E3FAF)
    val Indigo = Color(0xFF4B4FC4)

    val hero = Brush.linearGradient(listOf(Teal, Deep))
    val danger = Brush.linearGradient(listOf(Color(0xFFE53935), Danger))

    /** One colour per medicine, so a patient can say "the blue one" without reading. */
    private val palette = listOf(Color(0xFF1E63C8), Color(0xFF7E3FAF), Color(0xFFC2185B), Color(0xFF3F51B5),
        Color(0xFF00796B), Color(0xFFE65100), Color(0xFF6D4C41))
    fun medicineColor(i: Int): Color = palette[i % palette.size]

    fun medicineColorName(i: Int, l: Language): String {
        val names = listOf(Triple("blue", "ನೀಲಿ", "नीली"), Triple("purple", "ನೇರಳೆ", "बैंगनी"), Triple("pink", "ಗುಲಾಬಿ", "गुलाबी"),
            Triple("dark blue", "ಕಡು ನೀಲಿ", "गहरी नीली"), Triple("teal", "ಹಸಿರು-ನೀಲಿ", "हरी-नीली"),
            Triple("orange", "ಕಿತ್ತಳೆ", "नारंगी"), Triple("brown", "ಕಂದು", "भूरी"))
        val n = names[i % names.size]
        return l.t(n.first, n.second, n.third)
    }
}

@Composable
fun ArogyaTheme(largeText: Boolean, content: @Composable () -> Unit) {
    val scheme = if (isSystemInDarkTheme()) {
        darkColorScheme(primary = Color(0xFF4DB6AC), secondary = Brand.Saffron,
            background = Color(0xFF0E1514), surface = Color(0xFF172120), surfaceVariant = Color(0xFF22302E))
    } else {
        lightColorScheme(primary = Brand.Teal, secondary = Brand.Saffron,
            background = Color(0xFFF2F4F3), surface = Color.White, surfaceVariant = Color(0xFFE8EEEC))
    }
    val density = LocalDensity.current
    // "Bigger text" in Settings: scale every font by 30% on top of the phone's own setting.
    CompositionLocalProvider(LocalDensity provides Density(density.density, density.fontScale * if (largeText) 1.3f else 1f)) {
        MaterialTheme(colorScheme = scheme, content = content)
    }
}
