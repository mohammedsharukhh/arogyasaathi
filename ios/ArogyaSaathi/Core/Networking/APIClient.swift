import Foundation

enum Config {
    /// Cloud Run backend (keeps the Gemini key off the phone). Laptop fallback: http://<Mac IP>:8000
    static let baseURL = URL(string: "https://arogyasaathi-api-187601033121.asia-south1.run.app")!
    // shortcut: one demo household for the hackathon; replace with the patient's household id once there are accounts.
    static let household = "demo-lakshmamma"
}

struct APIError: LocalizedError {
    let status: Int
    let message: String
    var errorDescription: String? { message }
}

/// Thin client for the ArogyaSaathi backend. The app never calls Gemini directly.
struct API: Sendable {
    func readPrescription(jpeg: Data, lang: Language) async throws -> Prescription {
        try decode(try await send(multipart("read-prescription", fields: ["lang": lang.rawValue],
                                            file: ("image", "rx.jpg", jpeg, "image/jpeg"))))
    }

    /// WAV audio of the text, spoken slowly in the given language (Gemini TTS).
    func speak(_ text: String, lang: Language) async throws -> Data {
        try await send(multipart("speak", fields: ["text": text, "lang": lang.rawValue]))
    }

    func checkSymptoms(_ text: String, lang: Language) async throws -> SymptomCheck {
        try decode(try await send(multipart("check-symptoms", fields: [
            "symptoms": text, "lang": lang.rawValue, "household": Config.household])))
    }

    func teachBack(audio: Data, mime: String, medicines: [Medicine], lang: Language) async throws -> TeachBackResult {
        let meds = medicines.map { ["name": $0.name, "times": $0.times, "with_food": $0.withFood] as [String: Any] }
        let json = String(data: try JSONSerialization.data(withJSONObject: meds), encoding: .utf8) ?? "[]"
        return try decode(try await send(multipart("teach-back", fields: ["medicines": json, "lang": lang.rawValue],
                                                   file: ("audio", "answer.m4a", audio, mime))))
    }

    /// Which of the patient's medicines is in this photo of a strip, bottle or box (Gemini Decision 1).
    func identifyMedicine(jpeg: Data, medicines: [Medicine]) async throws -> MedicineMatch {
        let meds = medicines.map { ["name": $0.name, "dose": $0.dose] }
        let json = String(data: try JSONSerialization.data(withJSONObject: meds), encoding: .utf8) ?? "[]"
        return try decode(try await send(multipart("identify-medicine", fields: ["medicines": json],
                                                   file: ("image", "medicine.jpg", jpeg, "image/jpeg"))))
    }

    /// Nearest health centres from Google Places. Location is rounded to ~100 m and sent in the body.
    func nearbyCentres(lat: Double, lng: Double) async throws -> [HealthCentre] {
        struct Response: Decodable { let centres: [HealthCentre] }
        let fields = ["lat": String(format: "%.3f", lat), "lng": String(format: "%.3f", lng)]
        let response: Response = try decode(try await send(multipart("nearby-centres", fields: fields)))
        return response.centres
    }

    // MARK: - Plumbing

    private func decode<T: Decodable>(_ data: Data) throws -> T {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode(T.self, from: data)
    }

    private func multipart(_ path: String, fields: [String: String],
                           file: (field: String, filename: String, data: Data, mime: String)? = nil) -> URLRequest {
        var req = URLRequest(url: Config.baseURL.appendingPathComponent(path))
        req.httpMethod = "POST"
        req.timeoutInterval = 90
        let boundary = UUID().uuidString
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        var body = Data()
        for (key, value) in fields {
            body.append("--\(boundary)\r\nContent-Disposition: form-data; name=\"\(key)\"\r\n\r\n\(value)\r\n")
        }
        if let file {
            body.append("--\(boundary)\r\nContent-Disposition: form-data; name=\"\(file.field)\"; filename=\"\(file.filename)\"\r\nContent-Type: \(file.mime)\r\n\r\n")
            body.append(file.data)
            body.append("\r\n")
        }
        body.append("--\(boundary)--\r\n")
        req.httpBody = body
        return req
    }

    private func send(_ req: URLRequest) async throws -> Data {
        let (data, resp) = try await URLSession.shared.data(for: req)
        let status = (resp as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else {
            throw APIError(status: status, message: String(data: data, encoding: .utf8) ?? "Server error \(status)")
        }
        return data
    }
}

private extension Data {
    mutating func append(_ s: String) { append(Data(s.utf8)) }
}
