import SwiftUI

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
    
    // NEW: Converter state
    @State private var showingConverter = false
    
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
                        
                        Text(data.recommendation == "Loading" ? NSLocalizedString("value.loading", comment: "") :
                             (data.recommendation == "HODL" ? NSLocalizedString("recommendation.hodl", comment: "") : data.recommendation))
                            .font(.title2)
                            .foregroundColor(data.recommendation == "Loading" ? Color(hex: "#666666") :
                                             data.recommendation == "BUY" ? Color(hex: "#00FF00") :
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
            // NEW: Converter Button at Bottom-Right
            .overlay(alignment: .bottomTrailing) {
                Button(action: { showingConverter = true }) {
                    Image(systemName: "arrow.left.arrow.right.circle.fill")
                        .font(.system(size: 24))
                        .foregroundColor(labelColor)
                        .padding()
                        .background(Circle().fill(Color(hex: "#F0F0F0")))
                        .shadow(radius: 2)
                }
                .padding(.trailing, 20)
                .padding(.bottom, 20)
                .buttonStyle(PlainButtonStyle())  // Avoid default button padding
            }
            // NEW: Converter Sheet
            .sheet(isPresented: $showingConverter) {
                ConverterSheet(data: data)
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

// NEW: Converter Enum and Sheet
enum ConverterCurrency: String, CaseIterable, Identifiable {
    case brl = "BRL"
    case usd = "USD"
    case btc = "BTC"
    
    var id: String { rawValue }
    var localizedName: String {
        switch self {
        case .brl: return NSLocalizedString("converter.currency.brl", comment: "Brazilian Real")
        case .usd: return NSLocalizedString("converter.currency.usd", comment: "US Dollar")
        case .btc: return NSLocalizedString("converter.currency.btc", comment: "Bitcoin")
        }
    }
    var symbol: String {
        switch self {
        case .brl: return "R$"
        case .usd: return "$"
        case .btc: return "₿"
        }
    }
}

struct ConverterSheet: View {
    let data: CryptoState
    @Environment(\.dismiss) private var dismiss
    @State private var inputAmount: String = ""
    @State private var selectedCurrency: ConverterCurrency = .usd  // Default to USD
    
    @Environment(\.colorScheme) var colorScheme
    @State private var sheetBackground: Color = .white
    @State private var textColor: Color = .black
    
    // NEW: Formatter for locale-aware parsing (handles "," or ".")
    private let numberFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = .current  // Uses device locale (e.g., "," in Brazil)
        formatter.maximumFractionDigits = 8  // For BTC precision
        return formatter
    }()
    
    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                Text(NSLocalizedString("converter.title", comment: "Currency Converter"))
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundColor(textColor)
                
                // Input Section
                VStack(alignment: .leading, spacing: 10) {
                    Text(NSLocalizedString("converter.input_label", comment: "Enter Amount"))
                        .font(.headline)
                        .foregroundColor(textColor)
                    
                    HStack {
                        Text(selectedCurrency.symbol)
                            .font(.title2)
                            .foregroundColor(textColor)
                        TextField("", text: $inputAmount)
                            .keyboardType(.decimalPad)
                            .font(.title2)
                            .multilineTextAlignment(.trailing)
                            .foregroundColor(textColor)
                            .onChange(of: inputAmount) { oldValue, newValue in
                                // Filter to valid numbers only (prevents invalid chars)
                                let filtered = newValue.filter { "0123456789.,".contains($0) }
                                if filtered != newValue {
                                    inputAmount = filtered
                                }
                                // Make positive
                                if let value = parsedInput, value < 0 {
                                    inputAmount = String(value * -1)
                                }
                            }
                    }
                    .padding()
                    .background(Color.gray.opacity(0.1))
                    .cornerRadius(8)
                }
                
                // Currency Picker
                Picker("Currency", selection: $selectedCurrency) {
                    ForEach(ConverterCurrency.allCases) { currency in
                        Text(currency.localizedName).tag(currency)
                    }
                }
                .pickerStyle(SegmentedPickerStyle())
                .padding(.horizontal)
                
                // Conversions (only if input valid and rates loaded)
                if let input = parsedInput, input > 0,
                   data.btcUSD > 0, data.btcBRL > 0 {
                    VStack(spacing: 12) {
                        conversionRow(currency: .brl, amount: convert(amount: input, from: selectedCurrency, to: .brl))
                        conversionRow(currency: .usd, amount: convert(amount: input, from: selectedCurrency, to: .usd))
                        conversionRow(currency: .btc, amount: convert(amount: input, from: selectedCurrency, to: .btc))
                    }
                    .padding()
                    .background(Color.gray.opacity(0.05))
                    .cornerRadius(8)
                } else {
                    Text(NSLocalizedString("converter.loading", comment: "Loading rates..."))
                        .font(.caption)
                        .foregroundColor(.gray)
                }
                
                Spacer()
            }
            .padding()
            .background(sheetBackground)
            .onAppear {
                setColors()
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(NSLocalizedString("common.done", comment: "Done")) { dismiss() }
                        .foregroundColor(textColor)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
    
    // NEW: Locale-aware parsing
    private var parsedInput: Double? {
        if let number = numberFormatter.number(from: inputAmount) {
            return number.doubleValue
        }
        return nil
    }
    
    private func setColors() {
        sheetBackground = colorScheme == .dark ? Color(hex: "#0A0A0A") : Color(hex: "#FFFFFF")
        textColor = colorScheme == .dark ? Color(hex: "#F3F3F3") : Color(hex: "#000000")
    }
    
    // NEW: General conversion func (fixes BTC input bug)
    private func convert(amount: Double, from source: ConverterCurrency, to target: ConverterCurrency) -> Double {
        if source == target { return amount }
        
        switch (source, target) {
        case (.btc, .usd): return amount * data.btcUSD
        case (.btc, .brl): return amount * data.btcBRL
        case (.usd, .btc): return amount / data.btcUSD
        case (.usd, .brl): return amount * (data.btcBRL / data.btcUSD)
        case (.brl, .btc): return amount / data.btcBRL
        case (.brl, .usd): return amount * (data.btcUSD / data.btcBRL)
        default: return 0.0  // Fallback
        }
    }
    
    private func conversionRow(currency: ConverterCurrency, amount: Double) -> some View {
        let isInput = currency == selectedCurrency
        return HStack {
            VStack(alignment: .leading) {
                Text(currency.localizedName)
                    .font(.headline)
                    .foregroundColor(textColor)
                Text(currency.rawValue)
                    .font(.caption)
                    .foregroundColor(.gray)
            }
            Spacer()
            Text(formattedAmount(amount, for: currency))
                .font(.title2)
                .fontWeight(isInput ? .bold : .semibold)
                .foregroundColor(isInput ? textColor : textColor.opacity(0.8))
        }
    }
    
    private func formattedAmount(_ amount: Double, for currency: ConverterCurrency) -> String {
        let formatter: NumberFormatter
        switch currency {
        case .btc:
            formatter = NumberFormatter()
            formatter.numberStyle = .decimal
            formatter.maximumFractionDigits = 8
            formatter.minimumFractionDigits = amount < 1 ? 8 : 4
        case .usd:
            formatter = NumberFormatter()
            formatter.numberStyle = .currency
            formatter.currencyCode = "USD"
            formatter.maximumFractionDigits = 2
        case .brl:
            formatter = NumberFormatter()
            formatter.numberStyle = .currency
            formatter.currencyCode = "BRL"
            formatter.maximumFractionDigits = 2
        }
        return formatter.string(for: amount) ?? "N/A"
    }
}
