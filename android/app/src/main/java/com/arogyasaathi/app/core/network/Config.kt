package com.arogyasaathi.app.core.network

object Config {
    /** Cloud Run backend; the Gemini and Maps keys never leave it. */
    const val BASE_URL = "https://arogyasaathi-api-111263466424.asia-south1.run.app/"
    // shortcut: one demo household for the hackathon; replace with the patient's household id once there are accounts.
    const val HOUSEHOLD = "demo-lakshmamma"
}
