// Une todo: configuración, permisos, trackpad, panel y acciones.
import AppKit
import ServiceManagement
import PanelFnCore

final class Modelo: ObservableObject {
    @Published var config: Config { didSet { if config != oldValue { aplicar(); guardarPronto() } } }
    @Published var accesibilidad = false
    @Published var monitoreo = false
    @Published var listo = false
    @Published var alInicio = SMAppService.mainApp.status == .enabled
    @Published var grabando: String? { didSet { panel.grabando = grabando } }
    @Published var pestana = 0
    // Aquí y no como @State: así compila solo con las herramientas de línea de comandos, sin Xcode.
    @Published var letraNueva = ""
    @Published var avisoLetra = ""

    var abrirAjustes: () -> Void = {}
    let guardian = Guardian()
    let panel = EstadoPanel()
    private let trackpad = Trackpad()
    private let acciones = Acciones()
    private lazy var ventana = VentanaPanel(panel)
    private var rastreador = Rastreador(botones: 6)
    private var reconocedor = Reconocedor()
    private var nivel = 0.0, nivelPuesto = 0.0
    private var guardar: DispatchWorkItem?
    private var ocultar: DispatchWorkItem?
    private var revision: Timer?
    private var activo = false

    static let archivo = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("PanelFn/config.json")

    init() {
        let datos = try? Data(contentsOf: Self.archivo)
        let leida = datos.flatMap { try? JSONDecoder().decode(Config.self, from: $0) }
        if let datos, leida == nil {      // archivo dañado: se guarda una copia antes de volver a los ajustes de fábrica
            try? datos.write(to: Self.archivo.deletingLastPathComponent().appendingPathComponent("config-anterior.json"))
        }
        config = (leida ?? Config()).saneada()
        aplicar()
        acciones.avisar = { [weak self] t in self?.decir(t) }
        guardian.alActivar = { [weak self] in self?.abrir() ?? false }
        guardian.alDesactivar = { [weak self] in self?.cerrar() }
        guardian.alFallar = { [weak self] t in self?.decir(t) }
    }

    private func aplicar() {
        guardian.tecla = config.tecla
        guardian.demora = config.demora
        panel.tecla = config.tecla
        panel.botones = config.botones
        panel.barraIzquierda = config.barraIzquierda
        panel.barraDerecha = config.barraDerecha
        let conAccion = config.gestos.filter { $0.accion.tipo != .ninguna }
        reconocedor = Reconocedor(usar: conAccion.map(\.letra),
                                  propias: Dictionary(uniqueKeysWithValues: conAccion.compactMap { g in g.trazo.map { (g.letra, $0) } }))
    }

    private func guardarPronto() {
        guardar?.cancel()
        let t = DispatchWorkItem { [weak self] in self?.guardarYa() }
        guardar = t
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: t)
    }

    func guardarYa() {
        guard guardar != nil else { return }
        guardar = nil
        let j = JSONEncoder(); j.outputFormatting = [.prettyPrinted, .sortedKeys]
        try? FileManager.default.createDirectory(at: Self.archivo.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? j.encode(config).write(to: Self.archivo, options: .atomic)
    }

    // MARK: Permisos

    /// Revisa cada 2 s solo mientras falte algo; después no gasta nada.
    func revisarPermisos() {
        accesibilidad = AXIsProcessTrusted()
        monitoreo = CGPreflightListenEventAccess()
        if accesibilidad, !listo { listo = guardian.instalar() }
        if listo, monitoreo { revision?.invalidate(); revision = nil }
        else if revision == nil {
            revision = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in self?.revisarPermisos() }
        }
    }

    func pedirAccesibilidad() {
        _ = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
        abrirPrivacidad("Privacy_Accessibility")
    }

    func pedirMonitoreo() {
        _ = CGRequestListenEventAccess()
        abrirPrivacidad("Privacy_ListenEvent")
    }

    private func abrirPrivacidad(_ p: String) {
        if let u = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(p)") { NSWorkspace.shared.open(u) }
    }

    func ponerAlInicio(_ si: Bool) {
        do { if si { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } } catch { NSSound.beep() }
        alInicio = SMAppService.mainApp.status == .enabled
    }

    // MARK: Panel

    private func abrir() -> Bool {
        rastreador = Rastreador(botones: config.botones.count)
        guard trackpad.empezar({ [weak self] d in self?.dedos(d) }) else { return false }
        activo = true
        ocultar?.cancel()
        panel.brillo = Brillo.leer()
        panel.volumen = Volumen.leer()
        panel.mensaje = ""; panel.trazo = []; panel.dedo = nil; panel.zona = nil
        ventana.mostrar()
        return true
    }

    private func cerrar() {
        activo = false
        trackpad.terminar()
        panel.dedo = nil; panel.zona = nil; panel.trazo = []
        // Si hay un mensaje, se deja leer un momento; el cursor ya está libre.
        if panel.mensaje.isEmpty { ventana.orderOut(nil) } else { ocultarEn(0.9) }
        acciones.seSolto()
    }

    private func ocultarEn(_ s: Double) {
        ocultar?.cancel()
        let t = DispatchWorkItem { [weak self] in
            guard let self, !self.activo else { return }
            self.ventana.orderOut(nil); self.panel.mensaje = ""
        }
        ocultar = t
        DispatchQueue.main.asyncAfter(deadline: .now() + s, execute: t)
    }

    private func decir(_ t: String) {
        panel.mensaje = t
        if !activo { ventana.mostrar(); ocultarEn(1.8) }
    }

    /// Muestra el panel 4 s para conocerlo, sin bloquear nada.
    func demo() {
        panel.brillo = Brillo.leer(); panel.volumen = Volumen.leer(); panel.mensaje = ""
        ventana.mostrar(); ocultarEn(4)
    }

    private func dedos(_ d: [Dedo]) {
        guard activo else { return }
        if !d.isEmpty { guardian.huboToque() }
        for o in rastreador.cuadro(d) { cumplir(o) }
        let p = panel.zona == nil ? nil : d.first?.p
        if panel.dedo != p { panel.dedo = p }
    }

    private func cumplir(_ o: Orden) {
        switch o {
        case .empieza(let z):
            panel.zona = z; panel.mensaje = ""; panel.trazo = []
            if let b = barra(z) {
                nivel = leer(b) ?? 0; nivelPuesto = nivel
                if leer(b) == nil, b == .volumen || b == .brillo {
                    panel.mensaje = b == .volumen ? "Esta salida no deja cambiar el volumen" : "Esta pantalla no deja cambiar el brillo"
                }
            }
        case .desliza(let z, let delta):
            if let b = barra(z) { mover(b, delta) }
        case .trazo(let t): panel.trazo = t
        case .finTrazo(let t): terminarTrazo(t)
        case .boton(let i): if config.botones.indices.contains(i) { acciones.correr(config.botones[i].accion) }
        case .ajustes:
            guardian.liberar()      // primero devuelve el cursor, para poder usar la ventana
            pestana = 1
            abrirAjustes()
        case .termina: panel.zona = nil; panel.trazo = []
        }
    }

    private func barra(_ z: Zona) -> Barra? {
        switch z {
        case .izquierda: return config.barraIzquierda
        case .derecha: return config.barraDerecha
        default: return nil
        }
    }

    /// Nivel actual de la barra, de 0 a 1. nil si no tiene nivel o no se puede leer.
    private func leer(_ b: Barra) -> Double? {
        switch b {
        case .volumen: panel.volumen = Volumen.leer(); return panel.volumen
        case .brillo: panel.brillo = Brillo.leer(); return panel.brillo
        case .desplazar, .ninguna: return nil
        }
    }

    /// `delta`: cuánto se movió el dedo; 1 es todo el recorrido hacia arriba.
    private func mover(_ b: Barra, _ delta: Double) {
        if b == .desplazar { return Acciones.desplazar(delta, tecla: config.tecla) }
        guard b != .ninguna, (b == .volumen ? panel.volumen : panel.brillo) != nil else { return }
        nivel = min(1, max(0, nivel + delta))
        guard abs(nivel - nivelPuesto) >= 0.005 || (nivel != nivelPuesto && (nivel == 0 || nivel == 1)) else { return }
        nivelPuesto = nivel
        if b == .volumen { Volumen.poner(nivel); panel.volumen = nivel } else { Brillo.poner(nivel); panel.brillo = nivel }
    }

    private func terminarTrazo(_ t: [Punto]) {
        guard Reconocedor.esTrazo(t) else { return }
        if let l = grabando, let i = config.gestos.firstIndex(where: { $0.letra == l }) {
            config.gestos[i].trazo = t
            grabando = nil
            decir("Guardé tu \(l)")
        } else if let r = reconocedor.reconocer(t), let g = config.gestos.first(where: { $0.letra == r.letra }) {
            acciones.correr(g.accion)
        } else {
            decir("No reconocí el trazo")
        }
    }
}
