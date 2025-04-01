import SwiftUI

struct CryptoData: Codable {
    let bitcoin: [String: Double]
}

struct HistoricalData: Codable {
    let prices: [[Double]]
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

struct ContentView: View {
    @State private var data = CryptoState()
    @State private var isLoading = false
    @State private var errorMessage: String? = nil
    
    // Persistência com AppStorage
    @AppStorage("cachedData", store: UserDefaults(suiteName: "group.com.peitx0.MayerMultiple"))
    private var cachedDataString: String = ""
    
    // Detecta o modo claro/escuro
    @Environment(\.colorScheme) var colorScheme
    
    // Cores armazenadas para evitar recomputação
    @State private var backgroundColor: Color = .white
    @State private var titleColor: Color = .black
    @State private var labelColor: Color = .black
    
    private let service = CryptoService()
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 20) {
                    // Título
                    Text(NSLocalizedString("title.mayer_multiple", comment: "Título do app"))
                        .font(.largeTitle)
                        .fontWeight(.bold)
                        .multilineTextAlignment(.center)
                        .foregroundColor(titleColor)
                        .padding(.top, 60)
                    
                    if let lastUpdated = data.lastUpdated {
                        Text(String(format: NSLocalizedString("label.last_updated", comment: "Data da última atualização"), formattedDate(lastUpdated)))
                            .font(.caption)
                            .foregroundColor(Color(hex: "#B0B0B0"))
                            .padding(.bottom, 50)
                    }
                    
                    // Dados
                    Group {
                        infoBlock(title: NSLocalizedString("label.btc_usd", comment: ""),
                                  value: data.btcUSD == 0.0 ? NSLocalizedString("value.loading", comment: "") : String(format: "$%.0f", data.btcUSD))
                        
                        Divider().background(Color(hex: "#D3D3D3"))
                        
                        infoBlock(title: NSLocalizedString("label.btc_brl", comment: ""),
                                  value: data.btcBRL == 0.0 ? NSLocalizedString("value.loading", comment: "") : String(format: "R$%.0f", data.btcBRL))
                        
                        Divider().background(Color(hex: "#D3D3D3"))
                        
                        infoBlock(title: NSLocalizedString("label.mayer_multiple", comment: ""),
                                  value: data.mayerMultiple == 0.0 ? NSLocalizedString("value.loading", comment: "") : String(format: "%.2f", data.mayerMultiple))
                        
                        Divider().background(Color(hex: "#D3D3D3"))
                        
                        Text(data.recommendation == "HODL" ? NSLocalizedString("recommendation.hodl", comment: "") : data.recommendation)
                            .font(.title2)
                            .foregroundColor(data.recommendation == "BUY" ? Color(hex: "#00FF00") :
                                             data.recommendation == "SELL" ? Color(hex: "#FF0000") : Color(hex: "#FFA500"))
                    }
                    
                    // Mensagem de erro
                    if let errorMessage = errorMessage {
                        Text(errorMessage)
                            .font(.caption)
                            .foregroundColor(Color(hex: "#FF0000"))
                            .padding(.top, 70)
                    }
                }
                .padding()
                .frame(maxWidth: .infinity)
            }
            .background(backgroundColor)
            .refreshable {
                await fetchData()
            }
            .task {
                loadCachedData()
                setColors()
                await fetchData()
            }
            .onChange(of: colorScheme) { _, _ in
                setColors()
            }
        }
    }
    
    func infoBlock(title: String, value: String) -> some View {
        VStack {
            Text(title)
                .font(.headline)
                .foregroundColor(labelColor)
            Text(value)
                .font(.title2)
                .foregroundColor(Color(hex: "#666666"))
        }
    }
    
    func fetchData() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        
        do {
            async let currentPriceTask = service.fetchCurrentPrice()
            async let historicalTask = service.fetchHistoricalData()
            
            let currentPriceData = try await currentPriceTask
            let historicalData = try await historicalTask
            
            let btcUSD = currentPriceData.bitcoin["usd"] ?? 0.0
            let btcBRL = currentPriceData.bitcoin["brl"] ?? 0.0
            
            let prices = historicalData.prices.map { $0[1] }
            guard !prices.isEmpty else { throw URLError(.cannotParseResponse) }
            let movingAverage = prices.reduce(0, +) / Double(prices.count)
            
            let mayerMultiple = btcUSD / movingAverage
            let recommendation: String
            if mayerMultiple < 1.0 {
                recommendation = NSLocalizedString("recommendation.buy", comment: "")
            } else if mayerMultiple > 2.4 {
                recommendation = NSLocalizedString("recommendation.sell", comment: "")
            } else {
                recommendation = NSLocalizedString("recommendation.hodl", comment: "")
            }
            
            let newState = CryptoState(btcUSD: btcUSD, btcBRL: btcBRL, mayerMultiple: mayerMultiple, recommendation: recommendation, lastUpdated: Date())
            
            data = newState
            saveCachedData(newState)
            
        } catch let error as URLError {
            print("Erro de URL: \(error.localizedDescription), código: \(error.code)")
            errorMessage = String(format: NSLocalizedString("error.failed_to_update", comment: ""), formattedDate(data.lastUpdated ?? Date()))
        } catch {
            print("Erro ao buscar dados: \(error)")
            errorMessage = String(format: NSLocalizedString("error.failed_to_update", comment: ""), formattedDate(data.lastUpdated ?? Date()))
        }
    }
    
    func loadCachedData() {
        guard !cachedDataString.isEmpty,
              let decoded = try? JSONDecoder().decode(CryptoState.self, from: Data(cachedDataString.utf8))
        else { return }
        data = decoded
    }
    
    func saveCachedData(_ state: CryptoState) {
        if let encoded = try? JSONEncoder().encode(state),
           let jsonString = String(data: encoded, encoding: .utf8) {
            cachedDataString = jsonString
        }
    }
    
    func formattedDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss 'UTC'"
        return formatter.string(from: date)
    }
    
    func setColors() {
        backgroundColor = colorScheme == .dark ? Color(hex: "#0A0A0A") : Color(hex: "#FFFFFF")
        titleColor = colorScheme == .dark ? Color(hex: "#F3F3F3") : Color(hex: "#000000")
        labelColor = colorScheme == .dark ? Color(hex: "#F3F3F3") : Color(hex: "#000000")
    }
}

// Extensão para suportar cores hexadecimais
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
