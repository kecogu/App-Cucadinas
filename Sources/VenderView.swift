import SwiftUI

struct VenderView: View {
    @EnvironmentObject var store: Store
    @AppStorage("mercadoActual") private var actual: String = ""
    @AppStorage("ocultarEuros") private var ocultar = false
    @State private var busqueda = ""
    @State private var vendiendo: Producto?
    @State private var eligiendoMercado = false
    @State private var aBorrar: Venta?

    private var mercado: Mercado? { store.mercados.first { $0.id == actual } }
    private var ventasMercado: [Venta] {
        store.ventas.filter { $0.mercado == actual }.sorted { ($0.fecha, $0.creado) > ($1.fecha, $1.creado) }
    }
    private var lista: [Producto] {
        let q = Fmt.slug(busqueda)
        let activos = store.productos.filter { !$0.estaArchivado }
        if busqueda.trimmingCharacters(in: .whitespaces).isEmpty { return activos }
        return activos.filter { p in
            Fmt.slug(p.nombre + " " + p.modelos.map(\.nombre).joined(separator: " ")).contains(q)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    caja
                    if mercado == nil {
                        Button { eligiendoMercado = true } label: {
                            Label("Elige o crea un mercado para empezar", systemImage: "mappin.and.ellipse")
                                .frame(maxWidth: .infinity, minHeight: 52)
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 10)], spacing: 10) {
                        ForEach(lista) { p in
                            BotonProducto(p: p) {
                                if mercado == nil { eligiendoMercado = true } else { vendiendo = p }
                            }
                        }
                    }
                    if lista.isEmpty {
                        Text("No hay ningún producto con ese nombre.").foregroundColor(.suave).frame(maxWidth: .infinity)
                    }
                    ventasLista
                }
                .padding(16)
            }
            .background(Color.fondo.ignoresSafeArea())
            .searchable(text: $busqueda, placement: .navigationBarDrawer(displayMode: .always), prompt: "Buscar producto")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) { Logo() }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { eligiendoMercado = true } label: {
                        HStack(spacing: 4) {
                            Text(mercado?.nombre ?? "Mercado").lineLimit(1)
                            Image(systemName: "chevron.down").font(.caption.weight(.bold))
                        }
                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                        .padding(.horizontal, 12).padding(.vertical, 7)
                        .overlay(Capsule().strokeBorder(Color.teja, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])))
                    }
                    .frame(maxWidth: 200)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .sheet(item: $vendiendo) { p in
                VentaSheet(producto: p, mercadoId: actual).environmentObject(store)
            }
            .sheet(isPresented: $eligiendoMercado) {
                MercadoSheet(actual: $actual).environmentObject(store)
            }
            .confirmationDialog("¿Borrar esta venta?", isPresented: Binding(get: { aBorrar != nil }, set: { if !$0 { aBorrar = nil } }), titleVisibility: .visible) {
                Button("Borrar venta", role: .destructive) { if let v = aBorrar { store.borrar(v) }; aBorrar = nil }
                Button("Cancelar", role: .cancel) { aBorrar = nil }
            } message: {
                if let v = aBorrar { Text("\(v.productoNombre)\(v.modeloNombre.isEmpty ? "" : " – " + v.modeloNombre) · \(Fmt.eur(v.total))") }
            }
        }
    }

    private var caja: some View {
        let vs = ventasMercado
        let hoy = Fmt.hoy()
        let totalHoy = vs.filter { $0.fecha == hoy }.reduce(0) { $0 + $1.total }
        let total = vs.reduce(0) { $0 + $1.total }
        let uds = vs.reduce(0) { $0 + $1.uds }
        let tarjeta = vs.filter(\.tarjeta).reduce(0) { $0 + $1.total }
        let neto = store.neto(vs).neto
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Bruto de hoy, \(Fmt.diaBonito(hoy))").font(.footnote.weight(.bold)).opacity(0.9)
                    Text(dinero(totalHoy, oculto: ocultar)).font(.system(size: 44, weight: .semibold, design: .rounded))
                        .minimumScaleFactor(0.6).lineLimit(1)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("Todo el mercado").font(.footnote.weight(.bold)).opacity(0.9)
                    Text(dinero(total, oculto: ocultar)).font(.system(size: 24, weight: .semibold, design: .rounded))
                    Text("bruto · \(uds) uds").font(.caption.weight(.bold)).opacity(0.9)
                    Text("Neto \(dinero(neto, oculto: ocultar))").font(.footnote.weight(.bold))
                }
            }
            HStack(spacing: 16) {
                Text("Efectivo \(dinero(total - tarjeta, oculto: ocultar))")
                Text("Tarjeta \(dinero(tarjeta, oculto: ocultar))")
                Spacer()
                Button { ocultar.toggle() } label: {
                    Image(systemName: ocultar ? "eye.slash" : "eye").font(.body.weight(.semibold))
                }
                .foregroundColor(.white)
                .accessibilityLabel(ocultar ? "Mostrar importes" : "Ocultar importes")
            }
            .font(.footnote.weight(.bold))
        }
        .foregroundColor(.white)
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 20).fill(Color.teja))
    }

    @ViewBuilder private var ventasLista: some View {
        if mercado != nil {
            HStack {
                Text("Ventas de este mercado").font(.system(.title3, design: .rounded).weight(.semibold))
                Spacer()
                Text("\(ventasMercado.count)").foregroundColor(.suave)
            }
            .padding(.top, 8)
            if ventasMercado.isEmpty {
                Text("Aún no has apuntado ventas aquí.").foregroundColor(.suave)
                    .frame(maxWidth: .infinity).padding(20)
                    .background(RoundedRectangle(cornerRadius: 16).fill(Color.tarjeta))
            } else {
                VStack(spacing: 0) {
                    ForEach(ventasMercado) { v in
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(v.productoNombre)\(v.modeloNombre.isEmpty ? "" : " – " + v.modeloNombre)\(v.uds > 1 ? " ×\(v.uds)" : "")")
                                    .foregroundColor(.tinta)
                                Text([Fmt.diaBonito(v.fecha), Fmt.hora(v.creado), v.tarjeta ? "tarjeta" : "efectivo"].filter { !$0.isEmpty }.joined(separator: " · "))
                                    .font(.footnote).foregroundColor(.suave)
                            }
                            Spacer()
                            Text(dinero(v.total, oculto: ocultar)).fontWeight(.bold).foregroundColor(.tinta)
                            Button { aBorrar = v } label: {
                                Image(systemName: "xmark").foregroundColor(.suave).frame(width: 40, height: 40)
                            }
                            .accessibilityLabel("Borrar venta")
                        }
                        .padding(.leading, 14).padding(.vertical, 6)
                        Divider().overlay(Color.linea)
                    }
                }
                .background(RoundedRectangle(cornerRadius: 16).fill(Color.tarjeta))
            }
        }
    }
}

struct BotonProducto: View {
    @EnvironmentObject var store: Store
    let p: Producto
    let accion: () -> Void

    var body: some View {
        let t = store.totalQuedan(p)
        let precios = Set(p.modelos.map(\.precio))
        let minimo = precios.min() ?? 0
        Button(action: accion) {
            VStack(alignment: .leading, spacing: 6) {
                Text(p.nombre).font(.system(.body, design: .rounded).weight(.bold)).foregroundColor(.tinta)
                    .multilineTextAlignment(.leading).lineLimit(2)
                Spacer(minLength: 0)
                HStack {
                    Text(precios.count > 1 ? "desde \(Fmt.eur(minimo))" : Fmt.eur(minimo))
                    Spacer()
                    if let t { Text(t <= 0 ? "agotado" : "quedan \(t)") }
                }
                .font(.footnote).foregroundColor(.suave)
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 78, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 16).fill(Color.tarjeta))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.linea, lineWidth: 1))
            .opacity(t == 0 ? 0.55 : 1)
        }
        .buttonStyle(.plain)
    }
}

struct VentaSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let producto: Producto
    let mercadoId: String
    @State private var modeloId: String = ""
    @State private var uds = 1
    @State private var precioTexto = ""
    @State private var tarjeta = false

    private var modelo: Modelo? { producto.modelos.first { $0.id == modeloId } }
    private var precio: Double? { Fmt.numero(precioTexto) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if producto.modelos.count > 1 {
                        Text("Elige el modelo").font(.headline)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 8)], spacing: 8) {
                            ForEach(producto.modelos) { m in
                                let q = store.quedan(producto, m)
                                let sel = m.id == modeloId
                                Button {
                                    modeloId = m.id
                                    precioTexto = texto(m.precio)
                                } label: {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(m.nombre.isEmpty ? "sin modelo" : m.nombre).fontWeight(.bold).lineLimit(2)
                                        Text(Fmt.eur(m.precio) + (q == nil ? "" : (q! <= 0 ? " · agotado" : " · quedan \(q!)")))
                                            .font(.caption.weight(.semibold)).opacity(0.85)
                                    }
                                    .foregroundColor(sel ? .white : .tinta)
                                    .padding(10)
                                    .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
                                    .background(RoundedRectangle(cornerRadius: 14).fill(sel ? Color.teja : Color.tarjeta))
                                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(sel ? Color.teja : Color.linea, lineWidth: 1.5))
                                    .opacity(!sel && (q ?? 1) <= 0 ? 0.55 : 1)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    HStack(alignment: .bottom, spacing: 16) {
                        VStack(alignment: .leading) {
                            Text("Unidades").font(.headline)
                            HStack(spacing: 0) {
                                Button { if uds > 1 { uds -= 1 } } label: { Image(systemName: "minus").frame(width: 50, height: 50) }
                                Text("\(uds)").font(.system(.title2, design: .rounded).weight(.semibold)).frame(minWidth: 36)
                                Button { uds += 1 } label: { Image(systemName: "plus").frame(width: 50, height: 50) }
                            }
                            .font(.title3.weight(.bold))
                            .foregroundColor(.tinta)
                            .background(RoundedRectangle(cornerRadius: 14).fill(Color.tarjeta))
                        }
                        VStack(alignment: .leading) {
                            Text("Precio por unidad").font(.headline)
                            HStack {
                                TextField("0", text: $precioTexto).keyboardType(.decimalPad)
                                Text("€").foregroundColor(.suave)
                            }
                            .font(.title3)
                            .padding(.horizontal, 14).frame(height: 50)
                            .background(RoundedRectangle(cornerRadius: 14).fill(Color.tarjeta))
                        }
                    }

                    Text("Cómo pagó").font(.headline)
                    Picker("Cómo pagó", selection: $tarjeta) {
                        Text("Efectivo").tag(false)
                        Text("Tarjeta").tag(true)
                    }
                    .pickerStyle(.segmented)

                    Button {
                        guard let m = modelo, let pr = precio, pr >= 0 else { return }
                        store.apuntar(mercado: mercadoId, p: producto, m: m, uds: uds, precio: pr, tarjeta: tarjeta)
                        dismiss()
                    } label: {
                        Text(modelo == nil ? "Elige un modelo" : "Apuntar venta · \(Fmt.eur(Double(uds) * (precio ?? 0)))")
                            .font(.system(.title3, design: .rounded).weight(.bold))
                            .frame(maxWidth: .infinity, minHeight: 56)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(modelo == nil || precio == nil)
                    .padding(.top, 6)
                }
                .padding(16)
            }
            .background(Color.fondo.ignoresSafeArea())
            .navigationTitle(producto.nombre)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cerrar") { dismiss() } } }
            .onAppear {
                if producto.modelos.count == 1, let m = producto.modelos.first {
                    modeloId = m.id
                    precioTexto = texto(m.precio)
                } else {
                    precioTexto = texto(producto.modelos.first?.precio ?? 0)
                }
            }
        }
        .presentationDetents([.large])
    }

    private func texto(_ n: Double) -> String {
        n.rounded() == n ? String(Int(n)) : String(format: "%.2f", n).replacingOccurrences(of: ".", with: ",")
    }
}

struct MercadoSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @Binding var actual: String
    @State private var nuevo = ""

    var body: some View {
        NavigationStack {
            List {
                Section("Nuevo mercado") {
                    HStack {
                        TextField("p. ej. Nueva Llanes 2026", text: $nuevo)
                        Button("Crear") {
                            let n = nuevo.trimmingCharacters(in: .whitespaces)
                            guard !n.isEmpty else { return }
                            actual = store.nuevoMercado(n)
                            dismiss()
                        }
                        .fontWeight(.bold)
                        .disabled(nuevo.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
                Section("Tus mercados") {
                    ForEach(store.mercados.sorted { $0.creado > $1.creado }) { m in
                        Button {
                            actual = m.id
                            dismiss()
                        } label: {
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(m.nombre).foregroundColor(.tinta)
                                    Text(Fmt.diaBonito(m.creado)).font(.footnote).foregroundColor(.suave)
                                }
                                Spacer()
                                if m.id == actual { Image(systemName: "checkmark").foregroundColor(.teja) }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Mercado")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cerrar") { dismiss() } } }
        }
    }
}
