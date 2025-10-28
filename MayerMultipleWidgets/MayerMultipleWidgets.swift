import WidgetKit
import SwiftUI
import Foundation

// MARK: - Timeline Entry
struct CryptoEntry: TimelineEntry {
    let date: Date
    let state: CryptoState
}

// MARK: - Provider
struct Provider: TimelineProvider {
    private let userDefaults = UserDefaults(suiteName: "group.com.peitx0.MayerMultiple")
    private let cacheKey = "cachedData"
    private let staleInterval: TimeInterval = 900  // 15 minutes
    private let service = CryptoService()

    private func loadStateFromCache() -> CryptoState? {
        guard let cachedString = userDefaults?.string(forKey: cacheKey),
              let data = cachedString.data(using: .utf8),
              let state = try? JSONDecoder().decode(CryptoState.self, from: data) else {
            return nil
        }
        return state
    }

    private func saveStateToCache(_ state: CryptoState) {
        if let encoded = try? JSONEncoder().encode(state),
           let jsonString = String(data: encoded, encoding: .utf8) {
            userDefaults?.set(jsonString, forKey: cacheKey)
        }
    }

    private func isStale(_ state: CryptoState) -> Bool {
        guard let lastUpdated = state.lastUpdated else { return true }
        return Date().timeIntervalSince(lastUpdated) > staleInterval
    }

    func placeholder(in context: Context) -> CryptoEntry {
        let defaultState: CryptoState = CryptoState()
        return CryptoEntry(date: Date(), state: defaultState)
    }

    func getSnapshot(in context: Context, completion: @escaping (CryptoEntry) -> ()) {
        Task {
            let state: CryptoState
            if let cached = loadStateFromCache(), !isStale(cached) {
                state = cached
            } else {
                state = await fetchState()
            }
            let entry = CryptoEntry(date: Date(), state: state)
            completion(entry)
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<CryptoEntry>) -> ()) {
        Task {
            let currentDate = Date()
            let state: CryptoState
            if let cached = loadStateFromCache(), !isStale(cached) {
                state = cached
                print("Widget: Using cached state (last updated: \(cached.lastUpdated?.description ?? "nil"))")
            } else {
                state = await fetchState()
                print("Widget: Fetched fresh state")
            }
            let entry = CryptoEntry(date: currentDate, state: state)
            let nextUpdate = Calendar.current.date(byAdding: .minute, value: 15, to: currentDate)!
            let timeline = Timeline(entries: [entry], policy: .after(nextUpdate))
            completion(timeline)
        }
    }

    private func fetchState() async -> CryptoState {
        var btcUSD: Double = 0.0
        var btcBRL: Double = 0.0
        var mayerMultiple: Double = 0.0
        var recommendation: String = "N/A"
        let now = Date()

        do {
            async let priceTask = service.fetchCurrentPrice()
            async let historicalTask = service.fetchHistoricalData()

            let currentPriceData = try await priceTask
            let historicalData = try await historicalTask

            btcUSD = currentPriceData.bitcoin["usd"] ?? 0.0
            btcBRL = currentPriceData.bitcoin["brl"] ?? 0.0

            let prices = historicalData.prices.map { $0[1] }
            guard !prices.isEmpty else { throw URLError(.cannotParseResponse) }
            let movingAverage = prices.reduce(0, +) / Double(prices.count)

            guard movingAverage > 0 else { throw URLError(.cannotParseResponse) }
            mayerMultiple = btcUSD / movingAverage

            if mayerMultiple < 1.0 {
                recommendation = "BUY"
            } else if mayerMultiple > 2.4 {
                recommendation = "SELL"
            } else {
                recommendation = "HODL"
            }

        } catch {
            print("Widget fetch error: \(error)")
        }

        let newState = CryptoState(btcUSD: btcUSD, btcBRL: btcBRL, mayerMultiple: mayerMultiple, recommendation: recommendation, lastUpdated: now)
        saveStateToCache(newState)
        return newState
    }
}

// MARK: - Widget Background Wrappers
struct WidgetBackground<Content: View>: View {
    @ViewBuilder let content: () -> Content
    var body: some View {
        content()
            .padding()
            .containerBackground(for: .widget) { Color.clear }
            .cornerRadius(16)
    }
}

struct LockWidgetBackground<Content: View>: View {
    @ViewBuilder let content: () -> Content
    var body: some View {
        content()
            .padding(4)  // Prevents text clipping
            .containerBackground(for: .widget) { Color.clear }
            .cornerRadius(8)
    }
}

// MARK: - Lock Screen Circular Widget Views (with fallbacks)
struct LockWidget1View: View {
    let entry: CryptoEntry
    var body: some View {
        LockWidgetBackground {
            VStack(spacing: 2) {
                Text(entry.state.mayerMultiple == 0.0 ? "—" : String(format: "%.2f", entry.state.mayerMultiple))
                    .font(.system(size: 18, weight: .bold))
            }
        }
    }
}

struct LockWidget2View: View {
    let entry: CryptoEntry
    var body: some View {
        LockWidgetBackground {
            VStack(spacing: 2) {
                Text(entry.state.recommendation.isEmpty ? "—" : entry.state.recommendation)
                    .font(.system(size: 14, weight: .bold))
            }
        }
    }
}

struct LockWidget3View: View {
    let entry: CryptoEntry
    var body: some View {
        LockWidgetBackground {
            VStack(spacing: 2) {
                Text(entry.state.recommendation.isEmpty ? "—" : entry.state.recommendation)
                    .font(.system(size: 11, weight: .semibold))
                Text(entry.state.mayerMultiple == 0.0 ? "—" : String(format: "%.2f", entry.state.mayerMultiple))
                    .font(.system(size: 13, weight: .bold))
            }
        }
    }
}

// MARK: - Widget Views (with fallbacks)
struct Widget1View: View {
    let entry: CryptoEntry
    var body: some View {
        WidgetBackground {
            VStack {
                Text(entry.state.mayerMultiple == 0.0 ? "—" : String(format: "%.2f", entry.state.mayerMultiple))
                    .font(.system(size: 34, weight: .bold))
                if let lastUpdated = entry.state.lastUpdated {
                    Text(formattedDate(lastUpdated))
                        .font(.caption2)
                        .foregroundColor(.gray)
                }
            }
        }
    }
}

struct Widget2View: View {
    let entry: CryptoEntry
    var body: some View {
        WidgetBackground {
            VStack {
                Text(entry.state.recommendation.isEmpty ? "—" : entry.state.recommendation)
                    .font(.system(size: 30, weight: .bold))
                if let lastUpdated = entry.state.lastUpdated {
                    Text(formattedDate(lastUpdated))
                        .font(.caption2)
                        .foregroundColor(.gray)
                }
            }
        }
    }
}

struct Widget3View: View {
    let entry: CryptoEntry
    var body: some View {
        WidgetBackground {
            VStack {
                Text(entry.state.recommendation.isEmpty ? "—" : entry.state.recommendation)
                    .font(.headline)
                Text(entry.state.mayerMultiple == 0.0 ? "—" : String(format: "%.2f", entry.state.mayerMultiple))
                    .font(.system(size: 28, weight: .bold))
                if let lastUpdated = entry.state.lastUpdated {
                    Text(formattedDate(lastUpdated))
                        .font(.caption2)
                        .foregroundColor(.gray)
                }
            }
        }
    }
}

// MARK: - Widgets
struct Widget1: Widget {
    let kind: String = "Widget1"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            Widget1View(entry: entry)
        }
        .configurationDisplayName("Mayer Multiple")
        .description("Mostra apenas o Mayer Multiple.")
        .supportedFamilies([.systemSmall])
    }
}

struct Widget2: Widget {
    let kind: String = "Widget2"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            Widget2View(entry: entry)
        }
        .configurationDisplayName("Recomendação")
        .description("Mostra apenas a recomendação.")
        .supportedFamilies([.systemSmall])
    }
}

struct Widget3: Widget {
    let kind: String = "Widget3"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            Widget3View(entry: entry)
        }
        .configurationDisplayName("Recomendação + Mayer")
        .description("Mostra recomendação e Mayer Multiple.")
        .supportedFamilies([.systemSmall])
    }
}

// MARK: - Lock Screen Widgets
struct LockWidget1: Widget {
    let kind: String = "LockWidget1"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            LockWidget1View(entry: entry)
        }
        .configurationDisplayName("Mayer Multiple (Lock)")
        .description("Mayer Multiple para Lock Screen.")
        .supportedFamilies([.accessoryCircular])
    }
}

struct LockWidget2: Widget {
    let kind: String = "LockWidget2"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            LockWidget2View(entry: entry)
        }
        .configurationDisplayName("Recomendação (Lock)")
        .description("Recomendação para Lock Screen.")
        .supportedFamilies([.accessoryCircular])
    }
}

struct LockWidget3: Widget {
    let kind: String = "LockWidget3"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            LockWidget3View(entry: entry)
        }
        .configurationDisplayName("Recomendação + Mayer (Lock)")
        .description("Recomendação e Mayer Multiple para Lock Screen.")
        .supportedFamilies([.accessoryCircular])
    }
}

// MARK: - Helper
func formattedDate(_ date: Date) -> String {
    let formatter = DateFormatter()
    formatter.timeZone = TimeZone(identifier: "UTC")
    formatter.dateFormat = "yyyy-MM-dd HH:mm:ss 'UTC'"
    return formatter.string(from: date)
}
