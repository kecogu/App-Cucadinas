import SwiftUI
import UniformTypeIdentifiers

enum FiltroStock: String, CaseIterable, Identifiable {
    case todo = "Todo", agotado = "Agotado", pocos = "1 o 2", hay = "Con stock"
    var id: String { rawValue }
    func etiqueta(_ n: Int) -> String {
        switch self {
        case .todo: return ""
        case .agotado: return n == 1 ? "1 agotado" : "\(n) agotados"
        case .pocos: return n == 1 ? "1 con poco" : "\(n) con poco"
        case .hay: return n == 1 ? "1 modelo" : "\(n) modelos"
        }
    }
    func cumple(_ q: Int?) -> Bool {
        switch self {
        case .todo: return true
        case .agotado: return q != nil && q! <= 0
        case .pocos: return q != nil && q! > 0 && q! <= 2
        case .hay: return q != nil && q! > 0
        }
    }
}

struct StockView: View {
    @EnvironmentObject var store: Store
    @State private var busqueda = ""
    @State private var filtro: FiltroStock = .todo
    @State private var editando: Producto?
    @State private var fabricando: Producto?
    @State private var restaurando = false
    @State private var confirmarRestaurar: URL?
    @State private var aviso: String?
    @State private var verArchivados = false

    private var lista: [Producto] {
        let q = Fmt.slug(busqueda)
        let vacio = busqueda.trimmingCharacters(in: .whitespaces).isEmpty
        return store.productos.filter { p in
            !p.estaArchivado &&
            (vacio || Fmt.slug(p.nombre + " " + p.modelos.map(\.nombre).joined(separator: " ")).contains(q))
            && (filtro == .todo || p.modelos.contains { filtro.cumple(store.quedan(p, $0)) })
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink {
                        IdeasView()
                    } label: {
                        HStack {
                            Label("Ideas de productos", systemImage: "lightbulb")
                                .fontWeight(.semibold).foregroundColor(.tinta)
                            Spacer()
                            let n = store.ideas.filter { $0.estado == "Idea" || $0.estado == "Probando" }.count
                            if n > 0 { Text("\(n)").foregroundColor(.suave) }
                        }
                    }
                }
                .listRowBackground(Color.tarjeta)
                Section {
                    Picker("Filtro", selection: $filtro) {
                        ForEach(FiltroStock.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                }
                ForEach(lista) { p in
                    grupo(p)
                }
                let archivados = store.productos.filter(\.estaArchivado)
                if !archivados.isEmpty {
                    Section {
                        DisclosureGroup(isExpanded: $verArchivados) {
                            ForEach(archivados) { p in
                                HStack {
                                    Text(p.nombre).foregroundColor(.suave)
                                    Spacer()
                                    Button("Recuperar") { store.archivar(p.id, false) }
                                        .buttonStyle(.bordered)
                                        .font(.subheadline.weight(.bold))
                                }
                            }
                        } label: {
                            Label("Archivados (\(archivados.count))", systemImage: "archivebox")
                                .foregroundColor(.tinta)
                        }
                    } footer: {
                        Text("Los productos archivados no salen en Vender, pero sus ventas siguen contando en el Resumen.")
                    }
                    .listRowBackground(Color.tarjeta)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.fondo.ignoresSafeArea())
            .searchable(text: $busqueda, prompt: "Buscar en el stock")
            .navigationTitle("Stock")
            .toolbar { barra }
            .sheet(item: $editando) { p in EditarProducto(original: p).environmentObject(store) }
            .sheet(item: $fabricando) { p in FabricadasSheet(producto: p).environmentObject(store) }
            .fileImporter(isPresented: $restaurando, allowedContentTypes: [.json]) { r in
                if case .success(let u) = r { confirmarRestaurar = u }
            }
            .confirmationDialog("¿Restaurar esta copia?", isPresented: Binding(get: { confirmarRestaurar != nil }, set: { if !$0 { confirmarRestaurar = nil } }), titleVisibility: .visible) {
                Button("Restaurar y reemplazar todo", role: .destructive) {
                    if let u = confirmarRestaurar { aviso = store.restaurar(desde: u) ? "Copia restaurada." : "Ese archivo no es una copia de Cucadinas." }
                    confirmarRestaurar = nil
                }
                Button("Cancelar", role: .cancel) { confirmarRestaurar = nil }
            } message: {
                Text("Se sustituirán todos los productos, mercados y ventas de la app por los de la copia.")
            }
            .alert(aviso ?? "", isPresented: Binding(get: { aviso != nil }, set: { if !$0 { aviso = nil } })) {
                Button("Vale", role: .cancel) {}
            }
        }
    }

    private func grupo(_ p: Producto) -> some View {
                    DisclosureGroup {
                        ForEach(p.modelos.filter { filtro.cumple(store.quedan(p, $0)) }) { m in
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(m.nombre.isEmpty ? "sin modelo" : m.nombre).foregroundColor(.tinta)
                                    Text(Fmt.eur(m.precio)).font(.footnote).foregroundColor(.suave)
                                }
                                Spacer()
                                Insignia(quedan: store.quedan(p, m))
                                Button("+1") { store.sumarFabricadas(p.id, m.id, 1) }
                                    .buttonStyle(.bordered)
                                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                                    .accessibilityLabel("Sumar una fabricada de \(m.nombre)")
                            }
                        }
                        HStack {
                            Button("Sumar fabricadas…") { fabricando = p }.buttonStyle(.bordered)
                            Spacer()
                            Button { store.archivar(p.id, true) } label: { Image(systemName: "archivebox") }
                                .buttonStyle(.bordered)
                                .accessibilityLabel("Archivar \(p.nombre)")
                            Button("Editar") { editando = p }.buttonStyle(.bordered)
                        }
                        .font(.subheadline.weight(.bold))
                    } label: {
                        HStack {
                            Text(p.nombre).fontWeight(.bold).foregroundColor(.tinta)
                            Spacer()
                            if filtro == .todo {
                                Insignia(quedan: store.totalQuedan(p))
                            } else {
                                let n = p.modelos.filter { filtro.cumple(store.quedan(p, $0)) }.count
                                Text(filtro.etiqueta(n))
                                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                                    .foregroundColor(.tinta)
                                    .padding(.horizontal, 10).padding(.vertical, 4)
                                    .background(Capsule().fill(filtro == .agotado ? Color.agotadoBg : filtro == .pocos ? Color.pocoBg : Color.okBg))
                            }
                        }
                    }
                    .listRowBackground(Color.tarjeta)
                    .swipeActions {
                        Button { store.archivar(p.id, true) } label: { Label("Archivar", systemImage: "archivebox") }
                            .tint(.azul)
                    }
    }

    @ToolbarContentBuilder
    private var barra: some ToolbarContent {
                ToolbarItem(placement: .navigationBarLeading) {
                    Menu {
                        if let u = store.exportarCopia() {
                            ShareLink(item: u) { Label("Guardar copia de seguridad", systemImage: "square.and.arrow.up") }
                        }
                        Button { restaurando = true } label: { Label("Restaurar copia…", systemImage: "arrow.counterclockwise") }
                        Divider()
                        ShareLink(items: store.exportarCSV()) { Label("Exportar a Excel (CSV)", systemImage: "tablecells") }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        editando = Producto(id: "", nombre: "", orden: (store.productos.map(\.orden).max() ?? 0) + 1,
                                            modelos: [Modelo(id: "", nombre: "", precio: 0, stock: 0)])
                    } label: { Label("Producto", systemImage: "plus") }
                }
    }
}

struct FabricadasSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let producto: Producto
    @State private var modeloId = ""
    @State private var n = 1

    var body: some View {
        NavigationStack {
            Form {
                if producto.modelos.count > 1 {
                    Picker("Modelo", selection: $modeloId) {
                        Text("Elige…").tag("")
                        ForEach(producto.modelos) { m in
                            Text(m.nombre.isEmpty ? "sin modelo" : m.nombre).tag(m.id)
                        }
                    }
                }
                Stepper("Cosidas: \(n)", value: $n, in: 1...200)
                Button("Sumar \(n)") {
                    store.sumarFabricadas(producto.id, modeloId, n)
                    dismiss()
                }
                .fontWeight(.bold)
                .disabled(modeloId.isEmpty)
            }
            .navigationTitle(producto.nombre)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cerrar") { dismiss() } } }
            .onAppear { if producto.modelos.count == 1 { modeloId = producto.modelos[0].id } }
        }
    }
}

struct FilaEdicion: Identifiable {
    var id: String          // id del modelo ("" si es nuevo)
    var clave = UUID()
    var nombre: String
    var precio: String
    var queda: String
}

struct EditarProducto: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let original: Producto
    @State private var nombre = ""
    @State private var filas: [FilaEdicion] = []

    private var esNuevo: Bool { original.id.isEmpty }

    var body: some View {
        NavigationStack {
            Form {
                Section("Nombre") {
                    TextField("Nombre del producto", text: $nombre)
                }
                Section {
                    ForEach($filas, id: \.clave) { $f in
                        VStack(alignment: .leading, spacing: 6) {
                            TextField("Modelo (vacío = sin modelo)", text: $f.nombre)
                            HStack {
                                TextField("Precio €", text: $f.precio).keyboardType(.decimalPad)
                                Divider()
                                TextField("Queda (vacío = sin contar)", text: $f.queda).keyboardType(.numberPad)
                            }
                            .font(.subheadline)
                        }
                    }
                    .onDelete { filas.remove(atOffsets: $0) }
                    Button { filas.append(FilaEdicion(id: "", nombre: "", precio: filas.last?.precio ?? "", queda: "0")) } label: {
                        Label("Añadir modelo", systemImage: "plus")
                    }
                } header: {
                    Text("Modelos o telas")
                } footer: {
                    Text("Desliza una fila a la izquierda para quitar ese modelo.")
                }
            }
            .navigationTitle(esNuevo ? "Nuevo producto" : "Editar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") { guardar() }
                        .disabled(nombre.trimmingCharacters(in: .whitespaces).isEmpty || filas.isEmpty)
                }
            }
            .onAppear {
                nombre = original.nombre
                filas = original.modelos.map { m in
                    let q = esNuevo ? m.stock : store.quedan(original, m)
                    return FilaEdicion(id: m.id, nombre: m.nombre,
                                       precio: m.precio.rounded() == m.precio ? String(Int(m.precio)) : String(m.precio).replacingOccurrences(of: ".", with: ","),
                                       queda: q.map(String.init) ?? "")
                }
            }
        }
    }

    private func guardar() {
        var p = original
        p.nombre = nombre.trimmingCharacters(in: .whitespaces)
        if esNuevo { p.id = store.nuevoIdProducto(p.nombre) }
        var usados = Set<String>()
        var modelos: [Modelo] = []
        var quedan: [String: Int?] = [:]
        for f in filas {
            let n = f.nombre.trimmingCharacters(in: .whitespaces)
            var id = f.id
            if id.isEmpty {
                id = n.isEmpty ? "general" : Fmt.slug(n)
                while usados.contains(id) || filas.contains(where: { $0.id == id && $0.clave != f.clave }) { id += "-2" }
            }
            usados.insert(id)
            modelos.append(Modelo(id: id, nombre: n, precio: Fmt.numero(f.precio) ?? 0, stock: nil))
            let q = f.queda.trimmingCharacters(in: .whitespaces)
            quedan[id] = q.isEmpty ? .some(nil) : .some(Int(q) ?? 0)
        }
        p.modelos = modelos
        store.guardarProducto(p, quedan: quedan)
        dismiss()
    }
}
