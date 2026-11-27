package com.arogyasaathi.app.ui.components

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.automirrored.filled.VolumeUp
import androidx.compose.material.icons.filled.ArrowDropDown
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.Healing
import androidx.compose.material.icons.filled.Medication
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material.icons.filled.Vaccines
import androidx.compose.material.icons.filled.WaterDrop
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CenterAlignedTopAppBar
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.arogyasaathi.app.LocalAppContainer
import com.arogyasaathi.app.core.model.Language
import com.arogyasaathi.app.core.model.Medicine
import com.arogyasaathi.app.core.model.form
import com.arogyasaathi.app.ui.theme.Brand

// MARK: Big buttons

enum class Kind { Filled, Tinted, Outlined }

/** Large two-line button: title in the patient's language, small English hint under it. */
@Composable
fun BigButton(
    title: String,
    hint: String?,
    icon: ImageVector,
    color: Color = Brand.Teal,
    kind: Kind = Kind.Filled,
    enabled: Boolean = true,
    chevron: Boolean = true,
    onClick: () -> Unit,
) {
    val lang = LocalAppContainer.current.prefs.language
    val fg = if (kind == Kind.Filled) Color.White else color
    val bg = when (kind) {
        Kind.Filled -> color
        Kind.Tinted -> color.copy(alpha = 0.12f)
        Kind.Outlined -> MaterialTheme.colorScheme.surface
    }
    Surface(
        onClick = onClick,
        enabled = enabled,
        shape = RoundedCornerShape(22.dp),
        color = bg,
        border = if (kind == Kind.Outlined) BorderStroke(1.5.dp, color.copy(alpha = 0.35f)) else null,
        shadowElevation = if (kind == Kind.Filled) 4.dp else 0.dp,
        modifier = Modifier.fillMaxWidth().heightIn(min = 82.dp).alpha(if (enabled) 1f else 0.45f),
    ) {
        Row(Modifier.padding(16.dp), verticalAlignment = Alignment.CenterVertically) {
            Box(
                Modifier.size(50.dp).clip(CircleShape)
                    .background(if (kind == Kind.Filled) Color.White.copy(alpha = 0.2f) else color.copy(alpha = 0.14f)),
                contentAlignment = Alignment.Center,
            ) { Icon(icon, null, tint = fg) }
            Spacer(Modifier.width(16.dp))
            Column(Modifier.weight(1f)) {
                Text(title, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold, color = fg)
                if (hint != null && lang.needsEnglishHint) Text(hint, style = MaterialTheme.typography.bodySmall, color = fg.copy(alpha = 0.8f))
            }
            if (chevron) Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, null, tint = fg.copy(alpha = 0.6f))
        }
    }
}

/** Square tile for quick-action grids. */
@Composable
fun ActionTile(title: String, icon: ImageVector, tint: Color, modifier: Modifier = Modifier, filled: Boolean = false, onClick: () -> Unit) {
    Surface(
        onClick = onClick,
        shape = RoundedCornerShape(22.dp),
        color = if (filled) tint else MaterialTheme.colorScheme.surface,
        shadowElevation = 2.dp,
        modifier = modifier.heightIn(min = 128.dp),
    ) {
        Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
            Box(
                Modifier.size(48.dp).clip(RoundedCornerShape(14.dp))
                    .background(if (filled) Color.White.copy(alpha = 0.2f) else tint.copy(alpha = 0.14f)),
                contentAlignment = Alignment.Center,
            ) { Icon(icon, null, tint = if (filled) Color.White else tint) }
            Text(title, style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold,
                color = if (filled) Color.White else MaterialTheme.colorScheme.onSurface)
        }
    }
}

// MARK: Voice

/** Round play/stop button that speaks [text] (Gemini voice). Tap again to stop. */
@Composable
fun SpeakButton(text: String, id: String, language: Language? = null, tint: Color = Brand.Teal, size: Dp = 56.dp) {
    val c = LocalAppContainer.current
    val speaker = c.speaker
    val playing = speaker.playingId == id
    val loading = speaker.loadingId == id
    val pulse by rememberInfiniteTransition(label = "pulse").animateFloat(
        0.55f, 1f, infiniteRepeatable(tween(600), RepeatMode.Reverse), label = "pulse")
    Surface(
        onClick = { speaker.toggle(text, id, language ?: c.prefs.language) },
        shape = CircleShape,
        color = if (playing) Brand.Green else tint,
        shadowElevation = 4.dp,
        modifier = Modifier.size(size).semantics { contentDescription = if (playing) "Stop" else "Listen" },
    ) {
        Box(contentAlignment = Alignment.Center) {
            when {
                loading -> CircularProgressIndicator(Modifier.size(size * 0.45f), color = Color.White, strokeWidth = 3.dp)
                playing -> Icon(Icons.AutoMirrored.Filled.VolumeUp, null, tint = Color.White, modifier = Modifier.size(size * 0.5f).alpha(pulse))
                else -> Icon(Icons.Filled.PlayArrow, null, tint = Color.White, modifier = Modifier.size(size * 0.55f))
            }
        }
    }
}

// MARK: Small pieces

@Composable
fun Pill(text: String, color: Color, leading: String? = null) {
    Surface(shape = RoundedCornerShape(50), color = color.copy(alpha = 0.12f)) {
        Text(
            (leading?.let { "$it  " } ?: "") + text,
            Modifier.padding(horizontal = 12.dp, vertical = 7.dp),
            style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.SemiBold,
            color = MaterialTheme.colorScheme.onSurface,
        )
    }
}

@Composable
fun Badge(text: String, color: Color) {
    Text(
        text,
        Modifier.clip(RoundedCornerShape(50)).background(color.copy(alpha = 0.14f)).padding(horizontal = 8.dp, vertical = 3.dp),
        style = MaterialTheme.typography.labelMedium, fontWeight = FontWeight.Bold, color = color,
    )
}

@Composable
fun SectionHeader(title: String) {
    Text(title, Modifier.padding(top = 6.dp).semantics { heading() },
        style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.Bold)
}

@Composable
fun EmptyState(icon: ImageVector, title: String, message: String, actionTitle: String? = null, onAction: (() -> Unit)? = null) {
    Column(Modifier.fillMaxWidth().padding(vertical = 28.dp, horizontal = 12.dp),
        horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(12.dp)) {
        Box(Modifier.size(96.dp).clip(CircleShape).background(Brand.Teal.copy(alpha = 0.1f)), contentAlignment = Alignment.Center) {
            Icon(icon, null, tint = Brand.Teal, modifier = Modifier.size(44.dp))
        }
        Text(title, style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.Bold, textAlign = TextAlign.Center)
        Text(message, style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant, textAlign = TextAlign.Center)
        if (actionTitle != null && onAction != null) {
            Button(onClick = onAction, colors = ButtonDefaults.buttonColors(containerColor = Brand.Teal), modifier = Modifier.heightIn(min = 50.dp)) {
                Text(actionTitle, fontWeight = FontWeight.Bold)
            }
        }
    }
}

/** Compact language switcher (glyph + native name). */
@Composable
fun LanguageMenu() {
    val prefs = LocalAppContainer.current.prefs
    var open by remember { mutableStateOf(false) }
    Box {
        Surface(onClick = { open = true }, shape = RoundedCornerShape(50), color = Brand.Teal.copy(alpha = 0.12f),
            modifier = Modifier.semantics { contentDescription = "Language, ${prefs.language.apiName}" }) {
            Row(Modifier.padding(horizontal = 10.dp, vertical = 6.dp), verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                Text(prefs.language.glyph, Modifier.size(26.dp).clip(CircleShape).background(Brand.Teal.copy(alpha = 0.18f)),
                    textAlign = TextAlign.Center, fontWeight = FontWeight.Bold, color = Brand.Teal)
                Text(prefs.language.nativeName, fontWeight = FontWeight.SemiBold, color = Brand.Teal)
                Icon(Icons.Filled.ArrowDropDown, null, tint = Brand.Teal)
            }
        }
        DropdownMenu(expanded = open, onDismissRequest = { open = false }) {
            Language.entries.forEach { l ->
                DropdownMenuItem(text = { Text("${l.nativeName}  ·  ${l.apiName}") }, onClick = { prefs.language = l; open = false })
            }
        }
    }
}

/** Sub-screen frame: top bar with back/close, scrollable column on the grouped background. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ScreenScaffold(
    title: String,
    onBack: () -> Unit,
    closeIcon: Boolean = false,
    actions: @Composable () -> Unit = {},
    content: @Composable ColumnScope.() -> Unit,
) {
    Scaffold(
        containerColor = MaterialTheme.colorScheme.background,
        topBar = {
            CenterAlignedTopAppBar(
                title = { Text(title, fontWeight = FontWeight.SemiBold) },
                navigationIcon = {
                    IconButton(onClick = onBack) {
                        Icon(if (closeIcon) Icons.Filled.Close else Icons.AutoMirrored.Filled.ArrowBack,
                            contentDescription = if (closeIcon) "Close" else "Back")
                    }
                },
                actions = { actions() },
                colors = TopAppBarDefaults.centerAlignedTopAppBarColors(containerColor = MaterialTheme.colorScheme.background),
            )
        },
    ) { pad ->
        Column(
            Modifier.fillMaxSize().padding(pad).verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp, vertical = 8.dp).navigationBarsPadding(),
            verticalArrangement = Arrangement.spacedBy(16.dp),
            content = content,
        )
    }
}

val Medicine.formIcon: ImageVector
    get() = when (form) {
        "injection" -> Icons.Filled.Vaccines
        "drops", "syrup" -> Icons.Filled.WaterDrop
        "cream" -> Icons.Filled.Healing
        else -> Icons.Filled.Medication
    }

/** Opens a link, dialer or app; quietly ignores phones without a matching app. */
fun Context.open(uri: Uri, action: String = Intent.ACTION_VIEW) {
    try {
        startActivity(Intent(action, uri).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
    } catch (_: ActivityNotFoundException) {
    }
}

fun Context.share(text: String) {
    startActivity(Intent.createChooser(Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, text), null)
        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
}
