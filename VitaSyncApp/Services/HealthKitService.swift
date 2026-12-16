//
//  HealthKitService.swift
//  VitaSyncApp
//
//  Created by Manish Jawale on 19/03/26.
//

import HealthKit
import Foundation

@Observable
class HealthKitService {
    private let store = HKHealthStore()
    var isAuthorized = false
    
    // The data types we want to read
    private let readTypes: Set<HKObjectType> = [
        HKQuantityType(.stepCount),
        HKQuantityType(.heartRate),
        HKQuantityType(.heartRateVariabilitySDNN),
        HKQuantityType(.restingHeartRate),
        HKQuantityType(.activeEnergyBurned),
        HKCategoryType(.sleepAnalysis)
    ]
    
    // MARK: - Authorization
    
    func requestAuthorization() async throws {
        guard HKHealthStore.isHealthDataAvailable() else {
            throw HealthKitError.notAvailable
        }
        
        try await store.requestAuthorization(toShare: [], read: readTypes)
        isAuthorized = true
    }
    
    // MARK: - Steps
    
    func fetchTodaySteps() async -> Int {
        let type = HKQuantityType(.stepCount)
        let predicate = HKQuery.predicateForSamples(withStart: Calendar.current.startOfDay(for: Date()), end: Date()
        )
        let result = await fetchSum(type: type, predicate: predicate, unit: .count())
        return Int(result)
    }
    
    // MARK: - Resting Heart Rate
    
    func fetchRestingHeartRate() async -> Double {
        let type = HKQuantityType(.restingHeartRate)
        return await fetchMostRecent(type: type, unit: HKUnit(from: "count/min"))
    }
    
    // MARK: - Heart Rate Variability (HRV)
    
    func fetchHRV() async -> Double {
        let type = HKQuantityType(.heartRateVariabilitySDNN)
        return await fetchMostRecent(type: type, unit: .secondUnit(with: .milli))
    }
    
    // MARK: - Sleep
    
    func fetchLastNightSleep() async -> Double {
        let type = HKCategoryType(.sleepAnalysis)
        let now = Date()
        let yesterday = Calendar.current.date(byAdding: .hour, value: -24, to: now)!
        let predicate = HKQuery.predicateForSamples(withStart: yesterday, end: now)

        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: type,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: nil
            ) { _, samples, _ in
                guard let samples = samples as? [HKCategorySample] else {
                    continuation.resume(returning: 0)
                    return
                }

                let totalSeconds = samples.reduce(0.0) { result, sample in
                    let isAsleep = sample.value != HKCategoryValueSleepAnalysis.inBed.rawValue
                    let duration = sample.endDate.timeIntervalSince(sample.startDate)
                    return result + (isAsleep ? duration : 0)
                }

                continuation.resume(returning: totalSeconds / 3600)
            }
            self.store.execute(query)
        }
    }
    
    // MARK: - Historical day-by-day queries (for Trends)

    /// Daily step totals for each of the last `days` days, oldest first.
    func fetchStepsHistory(days: Int) async -> [HealthDataPoint] {
        await fetchDailyQuantityHistory(
            type: HKQuantityType(.stepCount),
            unit: .count(),
            statistic: .sum,
            days: days,
            label: "steps"
        )
    }

    /// Daily resting heart rate average for each of the last `days` days.
    func fetchRestingHRHistory(days: Int) async -> [HealthDataPoint] {
        await fetchDailyQuantityHistory(
            type: HKQuantityType(.restingHeartRate),
            unit: HKUnit(from: "count/min"),
            statistic: .average,
            days: days,
            label: "bpm"
        )
    }

    /// Daily HRV (SDNN) average for each of the last `days` days.
    func fetchHRVHistory(days: Int) async -> [HealthDataPoint] {
        await fetchDailyQuantityHistory(
            type: HKQuantityType(.heartRateVariabilitySDNN),
            unit: .secondUnit(with: .milli),
            statistic: .average,
            days: days,
            label: "ms"
        )
    }

    /// Total asleep hours for each of the last `days` nights, oldest first.
    func fetchSleepHistory(days: Int) async -> [HealthDataPoint] {
        guard days > 0, HKHealthStore.isHealthDataAvailable() else { return [] }

        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        guard let startDate = calendar.date(byAdding: .day, value: -(days - 1), to: today) else {
            return []
        }

        let type = HKCategoryType(.sleepAnalysis)
        let predicate = HKQuery.predicateForSamples(withStart: startDate, end: Date())

        let samples: [HKCategorySample] = await withCheckedContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: type,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: nil
            ) { _, samples, _ in
                continuation.resume(returning: (samples as? [HKCategorySample]) ?? [])
            }
            self.store.execute(query)
        }

        // Group asleep duration by the day each sample ended (the night it belongs to).
        var secondsByDay: [Date: Double] = [:]
        for sample in samples where sample.value != HKCategoryValueSleepAnalysis.inBed.rawValue {
            let day = calendar.startOfDay(for: sample.endDate)
            secondsByDay[day, default: 0] += sample.endDate.timeIntervalSince(sample.startDate)
        }

        // Always return exactly `days` points, in order, even for days with no data.
        return (0..<days).compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: startDate) else {
                return nil
            }
            return HealthDataPoint(date: day, value: (secondsByDay[day] ?? 0) / 3600, label: "h")
        }
    }

    // MARK: - Private helpers (historical)

    private enum DailyStatistic {
        case sum
        case average
    }

    private func fetchDailyQuantityHistory(
        type: HKQuantityType,
        unit: HKUnit,
        statistic: DailyStatistic,
        days: Int,
        label: String
    ) async -> [HealthDataPoint] {
        guard days > 0, HKHealthStore.isHealthDataAvailable() else { return [] }

        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        guard
            let startDate = calendar.date(byAdding: .day, value: -(days - 1), to: today),
            let endDate = calendar.date(byAdding: .day, value: 1, to: today)
        else {
            return []
        }

        let predicate = HKQuery.predicateForSamples(withStart: startDate, end: endDate)
        let options: HKStatisticsOptions = statistic == .sum ? .cumulativeSum : .discreteAverage

        return await withCheckedContinuation { continuation in
            let query = HKStatisticsCollectionQuery(
                quantityType: type,
                quantitySamplePredicate: predicate,
                options: options,
                anchorDate: startDate,
                intervalComponents: DateComponents(day: 1)
            )

            query.initialResultsHandler = { _, results, error in
                guard error == nil, let results else {
                    continuation.resume(returning: [])
                    return
                }

                var points: [HealthDataPoint] = []
                results.enumerateStatistics(from: startDate, to: endDate) { stats, _ in
                    let value = statistic == .sum
                        ? (stats.sumQuantity()?.doubleValue(for: unit) ?? 0)
                        : (stats.averageQuantity()?.doubleValue(for: unit) ?? 0)
                    points.append(HealthDataPoint(date: stats.startDate, value: value, label: label))
                }
                continuation.resume(returning: points)
            }

            self.store.execute(query)
        }
    }

    // MARK: - Private helpers

    private func fetchSum(type: HKQuantityType,
                          predicate: NSPredicate,
                          unit: HKUnit) async -> Double {
        await withCheckedContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: type,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum,
            ) { _, result, _ in
                continuation.resume(returning: result?.sumQuantity()?.doubleValue(for: unit) ?? 0)
            }
            self.store.execute(query)
        }
    }
    
    private func fetchMostRecent(type: HKQuantityType, unit: HKUnit) async -> Double {
        await withCheckedContinuation { continuation in
                let sort = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)
            let query = HKSampleQuery(
                sampleType: type,
                predicate: nil,
                limit: 1,
                sortDescriptors: [sort]
            ) { _, samples, _ in
                let value = (samples?.first as? HKQuantitySample)?
                    .quantity.doubleValue(for: unit) ?? 0
                continuation.resume(returning: value)
            }
            self.store.execute(query)
        }
    }
}

// MARK: Errors

enum HealthKitError: LocalizedError {
    case notAvailable
    
    var errorDescription: String? {
        switch self {
        case .notAvailable:
            return "HealthKit is not available on this device."
        }
    }
}
