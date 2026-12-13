import SwiftUI

struct ResumenMercado: Identifiable, Hashable {
    let id: String
    let nombre: String
    let total: Double
    let uds: Int
    let ultimo: String
}

enum OrdenProductos: String, CaseIterable, Identifiable {
    case eur = "Más €", uds = "Más uds", flojos = "No salen"
    var id: String { rawValue }
}

struct FilaProducto: Identifiable {
    let id: String
    let nombre: String
    let uds: Int
    let total: Double
    let mercados: Int
    let quedan: Int?
}

struct ResumenView: View {
    @EnvironmentObject var store: Store
    @State private var orden: OrdenProductos = .eur

    private var resumen: [ResumenMercado] {
        let grupos = Dictionary(grouping: store.ventas, by: \.mercado)
        return store.mercados.compactMap { m in
            let vs = grupos[m.id] ?? []
            if vs.isEmpty { return nil }
            return ResumenMercado(id: m.id, nombre: m.nombre, total: vs.reduce(0) { $0 + $1.total },
                                  uds: vs.reduce(0) { $0 + $1.uds }, ultimo: vs.map(\.fecha).max() ?? m.creado)
        }
        .sorted { $0.total > $1.total }
    }

    private var filas: [FilaProducto] {
        var uds: [String: Int] = [:], tot: [String: Double] = [:], mk: [String: Set<String>] = [:]
        for v in store.ventas {
            uds[v.producto, default: 0] += v.uds
            tot[v.producto, default: 0] += v.total
            mk[v.producto, default: []].insert(v.mercado)
        }
        var r = store.productos.map { p in
            FilaProducto(id: p.id, nombre: p.nombre, uds: uds[p.id] ?? 0, total: tot[p.id] ?? 0,
                         mercados: mk[p.id]?.count ?? 0, quedan: store.totalQuedan(p))
        }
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
                    HStack(spacing: 8) {
                        kpi("Facturado", Fmt.eur(rs.reduce(0) { $0 + $1.total }))
                        kpi("Unidades", "\(rs.reduce(0) { $0 + $1.uds })")
                        kpi("Mercados", "\(rs.count)")
                    }

                    Text("Por mercado").font(.system(.title3, design: .rounded).weight(.semibold)).padding(.top, 6)
                    let maximo = max(rs.first?.total ?? 1, 1)
                    VStack(spacing: 0) {
                        ForEach(Array(rs.enumerated()), id: \.element.id) { i, m in
                            NavigationLink(value: m) {
                                VStack(alignment: .leading, spacing: 5) {
                                    HStack {
                                        Text(m.nombre).fontWeight(.semibold).foregroundColor(.tinta).multilineTextAlignment(.leading)
                                        Spacer()
                                        Text(Fmt.eur(m.total)).fontWeight(.bold).foregroundColor(.tinta)
                                    }
                                    GeometryReader { g in
                                        ZStack(alignment: .leading) {
                                            Capsule().fill(Color.fondo)
                                            Capsule().fill(i < 3 ? Color.teja : Color.azul)
                                                .frame(width: max(6, g.size.width * m.total / maximo))
                                        }
                                    }
                                    .frame(height: 10)
                                    Text("\(m.uds) uds · \(Fmt.diaBonito(m.ultimo))").font(.footnote).foregroundColor(.suave)
                                }
                                .padding(.vertical, 9).padding(.horizontal, 14)
                            }
                            .buttonStyle(.plain)
                            Divider().overlay(Color.linea)
                        }
                    }
                    .background(RoundedRectangle(cornerRadius: 16).fill(Color.tarjeta))

                    Text("Por producto").font(.system(.title3, design: .rounded).weight(.semibold)).padding(.top, 6)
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
                                Text(Fmt.eur(f.total)).frame(width: 70, alignment: .trailing)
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
            .navigationDestination(for: ResumenMercado.self) { m in DetalleMercado(mercado: m).environmentObject(store) }
        }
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
                LabeledContent("Total", value: Fmt.eur(mercado.total))
                LabeledContent("Unidades", value: "\(mercado.uds)")
                LabeledContent("Con tarjeta", value: Fmt.eur(tarjeta))
            }
            Section("Por día") {
                ForEach(dias, id: \.0) { d in
                    LabeledContent(d.0.isEmpty ? "sin fecha" : Fmt.diaBonito(d.0), value: Fmt.eur(d.1))
                }
            }
            Section("Lo más vendido") {
                ForEach(porProducto, id: \.0) { p in
                    HStack {
                        Text(store.producto(p.0)?.nombre ?? p.1)
                        Spacer()
                        Text("\(p.2) uds").foregroundColor(.suave)
                        Text(Fmt.eur(p.3)).fontWeight(.bold).frame(minWidth: 70, alignment: .trailing)
                    }
                }
            }
        }
        .navigationTitle(mercado.nombre)
        .navigationBarTitleDisplayMode(.inline)
    }
}
