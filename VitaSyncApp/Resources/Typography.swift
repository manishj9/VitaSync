//
//  Typography.swift
//  VitaSyncApp
//
//  A small, semantic type scale on top of SF Pro so every screen reaches
//  for the same handful of text styles instead of ad-hoc `.font()` /
//  `.fontWeight()` pairs. Big numbers (steps, bpm, kcal, hours) use the
//  rounded SF design — the same treatment Apple's own Health and Fitness
//  apps use for metrics — so they read as "data" at a glance, distinct
//  from body copy. Every style is built on a Dynamic Type text style
//  (never a bare pixel size), so it still scales with the user's
//  preferred text size.
//

import SwiftUI

extension Font {

    /// A stat number — e.g. "7,843" steps, "62" bpm, "420" kcal. Bold,
    /// rounded, and noticeably heavier than any label around it.
    static func vitaStat(_ style: Font.TextStyle = .title2) -> Font {
        .system(style, design: .rounded, weight: .bold)
    }

    /// Screen-level title — the Home greeting, a sheet's big heading.
    static let vitaTitle = Font.system(.title2, design: .default, weight: .semibold)

    /// Section "eyebrow" label — small, bold, meant to be used with
    /// `.vitaEyebrowStyle()` below for the uppercase + letter-spacing.
    static let vitaEyebrow = Font.system(.caption2, design: .default, weight: .bold)

    /// Card or row headline — food name, insight badge text, etc.
    static let vitaHeadline = Font.system(.subheadline, design: .default, weight: .semibold)

    /// Standard paragraph copy (AI insight text, onboarding subtitle).
    static let vitaBody = Font.system(.subheadline, design: .default, weight: .regular)

    /// Supporting metadata — timestamps, units, trend captions.
    static let vitaCaption = Font.system(.caption, design: .default, weight: .medium)

    /// Smallest supporting text — units under a stat, widget labels.
    static let vitaMicro = Font.system(.caption2, design: .default, weight: .medium)
}

extension View {
    /// Styles text as a section eyebrow: uppercase, bold, letter-spaced.
    /// Used for things like "TODAY'S METRICS" above a grid, or a chart
    /// card's title above its numbers.
    func vitaEyebrowStyle() -> some View {
        self
            .font(.vitaEyebrow)
            .tracking(0.6)
            .textCase(.uppercase)
    }
}
