package com.arogyasaathi.app.features.reminders

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.provider.Settings
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.NotificationsActive
import androidx.compose.material.icons.filled.NotificationsOff
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.core.content.ContextCompat
import com.arogyasaathi.app.LocalAppContainer
import com.arogyasaathi.app.core.model.Medicine
import com.arogyasaathi.app.core.reminders.Reminders
import com.arogyasaathi.app.ui.components.AppCard
import com.arogyasaathi.app.ui.components.BigButton
import com.arogyasaathi.app.ui.components.Kind
import com.arogyasaathi.app.ui.theme.Brand

private sealed interface ReminderState {
    data object Idle : ReminderState
    data class Done(val count: Int) : ReminderState
    data object Denied : ReminderState
}

/** "Remind me at every dose": daily notifications with Taken / In 10 min buttons + 10-second test. */
@Composable
fun ReminderCard(medicines: List<Medicine>, prescriptionId: String?) {
    if (medicines.none { it.times.isNotEmpty() }) return

    val c = LocalAppContainer.current
    val ctx = LocalContext.current
    val lang = c.prefs.language
    var state by remember { mutableStateOf<ReminderState>(ReminderState.Idle) }
    var sampleSent by remember { mutableStateOf(false) }

    fun doSchedule() {
        val count = Reminders.schedule(ctx, medicines, prescriptionId ?: c.store.current?.id, lang)
        state = ReminderState.Done(count)
    }

    val permLauncher = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        if (granted) doSchedule() else state = ReminderState.Denied
    }

    fun requestAndSchedule() {
        if (Build.VERSION.SDK_INT >= 33) {
            val granted = ContextCompat.checkSelfPermission(ctx, Manifest.permission.POST_NOTIFICATIONS) ==
                PackageManager.PERMISSION_GRANTED
            if (granted) doSchedule() else permLauncher.launch(Manifest.permission.POST_NOTIFICATIONS)
        } else {
            doSchedule()
        }
    }

    when (val current = state) {
        ReminderState.Idle -> {
            BigButton(
                title = lang.t("Remind me at every dose", "ಪ್ರತಿ ಡೋಸ್‌ಗೆ ನೆನಪಿಸಿ", "हर खुराक पर याद दिलाएँ"),
                hint = "Reminders with Taken & snooze buttons",
                icon = Icons.Filled.NotificationsActive,
                color = Brand.Indigo,
                kind = Kind.Filled,
                onClick = ::requestAndSchedule,
            )
        }

        is ReminderState.Done -> {
            AppCard {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(14.dp),
                ) {
                    Icon(Icons.Filled.CheckCircle, null, tint = Brand.Green, modifier = Modifier.size(34.dp))
                    Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                        Text(
                            lang.t(
                                "${current.count} reminders set",
                                "${current.count} ಜ್ಞಾಪನೆಗಳು ಸಿದ್ಧ",
                                "${current.count} रिमाइंडर लग गए",
                            ),
                            style = MaterialTheme.typography.titleLarge,
                            fontWeight = FontWeight.Bold,
                        )
                        Text(
                            lang.t(
                                "Every day, in ${lang.nativeName}",
                                "ಪ್ರತಿದಿನ, ${lang.nativeName}ದಲ್ಲಿ",
                                "हर दिन, ${lang.nativeName} में",
                            ),
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                        )
                    }
                }
                OutlinedButton(
                    onClick = {
                        Reminders.tryOneNow(ctx)
                        sampleSent = true
                    },
                    shape = RoundedCornerShape(16.dp),
                    modifier = Modifier
                        .fillMaxWidth()
                        .heightIn(min = 50.dp),
                ) {
                    Icon(Icons.Filled.NotificationsActive, null, tint = Brand.Indigo)
                    Spacer(Modifier.width(8.dp))
                    Text(
                        if (sampleSent) lang.t("Coming in 10 seconds…", "10 ಸೆಕೆಂಡಿನಲ್ಲಿ ಬರುತ್ತದೆ…", "10 सेकंड में आएगा…")
                        else lang.t("Try one in 10 seconds", "10 ಸೆಕೆಂಡಿನಲ್ಲಿ ಒಂದನ್ನು ಪರೀಕ್ಷಿಸಿ", "10 सेकंड में एक देखें"),
                        fontWeight = FontWeight.SemiBold,
                        color = Brand.Indigo,
                    )
                }
            }
        }

        ReminderState.Denied -> {
            BigButton(
                title = lang.t("Notifications are off", "ಸೂಚನೆಗಳು ಆಫ್ ಆಗಿವೆ", "सूचनाएँ बंद हैं"),
                hint = "Tap to turn them on in Settings",
                icon = Icons.Filled.NotificationsOff,
                color = Brand.Orange,
                kind = Kind.Tinted,
                onClick = {
                    val intent = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                        .putExtra(Settings.EXTRA_APP_PACKAGE, ctx.packageName)
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    runCatching { ctx.startActivity(intent) }
                },
            )
        }
    }
}
