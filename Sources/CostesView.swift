import SwiftUI

/// Calculadora de costes por pieza a partir de los patrones y de lo que costaron los materiales.
struct CostesView: View {
    @EnvironmentObject var store: Store
    @AppStorage("ocultarEuros") private var ocultar = false
    @AppStorage("mermaTela") private var merma: Double = 10
    @AppStorage("precioHora") private var hora: Double = 0
    @State private var editando: Patron?
    @State private var aBorrar: Patron?

    private var lista: [Patron] {
        store.patrones.sorted { $0.nombre.localizedCaseInsensitiveCompare($1.nombre) == .orderedAscending }
    }

    var body: some View {
        List {
            Section {
                NavigationLink {
                    PreciosCosteView()
                } label: {
                    Label("Precios de coste guardados", systemImage: "eurosign.circle")
                        .fontWeight(.semibold).foregroundColor(.tinta)
                }
            }
            .listRowBackground(Color.tarjeta)

            Section {
                HStack {
                    Text("Margen de tela")
                    TextField("10", value: $merma, format: .number)
                        .keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                    Text("%").foregroundColor(.suave)
                }
                HStack {
                    Text("Tu hora de trabajo")
                    TextField("0", value: $hora, format: .number)
                        .keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                    Text("€/h").foregroundColor(.suave)
                }
            } header: {
                Text("Ajustes")
            } footer: {
                Text("El margen de tela suma un poco más por los recortes que se desperdician. Deja la hora a 0 si no quieres contar tu tiempo.")
            }
            .listRowBackground(Color.tarjeta)

            Section {
                if lista.isEmpty {
                    Text("Pulsa + para crear tu primer patrón: le pones nombre, añades sus piezas con sus medidas y eliges de qué material sale cada una.")
                        .font(.subheadline).foregroundColor(.suave).padding(.vertical, 4)
                }
                ForEach(lista) { p in
                    Button { editando = p } label: { fila(p) }
                        .swipeActions {
                            Button(role: .destructive) { aBorrar = p } label: { Label("Borrar", systemImage: "trash") }
                        }
                }
            } header: {
                Text("Patrones")
            }
            .listRowBackground(Color.tarjeta)
        }
        .scrollContentBackground(.hidden)
        .background(Color.fondo.ignoresSafeArea())
        .navigationTitle("Costes por pieza")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    editando = Patron(id: "", nombre: "", producto: "", piezas: [], minutos: nil, extra: 0, precio: nil, notas: "")
                } label: { Label("Patrón", systemImage: "plus") }
            }
        }
        .sheet(item: $editando) { p in EditarPatron(original: p).environmentObject(store) }
        .confirmationDialog("¿Borrar este patrón?", isPresented: Binding(get: { aBorrar != nil }, set: { if !$0 { aBorrar = nil } }), titleVisibility: .visible) {
            Button("Borrar", role: .destructive) { if let p = aBorrar { store.borrarPatron(p) }; aBorrar = nil }
            Button("Cancelar", role: .cancel) { aBorrar = nil }
        } message: {
            if let p = aBorrar { Text(p.nombre) }
        }
    }

    private func fila(_ p: Patron) -> some View {
        let c = Calculo(store: store, patron: p, merma: merma, hora: hora)
        return VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline) {
                Text(p.nombre.isEmpty ? "Sin nombre" : p.nombre).fontWeight(.bold).foregroundColor(.tinta)
                Spacer()
                Text(dinero(c.total, oculto: ocultar)).fontWeight(.bold).foregroundColor(.tinta)
            }
            HStack {
                Text("\(p.piezas.count) \(p.piezas.count == 1 ? "pieza" : "piezas")")
                if let v = c.venta, !ocultar {
                    Text("· vende a \(Fmt.eur(v)) · ganas \(Fmt.eur(v - c.total))")
                }
                if c.incompletas > 0 {
                    Text("· faltan datos").foregroundColor(.teja)
                }
            }
            .font(.footnote).foregroundColor(.suave)
        }
        .padding(.vertical, 2)
    }
}

/// Resultado del cálculo de un patrón.
struct Calculo {
    let materiales: Double
    let mano: Double
    let extra: Double
    let total: Double
    let venta: Double?
    let incompletas: Int

    init(store: Store, patron p: Patron, merma: Double, hora: Double) {
        var m = 0.0, faltan = 0
        for pz in p.piezas {
            if let c = store.coste(pz, merma: merma) { m += c } else { faltan += 1 }
        }
        materiales = m
        mano = (p.minutos ?? 0) / 60 * max(hora, 0)
        extra = p.extra
        total = m + mano + p.extra
        venta = store.precioVenta(p)
        incompletas = faltan
    }
}

struct EditarPatron: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @AppStorage("ocultarEuros") private var ocultar = false
    @AppStorage("mermaTela") private var merma: Double = 10
    @AppStorage("precioHora") private var hora: Double = 0
    let original: Patron
    @State private var p: Patron
    @State private var minutos = ""
    @State private var extra = ""
    @State private var precio = ""
    @State private var piezaEditando: Pieza?
    @State private var guardarCoste = true

    init(original: Patron) {
        self.original = original
        _p = State(initialValue: original)
        _minutos = State(initialValue: original.minutos.map(numero) ?? "")
        _extra = State(initialValue: original.extra == 0 ? "" : numero(original.extra))
        _precio = State(initialValue: original.precio.map(numero) ?? "")
    }

    private var actual: Patron {
        var a = p
        a.minutos = Fmt.numero(minutos)
        a.extra = Fmt.numero(extra) ?? 0
        a.precio = Fmt.numero(precio)
        return a
    }

    var body: some View {
        let c = Calculo(store: store, patron: actual, merma: merma, hora: hora)
        NavigationStack {
            Form {
                Section("Producto") {
                    TextField("Nombre (p. ej. Riñonera mediana)", text: $p.nombre)
                    Picker("Es el producto", selection: $p.producto) {
                        Text("Ninguno").tag("")
                        ForEach(store.productos) { pr in Text(pr.nombre).tag(pr.id) }
                    }
                    if let pr = store.producto(p.producto), pr.modelos.count > 1 {
                        Picker("Modelo", selection: Binding(get: { p.modelo ?? "" }, set: { p.modelo = $0 })) {
                            Text("Todos").tag("")
                            ForEach(pr.modelos) { m in Text(m.nombre.isEmpty ? "sin modelo" : m.nombre).tag(m.id) }
                        }
                    }
                }

                Section {
                    if store.materiales.isEmpty {
                        Text("Primero apunta en Materiales lo que compraste, con su precio y cantidad.")
                            .font(.subheadline).foregroundColor(.suave)
                    }
                    ForEach(p.piezas) { pz in
                        Button { piezaEditando = pz } label: { filaPieza(pz) }
                            .swipeActions {
                                Button(role: .destructive) { p.piezas.removeAll { $0.id == pz.id } } label: { Label("Quitar", systemImage: "trash") }
                            }
                    }
                    Button {
                        let ultima = p.piezas.last?.material
                        piezaEditando = Pieza(id: UUID().uuidString, nombre: "", material: ultima ?? store.materiales.first?.id ?? "",
                                              largo: nil, ancho: nil, cantidad: nil, copias: 1)
                    } label: { Label("Añadir pieza o material", systemImage: "plus.circle.fill") }
                    .disabled(store.materiales.isEmpty)
                } header: {
                    Text("Piezas del patrón")
                } footer: {
                    Text("Telas y cintas: pon las medidas en cm. Cremalleras, botones, etc.: pon cuántas lleva.")
                }

                Section("Otros") {
                    HStack {
                        Text("Tiempo de trabajo")
                        TextField("0", text: $minutos).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                        Text("min").foregroundColor(.suave)
                    }
                    HStack {
                        Text("Otros gastos")
                        TextField("etiqueta, bolsa…", text: $extra).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                        Text("€").foregroundColor(.suave)
                    }
                    HStack {
                        Text("Precio de venta")
                        TextField(store.producto(p.producto)?.modelos.map(\.precio).min().map(numero) ?? "0", text: $precio)
                            .keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                        Text("€").foregroundColor(.suave)
                    }
                }

                Section {
                    LabeledContent("Materiales", value: dinero(c.materiales, oculto: ocultar))
                    if c.mano > 0 { LabeledContent("Tu tiempo", value: dinero(c.mano, oculto: ocultar)) }
                    if c.extra > 0 { LabeledContent("Otros gastos", value: dinero(c.extra, oculto: ocultar)) }
                    LabeledContent("Coste total", value: dinero(c.total, oculto: ocultar)).fontWeight(.bold)
                    if let v = c.venta {
                        LabeledContent("Precio de venta", value: dinero(v, oculto: ocultar))
                        LabeledContent("Ganas por pieza", value: dinero(v - c.total, oculto: ocultar))
                            .fontWeight(.bold)
                            .foregroundColor(v - c.total < 0 ? .red : .tinta)
                        if v > 0 && !ocultar {
                            LabeledContent("Margen", value: "\(Int(((v - c.total) / v * 100).rounded())) %")
                        }
                    }
                    if c.total > 0 && !ocultar {
                        LabeledContent("Precio para ganar el doble del coste", value: Fmt.eur(c.total * 2))
                            .font(.footnote)
                    }
                    if c.incompletas > 0 {
                        Text("\(c.incompletas) \(c.incompletas == 1 ? "pieza no tiene" : "piezas no tienen") medidas, o su material no tiene cantidad y precio. No \(c.incompletas == 1 ? "cuenta" : "cuentan") en el coste.")
                            .font(.footnote).foregroundColor(.teja)
                    }
                    if !p.producto.isEmpty {
                        Toggle("Guardar como precio de coste del producto", isOn: $guardarCoste)
                    }
                } header: {
                    Text("Resultado")
                } footer: {
                    if !p.producto.isEmpty && guardarCoste {
                        Text("Al guardar, \(dinero(c.materiales + c.extra, oculto: ocultar)) (materiales y otros gastos, sin tu tiempo) quedará como coste de cada unidad para calcular tu facturación neta.")
                    }
                }

                Section("Notas") {
                    TextField("Talla, variantes, trucos…", text: $p.notas, axis: .vertical).lineLimit(2...5)
                }
            }
            .navigationTitle(original.id.isEmpty ? "Nuevo patrón" : "Editar patrón")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") {
                        var a = actual
                        a.nombre = a.nombre.trimmingCharacters(in: .whitespaces)
                        if store.producto(a.producto)?.modelos.contains(where: { $0.id == a.modelo }) != true { a.modelo = nil }
                        store.guardarPatron(a)
                        if guardarCoste && !a.producto.isEmpty {
                            let r = Calculo(store: store, patron: a, merma: merma, hora: hora)
                            store.ponerCoste(a.producto, a.modelo, ((r.materiales + r.extra) * 100).rounded() / 100)
                        }
                        dismiss()
                    }
                    .disabled(p.nombre.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .sheet(item: $piezaEditando) { pz in
                EditarPieza(original: pz) { nueva in
                    if let i = p.piezas.firstIndex(where: { $0.id == nueva.id }) { p.piezas[i] = nueva } else { p.piezas.append(nueva) }
                }
                .environmentObject(store)
            }
        }
    }

    private func filaPieza(_ pz: Pieza) -> some View {
        let m = store.material(pz.material)
        let coste = store.coste(pz, merma: merma)
        return HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(pz.nombre.isEmpty ? (m?.nombre ?? "Pieza") : pz.nombre).foregroundColor(.tinta)
                Text([m?.nombre ?? "material borrado", medidasPieza(pz, m)].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.footnote).foregroundColor(.suave)
            }
            Spacer()
            Text(coste.map { dinero($0, oculto: ocultar) } ?? "falta dato")
                .font(.subheadline.weight(.semibold))
                .foregroundColor(coste == nil ? .teja : .tinta)
        }
    }
}

func medidasPieza(_ pz: Pieza, _ m: CompraMaterial?) -> String {
    var t = ""
    if m?.unidad == "m", let l = pz.largo {
        t = pz.ancho.map { "\(numero(l)) × \(numero($0)) cm" } ?? "\(numero(l)) cm"
    } else if let c = pz.cantidad {
        t = "\(numero(c)) \(m?.unidad ?? "")"
    }
    if pz.copias > 1 { t += (t.isEmpty ? "" : " ") + "×\(pz.copias)" }
    return t
}

struct EditarPieza: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @AppStorage("ocultarEuros") private var ocultar = false
    @AppStorage("mermaTela") private var merma: Double = 10
    let original: Pieza
    let alGuardar: (Pieza) -> Void
    @State private var nombre = ""
    @State private var material = ""
    @State private var largo = ""
    @State private var ancho = ""
    @State private var cantidad = ""
    @State private var copias = 1

    private var mat: CompraMaterial? { store.material(material) }
    private var porMedida: Bool { mat?.unidad == "m" }

    private var actual: Pieza {
        Pieza(id: original.id, nombre: nombre.trimmingCharacters(in: .whitespaces), material: material,
              largo: porMedida ? Fmt.numero(largo) : nil,
              ancho: porMedida ? Fmt.numero(ancho) : nil,
              cantidad: porMedida ? nil : Fmt.numero(cantidad),
              copias: copias)
    }

    private var materialesOrdenados: [CompraMaterial] {
        store.materiales.sorted { $0.nombre.localizedCaseInsensitiveCompare($1.nombre) == .orderedAscending }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Nombre (p. ej. delantero, asa, forro)", text: $nombre)
                    Picker("Material", selection: $material) {
                        ForEach(materialesOrdenados) { m in
                            Text([m.nombre, m.proveedor].filter { !$0.isEmpty }.joined(separator: " · ")).tag(m.id)
                        }
                    }
                    if let m = mat {
                        Text(infoMaterial(m)).font(.footnote).foregroundColor(.suave)
                    }
                }

                Section {
                    if porMedida {
                        HStack {
                            Text("Largo")
                            TextField("0", text: $largo).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                            Text("cm").foregroundColor(.suave)
                        }
                        HStack {
                            Text("Ancho")
                            TextField("0", text: $ancho).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                            Text("cm").foregroundColor(.suave)
                        }
                    } else {
                        HStack {
                            Text("Cantidad")
                            TextField("1", text: $cantidad).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                            Text(mat?.unidad ?? "").foregroundColor(.suave)
                        }
                    }
                    Stepper("Se corta o se pone \(copias) \(copias == 1 ? "vez" : "veces")", value: $copias, in: 1...50)
                } header: {
                    Text("Medidas")
                } footer: {
                    if porMedida {
                        Text(mat?.ancho == nil
                             ? "Este material no tiene apuntado su ancho, así que se cuenta solo el largo (como una cinta). Para telas, añade el ancho en Materiales."
                             : "Se calcula con la superficie de la pieza más un \(numero(merma)) % de margen.")
                    }
                }

                Section {
                    LabeledContent("Coste de esta pieza",
                                   value: store.coste(actual, merma: merma).map { dinero($0, oculto: ocultar) } ?? "faltan datos")
                        .fontWeight(.bold)
                }
            }
            .navigationTitle(original.nombre.isEmpty ? "Nueva pieza" : original.nombre)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Hecho") { alGuardar(actual); dismiss() }
                        .disabled(store.material(material) == nil)
                }
            }
            .onAppear {
                nombre = original.nombre
                material = store.material(original.material) != nil ? original.material : (materialesOrdenados.first?.id ?? "")
                largo = original.largo.map(numero) ?? ""
                ancho = original.ancho.map(numero) ?? ""
                cantidad = original.cantidad.map(numero) ?? ""
                copias = max(original.copias, 1)
            }
        }
    }

    private func infoMaterial(_ m: CompraMaterial) -> String {
        var t: [String] = []
        if let c = m.cantidad { t.append("Compraste \(numero(c)) \(m.unidad)") }
        if let a = m.ancho { t.append("\(numero(a)) cm de ancho") }
        if let pu = m.precioUnidad, !ocultar { t.append("\(Fmt.eur(pu))/\(m.unidad)") }
        if m.precioUnidad == nil { t.append("le falta cantidad o precio") }
        return t.joined(separator: " · ")
    }
}
