import Foundation
import SwiftUI

struct Modelo: Codable, Identifiable, Hashable {
    var id: String
    var nombre: String
    var precio: Double
    var stock: Int?          // nil = no se controla el stock
    var coste: Double? = nil // precio de coste por unidad (materiales)
}

struct Producto: Codable, Identifiable, Hashable {
    var id: String
    var nombre: String
    var orden: Int
    var modelos: [Modelo]
    var archivado: Bool? = nil   // no sale en Vender (de temporada o en pausa)

    var estaArchivado: Bool { archivado ?? false }
}

struct Mercado: Codable, Identifiable, Hashable {
    var id: String
    var nombre: String
    var creado: String       // yyyy-MM-dd
}

struct Venta: Codable, Identifiable, Hashable {
    var id: String
    var mercado: String
    var fecha: String        // yyyy-MM-dd, hora local
    var producto: String
    var modelo: String
    var productoNombre: String
    var modeloNombre: String
    var uds: Int
    var precio: Double       // por unidad
    var total: Double
    var tarjeta: Bool
    var creado: Double       // segundos desde 1970
    var historica: Bool
    var coste: Double? = nil // coste por unidad cuando se vendió
}

struct CompraMaterial: Codable, Identifiable, Hashable {
    var id: String
    var nombre: String       // qué es (p. ej. Pana rosa, cremalleras 20 cm)
    var tipo: String         // Tela, Cremalleras, Hilos…
    var proveedor: String
    var fecha: String        // yyyy-MM-dd
    var cantidad: Double?
    var unidad: String       // m, uds, rollos, g…
    var ancho: Double?       // ancho en cm (telas)
    var medidas: String      // texto libre
    var precio: Double       // total pagado
    var notas: String

    var precioUnidad: Double? {
        guard let c = cantidad, c > 0 else { return nil }
        return precio / c
    }
}

struct Pieza: Codable, Identifiable, Hashable {
    var id: String
    var nombre: String       // delantero, asa, forro…
    var material: String     // id de la compra de material
    var largo: Double?       // cm
    var ancho: Double?       // cm
    var cantidad: Double?    // en la unidad del material (uds, g…)
    var copias: Int          // cuántas veces se corta
}

struct Patron: Codable, Identifiable, Hashable {
    var id: String
    var nombre: String
    var producto: String     // id del producto que se vende (opcional)
    var modelo: String? = nil // modelo concreto; nil o vacío = todos
    var piezas: [Pieza]
    var minutos: Double?     // tiempo de trabajo
    var extra: Double        // otros gastos (etiqueta, bolsa…)
    var precio: Double?      // precio de venta; si falta se usa el del producto
    var notas: String
}

struct Evento: Codable, Identifiable, Hashable {
    var id: String
    var nombre: String
    var lugar: String
    var inicio: String       // yyyy-MM-dd
    var fin: String          // yyyy-MM-dd
    var horario: String
    var estado: String       // Idea, Solicitado, Confirmado, Pagado, Descartado
    var coste: Double        // precio del puesto
    var gastos: Double       // gasolina, comida, alojamiento…
    var mercado: String      // id del mercado donde se apuntan las ventas
    var notas: String
}

struct Idea: Codable, Identifiable, Hashable {
    var id: String
    var nombre: String
    var notas: String
    var estado: String       // Idea, Probando, Incorporada, Descartada
    var fecha: String        // yyyy-MM-dd
    var precio: Double?      // precio de venta pensado
}

struct Datos: Codable {
    var productos: [Producto]
    var mercados: [Mercado]
    var ventas: [Venta]
    var materiales: [CompraMaterial] = []
    var patrones: [Patron] = []
    var eventos: [Evento] = []
    var ideas: [Idea] = []

    init(productos: [Producto], mercados: [Mercado], ventas: [Venta], materiales: [CompraMaterial] = [], patrones: [Patron] = [], eventos: [Evento] = [], ideas: [Idea] = []) {
        self.productos = productos; self.mercados = mercados; self.ventas = ventas; self.materiales = materiales; self.patrones = patrones; self.eventos = eventos; self.ideas = ideas
    }

    // Las copias antiguas no tienen materiales: se leen igual.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        productos = try c.decode([Producto].self, forKey: .productos)
        mercados = try c.decode([Mercado].self, forKey: .mercados)
        ventas = try c.decode([Venta].self, forKey: .ventas)
        materiales = try c.decodeIfPresent([CompraMaterial].self, forKey: .materiales) ?? []
        patrones = try c.decodeIfPresent([Patron].self, forKey: .patrones) ?? []
        eventos = try c.decodeIfPresent([Evento].self, forKey: .eventos) ?? []
        ideas = try c.decodeIfPresent([Idea].self, forKey: .ideas) ?? []
    }
}

// MARK: - Utilidades

enum Fmt {
    static let dia: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static func hoy() -> String { dia.string(from: Date()) }

    static func diaBonito(_ s: String) -> String {
        guard let d = dia.date(from: s) else { return s }
        let f = DateFormatter()
        f.locale = Locale(identifier: "es_ES")
        f.dateFormat = "EEE d MMM yyyy"
        return f.string(from: d)
    }

    static func hora(_ t: Double) -> String {
        guard t > 0 else { return "" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "es_ES")
        f.dateFormat = "HH:mm"
        return f.string(from: Date(timeIntervalSince1970: t))
    }

    static func eur(_ n: Double) -> String {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "es_ES")
        f.numberStyle = .decimal
        f.minimumFractionDigits = (n.rounded() == n) ? 0 : 2
        f.maximumFractionDigits = 2
        return (f.string(from: NSNumber(value: n)) ?? "\(n)") + " €"
    }

    static func slug(_ s: String) -> String {
        let base = s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "es_ES")).lowercased()
        var out = ""
        var guion = false
        for ch in base {
            if ch.isLetter && ch.isASCII || ch.isNumber && ch.isASCII {
                out.append(ch); guion = false
            } else if !guion && !out.isEmpty {
                out.append("-"); guion = true
            }
        }
        while out.hasSuffix("-") { out.removeLast() }
        return out.isEmpty ? "item" : String(out.prefix(40))
    }

    static func numero(_ s: String) -> Double? {
        Double(s.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces))
    }
}

// MARK: - Almacén

final class Store: ObservableObject {
    @Published var productos: [Producto] = []
    @Published var mercados: [Mercado] = []
    @Published var ventas: [Venta] = []
    @Published var materiales: [CompraMaterial] = []
    @Published var patrones: [Patron] = []
    @Published var eventos: [Evento] = []
    @Published var ideas: [Idea] = []
    @Published var error: String?

    private var url: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("datos.json")
    }

    init() { cargar() }

    func cargar() {
        if let data = try? Data(contentsOf: url), let d = try? JSONDecoder().decode(Datos.self, from: data) {
            aplicar(d)
        } else if let u = Bundle.main.url(forResource: "seed", withExtension: "json"),
                  let data = try? Data(contentsOf: u),
                  let d = Store.semilla(data) {
            aplicar(d)
            guardar()
        }
    }

    /// Lee los datos iniciales (formato compacto de listas) que vienen con la app.
    static func semilla(_ data: Data) -> Datos? {
        guard let raiz = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let ps = raiz["p"] as? [[Any]], let ms = raiz["m"] as? [[Any]], let vs = raiz["v"] as? [[Any]] else { return nil }
        func num(_ x: Any?) -> Double { (x as? NSNumber)?.doubleValue ?? 0 }
        var productos: [Producto] = []
        var nombresModelo: [String: String] = [:]
        for (i, p) in ps.enumerated() {
            let pid = p[0] as? String ?? ""
            let modelos: [Modelo] = (p[2] as? [[Any]] ?? []).map { m in
                let mid = m[0] as? String ?? ""
                let nombre = m[1] as? String ?? ""
                nombresModelo[pid + "|" + mid] = nombre
                return Modelo(id: mid, nombre: nombre, precio: num(m[2]), stock: (m[3] as? NSNumber)?.intValue)
            }
            productos.append(Producto(id: pid, nombre: p[1] as? String ?? pid, orden: i, modelos: modelos))
        }
        let nombresProducto = Dictionary(uniqueKeysWithValues: productos.map { ($0.id, $0.nombre) })
        let mercados = ms.map { Mercado(id: $0[0] as? String ?? "", nombre: $0[1] as? String ?? "", creado: $0[2] as? String ?? "") }
        var ventas: [Venta] = []
        for (i, v) in vs.enumerated() {
            let pid = v[2] as? String ?? "", mid = v[3] as? String ?? ""
            let uds = Int(num(v[4])), total = num(v[5])
            ventas.append(Venta(id: String(format: "h%04d", i + 1), mercado: v[0] as? String ?? "", fecha: v[1] as? String ?? "",
                                producto: pid, modelo: mid, productoNombre: nombresProducto[pid] ?? pid,
                                modeloNombre: nombresModelo[pid + "|" + mid] ?? "", uds: uds,
                                precio: uds > 0 ? total / Double(uds) : total, total: total,
                                tarjeta: num(v[6]) == 1, creado: 0, historica: true))
        }
        return Datos(productos: productos, mercados: mercados, ventas: ventas)
    }

    private func aplicar(_ d: Datos) {
        productos = d.productos.sorted { ($0.orden, $0.nombre) < ($1.orden, $1.nombre) }
        mercados = d.mercados
        ventas = d.ventas
        materiales = d.materiales
        patrones = d.patrones
        eventos = d.eventos
        ideas = d.ideas
    }

    func guardar() {
        do {
            let data = try JSONEncoder().encode(Datos(productos: productos, mercados: mercados, ventas: ventas, materiales: materiales, patrones: patrones, eventos: eventos, ideas: ideas))
            try data.write(to: url, options: .atomic)
        } catch {
            self.error = "No se pudieron guardar los datos: \(error.localizedDescription)"
        }
    }

    // Copia de seguridad
    func exportarCopia() -> URL? {
        let f = FileManager.default.temporaryDirectory.appendingPathComponent("Cucadinas copia \(Fmt.hoy()).json")
        guard let data = try? JSONEncoder().encode(Datos(productos: productos, mercados: mercados, ventas: ventas, materiales: materiales, patrones: patrones, eventos: eventos, ideas: ideas)) else { return nil }
        try? data.write(to: f, options: .atomic)
        return f
    }

    func restaurar(desde u: URL) -> Bool {
        let acceso = u.startAccessingSecurityScopedResource()
        defer { if acceso { u.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: u), let d = try? JSONDecoder().decode(Datos.self, from: data) else { return false }
        aplicar(d)
        guardar()
        return true
    }

    func exportarCSV() -> [URL] {
        func campo(_ s: String) -> String { "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\"" }
        func num(_ n: Double) -> String { String(format: "%.2f", n).replacingOccurrences(of: ".", with: ",") }
        var inv = "Producto;Modelo;Precio;Quedan\n"
        for p in productos {
            for m in p.modelos {
                let q = quedan(p, m).map(String.init) ?? ""
                inv += [campo(p.nombre), campo(m.nombre), num(m.precio), q].joined(separator: ";") + "\n"
            }
        }
        var ven = "Mercado;Fecha;Producto;Modelo;Uds;Precio;Total;Pago\n"
        let nombres = Dictionary(uniqueKeysWithValues: mercados.map { ($0.id, $0.nombre) })
        for v in ventas.sorted(by: { ($0.fecha, $0.creado) < ($1.fecha, $1.creado) }) {
            ven += [campo(nombres[v.mercado] ?? v.mercado), v.fecha, campo(v.productoNombre), campo(v.modeloNombre),
                    String(v.uds), num(v.precio), num(v.total), v.tarjeta ? "Tarjeta" : "Efectivo"].joined(separator: ";") + "\n"
        }
        var mat = "Fecha;Material;Tipo;Proveedor;Cantidad;Unidad;Ancho (cm);Medidas;Precio;Precio por unidad;Notas\n"
        for t in materiales.sorted(by: { $0.fecha < $1.fecha }) {
            mat += [t.fecha, campo(t.nombre), campo(t.tipo), campo(t.proveedor), t.cantidad.map(num) ?? "", campo(t.unidad),
                    t.ancho.map(num) ?? "", campo(t.medidas), num(t.precio), t.precioUnidad.map(num) ?? "", campo(t.notas)].joined(separator: ";") + "\n"
        }
        let dir = FileManager.default.temporaryDirectory
        let a = dir.appendingPathComponent("Cucadinas inventario \(Fmt.hoy()).csv")
        let b = dir.appendingPathComponent("Cucadinas ventas \(Fmt.hoy()).csv")
        let c = dir.appendingPathComponent("Cucadinas materiales \(Fmt.hoy()).csv")
        // BOM para que Excel lea bien las tildes
        try? ("\u{FEFF}" + inv).write(to: a, atomically: true, encoding: .utf8)
        try? ("\u{FEFF}" + ven).write(to: b, atomically: true, encoding: .utf8)
        try? ("\u{FEFF}" + mat).write(to: c, atomically: true, encoding: .utf8)
        return [a, b, c]
    }

    // MARK: Cálculos

    func vendidasNuevas(_ pid: String, _ mid: String) -> Int {
        ventas.reduce(0) { $0 + (!$1.historica && $1.producto == pid && $1.modelo == mid ? $1.uds : 0) }
    }

    func quedan(_ p: Producto, _ m: Modelo) -> Int? {
        guard let s = m.stock else { return nil }
        return s - vendidasNuevas(p.id, m.id)
    }

    func totalQuedan(_ p: Producto) -> Int? {
        var t: Int? = nil
        for m in p.modelos { if let q = quedan(p, m) { t = (t ?? 0) + q } }
        return t
    }

    func producto(_ id: String) -> Producto? { productos.first { $0.id == id } }

    // MARK: Acciones

    func apuntar(mercado: String, p: Producto, m: Modelo, uds: Int, precio: Double, tarjeta: Bool) {
        let v = Venta(id: UUID().uuidString, mercado: mercado, fecha: Fmt.hoy(), producto: p.id, modelo: m.id,
                      productoNombre: p.nombre, modeloNombre: m.nombre, uds: uds, precio: precio,
                      total: (Double(uds) * precio * 100).rounded() / 100, tarjeta: tarjeta,
                      creado: Date().timeIntervalSince1970, historica: false,
                      coste: costeModelo(p.id, m.id))
        ventas.append(v)
        guardar()
    }

    func borrar(_ v: Venta) {
        ventas.removeAll { $0.id == v.id }
        guardar()
    }

    func nuevoMercado(_ nombre: String) -> String {
        var id = Fmt.slug(nombre)
        while mercados.contains(where: { $0.id == id }) { id += "-2" }
        mercados.append(Mercado(id: id, nombre: nombre, creado: Fmt.hoy()))
        guardar()
        return id
    }

    func sumarFabricadas(_ pid: String, _ mid: String, _ n: Int) {
        guard let pi = productos.firstIndex(where: { $0.id == pid }),
              let mi = productos[pi].modelos.firstIndex(where: { $0.id == mid }), n != 0 else { return }
        let actual = productos[pi].modelos[mi].stock
        productos[pi].modelos[mi].stock = (actual ?? vendidasNuevas(pid, mid)) + n
        guardar()
    }

    /// Guarda un producto editado. `quedan` por modelo: lo que queda ahora (nil = sin contar).
    func guardarProducto(_ p: Producto, quedan: [String: Int?]) {
        var p = p
        for i in p.modelos.indices {
            let id = p.modelos[i].id
            if let q = quedan[id] {
                p.modelos[i].stock = q.map { $0 + vendidasNuevas(p.id, id) }
            }
        }
        if let i = productos.firstIndex(where: { $0.id == p.id }) {
            // conservar el precio de coste de los modelos que ya existían
            for j in p.modelos.indices where p.modelos[j].coste == nil {
                p.modelos[j].coste = productos[i].modelos.first { $0.id == p.modelos[j].id }?.coste
            }
            productos[i] = p
        } else {
            productos.append(p)
        }
        guardar()
    }

    func guardarMaterial(_ t: CompraMaterial) {
        var t = t
        if t.id.isEmpty { t.id = UUID().uuidString }
        if let i = materiales.firstIndex(where: { $0.id == t.id }) { materiales[i] = t } else { materiales.append(t) }
        guardar()
    }

    func borrarMaterial(_ t: CompraMaterial) {
        materiales.removeAll { $0.id == t.id }
        guardar()
    }

    func guardarPatron(_ p: Patron) {
        var p = p
        if p.id.isEmpty { p.id = UUID().uuidString }
        if let i = patrones.firstIndex(where: { $0.id == p.id }) { patrones[i] = p } else { patrones.append(p) }
        guardar()
    }

    func borrarPatron(_ p: Patron) {
        patrones.removeAll { $0.id == p.id }
        guardar()
    }

    func archivar(_ pid: String, _ si: Bool) {
        guard let i = productos.firstIndex(where: { $0.id == pid }) else { return }
        productos[i].archivado = si ? true : nil
        guardar()
    }

    func guardarIdea(_ d: Idea) {
        var d = d
        if d.id.isEmpty { d.id = UUID().uuidString }
        if let i = ideas.firstIndex(where: { $0.id == d.id }) { ideas[i] = d } else { ideas.append(d) }
        guardar()
    }

    func borrarIdea(_ d: Idea) {
        ideas.removeAll { $0.id == d.id }
        guardar()
    }

    /// Crea un producto nuevo a partir de una idea y la marca como incorporada.
    func incorporar(_ d: Idea) {
        let nombre = d.nombre.trimmingCharacters(in: .whitespaces)
        let p = Producto(id: nuevoIdProducto(nombre), nombre: nombre, orden: (productos.map(\.orden).max() ?? 0) + 1,
                         modelos: [Modelo(id: "general", nombre: "", precio: d.precio ?? 0, stock: 0)])
        productos.append(p)
        var d = d
        d.estado = "Incorporada"
        guardarIdea(d)
    }

    func guardarEvento(_ e: Evento) {
        var e = e
        if e.id.isEmpty { e.id = UUID().uuidString }
        if let i = eventos.firstIndex(where: { $0.id == e.id }) { eventos[i] = e } else { eventos.append(e) }
        guardar()
    }

    func borrarEvento(_ e: Evento) {
        eventos.removeAll { $0.id == e.id }
        guardar()
    }

    // MARK: Costes y beneficio

    func costeModelo(_ pid: String, _ mid: String) -> Double? {
        producto(pid)?.modelos.first { $0.id == mid }?.coste
    }

    /// Pone el precio de coste a un modelo, o a todos los del producto si `mid` es nil o vacío.
    func ponerCoste(_ pid: String, _ mid: String?, _ valor: Double?) {
        guard let i = productos.firstIndex(where: { $0.id == pid }) else { return }
        for j in productos[i].modelos.indices where (mid ?? "").isEmpty || productos[i].modelos[j].id == mid {
            productos[i].modelos[j].coste = valor
        }
        guardar()
    }

    /// Coste por unidad de una venta: el que tenía al venderse o, si no, el actual del modelo.
    func costeUnidad(_ v: Venta) -> Double? { v.coste ?? costeModelo(v.producto, v.modelo) }

    /// Facturación neta (ventas menos coste de materiales) y cuántas ventas no tienen coste.
    func neto(_ vs: [Venta]) -> (bruto: Double, coste: Double, neto: Double, sinCoste: Int) {
        var b = 0.0, c = 0.0, sin = 0
        for v in vs {
            b += v.total
            if let cu = costeUnidad(v) { c += cu * Double(v.uds) } else { sin += 1 }
        }
        return (b, c, b - c, sin)
    }

    func material(_ id: String) -> CompraMaterial? { materiales.first { $0.id == id } }

    /// Coste de una pieza del patrón. `merma`: % extra de tela por desperdicio. nil si falta algún dato.
    func coste(_ pz: Pieza, merma: Double) -> Double? {
        guard let m = material(pz.material), let pu = m.precioUnidad else { return nil }
        let n = Double(max(pz.copias, 1))
        let f = 1 + max(merma, 0) / 100
        if m.unidad == "m", let l = pz.largo, l > 0 {
            if let a = pz.ancho, a > 0, let at = m.ancho, at > 0 {
                // €/m dividido entre los cm² de un metro de tela (100 cm × ancho)
                return pu * l * a * n * f / (100 * at)
            }
            return pu * l / 100 * n * f
        }
        if let c = pz.cantidad, c > 0 { return pu * c * n * (m.unidad == "m" ? f : 1) }
        return nil
    }

    func precioVenta(_ p: Patron) -> Double? {
        if let v = p.precio { return v }
        return producto(p.producto)?.modelos.map(\.precio).min()
    }

    func nuevoIdProducto(_ nombre: String) -> String {
        var id = Fmt.slug(nombre)
        while productos.contains(where: { $0.id == id }) { id += "-2" }
        return id
    }
}

// MARK: - Colores de la marca

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
    static func dyn(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(Color(hex: dark)) : UIColor(Color(hex: light)) })
    }
    static let fondo = Color.dyn(0xF0E8E1, 0x231D1A)
    static let tarjeta = Color.dyn(0xFFFAF6, 0x322925)
    static let tinta = Color.dyn(0x3B2C26, 0xF3E9E2)
    static let suave = Color.dyn(0x7A645A, 0xC2AFA4)
    static let linea = Color.dyn(0xE2D3C8, 0x4A3E38)
    static let teja = Color(hex: 0xE17349)
    static let azul = Color(hex: 0x8DBBB8)
    static let amarillo = Color(hex: 0xF0B35B)
    static let rosa = Color(hex: 0xEAAEB2)
    static let okBg = Color.dyn(0xDCEFE9, 0x23403A)
    static let pocoBg = Color.dyn(0xFBE7C4, 0x4A3A1C)
    static let agotadoBg = Color.dyn(0xF8D6D8, 0x4C2A2D)
}

struct Insignia: View {
    let quedan: Int?
    var body: some View {
        let (txt, bg): (String, Color) = {
            guard let q = quedan else { return ("sin contar", .clear) }
            if q <= 0 { return (q < 0 ? "\(q)" : "0", .agotadoBg) }
            if q <= 2 { return ("\(q)", .pocoBg) }
            return ("\(q)", .okBg)
        }()
        Text(txt)
            .font(.system(.subheadline, design: .rounded).weight(.bold))
            .foregroundColor(quedan == nil ? .suave : .tinta)
            .padding(.horizontal, 10).padding(.vertical, 4)
            .background(Capsule().fill(bg))
    }
}

struct Logo: View {
    var body: some View {
        Image("Logo")
            .resizable()
            .scaledToFit()
            .frame(height: 30)
            .accessibilityLabel("Cucadinas")
    }
}
