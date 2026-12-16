//
//  GeminiService.swift
//  VitaSyncApp
//
//  Created by Manish Jawale on 20/03/26.
//

import Foundation

// The app never calls Google's Gemini API directly and never ships a
// Gemini key. It calls VitaSync's own Cloud Function proxy (see /firebase),
// which holds the real key server-side and builds the prompt itself from
// the numbers sent below. Retries on Gemini's side (rate limits, etc.) are
// handled by the proxy, so this client only needs to handle one request.
@Observable
class GeminiService {

    var isLoading = false
    var errorMessage: String?

    private var endpointURL: URL? {
        guard let base = Secrets.proxyBaseURL else { return nil }
        return URL(string: "\(base)/generateInsight")
    }

    // MARK: Generate insight from health data

    func generateInsight(
        steps: Int,
        restingHR: Double,
        hrv: Double,
        sleepHours: Double
    ) async -> String {

        isLoading = true
        defer { isLoading = false }

        do {
            return try await callProxy(
                steps: steps,
                restingHR: restingHR,
                hrv: hrv,
                sleepHours: sleepHours
            )
        } catch GeminiError.notConfigured {
            return "AI insights aren't set up yet — deploy the Gemini proxy to enable them (see README)."
        } catch {
            errorMessage = error.localizedDescription
            print("🔴 Gemini proxy error: \(error)")
            return "Could not generate insight right now. Try again later."
        }
    }

    // MARK: Call the proxy

    private func callProxy(
        steps: Int,
        restingHR: Double,
        hrv: Double,
        sleepHours: Double
    ) async throws -> String {
        guard let url = endpointURL else {
            throw GeminiError.notConfigured
        }
        guard let appToken = Secrets.proxyAppToken else {
            throw GeminiError.notConfigured
        }

        let requestBody: [String: Any] = [
            "steps": steps,
            "restingHR": restingHR,
            "hrv": hrv,
            "sleepHours": sleepHours
        ]

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(appToken, forHTTPHeaderField: "X-App-Token")
        request.httpBody = try JSONSerialization.data(withJSONObject: requestBody)

        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest  = 30
        config.timeoutIntervalForResource = 60
        let session = URLSession(configuration: config)
        let (data, response) = try await session.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw GeminiError.invalidResponse
        }

        guard httpResponse.statusCode == 200 else {
            let body = String(data: data, encoding: .utf8) ?? "unknown"
            throw GeminiError.apiError("Status \(httpResponse.statusCode): \(body)")
        }
        return try parseResponse(data: data)
    }

    // MARK: Parse proxy response

    private func parseResponse(data: Data) throws -> String {
        guard
            let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
            let insight = json["insight"] as? String
        else {
            throw GeminiError.parseError
        }
        return insight.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

// MARK: - Errors

enum GeminiError: LocalizedError {
    case notConfigured
    case invalidResponse
    case apiError(String)
    case parseError

    var errorDescription: String? {
        switch self {
        case .notConfigured:     return "Gemini proxy isn't configured (Secrets.plist missing)."
        case .invalidResponse:   return "Invalid server response."
        case .apiError(let msg): return msg
        case .parseError:        return "Could not read response from VitaSync's server."
        }
    }
}
