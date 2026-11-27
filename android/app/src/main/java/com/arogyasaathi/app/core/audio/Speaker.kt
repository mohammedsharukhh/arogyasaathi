package com.arogyasaathi.app.core.audio

import android.content.Context
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.arogyasaathi.app.core.model.Language
import com.arogyasaathi.app.core.network.ApiClient
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File

/**
 * Speaks text aloud: Gemini's warm voice first (natural Kannada/Hindi), the phone's own voice if offline.
 * One item plays at a time; screens compare [playingId] / [loadingId] with their own id.
 */
class Speaker(private val ctx: Context, private val api: ApiClient, private val scope: CoroutineScope) {
    var playingId by mutableStateOf<String?>(null)
        private set
    var loadingId by mutableStateOf<String?>(null)
        private set

    private var player: MediaPlayer? = null
    private var job: Job? = null
    private val cache = HashMap<String, File>()   // shortcut: unbounded, fine for one prescription per session
    private var ttsReady = false
    private val tts = TextToSpeech(ctx) { status -> ttsReady = status == TextToSpeech.SUCCESS }

    /** Tap once to play, tap again to stop. */
    fun toggle(text: String, id: String, lang: Language) {
        if (playingId == id || loadingId == id) { stop(); return }
        stop()
        loadingId = id
        job = scope.launch {
            val key = "${lang.name}|$text"
            val file = cache[key] ?: runCatching { api.speak(text, lang) }.getOrNull()?.let { wav ->
                withContext(Dispatchers.IO) { File(ctx.cacheDir, "tts-${key.hashCode()}.wav").apply { writeBytes(wav) } }
            }
            if (loadingId != id) return@launch   // stopped, or another item tapped, while loading
            loadingId = null
            if (file != null) {
                cache[key] = file
                play(file, id, text, lang)
            } else {
                speakOffline(text, lang, id)
            }
        }
    }

    fun stop() {
        job?.cancel()
        job = null
        loadingId = null
        playingId = null
        player?.let { runCatching { it.stop() }; it.release() }
        player = null
        tts.stop()
    }

    private fun play(file: File, id: String, text: String, lang: Language) {
        runCatching {
            MediaPlayer().apply {
                setAudioAttributes(AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH).build())
                setDataSource(file.path)
                setOnCompletionListener { mp ->
                    if (playingId == id) playingId = null
                    mp.release()
                    if (player === mp) player = null
                }
                prepare()
                start()
            }
        }.onSuccess {
            player = it
            playingId = id
        }.onFailure { speakOffline(text, lang, id) }
    }

    /** Offline fallback: the phone's own voice, a touch slower than normal. */
    private fun speakOffline(text: String, lang: Language, id: String) {
        if (!ttsReady) return
        tts.language = lang.locale
        tts.setSpeechRate(0.9f)
        tts.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
            override fun onStart(utteranceId: String?) {}
            override fun onDone(utteranceId: String?) { scope.launch { if (playingId == id) playingId = null } }
            @Deprecated("Deprecated in Java")
            override fun onError(utteranceId: String?) { scope.launch { if (playingId == id) playingId = null } }
        })
        tts.speak(text, TextToSpeech.QUEUE_FLUSH, null, id)
        playingId = id
    }
}
