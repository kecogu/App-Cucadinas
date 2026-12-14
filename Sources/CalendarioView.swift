import SwiftUI

let estadosEvento = ["Idea", "Solicitado", "Confirmado", "Pagado", "Descartado"]

func colorEstado(_ e: String) -> Color {
    switch e {
    case "Solicitado": return .amarillo
    case "Confirmado": return .azul
    case "Pagado": return .teja
    case "Descartado": return .suave
    default: return .rosa
    }
}

/// Resultado económico de un mercado del calendario.
struct Balance {
    let ventas: Double
    let materiales: Double
    let uds: Int
    let gastos: Double
    var neto: Double { ventas - materiales - gastos }

    init(store: Store, evento e: Evento) {
        let vs = e.mercado.isEmpty ? [] : store.ventas.filter { $0.mercado == e.mercado }
        let n = store.neto(vs)
        ventas = n.bruto
        materiales = n.coste
        uds = vs.reduce(0) { $0 + $1.uds }
        gastos = e.coste + e.gastos
    }
}

struct CalendarioView: View {
    @EnvironmentObject var store: Store
    @AppStorage("ocultarEuros") private var ocultar = false
    @State private var editando: Evento?
    @State private var aBorrar: Evento?
    @State private var verDescartados = false

    private var hoy: String { Fmt.hoy() }

    private var visibles: [Evento] {
        store.eventos.filter { verDescartados || $0.estado != "Descartado" }
    }

    private var proximos: [Evento] {
        visibles.filter { max($0.fin, $0.inicio) >= hoy }.sorted { $0.inicio < $1.inicio }
    }

    private var pasados: [Evento] {
        visibles.filter { max($0.fin, $0.inicio) < hoy }.sorted { $0.inicio > $1.inicio }
    }

    /// Próximos agrupados por mes ("enero 2027").
    private var porMes: [(String, [Evento])] {
        var orden: [String] = []
        var grupos: [String: [Evento]] = [:]
        for e in proximos {
            let k = String(e.inicio.prefix(7))
            if grupos[k] == nil { orden.append(k) }
            grupos[k, default: []].append(e)
        }
        return orden.map { (nombreMes($0), grupos[$0] ?? []) }
    }

    var body: some View {
        NavigationStack {
            List {
                if store.eventos.isEmpty {
                    Section {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Tu calendario de mercados").font(.headline).foregroundColor(.tinta)
                            Text("Pulsa + para apuntar los mercados a los que quieres ir: fechas, lugar, precio del puesto y si ya lo has solicitado, confirmado o pagado.")
                                .font(.subheadline).foregroundColor(.suave)
                        }
                        .padding(.vertical, 6)
                    }
                    .listRowBackground(Color.tarjeta)
                }

                if let siguiente = proximos.first(where: { $0.estado != "Descartado" }) {
                    Section {
                        Button { editando = siguiente } label: { destacado(siguiente) }
                            .listRowBackground(Color.teja)
                    } header: {
                        Text("El siguiente")
                    }
                }

                ForEach(porMes, id: \.0) { mes in
                    Section(mes.0) {
                        ForEach(mes.1) { e in fila(e) }
                    }
                    .listRowBackground(Color.tarjeta)
                }

                if !pasados.isEmpty {
                    let anuales = Dictionary(grouping: pasados) { String($0.inicio.prefix(4)) }
                    Section {
                        ForEach(pasados) { e in fila(e) }
                    } header: {
                        Text("Ya celebrados")
                    } footer: {
                        if !ocultar {
                            Text(anuales.keys.sorted(by: >).map { (anio: String) -> String in
                                let bs = (anuales[anio] ?? []).map { Balance(store: store, evento: $0) }
                                let bruto = bs.reduce(0.0) { $0 + $1.ventas }
                                let neto = bs.reduce(0.0) { $0 + $1.neto }
                                return "\(anio): bruto \(Fmt.eur(bruto)) · neto \(Fmt.eur(neto)) (tras coste, puestos y gastos)"
                            }.joined(separator: "\n"))
                        }
                    }
                    .listRowBackground(Color.tarjeta)
                }

                if store.eventos.contains(where: { $0.estado == "Descartado" }) {
                    Section {
                        Toggle("Ver descartados", isOn: $verDescartados)
                    }
                    .listRowBackground(Color.tarjeta)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.fondo.ignoresSafeArea())
            .navigationTitle("Calendario")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button { ocultar.toggle() } label: { Image(systemName: ocultar ? "eye.slash" : "eye") }
                        .accessibilityLabel(ocultar ? "Mostrar importes" : "Ocultar importes")
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        editando = Evento(id: "", nombre: "", lugar: "", inicio: hoy, fin: hoy, horario: "",
                                          estado: "Idea", coste: 0, gastos: 0, mercado: "", notas: "")
                    } label: { Label("Mercado", systemImage: "plus") }
                }
            }
            .sheet(item: $editando) { e in EditarEvento(original: e).environmentObject(store) }
            .confirmationDialog("¿Borrar este mercado del calendario?", isPresented: Binding(get: { aBorrar != nil }, set: { if !$0 { aBorrar = nil } }), titleVisibility: .visible) {
                Button("Borrar", role: .destructive) { if let e = aBorrar { store.borrarEvento(e) }; aBorrar = nil }
                Button("Cancelar", role: .cancel) { aBorrar = nil }
            } message: {
                Text("Las ventas que apuntaste en él no se borran.")
            }
        }
    }

    private func fila(_ e: Evento) -> some View {
        Button { editando = e } label: {
            HStack(alignment: .top, spacing: 12) {
                VStack(spacing: 0) {
                    Text(diaNumero(e.inicio)).font(.system(.title3, design: .rounded).weight(.bold))
                    Text(mesCorto(e.inicio)).font(.caption2.weight(.bold)).textCase(.uppercase)
                }
                .foregroundColor(.tinta)
                .frame(width: 44)
                VStack(alignment: .leading, spacing: 3) {
                    Text(e.nombre.isEmpty ? "Sin nombre" : e.nombre).fontWeight(.bold).foregroundColor(.tinta)
                        .strikethrough(e.estado == "Descartado")
                    Text([rango(e), e.lugar].filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(.footnote).foregroundColor(.suave)
                    HStack(spacing: 6) {
                        Text(e.estado)
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 8).padding(.vertical, 2)
                            .background(Capsule().fill(colorEstado(e.estado).opacity(0.35)))
                            .foregroundColor(.tinta)
                        if max(e.fin, e.inicio) < hoy {
                            let b = Balance(store: store, evento: e)
                            if b.ventas > 0 || b.gastos > 0 {
                                Text("bruto \(dinero(b.ventas, oculto: ocultar)) · neto \(dinero(b.neto, oculto: ocultar))").font(.caption.weight(.semibold))
                                    .foregroundColor(b.neto < 0 ? .red : .suave)
                            }
                        } else {
                            Text(cuenta(e)).font(.caption.weight(.semibold)).foregroundColor(.suave)
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 2)
        }
        .swipeActions {
            Button(role: .destructive) { aBorrar = e } label: { Label("Borrar", systemImage: "trash") }
        }
    }

    private func destacado(_ e: Evento) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(cuenta(e).capitalizedPrimero).font(.footnote.weight(.bold)).opacity(0.9)
            Text(e.nombre.isEmpty ? "Sin nombre" : e.nombre).font(.system(.title2, design: .rounded).weight(.semibold))
            Text([rango(e), e.lugar, e.horario].filter { !$0.isEmpty }.joined(separator: " · ")).font(.footnote.weight(.semibold))
            Text(e.estado == "Pagado" ? "Puesto pagado" : e.estado).font(.caption.weight(.bold))
                .padding(.horizontal, 8).padding(.vertical, 2)
                .background(Capsule().fill(Color.white.opacity(0.25)))
                .padding(.top, 2)
        }
        .foregroundColor(.white)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func cuenta(_ e: Evento) -> String {
        guard let d1 = Fmt.dia.date(from: hoy), let d2 = Fmt.dia.date(from: e.inicio) else { return "" }
        let n = Calendar.current.dateComponents([.day], from: d1, to: d2).day ?? 0
        if n < 0 { return "en curso" }
        if n == 0 { return "hoy" }
        if n == 1 { return "mañana" }
        if n < 14 { return "en \(n) días" }
        if n < 60 { return "en \(n / 7) semanas" }
        return "en \(n / 30) meses"
    }
}

extension String {
    var capitalizedPrimero: String { prefix(1).uppercased() + dropFirst() }
}

private let fmtES: (String) -> DateFormatter = { formato in
    let f = DateFormatter()
    f.locale = Locale(identifier: "es_ES")
    f.dateFormat = formato
    return f
}

func nombreMes(_ yyyyMM: String) -> String {
    guard let d = Fmt.dia.date(from: yyyyMM + "-01") else { return yyyyMM }
    return fmtES("LLLL yyyy").string(from: d).capitalizedPrimero
}

func diaNumero(_ s: String) -> String {
    guard let d = Fmt.dia.date(from: s) else { return "?" }
    return fmtES("d").string(from: d)
}

func mesCorto(_ s: String) -> String {
    guard let d = Fmt.dia.date(from: s) else { return "" }
    return fmtES("MMM").string(from: d).replacingOccurrences(of: ".", with: "")
}

func rango(_ e: Evento) -> String {
    guard let a = Fmt.dia.date(from: e.inicio) else { return "" }
    let b = Fmt.dia.date(from: e.fin) ?? a
    if e.fin <= e.inicio { return fmtES("EEE d MMM").string(from: a) }
    if e.inicio.prefix(7) == e.fin.prefix(7) {
        return "\(fmtES("d").string(from: a))–\(fmtES("d MMM").string(from: b))"
    }
    return "\(fmtES("d MMM").string(from: a)) – \(fmtES("d MMM").string(from: b))"
}

struct EditarEvento: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @AppStorage("ocultarEuros") private var ocultar = false
    @AppStorage("mercadoActual") private var mercadoActual: String = ""
    let original: Evento
    @State private var e: Evento
    @State private var inicio: Date
    @State private var fin: Date
    @State private var coste: String
    @State private var gastos: String

    init(original: Evento) {
        self.original = original
        _e = State(initialValue: original)
        let a = Fmt.dia.date(from: original.inicio) ?? Date()
        _inicio = State(initialValue: a)
        _fin = State(initialValue: max(Fmt.dia.date(from: original.fin) ?? a, a))
        _coste = State(initialValue: original.coste == 0 ? "" : numero(original.coste))
        _gastos = State(initialValue: original.gastos == 0 ? "" : numero(original.gastos))
    }

    private var actual: Evento {
        var a = e
        a.nombre = a.nombre.trimmingCharacters(in: .whitespaces)
        a.lugar = a.lugar.trimmingCharacters(in: .whitespaces)
        a.inicio = Fmt.dia.string(from: inicio)
        a.fin = Fmt.dia.string(from: max(fin, inicio))
        a.coste = Fmt.numero(coste) ?? 0
        a.gastos = Fmt.numero(gastos) ?? 0
        return a
    }

    var body: some View {
        let b = Balance(store: store, evento: actual)
        NavigationStack {
            Form {
                Section("Mercado") {
                    TextField("Nombre (p. ej. Allande Mágico 2027)", text: $e.nombre)
                    TextField("Lugar", text: $e.lugar)
                    DatePicker("Empieza", selection: $inicio, displayedComponents: .date)
                    DatePicker("Termina", selection: $fin, in: inicio..., displayedComponents: .date)
                    TextField("Horario (p. ej. 11:00–20:00)", text: $e.horario)
                }
                .environment(\.locale, Locale(identifier: "es_ES"))

                Section("Estado") {
                    Picker("Estado", selection: $e.estado) {
                        ForEach(estadosEvento, id: \.self) { Text($0).tag($0) }
                    }
                }

                Section {
                    HStack {
                        Text("Precio del puesto")
                        TextField("0", text: $coste).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                        Text("€").foregroundColor(.suave)
                    }
                    HStack {
                        Text("Otros gastos")
                        TextField("gasolina, comida…", text: $gastos).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                        Text("€").foregroundColor(.suave)
                    }
                } header: {
                    Text("Gastos")
                }

                Section {
                    Picker("Ventas apuntadas en", selection: $e.mercado) {
                        Text("Ninguno").tag("")
                        ForEach(store.mercados.sorted { $0.creado > $1.creado }) { m in Text(m.nombre).tag(m.id) }
                    }
                    if e.mercado.isEmpty {
                        Button {
                            let n = actual.nombre.isEmpty ? "Mercado \(Fmt.diaBonito(actual.inicio))" : actual.nombre
                            e.mercado = store.nuevoMercado(n)
                        } label: { Label("Crear su caja para apuntar ventas", systemImage: "plus.circle") }
                    } else {
                        Button {
                            mercadoActual = e.mercado
                        } label: {
                            Label(mercadoActual == e.mercado ? "Es el mercado elegido en Vender" : "Usarlo ahora en Vender",
                                  systemImage: mercadoActual == e.mercado ? "checkmark.circle.fill" : "bag")
                        }
                        .disabled(mercadoActual == e.mercado)
                        LabeledContent("Bruto", value: "\(dinero(b.ventas, oculto: ocultar)) · \(b.uds) uds")
                        if b.materiales > 0 { LabeledContent("Coste de lo vendido", value: dinero(b.materiales, oculto: ocultar)) }
                        LabeledContent("Puesto y gastos", value: dinero(b.gastos, oculto: ocultar))
                        LabeledContent("Neto", value: dinero(b.neto, oculto: ocultar))
                            .fontWeight(.bold)
                            .foregroundColor(b.neto < 0 ? .red : .tinta)
                    }
                } header: {
                    Text("Ventas")
                } footer: {
                    Text("Enlaza este mercado con su caja de Vender para ver cuánto ganaste después de pagar el puesto.")
                }

                Section("Notas") {
                    TextField("Contacto, cómo llegar, qué llevar…", text: $e.notas, axis: .vertical).lineLimit(2...6)
                }
            }
            .navigationTitle(original.id.isEmpty ? "Nuevo mercado" : "Editar mercado")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") { store.guardarEvento(actual); dismiss() }
                        .disabled(e.nombre.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}
