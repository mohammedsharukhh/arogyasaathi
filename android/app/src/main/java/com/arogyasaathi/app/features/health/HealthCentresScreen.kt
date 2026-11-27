package com.arogyasaathi.app.features.health

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.AccountBalance
import androidx.compose.material.icons.filled.Directions
import androidx.compose.material.icons.filled.LocationOff
import androidx.compose.material.icons.filled.LocationOn
import androidx.compose.material.icons.filled.MedicalServices
import androidx.compose.material.icons.filled.Phone
import androidx.compose.material.icons.filled.Star
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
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
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.core.content.ContextCompat
import com.arogyasaathi.app.LocalAppContainer
import com.arogyasaathi.app.core.data.telUri
import com.arogyasaathi.app.core.location.currentLocation
import com.arogyasaathi.app.core.model.HealthCentre
import com.arogyasaathi.app.core.model.Language
import com.arogyasaathi.app.ui.components.AppCard
import com.arogyasaathi.app.ui.components.Badge
import com.arogyasaathi.app.ui.components.BigButton
import com.arogyasaathi.app.ui.components.EmptyState
import com.arogyasaathi.app.ui.components.Kind
import com.arogyasaathi.app.ui.components.ScreenScaffold
import com.arogyasaathi.app.ui.components.open
import com.arogyasaathi.app.ui.theme.Brand
import kotlinx.coroutines.launch
import java.util.Locale

private sealed interface CentresState {
    data object Loading : CentresState
    data object Denied : CentresState
    data class Loaded(val centres: List<HealthCentre>) : CentresState
    data object Unavailable : CentresState
}

/** Closest health centres from Google Places via the backend; Call 108 is always on top. */
@Composable
fun HealthCentresScreen(onBack: () -> Unit) {
    val c = LocalAppContainer.current
    val ctx = LocalContext.current
    val lang = c.prefs.language
    val scope = rememberCoroutineScope()
    var state by remember { mutableStateOf<CentresState>(CentresState.Loading) }

    fun loadNearby() {
        scope.launch {
            state = CentresState.Loading
            val loc = currentLocation(ctx)
            if (loc == null) {
                state = CentresState.Unavailable
                return@launch
            }
            state = runCatching { c.api.nearbyCentres(loc.latitude, loc.longitude) }
                .fold(
                    onSuccess = { if (it.isEmpty()) CentresState.Unavailable else CentresState.Loaded(it) },
                    onFailure = { CentresState.Unavailable },
                )
        }
    }

    val permLauncher = rememberLauncherForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) { map ->
        val granted = map[Manifest.permission.ACCESS_FINE_LOCATION] == true ||
            map[Manifest.permission.ACCESS_COARSE_LOCATION] == true
        if (granted) loadNearby() else state = CentresState.Denied
    }

    LaunchedEffect(Unit) {
        val hasFine = ContextCompat.checkSelfPermission(ctx, Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED
        val hasCoarse = ContextCompat.checkSelfPermission(ctx, Manifest.permission.ACCESS_COARSE_LOCATION) == PackageManager.PERMISSION_GRANTED
        if (hasFine || hasCoarse) {
            loadNearby()
        } else {
            permLauncher.launch(arrayOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION))
        }
    }

    ScreenScaffold(
        title = lang.t("Health centres", "ಆರೋಗ್ಯ ಕೇಂದ್ರಗಳು", "स्वास्थ्य केंद्र"),
        onBack = onBack,
    ) {
        BigButton(
            title = lang.t("Call 108 ambulance", "108 ಆಂಬುಲೆನ್ಸ್‌ಗೆ ಕರೆ ಮಾಡಿ", "108 एम्बुलेंस को कॉल करें"),
            hint = "Free emergency ambulance",
            icon = Icons.Filled.Phone,
            color = Brand.Danger,
            kind = Kind.Filled,
            onClick = { ctx.open(Uri.parse("tel:108"), Intent.ACTION_DIAL) },
        )

        when (val current = state) {
            CentresState.Loading -> {
                AppCard {
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(14.dp),
                    ) {
                        CircularProgressIndicator(Modifier.size(26.dp), color = Brand.Teal)
                        Text(
                            lang.t(
                                "Finding health centres near you…",
                                "ಹತ್ತಿರದ ಆರೋಗ್ಯ ಕೇಂದ್ರಗಳನ್ನು ಹುಡುಕುತ್ತಿದ್ದೇವೆ…",
                                "पास के स्वास्थ्य केंद्र ढूँढ रहे हैं…",
                            ),
                            style = MaterialTheme.typography.titleMedium,
                            fontWeight = FontWeight.SemiBold,
                        )
                    }
                }
            }

            CentresState.Denied -> {
                AppCard {
                    EmptyState(
                        icon = Icons.Filled.LocationOff,
                        title = lang.t("Location is off", "ಸ್ಥಳ ಆಫ್ ಆಗಿದೆ", "लोकेशन बंद है"),
                        message = lang.t(
                            "Turn it on in Settings, or search in Google Maps.",
                            "ಸೆಟ್ಟಿಂಗ್ಸ್‌ನಲ್ಲಿ ಆನ್ ಮಾಡಿ, ಅಥವಾ ಗೂಗಲ್ ಮ್ಯಾಪ್ಸ್‌ನಲ್ಲಿ ಹುಡುಕಿ.",
                            "सेटिंग्स में चालू करें, या Google Maps में खोजें।",
                        ),
                        actionTitle = lang.t("Open Google Maps", "ಗೂಗಲ್ ಮ್ಯಾಪ್ಸ್ ತೆರೆಯಿರಿ", "Google Maps खोलें"),
                        onAction = {
                            ctx.open(Uri.parse("https://www.google.com/maps/search/primary+health+centre"))
                        },
                    )
                }
            }

            CentresState.Unavailable -> {
                AppCard {
                    EmptyState(
                        icon = Icons.Filled.LocationOn,
                        title = lang.t("Open Google Maps", "ಗೂಗಲ್ ಮ್ಯಾಪ್ಸ್ ತೆರೆಯಿರಿ", "Google Maps खोलें"),
                        message = lang.t(
                            "Couldn't load nearby centres right now. Search directly in Google Maps.",
                            "ಹತ್ತಿರದ ಕೇಂದ್ರಗಳನ್ನು ಲೋಡ್ ಮಾಡಲು ಆಗಲಿಲ್ಲ. ನೇರವಾಗಿ ಗೂಗಲ್ ಮ್ಯಾಪ್ಸ್‌ನಲ್ಲಿ ಹುಡುಕಿ.",
                            "पास के केंद्र लोड नहीं हो सके। सीधे Google Maps में खोजें।",
                        ),
                        actionTitle = lang.t("Open Google Maps", "ಗೂಗಲ್ ಮ್ಯಾಪ್ಸ್ ತೆರೆಯಿರಿ", "Google Maps खोलें"),
                        onAction = {
                            ctx.open(Uri.parse("https://www.google.com/maps/search/primary+health+centre"))
                        },
                    )
                }
            }

            is CentresState.Loaded -> {
                current.centres.forEach { centre ->
                    CentreCard(centre = centre, lang = lang)
                }
                Text(
                    "Results from Google Maps",
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    modifier = Modifier.align(Alignment.End),
                )
            }
        }
    }
}

@Composable
private fun CentreCard(centre: HealthCentre, lang: Language) {
    val ctx = LocalContext.current
    val directionsUri = Uri.parse(
        centre.mapsUrl ?: "https://www.google.com/maps/dir/?api=1&destination=${centre.lat},${centre.lng}",
    )
    val phoneUri = centre.phone?.let { telUri(it) }

    AppCard {
        Row(
            Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.Top,
            horizontalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            Box(
                Modifier
                    .size(48.dp)
                    .clip(RoundedCornerShape(14.dp))
                    .background(if (centre.government) Brand.Teal else Brand.Danger),
                contentAlignment = Alignment.Center,
            ) {
                Icon(
                    if (centre.government) Icons.Filled.AccountBalance else Icons.Filled.MedicalServices,
                    contentDescription = null,
                    tint = Color.White,
                    modifier = Modifier.size(24.dp),
                )
            }
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(5.dp)) {
                Text(centre.name, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    if (centre.government) {
                        Badge(lang.t("Government · free", "ಸರ್ಕಾರಿ · ಉಚಿತ", "सरकारी · मुफ़्त"), Brand.Teal)
                    }
                    centre.openNow?.let { open ->
                        Badge(
                            if (open) lang.t("Open now", "ಈಗ ತೆರೆದಿದೆ", "अभी खुला है")
                            else lang.t("Closed", "ಮುಚ್ಚಿದೆ", "बंद है"),
                            if (open) Brand.Green else Brand.Danger,
                        )
                    }
                }
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(12.dp),
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                        Icon(Icons.Filled.LocationOn, null, tint = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.size(16.dp))
                        Text(centre.distanceText, style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                    centre.rating?.let { rating ->
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                            Icon(Icons.Filled.Star, null, tint = Brand.Saffron, modifier = Modifier.size(16.dp))
                            Text(String.format(Locale.US, "%.1f", rating), style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
                        }
                    }
                }
                if (centre.address.isNotBlank()) {
                    Text(
                        centre.address,
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                        maxLines = 2,
                        overflow = TextOverflow.Ellipsis,
                    )
                }
            }
        }

        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            Button(
                onClick = { ctx.open(directionsUri) },
                colors = ButtonDefaults.buttonColors(containerColor = Brand.Blue),
                shape = RoundedCornerShape(14.dp),
                modifier = Modifier
                    .weight(1f)
                    .heightIn(min = 46.dp),
            ) {
                Icon(Icons.Filled.Directions, null, modifier = Modifier.size(18.dp))
                Spacer(Modifier.width(6.dp))
                Text(lang.t("Directions", "ದಾರಿ", "रास्ता"), fontWeight = FontWeight.SemiBold)
            }
            if (phoneUri != null) {
                OutlinedButton(
                    onClick = { ctx.open(phoneUri, Intent.ACTION_DIAL) },
                    shape = RoundedCornerShape(14.dp),
                    modifier = Modifier
                        .weight(1f)
                        .heightIn(min = 46.dp),
                ) {
                    Icon(Icons.Filled.Phone, null, tint = Brand.Green, modifier = Modifier.size(18.dp))
                    Spacer(Modifier.width(6.dp))
                    Text(lang.t("Call", "ಕರೆ", "कॉल"), fontWeight = FontWeight.SemiBold, color = Brand.Green)
                }
            }
        }
    }
}
