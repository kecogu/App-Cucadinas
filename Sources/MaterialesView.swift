import SwiftUI

let tiposMaterial = ["Tela", "Cremalleras", "Hilos", "Cintas y cordones", "Fornituras", "Guata y entretela", "Vinilo", "Metacrilato", "Embalaje", "Otros"]
let unidadesMaterial = ["m", "uds", "rollos", "paquetes", "g", "kg", "hojas"]

func numero(_ n: Double) -> String {
    n.rounded() == n ? String(Int(n)) : String(format: "%.2f", n).replacingOccurrences(of: ".", with: ",")
}

struct MaterialesView: View {
    @EnvironmentObject var store: Store
    @AppStorage("ocultarEuros") private var ocultar = false
    @State private var busqueda = ""
    @State private var tipo = "Todos"
    @State private var editando: CompraMaterial?
    @State private var aBorrar: CompraMaterial?

    private var tiposUsados: [String] {
        let usados = Set(store.materiales.map(\.tipo).filter { !$0.isEmpty })
        let fijos = tiposMaterial.filter { usados.contains($0) }
        let extra = usados.subtracting(tiposMaterial).sorted()
        return ["Todos"] + fijos + extra
    }

    private var lista: [CompraMaterial] {
        let q = Fmt.slug(busqueda)
        let vacio = busqueda.trimmingCharacters(in: .whitespaces).isEmpty
        return store.materiales
            .filter { tipo == "Todos" || $0.tipo == tipo }
            .filter { vacio || Fmt.slug([$0.nombre, $0.tipo, $0.proveedor, $0.medidas, $0.notas].joined(separator: " ")).contains(q) }
            .sorted { ($0.fecha, $0.nombre) > ($1.fecha, $1.nombre) }
    }

    private var porProveedor: [(String, Double, Int)] {
        let g = Dictionary(grouping: lista) { $0.proveedor.trimmingCharacters(in: .whitespaces).isEmpty ? "Sin proveedor" : $0.proveedor }
        return g.map { e -> (String, Double, Int) in (e.key, e.value.reduce(0.0) { $0 + $1.precio }, e.value.count) }
            .sorted { $0.1 > $1.1 }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink {
                        CostesView()
                    } label: {
                        Label("Calculadora de costes por pieza", systemImage: "function")
                            .fontWeight(.semibold).foregroundColor(.tinta)
                    }
                }
                .listRowBackground(Color.tarjeta)

                if store.materiales.isEmpty {
                    Section {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Aún no has apuntado ningún material").font(.headline).foregroundColor(.tinta)
                            Text("Pulsa + para anotar cada compra: telas, cremalleras, hilos, vinilo… Dónde lo compraste, cuánto te costó y cuánto mide.")
                                .font(.subheadline).foregroundColor(.suave)
                        }
                        .padding(.vertical, 6)
                    }
                    .listRowBackground(Color.tarjeta)
                } else {
                    if tiposUsados.count > 2 {
                        Section {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(tiposUsados, id: \.self) { t in
                                        Button(t) { tipo = t }
                                            .font(.subheadline.weight(.bold))
                                            .padding(.horizontal, 14).padding(.vertical, 8)
                                            .foregroundColor(tipo == t ? .white : .tinta)
                                            .background(Capsule().fill(tipo == t ? Color.teja : Color.tarjeta))
                                            .overlay(Capsule().stroke(Color.linea, lineWidth: tipo == t ? 0 : 1))
                                            .buttonStyle(.plain)
                                    }
                                }
                            }
                        }
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                    }

                    Section {
                        LabeledContent("Gastado", value: dinero(lista.reduce(0.0) { $0 + $1.precio }, oculto: ocultar))
                            .fontWeight(.bold)
                        ForEach(porProveedor, id: \.0) { p in
                            LabeledContent(p.0, value: "\(dinero(p.1, oculto: ocultar)) · \(p.2) \(p.2 == 1 ? "compra" : "compras")")
                                .font(.subheadline)
                        }
                    } header: {
                        Text(tipo == "Todos" ? "Por proveedor" : "\(tipo) · por proveedor")
                    }
                    .listRowBackground(Color.tarjeta)

                    Section {
                        if lista.isEmpty {
                            Text("No hay ningún material con esa búsqueda.").foregroundColor(.suave)
                        }
                        ForEach(lista) { t in
                            Button { editando = t } label: { fila(t) }
                                .swipeActions {
                                    Button(role: .destructive) { aBorrar = t } label: { Label("Borrar", systemImage: "trash") }
                                }
                        }
                    } header: {
                        Text("Compras")
                    } footer: {
                        Text("Toca un material para editarlo. Desliza a la izquierda para borrarlo.")
                    }
                    .listRowBackground(Color.tarjeta)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.fondo.ignoresSafeArea())
            .searchable(text: $busqueda, placement: .navigationBarDrawer(displayMode: .always), prompt: "Buscar material, tipo o proveedor")
            .navigationTitle("Materiales")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button { ocultar.toggle() } label: { Image(systemName: ocultar ? "eye.slash" : "eye") }
                        .accessibilityLabel(ocultar ? "Mostrar importes" : "Ocultar importes")
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        let ultimo = store.materiales.max { ($0.fecha, $0.nombre) < ($1.fecha, $1.nombre) }
                        editando = CompraMaterial(id: "", nombre: "", tipo: tipo == "Todos" ? "Tela" : tipo,
                                            proveedor: ultimo?.proveedor ?? "", fecha: Fmt.hoy(),
                                            cantidad: nil, unidad: "m", ancho: nil, medidas: "", precio: 0, notas: "")
                    } label: { Label("Material", systemImage: "plus") }
                }
            }
            .sheet(item: $editando) { t in EditarMaterial(original: t).environmentObject(store) }
            .confirmationDialog("¿Borrar este material?", isPresented: Binding(get: { aBorrar != nil }, set: { if !$0 { aBorrar = nil } }), titleVisibility: .visible) {
                Button("Borrar", role: .destructive) { if let t = aBorrar { store.borrarMaterial(t) }; aBorrar = nil }
                Button("Cancelar", role: .cancel) { aBorrar = nil }
            } message: {
                if let t = aBorrar { Text(t.nombre) }
            }
        }
    }

    private func fila(_ t: CompraMaterial) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline) {
                Text(t.nombre.isEmpty ? "Sin nombre" : t.nombre).fontWeight(.bold).foregroundColor(.tinta)
                Spacer()
                Text(dinero(t.precio, oculto: ocultar)).fontWeight(.bold).foregroundColor(.tinta)
            }
            Text([t.tipo, t.proveedor, Fmt.diaBonito(t.fecha)].filter { !$0.isEmpty }.joined(separator: " · "))
                .font(.footnote).foregroundColor(.suave)
            let medida = medidaTexto(t)
            if !medida.isEmpty {
                Text(medida).font(.footnote).foregroundColor(.tinta)
            }
            if !t.notas.isEmpty {
                Text(t.notas).font(.footnote).foregroundColor(.suave).lineLimit(2)
            }
        }
        .padding(.vertical, 2)
    }

    private func medidaTexto(_ t: CompraMaterial) -> String {
        var partes: [String] = []
        if let c = t.cantidad { partes.append("\(numero(c)) \(t.unidad)") }
        if let a = t.ancho { partes.append("\(numero(a)) cm de ancho") }
        if !t.medidas.isEmpty { partes.append(t.medidas) }
        if let pu = t.precioUnidad, !ocultar { partes.append("\(Fmt.eur(pu))/\(t.unidad)") }
        return partes.joined(separator: " · ")
    }
}

struct EditarMaterial: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let original: CompraMaterial
    @State private var nombre = ""
    @State private var tipo = "Tela"
    @State private var tipoOtro = ""
    @State private var proveedor = ""
    @State private var fecha = Date()
    @State private var cantidad = ""
    @State private var unidad = "m"
    @State private var ancho = ""
    @State private var medidas = ""
    @State private var precio = ""
    @State private var notas = ""

    private var esNuevo: Bool { original.id.isEmpty }
    private var proveedores: [String] {
        Array(Set(store.materiales.map(\.proveedor).filter { !$0.isEmpty })).sorted()
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Material") {
                    TextField("Qué es (p. ej. Pana rosa, cremalleras 20 cm)", text: $nombre)
                    Picker("Tipo", selection: $tipo) {
                        ForEach(tiposMaterial, id: \.self) { Text($0).tag($0) }
                    }
                    if tipo == "Otros" {
                        TextField("¿Qué tipo? (opcional)", text: $tipoOtro)
                    }
                    DatePicker("Fecha de compra", selection: $fecha, displayedComponents: .date)
                        .environment(\.locale, Locale(identifier: "es_ES"))
                }
                Section {
                    TextField("Proveedor o tienda", text: $proveedor)
                    if !proveedores.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack {
                                ForEach(proveedores, id: \.self) { p in
                                    Button(p) { proveedor = p }
                                        .buttonStyle(.bordered)
                                        .font(.footnote.weight(.semibold))
                                }
                            }
                        }
                    }
                } header: {
                    Text("Proveedor")
                }
                Section {
                    HStack {
                        Text("Cantidad")
                        TextField("p. ej. 1,5", text: $cantidad).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                        Picker("", selection: $unidad) {
                            ForEach(unidadesMaterial, id: \.self) { Text($0).tag($0) }
                        }
                        .labelsHidden()
                        .fixedSize()
                    }
                    if tipo == "Tela" {
                        HStack {
                            Text("Ancho (cm)")
                            TextField("p. ej. 140", text: $ancho).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                        }
                    }
                    TextField("Otras medidas (p. ej. retal 50 x 70 cm)", text: $medidas)
                } header: {
                    Text("Cantidad y medidas")
                }
                Section {
                    HStack {
                        Text("Precio pagado")
                        TextField("0", text: $precio).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                        Text("€").foregroundColor(.suave)
                    }
                    if let c = Fmt.numero(cantidad), c > 0, let p = Fmt.numero(precio) {
                        LabeledContent("Precio por \(unidad)", value: Fmt.eur(p / c))
                    }
                } header: {
                    Text("Precio")
                }
                Section("Notas") {
                    TextField("Para qué es, composición, referencia…", text: $notas, axis: .vertical)
                        .lineLimit(2...5)
                }
            }
            .navigationTitle(esNuevo ? "Nuevo material" : "Editar material")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") { guardar() }
                        .disabled(nombre.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                nombre = original.nombre
                if tiposMaterial.contains(original.tipo) {
                    tipo = original.tipo
                } else {
                    tipo = "Otros"
                    tipoOtro = original.tipo
                }
                proveedor = original.proveedor
                fecha = Fmt.dia.date(from: original.fecha) ?? Date()
                cantidad = original.cantidad.map(numero) ?? ""
                unidad = unidadesMaterial.contains(original.unidad) ? original.unidad : "m"
                ancho = original.ancho.map(numero) ?? ""
                medidas = original.medidas
                precio = original.precio == 0 && esNuevo ? "" : numero(original.precio)
                notas = original.notas
            }
        }
    }

    private func guardar() {
        var t = original
        t.nombre = nombre.trimmingCharacters(in: .whitespaces)
        let otro = tipoOtro.trimmingCharacters(in: .whitespaces)
        t.tipo = tipo == "Otros" && !otro.isEmpty ? otro : tipo
        t.proveedor = proveedor.trimmingCharacters(in: .whitespaces)
        t.fecha = Fmt.dia.string(from: fecha)
        t.cantidad = Fmt.numero(cantidad)
        t.unidad = unidad
        t.ancho = tipo == "Tela" ? Fmt.numero(ancho) : nil
        t.medidas = medidas.trimmingCharacters(in: .whitespaces)
        t.precio = Fmt.numero(precio) ?? 0
        t.notas = notas.trimmingCharacters(in: .whitespacesAndNewlines)
        store.guardarMaterial(t)
        dismiss()
    }
}
