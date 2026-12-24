import SwiftUI
import PanelFnCore

struct AjustesVista: View {
    @ObservedObject var m: Modelo
    var body: some View {
        TabView(selection: $m.pestana) {
            General(m: m).tabItem { Label("General", systemImage: "gearshape") }.tag(0)
            Botones(m: m).tabItem { Label("Botones y barras", systemImage: "square.grid.3x1.below.line.grid.1x2") }.tag(1)
            Gestos(m: m).tabItem { Label("Gestos", systemImage: "scribble") }.tag(2)
        }
        .frame(width: 640, height: 500)
        .padding(12)
    }
}

private struct General: View {
    @ObservedObject var m: Modelo
    var body: some View {
        Form {
            Section("Permisos") {
                Permiso(titulo: "Accesibilidad", dado: m.accesibilidad,
                        porque: "Para dejar quieto el cursor mientras mantienes la tecla.") { m.pedirAccesibilidad() }
                Permiso(titulo: "Monitoreo de entrada", dado: m.monitoreo,
                        porque: "Para saber cuándo oprimes y sueltas la tecla. No guarda lo que escribes.") { m.pedirMonitoreo() }
                if m.listo && m.monitoreo {
                    Label("Listo: mantén \(m.config.tecla.nombre) para abrir el panel.", systemImage: "checkmark.seal.fill").foregroundStyle(.green)
                } else if m.accesibilidad && m.monitoreo {
                    HStack {
                        Text("Los permisos están dados, pero macOS pide reiniciar la app.")
                        Spacer()
                        Button("Cerrar PanelFn") { NSApp.terminate(nil) }
                    }
                }
            }
            Section("Tecla") {
                Picker("Mantener", selection: $m.config.tecla) {
                    ForEach(TeclaPanel.allCases, id: \.self) { Text($0.nombre).tag($0) }
                }
                .pickerStyle(.segmented)
                Text(m.config.tecla == .fn
                     ? "Si al soltar Fn se abren los emojis o el dictado: Ajustes del Sistema › Teclado › «Presionar la tecla 🌐 para» › No hacer nada."
                     : "Si otra app ya usa Option, es mejor Fn.")
                    .font(.callout).foregroundStyle(.secondary)
                HStack {
                    Text("Espera antes de abrir")
                    Slider(value: $m.config.demora, in: 0.05...0.6)
                    Text("\(Int(m.config.demora * 1000)) ms").monospacedDigit().frame(width: 60, alignment: .trailing)
                }
            }
            Section {
                Toggle("Abrir PanelFn al iniciar sesión", isOn: Binding(get: { m.alInicio }, set: { m.ponerAlInicio($0) }))
            }
        }
        .formStyle(.grouped)
    }
}

private struct Permiso: View {
    let titulo: String, dado: Bool, porque: String
    let pedir: () -> Void
    var body: some View {
        HStack {
            Image(systemName: dado ? "checkmark.circle.fill" : "exclamationmark.circle.fill").foregroundStyle(dado ? .green : .orange)
            VStack(alignment: .leading) {
                Text(titulo)
                Text(porque).font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
            if !dado { Button("Dar permiso", action: pedir) }
        }
    }
}

private struct EditorAccion: View {
    @Binding var a: Accion
    var body: some View {
        Picker("", selection: $a.tipo) { ForEach(Accion.Tipo.allCases, id: \.self) { Text($0.nombre).tag($0) } }
            .labelsHidden().frame(width: 190)
        if a.tipo == .ia {
            Picker("", selection: Binding(get: { IA.de(a.valor) }, set: { a.valor = $0.rawValue })) {
                ForEach(IA.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .labelsHidden()
            Spacer()
        } else if let ayuda = a.tipo.ayuda {
            TextField("", text: $a.valor, prompt: Text(ayuda)).labelsHidden().textFieldStyle(.roundedBorder)
        } else {
            Spacer()
        }
    }
}

private struct Botones: View {
    @ObservedObject var m: Modelo
    static let iconos = ["safari.fill", "terminal.fill", "waveform", "hifispeaker.2.fill", "sparkles", "music.note", "message.fill", "camera.viewfinder",
                         "envelope.fill", "calendar", "globe", "folder.fill", "note.text", "lock.fill", "moon.fill", "bolt.fill", "star.fill",
                         "doc.on.doc.fill", "clipboard.fill", "link"]
    var body: some View {
        Form {
            Section("De izquierda a derecha en el trackpad") {
                ForEach($m.config.botones) { $b in
                    HStack {
                        Picker("", selection: $b.icono) {
                            ForEach(Self.iconos.contains(b.icono) ? Self.iconos : Self.iconos + [b.icono], id: \.self) { Image(systemName: $0).tag($0) }
                        }
                        .labelsHidden().frame(width: 56)
                        TextField("", text: $b.titulo, prompt: Text("Nombre")).labelsHidden().textFieldStyle(.roundedBorder).frame(width: 90)
                        EditorAccion(a: Binding(get: { b.accion }, set: { b.cambiar($0) }))
                    }
                }
            }
            Section("Barras de los lados") {
                Picker("Izquierda", selection: $m.config.barraIzquierda) { ForEach(Barra.allCases, id: \.self) { Text($0.nombre).tag($0) } }
                Picker("Derecha", selection: $m.config.barraDerecha) { ForEach(Barra.allCases, id: \.self) { Text($0.nombre).tag($0) } }
            }
            Section {
                HStack {
                    Button("Agregar botón") { m.config.botones.append(Boton("Nuevo", "star.fill", Accion(.ninguna))) }
                        .disabled(m.config.botones.count >= Config.maxBotones)
                    Button("Quitar el último") { m.config.botones.removeLast() }
                        .disabled(m.config.botones.count <= Config.minBotones)
                    Spacer()
                    Text("Entre 4 y 6").foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
    }
}

private struct Gestos: View {
    @ObservedObject var m: Modelo

    private func agregar() {
        if let l = m.config.agregarLetra(m.letraNueva) { m.grabando = l; m.letraNueva = ""; m.avisoLetra = "" }
        else { m.avisoLetra = "Escribe una sola letra o número que no esté en la lista." }
    }

    private func quitar(_ l: String) {
        if m.grabando == l { m.grabando = nil }
        DispatchQueue.main.async { m.config.gestos.removeAll { $0.letra == l } }
    }

    var body: some View {
        Form {
            if let l = m.grabando {
                Label("Mantén \(m.config.tecla.nombre) y traza tu \(l) en el centro del trackpad.", systemImage: "record.circle").font(.headline)
            }
            Section("Agregar otra letra") {
                HStack {
                    TextField("", text: $m.letraNueva, prompt: Text("p. ej. B")).labelsHidden().textFieldStyle(.roundedBorder)
                        .frame(width: 80).onSubmit(agregar)
                    Button("Agregar y grabar", action: agregar).disabled(m.letraNueva.isEmpty)
                    Text(m.avisoLetra).font(.callout).foregroundStyle(.secondary)
                    Spacer()
                }
            }
            Section("Traza la letra en el centro, sin levantar el dedo") {
                ForEach($m.config.gestos) { $g in
                    HStack {
                        Text(g.letra).font(.system(size: 17, weight: .bold)).frame(width: 24)
                        EditorAccion(a: $g.accion)
                        if !Reconocedor.letras.contains(g.letra) {
                            if g.trazo == nil { Text("Falta grabarla").font(.callout).foregroundStyle(.orange) }
                            Button("Quitar") { quitar(g.letra) }
                        } else if g.trazo != nil {
                            Button("Original") { g.trazo = nil }.help("Volver a la forma de fábrica")
                        }
                        Button(m.grabando == g.letra ? "Cancelar" : "Grabar") { m.grabando = m.grabando == g.letra ? nil : g.letra }
                            .help("Enséñale cómo trazas tú esta letra")
                    }
                }
            }
        }
        .formStyle(.grouped)
    }
}
