//
//  Secrets.swift
//  VitaSyncApp
//
//  Created by Manish Jawale on 20/03/26.
//

import Foundation

// The real Gemini API key is NOT read here — it never ships in the app.
// It lives only in Firebase Secret Manager, used by the Cloud Function
// proxy in /firebase. The app only knows that proxy's URL and a lightweight
// app-identifying token (see /firebase/README.md for the full setup).
// Secrets.plist is optional: the app builds and runs fully without it, and
// GeminiService fails soft to a friendly placeholder insight when the proxy
// isn't configured. This is deliberate — a clone of this repo should never
// crash just because no one has deployed the (optional) Firebase proxy yet.
enum Secrets {
    /// Base URL of the VitaSync Gemini proxy, e.g.
    /// "https://us-central1-<project-id>.cloudfunctions.net", or `nil` if
    /// Secrets.plist hasn't been created (see README setup).
    static var proxyBaseURL: String? {
        value(for: "PROXY_BASE_URL")
    }

    /// App-identifying token sent as `X-App-Token` to the proxy. Not the
    /// Gemini key itself — safe to rotate without touching Google's side.
    static var proxyAppToken: String? {
        value(for: "PROXY_APP_TOKEN")
    }

    private static func value(for key: String) -> String? {
        guard
            let path = Bundle.main.path(forResource: "Secrets", ofType: "plist"),
            let dict = NSDictionary(contentsOfFile: path),
            let value = dict[key] as? String
        else {
            return nil
        }
        return value
    }
}
