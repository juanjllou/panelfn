// Vigila la tecla y bloquea el cursor SOLO mientras se mantiene.
//
// Salidas de emergencia, de la más normal a la más extrema:
//  1. Soltar la tecla.              2. Esc o cualquier otra tecla.
//  3. Revisión cada 50 ms del estado real de la tecla, por si se perdió el aviso.
//  4. 15 s sin tocar el trackpad, o 60 s en total.
//  5. Dormir, bloquear pantalla o cambiar de usuario.
//  6. Un perro guardián en otro hilo libera el cursor si la app se congela más de 1 s.
//  7. Si la app se cierra o se cae, macOS deshace el bloqueo, que pertenece al proceso.
import AppKit
import PanelFnCore

/// Marca de los eventos que fabrica la propia app, para dejarlos pasar.
let marcaPanelFn: Int64 = 0x50464E31

final class Guardian {
    var tecla: TeclaPanel = .fn { didSet { if tecla != oldValue { procesar(.emergencia) } } }
    var demora = 0.18
    var pausado = false { didSet { if pausado { procesar(.emergencia) } } }
    /// Debe empezar a leer el trackpad y devolver si pudo. Si no puede, el cursor no se bloquea.
    var alActivar: () -> Bool = { false }
    var alDesactivar: () -> Void = {}
    var alFallar: (String) -> Void = { _ in }

    private var maquina = Maquina()
    private var escucha: CFMachPort?      // solo oye modificadores; siempre encendida
    private var bloqueo: CFMachPort?      // retiene mouse y teclado; apagada en reposo
    private var fuentes: [CFRunLoopSource] = []
    private var ancla = CGPoint.zero
    private var pulso: Timer?
    private var espera: DispatchWorkItem?
    private var sondeoConfiable = false
    private var inicio = 0.0, ultimoToque = 0.0
    private let perro = PerroGuardian()

    var listo: Bool { escucha != nil && bloqueo != nil }
    private var ahora: Double { ProcessInfo.processInfo.systemUptime }

    init() {
        let c = NSWorkspace.shared.notificationCenter
        for n in [NSWorkspace.willSleepNotification, NSWorkspace.screensDidSleepNotification,
                  NSWorkspace.sessionDidResignActiveNotification] {
            c.addObserver(forName: n, object: nil, queue: .main) { [weak self] _ in self?.procesar(.emergencia) }
        }
        DistributedNotificationCenter.default().addObserver(
            forName: .init("com.apple.screenIsLocked"), object: nil, queue: .main) { [weak self] _ in self?.procesar(.emergencia) }
    }

    /// Crea los interceptores. Falla (false) mientras falten permisos.
    func instalar() -> Bool {
        if listo { return true }
        let yo = Unmanaged.passUnretained(self).toOpaque()
        let oir: CGEventTapCallBack = { _, tipo, ev, ref in
            if let ref { Unmanaged<Guardian>.fromOpaque(ref).takeUnretainedValue().oido(tipo, ev) }
            return Unmanaged.passUnretained(ev)
        }
        let retener: CGEventTapCallBack = { _, tipo, ev, ref in
            guard let ref else { return Unmanaged.passUnretained(ev) }
            return Unmanaged<Guardian>.fromOpaque(ref).takeUnretainedValue().deja(tipo, ev) ? Unmanaged.passUnretained(ev) : nil
        }
        // 1-7 clics y movimiento · 10 tecla · 18-20 y 29-34 gestos · 22 desplazamiento · 25-27 otros botones
        let tipos: [UInt64] = [1, 2, 3, 4, 5, 6, 7, 10, 18, 19, 20, 22, 25, 26, 27, 29, 30, 31, 32, 34]
        let mascara = tipos.reduce(CGEventMask(0)) { $0 | (1 << $1) }

        guard let e = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .listenOnly,
                                        eventsOfInterest: 1 << CGEventType.flagsChanged.rawValue, callback: oir, userInfo: yo)
        else { return false }
        guard let b = CGEvent.tapCreate(tap: .cghidEventTap, place: .headInsertEventTap, options: .defaultTap,
                                        eventsOfInterest: mascara, callback: retener, userInfo: yo)
        else { CFMachPortInvalidate(e); return false }
        CGEvent.tapEnable(tap: b, enable: false)
        for t in [e, b] {
            guard let f = CFMachPortCreateRunLoopSource(nil, t, 0) else { continue }
            CFRunLoopAddSource(CFRunLoopGetMain(), f, .commonModes)
            fuentes.append(f)
        }
        escucha = e; bloqueo = b
        return true
    }

    func huboToque() { ultimoToque = ahora }
    func liberar() { procesar(.emergencia) }

    // MARK: Eventos

    private var bandera: CGEventFlags { tecla == .fn ? .maskSecondaryFn : .maskAlternate }

    private func oido(_ tipo: CGEventType, _ ev: CGEvent) {
        if tipo == .tapDisabledByTimeout || tipo == .tapDisabledByUserInput {
            if let escucha { CGEvent.tapEnable(tap: escucha, enable: true) }
            procesar(.emergencia)
            return
        }
        guard !pausado, tipo == .flagsChanged, ev.getIntegerValueField(.eventSourceUserData) != marcaPanelFn else { return }
        let codigo = ev.getIntegerValueField(.keyboardEventKeycode)
        let esMia = tecla == .fn ? codigo == 63 : (codigo == 58 || codigo == 61)
        let puesta = ev.flags.contains(bandera)
        if esMia {
            if !puesta { procesar(.teclaArriba) }
            else if maquina.estado == .reposo || maquina.estado == .bloqueado {
                // Con otro modificador ya puesto es un atajo (p. ej. Control+Option): no se abre.
                if ev.flags.isDisjoint(with: otros) { procesar(.teclaAbajo) }
            }
        } else {
            procesar(.otraTecla)
        }
    }

    private var otros: CGEventFlags {
        var o: CGEventFlags = [.maskCommand, .maskControl, .maskShift, .maskAlternate, .maskSecondaryFn]
        o.remove(bandera)
        return o
    }

    /// true = el evento sigue su camino normal.
    private func deja(_ tipo: CGEventType, _ ev: CGEvent) -> Bool {
        if tipo == .tapDisabledByTimeout || tipo == .tapDisabledByUserInput { procesar(.emergencia); return true }
        if ev.getIntegerValueField(.eventSourceUserData) == marcaPanelFn { return true }
        let activo = maquina.estado == .activo
        switch tipo {
        case .keyDown:
            let esc = ev.getIntegerValueField(.keyboardEventKeycode) == 53
            procesar(esc ? .esc : .otraTecla)
            return !(esc && activo)
        case .leftMouseDown, .rightMouseDown, .otherMouseDown:
            if !activo { procesar(.clic) }      // Option+clic y arrastres siguen funcionando
            return !activo
        default:
            if activo { sujetarCursor() }
            return !activo
        }
    }

    // MARK: Estado

    private func procesar(_ e: Maquina.Evento) {
        switch maquina.recibir(e) {
        case .nada: break
        case .armar: armar()
        case .desarmar: soltarTodo()
        case .activar: activar()
        case .desactivar: soltarTodo(); alDesactivar()
        }
    }

    private func armar() {
        guard let bloqueo else { return }
        CGEvent.tapEnable(tap: bloqueo, enable: true)
        // El teclado puede no reportar la tecla por esta vía: solo se usa el sondeo si aquí la ve.
        sondeoConfiable = false
        espera?.cancel()
        let t = DispatchWorkItem { [weak self] in self?.procesar(.demoraCumplida) }
        espera = t
        DispatchQueue.main.asyncAfter(deadline: .now() + demora, execute: t)
    }

    private func activar() {
        guard let bloqueo, CGEvent.tapIsEnabled(tap: bloqueo) else {
            alFallar("Falta el permiso de Accesibilidad"); procesar(.emergencia); return
        }
        if [CGMouseButton.left, .right, .center].contains(where: { CGEventSource.buttonState(.combinedSessionState, button: $0) }) {
            procesar(.emergencia); return      // está arrastrando algo
        }
        guard alActivar() else {
            alFallar("No pude leer el trackpad"); procesar(.emergencia); return
        }
        ancla = CGEvent(source: nil)?.location ?? .zero
        CGAssociateMouseAndMouseCursorPosition(0)
        sondeoConfiable = teclaPuesta
        inicio = ahora; ultimoToque = inicio
        perro.vigilar(bloqueo)
        let t = Timer(timeInterval: 0.05, repeats: true) { [weak self] _ in self?.revisar() }
        RunLoop.main.add(t, forMode: .common)
        pulso = t
    }

    private var teclaPuesta: Bool { CGEventSource.flagsState(.combinedSessionState).contains(bandera) }

    private func revisar() {
        if perro.latir() { procesar(.emergencia); return }
        if sondeoConfiable, !teclaPuesta { procesar(.teclaArriba); return }
        if ahora - ultimoToque > 15 || ahora - inicio > 60 { procesar(.emergencia); return }
        if let bloqueo, !CGEvent.tapIsEnabled(tap: bloqueo) { procesar(.emergencia) }
    }

    private func sujetarCursor() {
        guard let p = CGEvent(source: nil)?.location, hypot(p.x - ancla.x, p.y - ancla.y) > 2 else { return }
        CGWarpMouseCursorPosition(ancla)
    }

    /// Deja mouse y teclado normales. Se puede llamar cuantas veces sea.
    private func soltarTodo() {
        espera?.cancel(); espera = nil
        pulso?.invalidate(); pulso = nil
        perro.descansar()
        CGAssociateMouseAndMouseCursorPosition(1)
        if let bloqueo { CGEvent.tapEnable(tap: bloqueo, enable: false) }
    }
}

/// Corre en su propio hilo: si el principal deja de latir, libera el cursor sin pedirle permiso.
private final class PerroGuardian {
    private let cola = DispatchQueue(label: "co.myzima.panelfn.perro", qos: .userInteractive)
    private let candado = NSLock()
    private var reloj: DispatchSourceTimer?
    private var ultimo = 0.0
    private var solto = false

    func vigilar(_ tap: CFMachPort) {
        descansar()
        candado.lock(); ultimo = ProcessInfo.processInfo.systemUptime; solto = false; candado.unlock()
        let t = DispatchSource.makeTimerSource(queue: cola)
        t.schedule(deadline: .now() + 0.25, repeating: 0.25)
        t.setEventHandler { [weak self] in
            guard let self else { return }
            self.candado.lock(); defer { self.candado.unlock() }
            guard !self.solto, ProcessInfo.processInfo.systemUptime - self.ultimo > 1 else { return }
            self.solto = true
            CGAssociateMouseAndMouseCursorPosition(1)
            CGEvent.tapEnable(tap: tap, enable: false)
        }
        t.resume()
        reloj = t
    }

    /// Devuelve true si el perro ya tuvo que liberar el cursor.
    func latir() -> Bool {
        candado.lock(); defer { candado.unlock() }
        ultimo = ProcessInfo.processInfo.systemUptime
        return solto
    }

    func descansar() { reloj?.cancel(); reloj = nil }
}
