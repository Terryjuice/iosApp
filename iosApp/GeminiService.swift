import Foundation
import UIKit

// MARK: - Gemini Response Models

struct GeminiDamageAnalysis: Codable {
    let damageType: String
    let severityLevel: Int
    let confidence: Double
    let estimatedCost: Double
    let description: String?
    let damageLocation: String?
    let affectedParts: [String]
    let repairMethod: String?
    let laborHours: Double?
    let urgencyLevel: Int?
    let partsNeeded: [GeminiPart]

    struct GeminiPart: Codable {
        let name: String
        let estimatedCost: Double
        let required: Bool
    }
}

// MARK: - GeminiService

class GeminiService {

    // gemini-2.5-flash-lite: бесплатно, быстрее (~1s), валидный JSON, мультимодальный — оптимален для продакшна
    static let model = "gemini-2.5-flash-lite"
    static let apiKey = "AIzaSyAk4AR9WkSJNFKKEVcxJxcbhQnK9n5yIjY"
    static let baseURL = "https://generativelanguage.googleapis.com/v1beta"

    // MARK: - Public API

    // MARK: - Mock data для симулятора (демо без API)
    static func mockAnalysis() -> GeminiDamageAnalysis {
        GeminiDamageAnalysis(
            damageType: "Столкновение сзади",
            severityLevel: 3,
            confidence: 0.92,
            estimatedCost: 485_000,
            description: "Значительные повреждения задней части кузова — деформация бампера и вмятина крышки багажника после удара на парковке.",
            damageLocation: "Задняя часть, правая сторона",
            affectedParts: ["Задний бампер", "Крышка багажника", "Стоп-сигнал (правый)", "Отделка кузова"],
            repairMethod: "Замена бампера и стоп-сигнала, рихтовка и покраска крышки багажника в условиях сервиса.",
            laborHours: 8.5,
            urgencyLevel: 2,
            partsNeeded: [
                GeminiDamageAnalysis.GeminiPart(name: "Задний бампер Audi A6", estimatedCost: 185_000, required: true),
                GeminiDamageAnalysis.GeminiPart(name: "Стоп-сигнал правый", estimatedCost: 95_000, required: true),
                GeminiDamageAnalysis.GeminiPart(name: "Молдинг бампера", estimatedCost: 28_000, required: false),
                GeminiDamageAnalysis.GeminiPart(name: "Работа (рихтовка + покраска)", estimatedCost: 177_000, required: true)
            ]
        )
    }

    static func analyzeDamage(image: UIImage) async throws -> GeminiDamageAnalysis {
        #if targetEnvironment(simulator)
        // В симуляторе — мок без сетевого запроса
        try await Task.sleep(nanoseconds: 3_000_000_000) // имитация 3 сек анализа
        return mockAnalysis()
        #else
        guard let imageData = compressImage(image),
              !imageData.isEmpty else {
            throw GeminiError.imageEncodingFailed
        }

        let base64 = imageData.base64EncodedString()
        let prompt = buildPrompt()
        let payload = buildPayload(base64: base64, prompt: prompt)

        let url = URL(string: "\(baseURL)/models/\(model):generateContent?key=\(apiKey)")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 60
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let http = response as? HTTPURLResponse else {
            throw GeminiError.networkError("Нет HTTP ответа")
        }
        guard http.statusCode == 200 else {
            let msg = String(data: data, encoding: .utf8) ?? "unknown"
            throw GeminiError.apiError(http.statusCode, msg)
        }

        return try parseResponse(data: data)
        #endif
    }

    // MARK: - Private Helpers

    private static func compressImage(_ image: UIImage) -> Data? {
        // Сжимаем до max 1024px для экономии токенов
        let maxSize: CGFloat = 1024
        let scale = min(maxSize / image.size.width, maxSize / image.size.height, 1.0)
        let newSize = CGSize(width: image.size.width * scale, height: image.size.height * scale)

        UIGraphicsBeginImageContextWithOptions(newSize, false, 1.0)
        image.draw(in: CGRect(origin: .zero, size: newSize))
        let resized = UIGraphicsGetImageFromCurrentImageContext()
        UIGraphicsEndImageContext()

        return resized?.jpegData(compressionQuality: 0.82)
    }

    private static func buildPrompt() -> String {
        return """
        Ты — эксперт по оценке повреждений автомобилей в Казахстане с 20-летним опытом.
        Проанализируй изображение и предоставь детальную оценку повреждений.

        Ответь СТРОГО только валидным JSON без markdown и без ```json:
        {
            "damageType": "тип повреждения (Вмятина/Царапина/Скол/Трещина/Деформация/Разлом)",
            "severityLevel": число от 1 до 5,
            "confidence": число от 0.0 до 1.0,
            "estimatedCost": стоимость ремонта в тенге (число),
            "description": "подробное описание повреждений",
            "damageLocation": "точное место повреждения на автомобиле",
            "affectedParts": ["список", "затронутых", "деталей"],
            "repairMethod": "рекомендуемый метод ремонта",
            "laborHours": часы работы (число),
            "urgencyLevel": срочность от 1 до 3,
            "partsNeeded": [
                {"name": "название детали", "estimatedCost": стоимость в тенге, "required": true}
            ]
        }

        Важно:
        - Цены актуальны для Казахстана (тенге, 2024-2025)
        - Если автомобиль не виден — укажи confidence: 0.0 и описание "Автомобиль не обнаружен"
        - severityLevel: 1=лёгкое, 2=незначительное, 3=среднее, 4=тяжёлое, 5=критическое
        - urgencyLevel: 1=не срочно, 2=желательно скоро, 3=срочный ремонт
        """
    }

    private static func buildPayload(base64: String, prompt: String) -> [String: Any] {
        return [
            "contents": [[
                "parts": [
                    ["text": prompt],
                    ["inline_data": ["mime_type": "image/jpeg", "data": base64]]
                ]
            ]],
            "generationConfig": [
                "temperature": 0.1,
                "maxOutputTokens": 2048,
                "responseMimeType": "application/json"
            ]
        ]
    }

    private static func parseResponse(data: Data) throws -> GeminiDamageAnalysis {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let candidates = json["candidates"] as? [[String: Any]],
              let first = candidates.first,
              let content = first["content"] as? [String: Any],
              let parts = content["parts"] as? [[String: Any]],
              let text = parts.first?["text"] as? String else {
            throw GeminiError.parseError("Не удалось извлечь текст из ответа Gemini")
        }

        // Ищем JSON в тексте (на случай если модель добавила обёртку)
        let jsonText = extractJSON(from: text)

        guard let jsonData = jsonText.data(using: .utf8) else {
            throw GeminiError.parseError("Не удалось конвертировать текст в Data")
        }

        let decoder = JSONDecoder()
        do {
            return try decoder.decode(GeminiDamageAnalysis.self, from: jsonData)
        } catch {
            throw GeminiError.parseError("JSON parse error: \(error.localizedDescription)\nText: \(jsonText.prefix(200))")
        }
    }

    private static func extractJSON(from text: String) -> String {
        // Убираем markdown блоки если есть
        var cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("```json") { cleaned = String(cleaned.dropFirst(7)) }
        if cleaned.hasPrefix("```") { cleaned = String(cleaned.dropFirst(3)) }
        if cleaned.hasSuffix("```") { cleaned = String(cleaned.dropLast(3)) }

        // Вырезаем JSON объект
        if let start = cleaned.firstIndex(of: "{"),
           let end = cleaned.lastIndex(of: "}") {
            return String(cleaned[start...end])
        }
        return cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

// MARK: - Errors

enum GeminiError: LocalizedError {
    case imageEncodingFailed
    case networkError(String)
    case apiError(Int, String)
    case parseError(String)

    var errorDescription: String? {
        switch self {
        case .imageEncodingFailed:  return "Не удалось обработать изображение"
        case .networkError(let m):  return "Ошибка сети: \(m)"
        case .apiError(let c, _):   return "Ошибка Gemini API (\(c))"
        case .parseError(let m):    return "Ошибка разбора ответа: \(m)"
        }
    }
}

// MARK: - Helpers for UI

extension GeminiDamageAnalysis {
    var severityText: String {
        switch severityLevel {
        case 1: return "Лёгкое"
        case 2: return "Незначительное"
        case 3: return "Среднее"
        case 4: return "Тяжёлое"
        case 5: return "Критическое"
        default: return "Неизвестно"
        }
    }

    var severityColor: String {
        switch severityLevel {
        case 1, 2: return "green"
        case 3:    return "orange"
        case 4, 5: return "red"
        default:   return "gray"
        }
    }

    var urgencyText: String {
        switch urgencyLevel ?? 1 {
        case 1: return "Не срочно"
        case 2: return "Желательно скоро"
        case 3: return "Срочный ремонт"
        default: return "Не срочно"
        }
    }

    var formattedCost: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = " "
        let val = formatter.string(from: NSNumber(value: estimatedCost)) ?? "\(Int(estimatedCost))"
        return "\(val) ₸"
    }

    var confidencePercent: Int {
        Int(confidence * 100)
    }
}
