import SwiftUI

@main
struct CucadinasApp: App {
    @StateObject private var store = Store()

    var body: some Scene {
        WindowGroup {
            TabView {
                VenderView()
                    .tabItem { Label("Vender", systemImage: "bag") }
                StockView()
                    .tabItem { Label("Stock", systemImage: "shippingbox") }
                ResumenView()
                    .tabItem { Label("Resumen", systemImage: "chart.bar") }
                MaterialesView()
                    .tabItem { Label("Materiales", systemImage: "scissors") }
                CalendarioView()
                    .tabItem { Label("Calendario", systemImage: "calendar") }
            }
            .tint(.teja)
            .environmentObject(store)
            .alert("Aviso", isPresented: Binding(get: { store.error != nil }, set: { if !$0 { store.error = nil } })) {
                Button("Vale", role: .cancel) {}
            } message: {
                Text(store.error ?? "")
            }
        }
    }
}
