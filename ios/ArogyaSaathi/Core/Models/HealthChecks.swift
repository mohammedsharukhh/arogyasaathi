import Foundation

/// Answer of /check-symptoms (Gemini Decision 1 plus the danger-word safety net).
struct SymptomCheck: Codable, Equatable {
    let risk: String            // "high" | "medium" | "low"
    let confidence: Double
    let adviceLocal: String
    let alertSent: Bool
    let decidedBy: String       // "gemini-decision-1" | "keywords" | "offline"
    let latencyMs: Int
}

/// Answer of /teach-back: did the patient say each medicine's timing right (Gemini Decision 1).
struct TeachBackResult: Codable, Equatable {
    struct Item: Codable, Equatable { let index: Int; let understood: Bool; let probability: Double }
    let heardSpeech: Bool
    let medicines: [Item]
    let understoodCount: Int
    let total: Int
    let latencyMs: Int
}
