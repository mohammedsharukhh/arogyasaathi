package com.arogyasaathi.app.features.splash

import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.LinearOutSlowInEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.AutoAwesome
import androidx.compose.material.icons.filled.GraphicEq
import androidx.compose.material.icons.filled.HealthAndSafety
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.scale
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.arogyasaathi.app.ui.theme.Brand

/** Branded launch: logo pops in, a pulse ring spreads, name and tagline fade up. */
@Composable
fun SplashScreen() {
    var appear by remember { mutableStateOf(false) }
    LaunchedEffect(Unit) { appear = true }

    val logoScale by animateFloatAsState(
        targetValue = if (appear) 1f else 0.6f,
        animationSpec = spring(dampingRatio = 0.7f, stiffness = 220f),
        label = "logoScale",
    )
    val contentAlpha by animateFloatAsState(
        targetValue = if (appear) 1f else 0f,
        animationSpec = tween(600, easing = FastOutSlowInEasing),
        label = "contentAlpha",
    )
    val textOffset by animateFloatAsState(
        targetValue = if (appear) 0f else 18f,
        animationSpec = tween(650, easing = FastOutSlowInEasing),
        label = "textOffset",
    )

    val pulseTransition = rememberInfiniteTransition(label = "splashPulse")
    val pulseScale by pulseTransition.animateFloat(
        initialValue = 1f,
        targetValue = 1.6f,
        animationSpec = infiniteRepeatable(
            animation = tween(1400, delayMillis = 350, easing = LinearOutSlowInEasing),
            repeatMode = RepeatMode.Restart,
        ),
        label = "pulseScale",
    )
    val pulseAlpha by pulseTransition.animateFloat(
        initialValue = 0.45f,
        targetValue = 0f,
        animationSpec = infiniteRepeatable(
            animation = tween(1400, delayMillis = 350, easing = LinearOutSlowInEasing),
            repeatMode = RepeatMode.Restart,
        ),
        label = "pulseAlpha",
    )

    Box(
        Modifier
            .fillMaxSize()
            .background(Brand.hero)
            .semantics(mergeDescendants = true) {
                contentDescription = "ArogyaSaathi. Your medicines, explained in your language."
            },
    ) {
        // Soft decorative corner glows.
        Box(
            Modifier
                .size(420.dp)
                .align(Alignment.TopEnd)
                .offset(x = 170.dp, y = (-160).dp)
                .clip(CircleShape)
                .background(Color.White.copy(alpha = 0.07f)),
        )
        Box(
            Modifier
                .size(320.dp)
                .align(Alignment.BottomStart)
                .offset(x = (-140).dp, y = 140.dp)
                .clip(CircleShape)
                .background(Brand.Saffron.copy(alpha = 0.14f)),
        )

        Column(
            Modifier
                .align(Alignment.Center)
                .padding(horizontal = 24.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(26.dp),
        ) {
            Box(
                Modifier
                    .size(160.dp)
                    .scale(logoScale)
                    .alpha(contentAlpha),
                contentAlignment = Alignment.Center,
            ) {
                Box(
                    Modifier
                        .size(148.dp)
                        .scale(pulseScale)
                        .alpha(pulseAlpha)
                        .border(2.dp, Color.White, CircleShape),
                )
                Surface(
                    shape = RoundedCornerShape(36.dp),
                    color = Color.White,
                    shadowElevation = 16.dp,
                    modifier = Modifier.size(128.dp),
                ) {
                    Box(contentAlignment = Alignment.Center) {
                        Icon(
                            Icons.Filled.HealthAndSafety,
                            contentDescription = null,
                            tint = Brand.Teal,
                            modifier = Modifier.size(66.dp),
                        )
                    }
                }
                Box(
                    Modifier
                        .align(Alignment.BottomEnd)
                        .offset(x = (-6).dp, y = (-6).dp)
                        .size(44.dp)
                        .clip(CircleShape)
                        .background(Brand.Saffron),
                    contentAlignment = Alignment.Center,
                ) {
                    Icon(
                        Icons.Filled.GraphicEq,
                        contentDescription = null,
                        tint = Color.White,
                        modifier = Modifier.size(24.dp),
                    )
                }
            }

            Column(
                Modifier
                    .offset(y = textOffset.dp)
                    .alpha(contentAlpha),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                Text(
                    "ArogyaSaathi",
                    fontSize = 38.sp,
                    fontWeight = FontWeight.ExtraBold,
                    color = Color.White,
                    textAlign = TextAlign.Center,
                )
                Text(
                    "Your medicines, explained in your language",
                    style = MaterialTheme.typography.titleMedium,
                    fontWeight = FontWeight.SemiBold,
                    color = Color.White.copy(alpha = 0.92f),
                    textAlign = TextAlign.Center,
                )
                Text(
                    "ನಿಮ್ಮ ಔಷಧಿ, ನಿಮ್ಮ ಭಾಷೆಯಲ್ಲಿ  ·  आपकी दवा, आपकी भाषा में",
                    style = MaterialTheme.typography.bodyMedium,
                    color = Color.White.copy(alpha = 0.78f),
                    textAlign = TextAlign.Center,
                )
            }
        }

        Row(
            Modifier
                .align(Alignment.BottomCenter)
                .navigationBarsPadding()
                .padding(bottom = 28.dp)
                .alpha(contentAlpha),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(6.dp),
        ) {
            Icon(
                Icons.Filled.AutoAwesome,
                contentDescription = null,
                tint = Color.White.copy(alpha = 0.85f),
                modifier = Modifier.size(16.dp),
            )
            Text(
                "Powered by Gemini 4",
                style = MaterialTheme.typography.labelLarge,
                fontWeight = FontWeight.SemiBold,
                color = Color.White.copy(alpha = 0.85f),
            )
        }
    }
}
