import SwiftUI

/// Precio de coste de cada producto y modelo, para calcular la facturación neta.
struct PreciosCosteView: View {
    @EnvironmentObject var store: Store
    @AppStorage("ocultarEuros") private var ocultar = false
    @State private var textos: [String: String] = [:]
    @State private var busqueda = ""
    @FocusState private var enfocado: String?

    private func clave(_ p: Producto, _ m: Modelo) -> String { p.id + "|" + m.id }

    private var lista: [Producto] {
        let q = Fmt.slug(busqueda)
        if busqueda.trimmingCharacters(in: .whitespaces).isEmpty { return store.productos }
        return store.productos.filter { Fmt.slug($0.nombre + " " + $0.modelos.map(\.nombre).joined(separator: " ")).contains(q) }
    }

    var body: some View {
        let total = store.productos.reduce(0) { $0 + $1.modelos.count }
        let conCoste = store.productos.reduce(0) { $0 + $1.modelos.filter { $0.coste != nil }.count }
        List {
            Section {
                LabeledContent("Modelos con coste", value: "\(conCoste) de \(total)")
            } footer: {
                Text("Escribe lo que te cuesta hacer cada unidad (materiales). También se rellena solo al guardar un patrón en la calculadora. Las ventas nuevas guardan el coste que tenía el producto ese día.")
            }
            .listRowBackground(Color.tarjeta)

            ForEach(lista) { p in
                Section(p.nombre) {
                    ForEach(p.modelos) { m in fila(p, m) }
                }
                .listRowBackground(Color.tarjeta)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.fondo.ignoresSafeArea())
        .searchable(text: $busqueda, prompt: "Buscar producto")
        .navigationTitle("Precios de coste")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Hecho") { enfocado = nil; guardarTodo() }
            }
        }
        .onAppear {
            var t: [String: String] = [:]
            for p in store.productos {
                for m in p.modelos { t[clave(p, m)] = m.coste.map(numero) ?? "" }
            }
            textos = t
        }
        .onChange(of: enfocado) { _ in guardarTodo() }
        .onDisappear { guardarTodo() }
    }

    private func fila(_ p: Producto, _ m: Modelo) -> some View {
        let k = clave(p, m)
        let coste = Fmt.numero(textos[k] ?? "")
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(m.nombre.isEmpty ? "Único" : m.nombre).foregroundColor(.tinta)
                Spacer()
                TextField("coste", text: Binding(get: { textos[k] ?? "" }, set: { textos[k] = $0 }))
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 80)
                    .focused($enfocado, equals: k)
                Text("€").foregroundColor(.suave)
            }
            HStack {
                Text("Se vende a \(dinero(m.precio, oculto: ocultar))")
                if let c = coste, !ocultar {
                    let g = m.precio - c
                    Text("· te quedan \(Fmt.eur(g))")
                        .foregroundColor(g < 0 ? .red : .suave)
                    if m.precio > 0 {
                        Text("(\(Int((g / m.precio * 100).rounded())) %)")
                    }
                }
            }
            .font(.footnote).foregroundColor(.suave)
        }
        .padding(.vertical, 2)
    }

    private func guardarTodo() {
        var cambiado = false
        for i in store.productos.indices {
            for j in store.productos[i].modelos.indices {
                let p = store.productos[i], m = p.modelos[j]
                guard let t = textos[clave(p, m)] else { continue }
                let nuevo = t.trimmingCharacters(in: .whitespaces).isEmpty ? nil : Fmt.numero(t)
                if nuevo != m.coste {
                    store.productos[i].modelos[j].coste = nuevo
                    cambiado = true
                }
            }
        }
        if cambiado { store.guardar() }
    }
}
