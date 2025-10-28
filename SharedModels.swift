import SwiftUI
import Foundation

struct CryptoData: Codable {
    let bitcoin: [String: Double]
}

struct HistoricalData: Codable {
    let prices: [[Double]]
}

struct CryptoState: Codable {
    let btcUSD: Double
    let btcBRL: Double
    let mayerMultiple: Double
    let recommendation: String
    let lastUpdated: Date?

    init(btcUSD: Double = 0.0, btcBRL: Double = 0.0, mayerMultiple: Double = 0.0, recommendation: String = "Loading", lastUpdated: Date? = nil) {
        self.btcUSD = btcUSD
        self.btcBRL = btcBRL
        self.mayerMultiple = mayerMultiple
        self.recommendation = recommendation
        self.lastUpdated = lastUpdated
    }
}

class CryptoService {
    private let session = URLSession.shared
    private let userAgent = "MayerMultiple2/1.0 (iOS)"
    
    func fetchCurrentPrice() async throws -> CryptoData {
        let url = URL(string: "https://api.coingecko.com/api/v3/simple/price?ids=bitcoin&vs_currencies=usd,brl")!
        var request = URLRequest(url: url)
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(CryptoData.self, from: data)
    }
    
    func fetchHistoricalData() async throws -> HistoricalData {
        let url = URL(string: "https://api.coingecko.com/api/v3/coins/bitcoin/market_chart?vs_currency=usd&days=200&interval=daily")!
        var request = URLRequest(url: url)
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(HistoricalData.self, from: data)
    }
}

// Color Extension (if not in another file)
extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3:
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6:
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8:
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (1, 1, 1, 0)
        }
        self.init(.sRGB,
                  red: Double(r) / 255,
                  green: Double(g) / 255,
                  blue: Double(b) / 255,
                  opacity: Double(a) / 255)
    }
}
