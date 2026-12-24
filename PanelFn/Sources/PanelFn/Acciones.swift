// Lo que hacen los botones y los gestos.
import AppKit
import PanelFnCore

final class Acciones {
    var avisar: (String) -> Void = { _ in }
    private let sonos = Sonos()
    private var alSoltar: [() -> Void] = []

    func correr(_ a: Accion) {
        let valor = a.valor.trimmingCharacters(in: .whitespaces)
        switch a.tipo {
        case .ninguna: avisar("Sin acción asignada")
        case .app: abrirApp(valor)
        case .ia: abrirIA(IA.de(valor))
        case .enlace:
            guard let u = URL(string: valor), let e = u.scheme?.lowercased(), e != "file" else { return avisar("Enlace inválido") }
            avisar(NSWorkspace.shared.open(u) ? "Abriendo enlace" : "No pude abrir el enlace")
        case .atajo:
            var c = URLComponents(string: "shortcuts://run-shortcut")!
            c.queryItems = [URLQueryItem(name: "name", value: valor)]
            guard !valor.isEmpty, let u = c.url else { return avisar("Falta el nombre del atajo") }
            avisar(NSWorkspace.shared.open(u) ? "Atajo: \(valor)" : "No pude correr el atajo")
        case .teclas:
            guard let c = Combinacion(valor) else { return avisar("Teclas inválidas: \(valor)") }
            avisar("\(valor) al soltar la tecla")
            alSoltar.append { Self.oprimir(c) }
        case .terminal: terminalNueva()
        case .sonos:
            avisar("Buscando los Sonos…")
            sonos.alternar { [weak self] in self?.avisar($0) }
        }
    }

    /// Las teclas se mandan al soltar Fn u Option, para que no se mezclen con la combinación.
    func seSolto() {
        let pendientes = alSoltar
        alSoltar = []
        guard !pendientes.isEmpty else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { pendientes.forEach { $0() } }
    }

    // MARK: Apps y teclas

    /// Abrir una carpeta con Terminal siempre crea una ventana nueva, sin permisos adicionales.
    private func terminalNueva() {
        guard let u = Self.buscarApp("Terminal") else { return avisar("No encontré Terminal") }
        avisar("Terminal nueva")
        NSWorkspace.shared.open([FileManager.default.homeDirectoryForCurrentUser], withApplicationAt: u, configuration: .init()) { [weak self] _, error in
            if error != nil { DispatchQueue.main.async { self?.avisar("No pude abrir Terminal") } }
        }
    }

    private func abrirApp(_ nombre: String) {
        guard !nombre.isEmpty else { return avisar("Falta el nombre de la app") }
        guard let u = Self.buscarApp(nombre) else { return avisar("No encontré \(nombre)") }
        abrir(u, nombre)
    }

    /// Su app si está instalada; si no, su página en el navegador.
    private func abrirIA(_ ia: IA) {
        if let n = ia.app, let u = Self.buscarApp(n) { return abrir(u, n) }
        avisar(NSWorkspace.shared.open(ia.web) ? "Abriendo \(ia.rawValue)" : "No pude abrir \(ia.rawValue)")
    }

    private func abrir(_ u: URL, _ nombre: String) {
        avisar("Abriendo \(nombre)")
        NSWorkspace.shared.openApplication(at: u, configuration: .init()) { [weak self] _, error in
            if error != nil { DispatchQueue.main.async { self?.avisar("No pude abrir \(nombre)") } }
        }
    }

    static func buscarApp(_ nombre: String) -> URL? {
        if nombre.contains("."), let u = NSWorkspace.shared.urlForApplication(withBundleIdentifier: nombre) { return u }
        let limpio = NombreApp.enDisco(nombre)
        guard !limpio.isEmpty, !limpio.contains("/") else { return nil }
        let fm = FileManager.default
        let carpetas = ["/Applications", "/System/Applications", "/System/Applications/Utilities",
                        "\(fm.homeDirectoryForCurrentUser.path)/Applications", "/System/Volumes/Preboot/Cryptexes/App/System/Applications"]
            .map { URL(fileURLWithPath: $0) }
        if let u = carpetas.map({ $0.appendingPathComponent("\(limpio).app") }).first(where: { fm.fileExists(atPath: $0.path) }) { return u }
        // Si no está con ese nombre exacto: compara el nombre que muestra el Finder, también en subcarpetas.
        let buscado = NombreApp.simple(limpio)
        for c in carpetas {
            let nivel = (try? fm.contentsOfDirectory(at: c, includingPropertiesForKeys: nil)) ?? []
            let dentro = nivel.filter { $0.pathExtension.isEmpty }.flatMap { (try? fm.contentsOfDirectory(at: $0, includingPropertiesForKeys: nil)) ?? [] }
            if let u = (nivel + dentro).first(where: { $0.pathExtension == "app" && (NombreApp.simple($0.deletingPathExtension().lastPathComponent) == buscado
                || NombreApp.simple(NombreApp.enDisco(fm.displayName(atPath: $0.path))) == buscado) }) { return u }
        }
        return nil
    }

    /// Desplaza lo que esté debajo del cursor. Igual que con dos dedos: dedo hacia arriba, la página sube.
    /// `tecla`: la que mantiene abierto el panel. El evento debe llevarla: sin ella, macOS cree que se soltó y el panel se cierra.
    static func desplazar(_ delta: Double, tecla: TeclaPanel) {
        let pixeles = Int32((-delta * 1600).rounded())
        guard pixeles != 0, let e = CGEvent(scrollWheelEvent2Source: CGEventSource(stateID: .privateState), units: .pixel,
                                           wheelCount: 1, wheel1: pixeles, wheel2: 0, wheel3: 0) else { return }
        e.flags = tecla == .fn ? .maskSecondaryFn : .maskAlternate
        e.setIntegerValueField(.eventSourceUserData, value: marcaPanelFn)
        e.post(tap: .cghidEventTap)
    }

    static func oprimir(_ c: Combinacion) {
        var f: CGEventFlags = []
        if c.mods.contains(.cmd) { f.insert(.maskCommand) }
        if c.mods.contains(.shift) { f.insert(.maskShift) }
        if c.mods.contains(.opt) { f.insert(.maskAlternate) }
        if c.mods.contains(.ctrl) { f.insert(.maskControl) }
        let origen = CGEventSource(stateID: .privateState)
        for abajo in [true, false] {
            guard let e = CGEvent(keyboardEventSource: origen, virtualKey: c.codigo, keyDown: abajo) else { continue }
            e.flags = f
            e.setIntegerValueField(.eventSourceUserData, value: marcaPanelFn)
            e.post(tap: .cghidEventTap)
        }
    }
}
