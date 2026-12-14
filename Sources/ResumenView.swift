import SwiftUI
import Charts

struct ResumenMercado: Identifiable, Hashable {
    let id: String
    let nombre: String
    let total: Double
    let neto: Double
    let uds: Int
    let primero: String
    let ultimo: String
}

enum OrdenProductos: String, CaseIterable, Identifiable {
    case eur = "Más €", uds = "Más uds", flojos = "No salen"
    var id: String { rawValue }
}

enum Metrica: String, CaseIterable, Identifiable {
    case eur = "Bruto", neto = "Neto", uds = "Unidades"
    var id: String { rawValue }
}

struct FilaProducto: Identifiable {
    let id: String
    let nombre: String
    let uds: Int
    let total: Double
    let neto: Double
    let mercados: Int
    let quedan: Int?
}

struct BarraMercado: Identifiable {
    let id: String
    let nombre: String
    let tipo: String
    let valor: Double
}

/// Importe en euros, o puntos si está activado «ocultar importes».
func dinero(_ n: Double, oculto: Bool) -> String { oculto ? "••• €" : Fmt.eur(n) }

struct ResumenView: View {
    @EnvironmentObject var store: Store
    @AppStorage("ocultarEuros") private var ocultar = false
    @State private var orden: OrdenProductos = .eur
    @State private var metrica: Metrica = .eur

    private var resumen: [ResumenMercado] {
        let grupos = Dictionary(grouping: store.ventas, by: \.mercado)
        return store.mercados.compactMap { m in
            let vs = grupos[m.id] ?? []
            if vs.isEmpty { return nil }
            let fechas = vs.map(\.fecha).filter { !$0.isEmpty }
            return ResumenMercado(id: m.id, nombre: m.nombre, total: vs.reduce(0) { $0 + $1.total }, neto: store.neto(vs).neto,
                                  uds: vs.reduce(0) { $0 + $1.uds },
                                  primero: fechas.min() ?? m.creado, ultimo: fechas.max() ?? m.creado)
        }
        .sorted { $0.total > $1.total }
    }

    private var todasLasFilas: [FilaProducto] {
        var uds: [String: Int] = [:], tot: [String: Double] = [:], net: [String: Double] = [:], mk: [String: Set<String>] = [:]
        for v in store.ventas {
            uds[v.producto, default: 0] += v.uds
            tot[v.producto, default: 0] += v.total
            net[v.producto, default: 0] += v.total - (store.costeUnidad(v) ?? 0) * Double(v.uds)
            mk[v.producto, default: []].insert(v.mercado)
        }
        return store.productos.map { p in
            FilaProducto(id: p.id, nombre: p.nombre, uds: uds[p.id] ?? 0, total: tot[p.id] ?? 0, neto: net[p.id] ?? 0,
                         mercados: mk[p.id]?.count ?? 0, quedan: store.totalQuedan(p))
        }
    }

    private var filas: [FilaProducto] {
        var r = todasLasFilas
        switch orden {
        case .eur: r.sort { $0.total > $1.total }
        case .uds: r.sort { $0.uds > $1.uds }
        case .flojos:
            r = r.filter { ($0.quedan ?? 0) > 0 && Double($0.quedan ?? 0) >= Double($0.uds) / 2 }
            r.sort { Double(($0.quedan ?? 0) + 1) / Double($0.uds + 1) > Double(($1.quedan ?? 0) + 1) / Double($1.uds + 1) }
        }
        return r
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    let rs = resumen
                    let global = store.neto(store.ventas)
                    HStack(spacing: 8) {
                        kpi("Bruto", dinero(global.bruto, oculto: ocultar))
                        kpi("Neto", dinero(global.neto, oculto: ocultar))
                        kpi("Unidades", "\(rs.reduce(0) { $0 + $1.uds })")
                    }
                    NavigationLink {
                        PreciosCosteView()
                    } label: {
                        HStack {
                            Image(systemName: "eurosign.circle")
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Precios de coste").fontWeight(.semibold)
                                Text(global.sinCoste == 0
                                     ? "Neto = lo vendido menos lo que te costaron los materiales"
                                     : "\(global.sinCoste) ventas sin precio de coste: el neto aún no las descuenta")
                                    .font(.footnote).foregroundColor(global.sinCoste == 0 ? .suave : .teja)
                                    .multilineTextAlignment(.leading)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").foregroundColor(.suave)
                        }
                        .foregroundColor(.tinta)
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 16).fill(Color.tarjeta))
                    }
                    .buttonStyle(.plain)

                    Picker("Medir por", selection: $metrica) {
                        ForEach(Metrica.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .padding(.top, 4)

                    titulo("Podio de productos")
                    podio
                        .padding(14)
                        .background(RoundedRectangle(cornerRadius: 16).fill(Color.tarjeta))

                    titulo("Comparativa de mercados")
                    grafica(rs)
                        .padding(14)
                        .background(RoundedRectangle(cornerRadius: 16).fill(Color.tarjeta))

                    titulo("Por mercado")
                    Text("Toca uno para ver el detalle").font(.footnote).foregroundColor(.suave).padding(.top, -10)
                    let maximo = max(rs.first?.total ?? 1, 1)
                    VStack(spacing: 0) {
                        ForEach(Array(rs.enumerated()), id: \.element.id) { i, m in
                            NavigationLink(value: m) {
                                VStack(alignment: .leading, spacing: 5) {
                                    HStack {
                                        Text(m.nombre).fontWeight(.semibold).foregroundColor(.tinta).multilineTextAlignment(.leading)
                                        Spacer()
                                        Text(dinero(m.total, oculto: ocultar)).fontWeight(.bold).foregroundColor(.tinta)
                                    }
                                    GeometryReader { g in
                                        ZStack(alignment: .leading) {
                                            Capsule().fill(Color.fondo)
                                            Capsule().fill(i < 3 ? Color.teja : Color.azul)
                                                .frame(width: max(6, g.size.width * m.total / maximo))
                                        }
                                    }
                                    .frame(height: 10)
                                    Text("Bruto \(dinero(m.total, oculto: ocultar)) · Neto \(dinero(m.neto, oculto: ocultar))").font(.footnote.weight(.semibold)).foregroundColor(.tinta)
                                    Text("\(m.uds) uds · \(Fmt.diaBonito(m.ultimo))").font(.footnote).foregroundColor(.suave)
                                }
                                .padding(.vertical, 9).padding(.horizontal, 14)
                            }
                            .buttonStyle(.plain)
                            Divider().overlay(Color.linea)
                        }
                    }
                    .background(RoundedRectangle(cornerRadius: 16).fill(Color.tarjeta))

                    titulo("Por producto")
                    Picker("Orden", selection: $orden) {
                        ForEach(OrdenProductos.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    VStack(spacing: 0) {
                        HStack {
                            Text("Producto").frame(maxWidth: .infinity, alignment: .leading)
                            Text("Uds").frame(width: 40, alignment: .trailing)
                            Text("€").frame(width: 70, alignment: .trailing)
                            Text("Merc.").frame(width: 44, alignment: .trailing)
                            Text("Quedan").frame(width: 56, alignment: .trailing)
                        }
                        .font(.caption.weight(.bold)).foregroundColor(.suave)
                        .padding(.horizontal, 12).padding(.vertical, 8)
                        ForEach(filas) { f in
                            Divider().overlay(Color.linea)
                            HStack {
                                HStack(spacing: 4) {
                                    Text(f.nombre).lineLimit(2)
                                    if f.uds == 0 && (f.quedan ?? 0) > 0 {
                                        Text("nunca").font(.caption2.weight(.bold)).padding(.horizontal, 6).padding(.vertical, 1)
                                            .background(Capsule().fill(Color.agotadoBg))
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                Text("\(f.uds)").frame(width: 40, alignment: .trailing)
                                Text(dinero(f.total, oculto: ocultar)).frame(width: 70, alignment: .trailing)
                                Text("\(f.mercados)").frame(width: 44, alignment: .trailing)
                                Text(f.quedan.map(String.init) ?? "–").frame(width: 56, alignment: .trailing)
                            }
                            .font(.footnote).foregroundColor(.tinta)
                            .padding(.horizontal, 12).padding(.vertical, 7)
                        }
                        if orden == .flojos {
                            Text("Productos con más stock que la mitad de todo lo que has vendido de ellos.")
                                .font(.footnote).foregroundColor(.suave).padding(12)
                        }
                    }
                    .background(RoundedRectangle(cornerRadius: 16).fill(Color.tarjeta))
                }
                .padding(16)
            }
            .background(Color.fondo.ignoresSafeArea())
            .navigationTitle("Resumen")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { ocultar.toggle() } label: {
                        Image(systemName: ocultar ? "eye.slash" : "eye")
                    }
                    .accessibilityLabel(ocultar ? "Mostrar importes" : "Ocultar importes")
                }
            }
            .navigationDestination(for: ResumenMercado.self) { m in DetalleMercado(mercado: m).environmentObject(store) }
        }
    }

    // MARK: Podio

    private var podio: some View {
        let top: [FilaProducto] = Array(todasLasFilas
            .filter { $0.uds > 0 }
            .sorted { valor($0) > valor($1) }
            .prefix(3))
        let colores: [Color] = [.teja, .azul, .amarillo]
        let alturas: [CGFloat] = [120, 88, 64]
        let posiciones = [1, 0, 2].filter { $0 < top.count }
        return HStack(alignment: .bottom, spacing: 8) {
            ForEach(posiciones, id: \.self) { i in
                let f = top[i]
                VStack(spacing: 6) {
                    Text(f.nombre)
                        .font(.system(.footnote, design: .rounded).weight(.bold))
                        .foregroundColor(.tinta)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                    Text(metrica == .uds ? "\(f.uds) uds" : dinero(valor(f), oculto: ocultar))
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.suave)
                    ZStack {
                        RoundedRectangle(cornerRadius: 12).fill(colores[i])
                        Text("\(i + 1)")
                            .font(.system(size: 34, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                    }
                    .frame(height: alturas[i])
                }
                .frame(maxWidth: .infinity)
            }
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Gráfica

    @ViewBuilder
    private func grafica(_ rs: [ResumenMercado]) -> some View {
        let crono = rs.sorted { $0.primero < $1.primero }
        let barras: [BarraMercado] = metrica == .uds
            ? crono.map { BarraMercado(id: $0.id + "|u", nombre: $0.nombre, tipo: "Unidades", valor: Double($0.uds)) }
            : crono.flatMap { [BarraMercado(id: $0.id + "|b", nombre: $0.nombre, tipo: "Bruto", valor: $0.total),
                               BarraMercado(id: $0.id + "|n", nombre: $0.nombre, tipo: "Neto", valor: $0.neto)] }
        let sinCifras = ocultar && metrica != .uds
        VStack(alignment: .leading, spacing: 8) {
            Text("Ordenados por fecha, del más antiguo al más reciente")
                .font(.footnote).foregroundColor(.suave)
            Chart(barras) { b in
                BarMark(
                    x: .value(metrica == .uds ? "Unidades" : "€", b.valor),
                    y: .value("Mercado", b.nombre)
                )
                .foregroundStyle(by: .value("Tipo", b.tipo))
                .position(by: .value("Tipo", b.tipo))
                .cornerRadius(4)
                .annotation(position: .trailing) {
                    if !sinCifras {
                        Text(b.tipo == "Unidades" ? numero(b.valor) : Fmt.eur(b.valor))
                            .font(.caption2.weight(.semibold))
                            .foregroundColor(.suave)
                    }
                }
            }
            .chartForegroundStyleScale(domain: ["Bruto", "Neto", "Unidades"], range: [Color.teja, Color.azul, Color.amarillo])
            .chartXAxis(sinCifras ? .hidden : .automatic)
            .chartLegend(position: .bottom)
            .frame(height: CGFloat(crono.count) * (metrica == .uds ? 34 : 52) + 50)
        }
    }

    private func valor(_ f: FilaProducto) -> Double {
        switch metrica {
        case .eur: return f.total
        case .neto: return f.neto
        case .uds: return Double(f.uds)
        }
    }

    private func valor(_ m: ResumenMercado) -> Double {
        switch metrica {
        case .eur: return m.total
        case .neto: return m.neto
        case .uds: return Double(m.uds)
        }
    }

    private func titulo(_ t: String) -> some View {
        Text(t).font(.system(.title3, design: .rounded).weight(.semibold)).padding(.top, 6)
    }

    private func kpi(_ t: String, _ v: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(t).font(.caption.weight(.bold)).foregroundColor(.suave)
            Text(v).font(.system(.title3, design: .rounded).weight(.semibold)).foregroundColor(.tinta)
                .minimumScaleFactor(0.6).lineLimit(1)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color.tarjeta))
    }
}

struct DetalleMercado: View {
    @EnvironmentObject var store: Store
    @AppStorage("ocultarEuros") private var ocultar = false
    let mercado: ResumenMercado

    var body: some View {
        let vs = store.ventas.filter { $0.mercado == mercado.id }
        let dias: [(String, Double)] = Dictionary(grouping: vs, by: \.fecha)
            .map { e -> (String, Double) in (e.key, e.value.reduce(0.0) { $0 + $1.total }) }
            .sorted { $0.0 < $1.0 }
        let tarjeta: Double = vs.filter(\.tarjeta).reduce(0.0) { $0 + $1.total }
        let porProducto: [(String, String, Int, Double)] = Dictionary(grouping: vs, by: \.producto).map { e -> (String, String, Int, Double) in
            let k = e.key, v = e.value
            let u: Int = v.reduce(0) { $0 + $1.uds }
            let t: Double = v.reduce(0.0) { $0 + $1.total }
            return (k, v.first?.productoNombre ?? k, u, t)
        }.sorted { $0.3 > $1.3 }

        List {
            Section {
                let n = store.neto(vs)
                LabeledContent("Bruto", value: dinero(mercado.total, oculto: ocultar))
                LabeledContent("Coste de lo vendido", value: dinero(n.coste, oculto: ocultar))
                LabeledContent("Neto", value: dinero(n.neto, oculto: ocultar)).fontWeight(.bold)
                LabeledContent("Unidades", value: "\(mercado.uds)")
                LabeledContent("Con tarjeta", value: dinero(tarjeta, oculto: ocultar))
            }
            Section("Por día") {
                ForEach(dias, id: \.0) { d in
                    LabeledContent(d.0.isEmpty ? "sin fecha" : Fmt.diaBonito(d.0), value: dinero(d.1, oculto: ocultar))
                }
            }
            Section("Lo más vendido") {
                ForEach(porProducto, id: \.0) { p in
                    HStack {
                        Text(store.producto(p.0)?.nombre ?? p.1)
                        Spacer()
                        Text("\(p.2) uds").foregroundColor(.suave)
                        Text(dinero(p.3, oculto: ocultar)).fontWeight(.bold).frame(minWidth: 70, alignment: .trailing)
                    }
                }
            }
        }
        .navigationTitle(mercado.nombre)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button { ocultar.toggle() } label: {
                    Image(systemName: ocultar ? "eye.slash" : "eye")
                }
                .accessibilityLabel(ocultar ? "Mostrar importes" : "Ocultar importes")
            }
        }
    }
}
