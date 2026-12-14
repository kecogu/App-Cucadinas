import SwiftUI

let estadosIdea = ["Idea", "Probando", "Incorporada", "Descartada"]

/// Ideas de productos nuevos para Cucadinas.
struct IdeasView: View {
    @EnvironmentObject var store: Store
    @State private var editando: Idea?
    @State private var aBorrar: Idea?
    @State private var busqueda = ""

    private func de(_ estado: String) -> [Idea] {
        let q = Fmt.slug(busqueda)
        let vacio = busqueda.trimmingCharacters(in: .whitespaces).isEmpty
        return store.ideas
            .filter { $0.estado == estado && (vacio || Fmt.slug($0.nombre + " " + $0.notas).contains(q)) }
            .sorted { $0.fecha > $1.fecha }
    }

    var body: some View {
        List {
            if store.ideas.isEmpty {
                Section {
                    Text("Apunta aquí los productos que te gustaría hacer: el nombre, qué materiales llevaría, a cuánto lo venderías… Cuando lo tengas claro, pásalo a tus productos con un toque.")
                        .font(.subheadline).foregroundColor(.suave).padding(.vertical, 4)
                }
                .listRowBackground(Color.tarjeta)
            }
            ForEach(estadosIdea, id: \.self) { estado in
                let lista = de(estado)
                if !lista.isEmpty {
                    Section(estado == "Idea" ? "Ideas" : estado == "Probando" ? "Probando" : estado == "Incorporada" ? "Ya incorporadas" : "Descartadas") {
                        ForEach(lista) { d in
                            Button { editando = d } label: { fila(d) }
                                .swipeActions {
                                    Button(role: .destructive) { aBorrar = d } label: { Label("Borrar", systemImage: "trash") }
                                }
                        }
                    }
                    .listRowBackground(Color.tarjeta)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.fondo.ignoresSafeArea())
        .searchable(text: $busqueda, prompt: "Buscar idea")
        .navigationTitle("Ideas")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    editando = Idea(id: "", nombre: "", notas: "", estado: "Idea", fecha: Fmt.hoy(), precio: nil)
                } label: { Label("Idea", systemImage: "plus") }
            }
        }
        .sheet(item: $editando) { d in EditarIdea(original: d).environmentObject(store) }
        .confirmationDialog("¿Borrar esta idea?", isPresented: Binding(get: { aBorrar != nil }, set: { if !$0 { aBorrar = nil } }), titleVisibility: .visible) {
            Button("Borrar", role: .destructive) { if let d = aBorrar { store.borrarIdea(d) }; aBorrar = nil }
            Button("Cancelar", role: .cancel) { aBorrar = nil }
        } message: {
            if let d = aBorrar { Text(d.nombre) }
        }
    }

    private func fila(_ d: Idea) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline) {
                Text(d.nombre.isEmpty ? "Sin nombre" : d.nombre).fontWeight(.bold).foregroundColor(.tinta)
                    .strikethrough(d.estado == "Descartada")
                Spacer()
                if let p = d.precio { Text(Fmt.eur(p)).font(.subheadline).foregroundColor(.suave) }
            }
            if !d.notas.isEmpty {
                Text(d.notas).font(.footnote).foregroundColor(.suave).lineLimit(2)
            }
            Text(Fmt.diaBonito(d.fecha)).font(.caption).foregroundColor(.suave)
        }
        .padding(.vertical, 2)
    }
}

struct EditarIdea: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let original: Idea
    @State private var d: Idea
    @State private var precio: String
    @State private var confirmar = false

    init(original: Idea) {
        self.original = original
        _d = State(initialValue: original)
        _precio = State(initialValue: original.precio.map(numero) ?? "")
    }

    private var actual: Idea {
        var a = d
        a.nombre = a.nombre.trimmingCharacters(in: .whitespaces)
        a.notas = a.notas.trimmingCharacters(in: .whitespacesAndNewlines)
        a.precio = Fmt.numero(precio)
        return a
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Idea") {
                    TextField("Producto (p. ej. Funda de gafas acolchada)", text: $d.nombre)
                    Picker("Estado", selection: $d.estado) {
                        ForEach(estadosIdea, id: \.self) { Text($0).tag($0) }
                    }
                    HStack {
                        Text("Lo vendería a")
                        TextField("0", text: $precio).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                        Text("€").foregroundColor(.suave)
                    }
                }
                Section("Notas") {
                    TextField("Materiales, medidas, dónde lo viste, colores…", text: $d.notas, axis: .vertical)
                        .lineLimit(3...10)
                }
                if d.estado != "Incorporada" {
                    Section {
                        Button {
                            confirmar = true
                        } label: {
                            Label("Pasar a mis productos", systemImage: "arrow.right.circle.fill")
                        }
                        .disabled(d.nombre.trimmingCharacters(in: .whitespaces).isEmpty)
                    } footer: {
                        Text("Lo crea en Stock con 0 unidades. Después puedes añadirle modelos y precio de coste.")
                    }
                }
            }
            .navigationTitle(original.id.isEmpty ? "Nueva idea" : "Idea")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") { store.guardarIdea(actual); dismiss() }
                        .disabled(d.nombre.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .confirmationDialog("¿Crear «\(actual.nombre)» en tus productos?", isPresented: $confirmar, titleVisibility: .visible) {
                Button("Crear producto") { store.incorporar(actual); dismiss() }
                Button("Cancelar", role: .cancel) {}
            }
        }
    }
}
