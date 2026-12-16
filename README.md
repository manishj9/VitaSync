<div align="center">

<img src="Screenshots/vitasync_icon.png" width="120" height="120" style="border-radius: 28px"/>

# VitaSync
### AI-Powered iOS Health Coach

[![Swift](https://img.shields.io/badge/Swift-6.0-orange?logo=swift)](https://swift.org)
[![iOS](https://img.shields.io/badge/iOS-17%2B-blue?logo=apple)](https://developer.apple.com)
[![SwiftUI](https://img.shields.io/badge/SwiftUI-5.0-purple)](https://developer.apple.com/swiftui)
[![Gemini](https://img.shields.io/badge/Gemini_AI-2.5_Flash-green?logo=google)](https://ai.google.dev)
[![HealthKit](https://img.shields.io/badge/HealthKit-Integrated-red)](https://developer.apple.com/healthkit)
[![License](https://img.shields.io/badge/License-MIT-lightgrey)](LICENSE)

**VitaSync passively reads your biometrics, generates a personalized AI health insight every morning, and surfaces it on your lock screen — zero manual input required.**

[Features](#features) • [Screenshots](#screenshots) • [Architecture](#architecture) • [Tech Stack](#tech-stack) • [Setup](#setup) • [Author](#author)

</div>

---

## Screenshots

<div align="center">
<table>
  <tr>
    <td align="center">
      <img src="Screenshots/screenshot_onboarding1.png" width="200"/>
      <br/><sub>Onboarding View1</sub>
    </td>
    <td align="center">
      <img src="Screenshots/screenshot_onboarding2.png" width="200"/>
      <br/><sub>Onboarding View2</sub>
    </td>
    <td align="center">
      <img src="Screenshots/screenshot_onboarding3.png" width="200"/>
      <br/><sub>Onboarding View3</sub>
    </td>
    <td align="center">
      <img src="Screenshots/screenshot_onboarding4.png" width="200"/>
      <br/><sub>Onboarding View4</sub>
    </td>
    <td align="center">
      <img src="Screenshots/screenshot_home.png" width="200"/>
      <br/><sub>Home — AI Insight</sub>
    </td>
    <td align="center">
      <img src="Screenshots/screenshot_trends.png" width="200"/>
      <br/><sub>Trends — Swift Charts</sub>
    </td>
    <td align="center">
      <img src="Screenshots/screenshot_food.png" width="200"/>
      <br/><sub>Food Log</sub>
    </td>
    <td align="center">
      <img src="Screenshots/screenshot_widget.png" width="200"/>
      <br/><sub>Home Screen Widgets</sub>
    </td>
  </tr>
</table>
</div>

> All screenshots above are real Simulator captures of the running app, not mockups.
> The food scanner uses the device camera and isn't pictured here since the
> Simulator has none — see the Vision Food Scanner feature below.

---

## Features

### 🤖 AI-Powered Daily Insights
VitaSync sends your biometric data to a Firebase Cloud Function proxy every night, which forwards a server-built prompt to Google Gemini 2.5 Flash and returns a warm, specific, actionable health insight — referenced to your actual numbers. No generic advice, and no Gemini API key ever ships inside the app (see [Architecture](#architecture)).

### 💓 Passive HealthKit Integration  
Reads steps, resting heart rate, HRV, and sleep automatically from Apple Health. No manual logging. Uses `async let` concurrent fetching for sub-second data loading across all 4 metrics simultaneously.

### 📸 Vision Food Scanner
Point the camera at any meal — VitaSync uses `VNClassifyImageRequest` to identify the food and estimate calories. Covers 40+ foods including Indian cuisine. Confidence score surfaced with reliability warning.

### 🌙 Nightly Background Refresh
`BGProcessingTask` wakes the app at 2am, fetches fresh health data, calls Gemini AI, and saves the new insight — all before you wake up. The morning insight loads instantly with no spinner.

### 📊 Swift Charts Trend Visualisation
7, 14, and 30-day animated trend charts for all 4 health metrics using `AreaMark`, `LineMark`, and `PointMark`. Trend badge shows percentage change vs prior period.

### 🔒 Lock Screen Widget
Four WidgetKit widget sizes including lock screen `accessoryRectangular` and `accessoryCircular`. Data bridges from app to widget via App Groups shared `UserDefaults` container.

### 🎙️ Siri Integration
`AppIntent` allows users to ask "Hey Siri, get my health status with VitaSync." Returns a spoken summary plus a custom SwiftUI `HealthSnippetView` with live metrics.

### 🎨 A Real Type & Color System
A small semantic type scale (`Font.vitaStat`, `.vitaEyebrow`, `.vitaHeadline`, `.vitaBody`...) built on Dynamic Type text styles — not fixed pixel sizes — so every screen reaches for the same handful of styles instead of ad-hoc `.font()` calls. Stat numbers (steps, bpm, kcal) use the rounded SF design to read as data at a glance; section labels get a shared "eyebrow" style (uppercase + tracking). Shared across the app **and** the widget extension target. See [`Typography.swift`](VitaSyncApp/Resources/Typography.swift).

---

## Architecture

VitaSync follows **MVVM** with a clean service layer:
```
┌─────────────────────────────────────────┐
│              Presentation               │
│   SwiftUI Views  ←→  @Observable VMs   │
└────────────────┬────────────────────────┘
                 │
┌────────────────▼────────────────────────┐
│               Services                  │
│  HealthKitService  │  GeminiService     │
│  FoodClassifier    │  BackgroundTask    │
└────────────────┬────────────────────────┘
                 │
┌────────────────▼────────────────────────┐
│             Persistence                 │
│  SwiftData (HealthLog, FoodEntry)       │
│  App Groups UserDefaults (Widget)       │
└─────────────────────────────────────────┘
```

### Data Flow
```
HealthKit ──► HealthKitService ──► HomeViewModel
                                        │
                                        ▼
                             GeminiService (REST, X-App-Token)
                                        │
                                        ▼
                     Firebase Cloud Function proxy (/firebase)
                     — holds the real Gemini key as a secret,
                       builds the prompt, calls Gemini itself —
                                        │
                                        ▼
                               SwiftData + App Groups
                                        │
                              ┌─────────┴──────────┐
                              ▼                    ▼
                          HomeView            WidgetKit
                       (instant load)     (lock screen)
```

> The app never calls `generativelanguage.googleapis.com` directly and
> never contains a Gemini API key — see [`/firebase`](firebase/README.md)
> for the proxy that does, and why.

---

## Tech Stack

| Framework | Usage |
|-----------|-------|
| **SwiftUI** | All UI — views, navigation, animations |
| **SwiftData** | Local persistence — HealthLog, FoodEntry |
| **HealthKit** | Steps, resting HR, HRV, sleep analysis |
| **Vision** | `VNClassifyImageRequest` food classification |
| **AVFoundation** | Camera capture session |
| **BackgroundTasks** | Nightly 2am BGProcessingTask |
| **WidgetKit** | 4 widget families including lock screen |
| **Swift Charts** | Animated area + line trend charts |
| **App Intents** | Siri voice query integration |
| **Gemini API** | LLM insight generation (2.5 Flash), called server-side only |
| **Firebase Cloud Functions** | Gemini proxy — holds the real API key, never shipped in the app |
| **App Groups** | App ↔ Widget data bridging |

---

## Project Structure
```
VitaSync/
├── Models/
│   ├── HealthLog.swift          # @Model — biometric log with AI insight
│   ├── FoodEntry.swift          # @Model — food scan result
│   └── HealthDataPoint.swift    # Chart data model
├── Resources/
│   ├── VitaSyncColors.swift     # Brand color system
│   ├── WidgetDataStore.swift    # App Groups bridge (shared target)
│   ├── Secrets.swift            # Proxy URL + app token loader (Secrets.plist gitignored)
│   └── Secrets.plist.template   # Shape of the (gitignored) Secrets.plist
├── Services/
│   ├── HealthKitService.swift   # HKHealthStore queries
│   ├── GeminiService.swift      # REST client + prompt engineering
│   ├── BackgroundTaskManager.swift
│   ├── FoodClassifierService.swift
│   └── VitaSyncIntent.swift     # Siri AppIntent
├── Views/
│   ├── Home/                    # Dashboard + insight card
│   ├── Trends/                  # Swift Charts screens
│   ├── Food/                    # Scanner + food log
│   └── Onboarding/             # 4-page onboarding flow
├── VitaSyncWidget/              # Widget extension target
│   ├── VitaSyncWidget.swift     # Timeline provider
│   └── VitaSyncWidgetViews.swift
└── firebase/                    # Gemini proxy (holds the real API key)
    ├── firebase.json
    └── functions/
        └── index.js             # Server-built prompt + Gemini call
```

---

## Setup

### Quick start — run it locally
No backend, API key, or account is required to build and explore the app.

```bash
git clone https://github.com/manishj9/VitaSync.git
cd VitaSync
open VitaSync.xcodeproj
```

Build and run on a Simulator or device. Onboarding, HealthKit sync, Trends
charts, the food log, and the widget all work immediately. The only screen
that needs the step below is the AI insight card on Home (it falls back to
a friendly placeholder until then).

### Optional — enable live AI insights
The Gemini API key is **never shipped in the app**. Instead, the app calls a
small Firebase Cloud Function proxy that holds the key server-side — this
repo includes that proxy ([`/firebase`](firebase)) as a demonstration of the
architecture, not a dependency you must deploy to run the app.

To wire up real insights:

**Prerequisites:** a Google AI Studio account (free), a Firebase project
(free Spark plan works), and the [Firebase CLI](https://firebase.google.com/docs/cli)
(`npm install -g firebase-tools`).

```bash
# Deploy the proxy (holds the real API key server-side)
cd firebase && firebase login && firebase use --add
firebase functions:secrets:set GEMINI_API_KEY
openssl rand -hex 32   # generate a token, then:
firebase functions:secrets:set APP_PROXY_TOKEN
firebase deploy --only functions
cd ..

# Point the app at it — Secrets.plist holds the proxy URL + app token,
# never a Gemini key
cp VitaSyncApp/Resources/Secrets.plist.template VitaSyncApp/Resources/Secrets.plist
# Fill in PROXY_BASE_URL (from the deploy output) and PROXY_APP_TOKEN
```

See [`firebase/README.md`](firebase/README.md) for the full proxy setup,
secret rotation, and optional App Check hardening.

### Secrets.plist format
```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN"
  "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>PROXY_BASE_URL</key>
    <string>https://us-central1-YOUR_PROJECT_ID.cloudfunctions.net</string>
    <key>PROXY_APP_TOKEN</key>
    <string>YOUR_APP_PROXY_TOKEN</string>
</dict>
</plist>
```

> ⚠️ `Secrets.plist` is in `.gitignore` and will never be committed. Unlike
> the old design, even if this file leaked, it would only expose an
> app-identifying token for this one proxy endpoint — never the real,
> billed Gemini API key, which lives only in Firebase Secret Manager.

---

## Key Implementation Details

### Concurrent HealthKit fetching
```swift
async let steps      = healthKit.fetchTodaySteps()
async let restingHR  = healthKit.fetchRestingHeartRate()
async let hrv        = healthKit.fetchHRV()
async let sleepHours = healthKit.fetchLastNightSleep()

// All 4 run in parallel — not sequentially
steps = await steps
```

### Gemini prompt engineering (server-side, in `firebase/functions/index.js`)
The prompt is built **in the Cloud Function**, not on the device, from
numeric inputs the function clamps to sane physiological ranges — the app
only sends `{ steps, restingHR, hrv, sleepHours }` as JSON, never prompt
text, so a client can't inject arbitrary instructions into what gets sent
to Gemini:
```js
`You are VitaSync, a warm personal health coach AI.
- Steps today: ${steps}
- Resting HR: ${Math.round(restingHR)} bpm
- HRV: ${Math.round(hrv)} ms
- Sleep: ${sleepHours.toFixed(1)} hours

Write exactly 2 complete sentences. Reference at least
one actual number. End with one actionable suggestion.`
```

### App Groups widget bridge
```swift
// Main app writes
UserDefaults(suiteName: "group.com.manishjawale.VitaSync")?
    .set(encoded, forKey: "vitasync.widget.healthdata")
WidgetCenter.shared.reloadAllTimelines()

// Widget reads
UserDefaults(suiteName: "group.com.manishjawale.VitaSync")?
    .data(forKey: "vitasync.widget.healthdata")
```

---

## Roadmap

- [ ] Apple Watch companion app
- [ ] Streak tracking and goal setting
- [ ] Nutrition breakdown from food scans
- [ ] CloudKit cross-device sync
- [ ] App Store submission

---

## Author

**Manish Jawale**  
iOS App Developer

[![GitHub](https://img.shields.io/badge/GitHub-manishj9-black?logo=github)](https://github.com/manishj9)

---

## License

MIT License — see [LICENSE](LICENSE) for details.

---

<div align="center">
Built with ❤️ using Swift, SwiftUI, and way too much HealthKit documentation.
</div>
