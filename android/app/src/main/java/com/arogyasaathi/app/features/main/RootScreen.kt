package com.arogyasaathi.app.features.main

import androidx.compose.animation.Crossfade
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Checklist
import androidx.compose.material.icons.filled.Home
import androidx.compose.material.icons.filled.MedicalServices
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.NavigationBarItemDefaults
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import com.arogyasaathi.app.ui.theme.Brand
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.style.TextOverflow
import androidx.navigation.NavType
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.compose.rememberNavController
import androidx.navigation.navArgument
import com.arogyasaathi.app.LocalAppContainer
import com.arogyasaathi.app.Tab
import com.arogyasaathi.app.features.health.HealthCentresScreen
import com.arogyasaathi.app.features.health.HealthScreen
import com.arogyasaathi.app.features.home.HomeScreen
import com.arogyasaathi.app.features.identify.IdentifyMedicineScreen
import com.arogyasaathi.app.features.onboarding.OnboardingScreen
import com.arogyasaathi.app.features.scan.SavedPrescriptionScreen
import com.arogyasaathi.app.features.scan.ScanFlowScreen
import com.arogyasaathi.app.features.settings.SettingsScreen
import com.arogyasaathi.app.features.splash.SplashScreen
import com.arogyasaathi.app.features.symptoms.SymptomCheckScreen
import com.arogyasaathi.app.features.today.TodayScreen
import kotlinx.coroutines.delay

/** Splash → first-launch onboarding → main tabs & pushed flows. */
@Composable
fun RootScreen() {
    val c = LocalAppContainer.current
    var showSplash by remember { mutableStateOf(true) }

    LaunchedEffect(Unit) {
        delay(2200)
        showSplash = false
    }

    // Reminder tap: once inside the app, read that medicine aloud.
    val speakOnOpen = c.speakOnOpen
    LaunchedEffect(showSplash, c.prefs.onboarded, speakOnOpen) {
        if (!showSplash && c.prefs.onboarded && speakOnOpen != null) {
            c.speaker.toggle(speakOnOpen, "reminder-open", c.prefs.language)
            c.speakOnOpen = null
        }
    }

    val stage = when {
        showSplash -> 0
        !c.prefs.onboarded -> 1
        else -> 2
    }

    Crossfade(targetState = stage, label = "rootStage") { s ->
        when (s) {
            0 -> SplashScreen()
            1 -> OnboardingScreen()
            else -> MainShell()
        }
    }
}

@Composable
private fun MainShell() {
    val c = LocalAppContainer.current
    val nav = rememberNavController()

    NavHost(navController = nav, startDestination = "tabs") {
        composable("tabs") {
            MainTabsScreen(
                onOpenScan = { nav.navigate("scan") },
                onOpenSaved = { id -> nav.navigate("saved/$id") },
                onOpenSymptoms = { nav.navigate("symptoms") },
                onOpenCentres = { nav.navigate("centres") },
                onOpenIdentify = { nav.navigate("identify") },
            )
        }
        composable("scan") {
            ScanFlowScreen(
                onClose = { nav.popBackStack() },
                onOpenSymptoms = { nav.navigate("symptoms") },
            )
        }
        composable(
            route = "saved/{id}",
            arguments = listOf(navArgument("id") { type = NavType.StringType }),
        ) { backStack ->
            val id = backStack.arguments?.getString("id").orEmpty()
            SavedPrescriptionScreen(
                savedId = id,
                onBack = { nav.popBackStack() },
                onOpenSymptoms = { nav.navigate("symptoms") },
            )
        }
        composable("symptoms") {
            SymptomCheckScreen(
                onBack = { nav.popBackStack() },
                onOpenCentres = { nav.navigate("centres") },
            )
        }
        composable("centres") {
            HealthCentresScreen(onBack = { nav.popBackStack() })
        }
        composable("identify") {
            IdentifyMedicineScreen(onClose = { nav.popBackStack() })
        }
    }
}

@Composable
private fun MainTabsScreen(
    onOpenScan: () -> Unit,
    onOpenSaved: (String) -> Unit,
    onOpenSymptoms: () -> Unit,
    onOpenCentres: () -> Unit,
    onOpenIdentify: () -> Unit,
) {
    val c = LocalAppContainer.current
    val lang = c.prefs.language

    Scaffold(
        containerColor = MaterialTheme.colorScheme.background,
        bottomBar = {
            NavigationBar(containerColor = MaterialTheme.colorScheme.surface) {
                val items = listOf(
                    Triple(Tab.Home, Icons.Filled.Home, lang.t("Home", "ಮುಖಪುಟ", "होम")),
                    Triple(Tab.Today, Icons.Filled.Checklist, lang.t("Today", "ಇಂದು", "आज")),
                    Triple(Tab.Health, Icons.Filled.MedicalServices, lang.t("Health", "ಆರೋಗ್ಯ", "सेहत")),
                    Triple(Tab.Settings, Icons.Filled.Settings, lang.t("Settings", "ಸೆಟ್ಟಿಂಗ್ಸ್", "सेटिंग्स")),
                )
                items.forEach { (tab, icon, label) ->
                    NavigationBarItem(
                        selected = c.selectedTab == tab,
                        onClick = { c.selectedTab = tab },
                        icon = { Icon(icon, contentDescription = label) },
                        label = { Text(label, maxLines = 1, overflow = TextOverflow.Ellipsis) },
                        colors = NavigationBarItemDefaults.colors(
                            indicatorColor = Brand.Teal.copy(alpha = 0.14f),
                            selectedIconColor = Brand.Teal,
                            selectedTextColor = Brand.Teal,
                        ),
                    )
                }
            }
        },
    ) { pad ->
        Box(Modifier.fillMaxSize().padding(pad)) {
            when (c.selectedTab) {
                Tab.Home -> HomeScreen(
                    onOpenScan = onOpenScan,
                    onOpenSaved = onOpenSaved,
                    onOpenSymptoms = onOpenSymptoms,
                    onOpenCentres = onOpenCentres,
                    onOpenIdentify = onOpenIdentify,
                )
                Tab.Today -> TodayScreen(onOpenIdentify = onOpenIdentify)
                Tab.Health -> HealthScreen(
                    onOpenSymptoms = onOpenSymptoms,
                    onOpenCentres = onOpenCentres,
                )
                Tab.Settings -> SettingsScreen()
            }
        }
    }
}
