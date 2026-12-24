// Lee la posición de los dedos con MultitouchSupport, un framework privado de Apple.
// Se carga en tiempo de ejecución: si macOS deja de ofrecerlo, el panel no abre y el cursor queda libre.
// Si Apple cambia el formato de los datos, puede fallar: por eso Diagnostico.swift revisa la lectura.
import Foundation
import PanelFnCore

private typealias Cuadro = @convention(c) (UnsafeMutableRawPointer?, UnsafeMutableRawPointer?, Int32, Double, Int32) -> Int32

/// Distribución en memoria de cada contacto (solo los campos que se usan).
private enum Contacto {
    static let tamano = 96, id = 16, estado = 20, x = 32, y = 36
}

/// Puente entre el hilo del trackpad y el hilo principal.
private final class Buzon {
    static let uno = Buzon()
    private let candado = NSLock()
    private var destino: (([Dedo]) -> Void)?
    private var dueno: UnsafeMutableRawPointer?      // con dos trackpads manda el primero que se toca

    func conectar(_ d: (([Dedo]) -> Void)?) {
        candado.lock(); destino = d; dueno = nil; candado.unlock()
    }

    func recibir(_ aparato: UnsafeMutableRawPointer?, _ datos: UnsafeMutableRawPointer?, _ n: Int) {
        var dedos: [Dedo] = []
        if let datos {
            for i in 0..<min(max(n, 0), 16) {
                let c = datos + i * Contacto.tamano
                let estado = c.load(fromByteOffset: Contacto.estado, as: Int32.self)
                guard estado == 3 || estado == 4 else { continue }      // apoyándose o apoyado
                let x = c.load(fromByteOffset: Contacto.x, as: Float.self)
                let y = c.load(fromByteOffset: Contacto.y, as: Float.self)
                guard x.isFinite, y.isFinite, (-0.1...1.1).contains(x), (-0.1...1.1).contains(y) else { continue }
                dedos.append(Dedo(id: Int(c.load(fromByteOffset: Contacto.id, as: Int32.self)),
                                  Double(min(1, max(0, x))), Double(min(1, max(0, y)))))
            }
        }
        candado.lock()
        if dueno == nil, !dedos.isEmpty { dueno = aparato }
        let mio = dueno == nil || dueno == aparato
        if mio, dedos.isEmpty { dueno = nil }
        let d = mio ? destino : nil
        candado.unlock()
        if let d { DispatchQueue.main.async { d(dedos) } }
    }
}

private let alLlegarCuadro: Cuadro = { aparato, datos, n, _, _ in
    Buzon.uno.recibir(aparato, datos, Int(n))
    return 0
}

final class Trackpad {
    private typealias FnLista = @convention(c) () -> Unmanaged<CFArray>?
    private typealias FnRegistro = @convention(c) (UnsafeMutableRawPointer, Cuadro) -> Void
    private typealias FnInicio = @convention(c) (UnsafeMutableRawPointer, Int32) -> Int32
    private typealias FnFin = @convention(c) (UnsafeMutableRawPointer) -> Int32
    private typealias FnFamilia = @convention(c) (UnsafeMutableRawPointer, UnsafeMutablePointer<Int32>) -> Int32

    private let lista: FnLista?
    private let registrar: FnRegistro?
    private let desregistrar: FnRegistro?
    private let iniciar: FnInicio?
    private let parar: FnFin?
    private let familia: FnFamilia?

    private var aparatos: CFArray?
    private var andando: [UnsafeMutableRawPointer] = []
    private var sesion = 0

    init() {
        let h = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_NOW)
        func f<T>(_ n: String, _ t: T.Type) -> T? {
            guard let h, let s = dlsym(h, n) else { return nil }
            return unsafeBitCast(s, to: t)
        }
        lista = f("MTDeviceCreateList", FnLista.self)
        registrar = f("MTRegisterContactFrameCallback", FnRegistro.self)
        desregistrar = f("MTUnregisterContactFrameCallback", FnRegistro.self)
        iniciar = f("MTDeviceStart", FnInicio.self)
        parar = f("MTDeviceStop", FnFin.self)
        familia = f("MTDeviceGetFamilyID", FnFamilia.self)
    }

    /// Empieza a leer. Devuelve false si no hay trackpad legible; en ese caso no se debe bloquear el cursor.
    func empezar(_ alMover: @escaping ([Dedo]) -> Void) -> Bool {
        terminar()
        guard let lista, let registrar, let desregistrar, let iniciar, parar != nil else { return false }
        // La lista se pide cada vez: así funciona tras dormir el Mac o conectar un Magic Trackpad.
        guard let arr = lista()?.takeRetainedValue() else { return false }
        aparatos = arr
        sesion += 1
        let mia = sesion
        Buzon.uno.conectar { [weak self] dedos in
            guard let self, self.sesion == mia, !self.andando.isEmpty else { return }   // cuadros viejos no cuentan
            alMover(dedos)
        }
        for i in 0..<CFArrayGetCount(arr) {
            guard let v = CFArrayGetValueAtIndex(arr, i) else { continue }
            let d = UnsafeMutableRawPointer(mutating: v)
            if esMouse(d) { continue }
            registrar(d, alLlegarCuadro)
            if iniciar(d, 0) == 0 { andando.append(d) } else { desregistrar(d, alLlegarCuadro) }
        }
        if andando.isEmpty { terminar(); return false }
        return true
    }

    func terminar() {
        Buzon.uno.conectar(nil)
        for d in andando {
            desregistrar?(d, alLlegarCuadro)
            _ = parar?(d)
        }
        andando = []
        // `aparatos` se conserva hasta la próxima vez: soltarlo justo al parar puede tumbar el hilo del sistema.
    }

    private func esMouse(_ d: UnsafeMutableRawPointer) -> Bool {
        var f: Int32 = 0
        guard let familia, familia(d, &f) == 0 else { return false }
        return f == 112 || f == 113      // Magic Mouse
    }
}
