// MARK: - Lock Screen Circular Widget Views

struct LockWidget1View: View {
    let entry: CryptoEntry
    var body: some View {
        LockWidgetBackground {
            VStack(spacing: 2) {
                Text(String(format: "%.2f", entry.state.mayerMultiple))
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
                Text(entry.state.recommendation)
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
                Text(entry.state.recommendation)
                    .font(.system(size: 11, weight: .semibold))
                Text(String(format: "%.2f", entry.state.mayerMultiple))
                    .font(.system(size: 13, weight: .bold))
            }
        }
    }
}
import WidgetKit
import SwiftUI
import Foundation

// MARK: - Modelo de Estado
struct MM_CryptoState: Codable {
    var btcUSD: Double = 0.0
    var btcBRL: Double = 0.0
    var mayerMultiple: Double = 0.0
    var recommendation: String = ""
    var lastUpdated: Date? = nil
}

// MARK: - Timeline Entry
struct CryptoEntry: TimelineEntry {
    let date: Date
    let state: MM_CryptoState
}

// MARK: - Provider
struct Provider: TimelineProvider {
    let userDefaults = UserDefaults(suiteName: "group.com.seuBundleID")
    
    private func loadStateFromUserDefaults() -> MM_CryptoState? {
        if let data = userDefaults?.data(forKey: "cryptoState"),
           let state = try? JSONDecoder().decode(MM_CryptoState.self, from: data) {
            return state
        }
        return nil
    }
    
    func placeholder(in context: Context) -> CryptoEntry {
        if let savedState = loadStateFromUserDefaults() {
            return CryptoEntry(date: Date(), state: savedState)
        } else {
            let semaphore = DispatchSemaphore(value: 0)
            var state = MM_CryptoState()
            Task {
                state = await fetchState()
                semaphore.signal()
            }
            _ = semaphore.wait(timeout: .now() + 2)
            return CryptoEntry(date: Date(), state: state)
        }
    }

    func getSnapshot(in context: Context, completion: @escaping (CryptoEntry) -> ()) {
        if let savedState = loadStateFromUserDefaults() {
            completion(CryptoEntry(date: Date(), state: savedState))
        } else {
            Task {
                let state = await fetchState()
                completion(CryptoEntry(date: Date(), state: state))
            }
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<CryptoEntry>) -> ()) {
        Task {
            let currentDate = Date()
            let state: MM_CryptoState
            if let savedState = loadStateFromUserDefaults() {
                state = savedState
            } else {
                state = await fetchState()
            }
            let entry = CryptoEntry(date: currentDate, state: state)
            let nextUpdate = Calendar.current.date(byAdding: .minute, value: 15, to: currentDate)!
            let timeline = Timeline(entries: [entry], policy: .after(nextUpdate))
            completion(timeline)
        }
    }

    // Busca dados da CoinGecko e calcula Mayer Multiple e recomendação
    private func fetchState() async -> MM_CryptoState {
        // URLs para preço atual e histórico
        let priceURL = URL(string: "https://api.coingecko.com/api/v3/simple/price?ids=bitcoin&vs_currencies=usd,brl")!
        let historyURL = URL(string: "https://api.coingecko.com/api/v3/coins/bitcoin/market_chart?vs_currency=usd&days=200&interval=daily")!

        var btcUSD: Double = 0.0
        var btcBRL: Double = 0.0
        var mayerMultiple: Double = 0.0
        var recommendation: String = ""
        let now = Date()

        do {
            // Preço atual
            let (priceData, _) = try await URLSession.shared.data(from: priceURL)
            if let priceJson = try? JSONSerialization.jsonObject(with: priceData) as? [String: Any],
               let bitcoin = priceJson["bitcoin"] as? [String: Any] {
                btcUSD = (bitcoin["usd"] as? Double) ?? 0.0
                btcBRL = (bitcoin["brl"] as? Double) ?? 0.0
            }

            // Histórico de 200 dias
            let (historyData, _) = try await URLSession.shared.data(from: historyURL)
            if let historyJson = try? JSONSerialization.jsonObject(with: historyData) as? [String: Any],
               let prices = historyJson["prices"] as? [[Any]] {
                // Cada elemento: [timestamp, price]
                let closes: [Double] = prices.compactMap { arr in
                    if arr.count >= 2, let price = arr[1] as? Double { return price }
                    return nil
                }
                if closes.count >= 200 {
                    let sma200 = closes.reduce(0, +) / Double(closes.count)
                    if sma200 > 0 {
                        mayerMultiple = btcUSD / sma200
                    }
                }
            }

            // Recomendações
            switch mayerMultiple {
            case ..<1.0:
                recommendation = "BUY"
            case 1.0..<2.0:
                recommendation = "HODL"
            default:
                recommendation = "SELL"
            }
        } catch {
            // fallback em caso de erro
            btcUSD = 0.0
            btcBRL = 0.0
            mayerMultiple = 0.0
            recommendation = "N/A"
        }

        let state = MM_CryptoState(
            btcUSD: btcUSD,
            btcBRL: btcBRL,
            mayerMultiple: mayerMultiple,
            recommendation: recommendation,
            lastUpdated: now
        )
        
        // Save fetched state to UserDefaults
        if let encoded = try? JSONEncoder().encode(state) {
            userDefaults?.set(encoded, forKey: "cryptoState")
        }
        
        return state
    }
}

// MARK: - Widget Background Wrapper
struct WidgetBackground<Content: View>: View {
    @ViewBuilder let content: () -> Content
    var body: some View {
        content()
            .padding()
            .containerBackground(for: .widget) { Color.clear }
            .cornerRadius(16)
    }
}

// MARK: - Lock Screen Circular Widgets Background Wrapper
struct LockWidgetBackground<Content: View>: View {
    @ViewBuilder let content: () -> Content
    var body: some View {
        content()
            .containerBackground(for: .widget) { Color.clear }
            .cornerRadius(8)
    }
}

// MARK: - Widget Views

struct Widget1View: View {
    let entry: CryptoEntry
    var body: some View {
        WidgetBackground {
            VStack {
                Text(String(format: "%.2f", entry.state.mayerMultiple))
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
                Text(entry.state.recommendation)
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
                Text(entry.state.recommendation)
                    .font(.headline)
                Text(String(format: "%.2f", entry.state.mayerMultiple))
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

// MARK: - Função auxiliar
func formattedDate(_ date: Date) -> String {
    let formatter = DateFormatter()
    formatter.timeZone = TimeZone(identifier: "UTC")
    formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
    return formatter.string(from: date)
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
