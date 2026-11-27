package com.arogyasaathi.app.core.location

import android.annotation.SuppressLint
import android.content.Context
import android.location.Location
import android.location.LocationManager
import android.os.Build
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlin.coroutines.resume

/** One-shot "where am I" for the nearest health centre. Caller must hold a location permission. */
@SuppressLint("MissingPermission")
suspend fun currentLocation(ctx: Context): Location? = suspendCancellableCoroutine { cont ->
    val lm = ctx.getSystemService(LocationManager::class.java)
    val candidates = buildList {
        if (Build.VERSION.SDK_INT >= 31) add(LocationManager.FUSED_PROVIDER)
        add(LocationManager.NETWORK_PROVIDER)
        add(LocationManager.GPS_PROVIDER)
    }
    val provider = candidates.firstOrNull { runCatching { lm.isProviderEnabled(it) }.getOrDefault(false) }
    if (provider == null) {
        cont.resume(null)
    } else if (Build.VERSION.SDK_INT >= 30) {
        lm.getCurrentLocation(provider, null, ctx.mainExecutor) { loc ->
            if (cont.isActive) cont.resume(loc ?: runCatching { lm.getLastKnownLocation(provider) }.getOrNull())
        }
    } else {
        cont.resume(runCatching { lm.getLastKnownLocation(provider) }.getOrNull())
    }
}
