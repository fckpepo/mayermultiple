import SwiftUI

struct CryptoData: Codable {
    let bitcoin: [String: Double]
}

struct HistoricalData: Codable {
    let prices: [[Double]]
}

struct ContentView: View {
    @State private var btcUSD: Double = 0.0
    @State private var btcBRL: Double = 0.0
    @State private var mayerMultiple: Double = 0.0
    @State private var recommendation: String = NSLocalizedString("value.loading", comment: "Texto exibido enquanto os dados estão carregando")
    @State private var lastUpdated: Date? = nil
    @State private var isLoading: Bool = false
    @State private var errorMessage: String? = nil
    
    // Variáveis de cache
    @State private var cachedBtcUSD: Double = 0.0
    @State private var cachedBtcBRL: Double = 0.0
    @State private var cachedMayerMultiple: Double = 0.0
    @State private var cachedRecommendation: String = NSLocalizedString("value.loading", comment: "Texto exibido enquanto os dados estão carregando")
    @State private var cachedLastUpdated: Date? = nil
    
    // Detecta o modo claro/escuro
    @Environment(\.colorScheme) var colorScheme
    
    // Cores dinâmicas
    var backgroundColor: Color {
        colorScheme == .dark ? Color(hex: "#0A0A0A") : Color(hex: "#FFFFFF")
    }
    
    var titleColor: Color {
        colorScheme == .dark ? Color(hex: "#F3F3F3") : Color(hex: "#000000")
    }
    
    var labelColor: Color {
        colorScheme == .dark ? Color(hex: "#F3F3F3") : Color(hex: "#000000")
    }
    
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
                    
                    if let cachedLastUpdated = cachedLastUpdated {
                        Text(String(format: NSLocalizedString("label.last_updated", comment: "Data da última atualização"), formattedDate(cachedLastUpdated)))
                            .font(.caption)
                            .foregroundColor(Color(hex: "#B0B0B0"))
                            .padding(.top, 0)
                            .padding(.bottom, 50)
                    }
                    
                    // Dados
                    Group {
                        Text(NSLocalizedString("label.btc_usd", comment: "Rótulo para preço em USD"))
                            .font(.headline)
                            .foregroundColor(labelColor)
                        Text(btcUSD == 0.0 ? NSLocalizedString("value.loading", comment: "Texto exibido enquanto os dados estão carregando") : String(format: "$%.0f", btcUSD))
                            .font(.title2)
                            .foregroundColor(Color(hex: "#666666"))
                        
                        Divider()
                            .background(Color(hex: "#D3D3D3"))
                        
                        Text(NSLocalizedString("label.btc_brl", comment: "Rótulo para preço em BRL"))
                            .font(.headline)
                            .foregroundColor(labelColor)
                        Text(btcBRL == 0.0 ? NSLocalizedString("value.loading", comment: "Texto exibido enquanto os dados estão carregando") : String(format: "R$%.0f", btcBRL))
                            .font(.title2)
                            .foregroundColor(Color(hex: "#666666"))
                        
                        Divider()
                            .background(Color(hex: "#D3D3D3"))
                        
                        Text(NSLocalizedString("label.mayer_multiple", comment: "Rótulo para Mayer Multiple"))
                            .font(.headline)
                            .foregroundColor(labelColor)
                        Text(mayerMultiple == 0.0 ? NSLocalizedString("value.loading", comment: "Texto exibido enquanto os dados estão carregando") : String(format: "%.2f", mayerMultiple))
                            .font(.title2)
                            .foregroundColor(Color(hex: "#666666"))
                        
                        Divider()
                            .background(Color(hex: "#D3D3D3"))
                        
                        Text(recommendation == "HOLD" ? NSLocalizedString("recommendation.hodl", comment: "Recomendação HODL") : recommendation)
                            .font(.title2)
                            .foregroundColor(recommendation == "BUY" ? Color(hex: "#00FF00") : recommendation == "SELL" ? Color(hex: "#FF0000") : Color(hex: "#FFA500"))
                    }
                    
                    // Mensagem de erro, se houver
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
                await fetchData()
            }
        }
    }
    
    func fetchData() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        
        do {
            let currentPriceURL = URL(string: "https://api.coingecko.com/api/v3/simple/price?ids=bitcoin&vs_currencies=usd,brl")!
            var request = URLRequest(url: currentPriceURL)
            request.setValue("MayerMultiple2/1.0 (iOS)", forHTTPHeaderField: "User-Agent")
            let (currentPriceData, urlResponse) = try await URLSession.shared.data(for: request)
            
            guard let httpResponse = urlResponse as? HTTPURLResponse, httpResponse.statusCode == 200 else {
                throw URLError(.badServerResponse)
            }
            
            let currentPriceDataDecoded = try JSONDecoder().decode(CryptoData.self, from: currentPriceData)
            btcUSD = currentPriceDataDecoded.bitcoin["usd"] ?? 0.0
            btcBRL = currentPriceDataDecoded.bitcoin["brl"] ?? 0.0
            
            let historicalPriceURL = URL(string: "https://api.coingecko.com/api/v3/coins/bitcoin/market_chart?vs_currency=usd&days=200&interval=daily")!
            var historicalRequest = URLRequest(url: historicalPriceURL)
            historicalRequest.setValue("MayerMultiple2/1.0 (iOS)", forHTTPHeaderField: "User-Agent")
            let (historicalData, historicalUrlResponse) = try await URLSession.shared.data(for: historicalRequest)
            
            guard let historicalHttpResponse = historicalUrlResponse as? HTTPURLResponse, historicalHttpResponse.statusCode == 200 else {
                throw URLError(.badServerResponse)
            }
            
            let historicalDataDecoded = try JSONDecoder().decode(HistoricalData.self, from: historicalData)
            let prices = historicalDataDecoded.prices.map { $0[1] }
            guard !prices.isEmpty else { throw URLError(.cannotParseResponse) }
            let movingAverage = prices.reduce(0, +) / Double(prices.count)
            
            mayerMultiple = btcUSD / movingAverage
            recommendation = mayerMultiple < 1.0 ? NSLocalizedString("recommendation.buy", comment: "Recomendação BUY") : mayerMultiple > 2.4 ? NSLocalizedString("recommendation.sell", comment: "Recomendação SELL") : NSLocalizedString("recommendation.hodl", comment: "Recomendação HODL")
            lastUpdated = Date()
            
            // Atualiza o cache
            cachedBtcUSD = btcUSD
            cachedBtcBRL = btcBRL
            cachedMayerMultiple = mayerMultiple
            cachedRecommendation = recommendation
            cachedLastUpdated = lastUpdated
        } catch let error as URLError {
            print("Erro de URL: \(error.localizedDescription), código: \(error.code)")
            errorMessage = String(format: NSLocalizedString("error.failed_to_update", comment: "Mensagem de erro ao falhar na atualização"), formattedDate(cachedLastUpdated ?? Date()))
        } catch {
            print("Erro ao buscar dados: \(error)")
            errorMessage = String(format: NSLocalizedString("error.failed_to_update", comment: "Mensagem de erro ao falhar na atualização"), formattedDate(cachedLastUpdated ?? Date()))
        }
    }
    
    func formattedDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss 'UTC'"
        return formatter.string(from: date)
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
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
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (1, 1, 1, 0)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}
