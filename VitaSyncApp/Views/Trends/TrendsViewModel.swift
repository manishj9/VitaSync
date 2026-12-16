//
//  TrendsViewModel.swift
//  VitaSyncApp
//
//  Created by Manish Jawale on 23/03/26.
//

import Foundation

@Observable
@MainActor
class TrendsViewModel {

    var stepsData: [HealthDataPoint] = []
    var heartRateData: [HealthDataPoint] = []
    var hrvData: [HealthDataPoint] = []
    var sleepData: [HealthDataPoint] = []
    var isLoading = false
    var errorMessage: String?

    private let healthKit = HealthKitService()
    private var loadTask: Task<Void, Never>?

    var selectedRange: Int = 7 {
        didSet { loadData() }
    }

    // MARK: - Load Data

    func loadData() {
        // Cancel any in-flight load so a fast range switch can't let a stale
        // response overwrite a newer one.
        loadTask?.cancel()
        errorMessage = nil
        isLoading = true

        let range = selectedRange
        loadTask = Task { [weak self] in
            guard let self else { return }

            #if targetEnvironment(simulator)
            // The Simulator has no real sensors/health data, so sample data
            // is used here deliberately — this path never runs on a device.
            self.loadSimulatorData(range: range)
            #else
            await self.loadRealData(range: range)
            #endif

            if !Task.isCancelled {
                self.isLoading = false
            }
        }
    }

    private func loadSimulatorData(range: Int) {
        stepsData = HealthSampleData.steps(for: range)
        heartRateData = HealthSampleData.heartRate(for: range)
        hrvData = HealthSampleData.hrv(for: range)
        sleepData = HealthSampleData.sleep(for: range)
    }

    private func loadRealData(range: Int) async {
        // Requesting authorization here too (not just from HomeView) means
        // Trends still works if it's the first screen the user ever opens,
        // and is a safe no-op if access was already granted or denied.
        do {
            try await healthKit.requestAuthorization()
        } catch {
            errorMessage = "Couldn't access Health data. Check permissions in Settings."
            stepsData = []
            heartRateData = []
            hrvData = []
            sleepData = []
            return
        }

        async let steps = healthKit.fetchStepsHistory(days: range)
        async let hr    = healthKit.fetchRestingHRHistory(days: range)
        async let hrv   = healthKit.fetchHRVHistory(days: range)
        async let sleep = healthKit.fetchSleepHistory(days: range)

        let (s, h, v, sl) = await (steps, hr, hrv, sleep)
        guard !Task.isCancelled else { return }

        stepsData = s
        heartRateData = h
        hrvData = v
        sleepData = sl
    }

    // MARK: Summary Stats

    func average(of data: [HealthDataPoint]) -> Double {
        guard !data.isEmpty else { return 0 }
        return data.reduce(0) { $0 + $1.value } / Double(data.count)
    }

    func trend(of data: [HealthDataPoint]) -> Double {
        guard data.count >= 2 else { return 0 }
        let half = data.count / 2
        let first = data.prefix(half).reduce(0) { $0 + $1.value } / Double(half)
        let last = data.suffix(half).reduce(0) { $0 + $1.value } / Double(half)
        guard first != 0 else { return 0 }
        return ((last - first) / first) * 100
    }

    func trendIsUp(_ data: [HealthDataPoint], higherIsBetter: Bool) -> Bool {
        let t = trend(of: data)
        return higherIsBetter ? t >= 0 : t <= 0
    }
}

