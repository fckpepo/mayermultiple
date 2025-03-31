import WidgetKit
import SwiftUI

// Estrutura para a entrada do widget
struct RecommendationEntry: TimelineEntry {
    let date: Date
    let recommendation: String
}

// Provedor de dados para o widget
struct RecommendationProvider: TimelineProvider {
    let suiteName = "group.com.peitx0.MayerMultiple3"
    
    func placeholder(in context: Context) -> RecommendationEntry {
        print("Widget: Providing placeholder")
        return RecommendationEntry(date: Date(), recommendation: "HODL")
    }
    
    func getSnapshot(in context: Context, completion: @escaping (RecommendationEntry) -> ()) {
        print("Widget: Providing snapshot")
        let entry = RecommendationEntry(date: Date(), recommendation: "HODL")
        completion(entry)
    }
    
    func getTimeline(in context: Context, completion: @escaping (Timeline<RecommendationEntry>) -> ()) {
        print("Widget: Providing timeline")
        // Recupera a recomendação do App Group
        let recommendation: String
        if let userDefaults = UserDefaults(suiteName: suiteName),
           let cachedRecommendation = userDefaults.string(forKey: "cachedRecommendation") {
            recommendation = cachedRecommendation
            print("Widget read recommendation from App Group: \(recommendation)")
        } else {
            recommendation = "HODL" // Valor padrão se não houver dados
            print("Widget could not read recommendation, using default: HODL")
        }
        
        // Cria uma entrada com a data atual
        let entry = RecommendationEntry(date: Date(), recommendation: recommendation)
        
        // Define a política de atualização: atualizar a cada 5 minutos para testes
        let nextUpdate = Calendar.current.date(byAdding: .minute, value: 5, to: Date())!
        let timeline = Timeline(entries: [entry], policy: .after(nextUpdate))
        print("Widget: Timeline created with recommendation: \(recommendation), next update: \(nextUpdate)")
        completion(timeline)
    }
}

// Visualização do widget
struct RecommendationWidgetEntryView: View {
    var entry: RecommendationEntry
    
    var body: some View {
        VStack {
            Text(entry.recommendation == "HOLD" ? "HODL" : entry.recommendation)
                .font(.system(size: 20, weight: .bold))
                .foregroundColor(entry.recommendation == "BUY" ? Color(hex: "#00FF00") :
                                 entry.recommendation == "SELL" ? Color(hex: "#FF0000") :
                                 Color(hex: "#FFA500"))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(hex: "#FFFFFF"))
    }
}

// Configuração do widget
@main
struct MayerMultipleWidget: Widget {
    let kind: String = "MayerMultipleWidget"
    
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: RecommendationProvider()) { entry in
            RecommendationWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Mayer Multiple Recommendation")
        .description("Shows the current recommendation: HODL, BUY, or SELL.")
        .supportedFamilies([.systemSmall])
    }
}

// Preview do widget
struct MayerMultipleWidget_Previews: PreviewProvider {
    static var previews: some View {
        RecommendationWidgetEntryView(entry: RecommendationEntry(date: Date(), recommendation: "HODL"))
            .previewContext(WidgetPreviewContext(family: .systemSmall))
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
