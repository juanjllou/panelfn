// PanelFn --diagnostico [carpeta]
// Revisa el equipo sin bloquear el cursor ni cambiar volumen o brillo. Con una carpeta, guarda ahí imágenes de las pantallas.
import AppKit
import SwiftUI
import PanelFnCore

enum Diagnostico {
    static func correr(_ args: [String]) {
        _ = NSApplication.shared
        print("Accesibilidad:", AXIsProcessTrusted() ? "sí" : "no", "· Monitoreo de entrada:", CGPreflightListenEventAccess() ? "sí" : "no")
        print("Volumen:", Volumen.leer().map { "\(Int($0 * 100)) %" } ?? "no disponible",
              "· Brillo:", Brillo.leer().map { "\(Int($0 * 100)) %" } ?? "no disponible")

        print("Apps:", ["Notas", "Calendario", "Safari", "Terminal", "Chrome", "NoExiste"].map { "\($0)=\(Acciones.buscarApp($0)?.lastPathComponent ?? "no")" }.joined(separator: " · "))

        // Prender y apagar la lectura muchas veces: aquí es donde se caería si algo estuviera mal.
        let t = Trackpad()
        var bien = 0, cuadros = 0
        for _ in 0..<20 {
            if t.empezar({ _ in cuadros += 1 }) { bien += 1 }
            RunLoop.main.run(until: Date() + 0.03)
            t.terminar()
        }
        print("Trackpad: \(bien) de 20 arranques, \(cuadros) lecturas")

        if let i = args.firstIndex(of: "--diagnostico"), args.count > i + 1 {
            let carpeta = URL(fileURLWithPath: args[i + 1])
            let c = Config(), e = EstadoPanel()
            e.botones = c.botones; e.brillo = 0.7; e.volumen = 0.45
            foto(PanelVista(e: e), carpeta, "panel-reposo.png")
            e.zona = .centro
            e.trazo = [Punto(0.35, 0.62), Punto(0.62, 0.62), Punto(0.36, 0.2), Punto(0.64, 0.2)]
            e.dedo = e.trazo.last
            foto(PanelVista(e: e), carpeta, "panel-trazo.png")
            e.trazo = []; e.zona = .boton(4); e.dedo = Punto(0.75, 0.88); e.mensaje = "Abriendo Claude"
            foto(PanelVista(e: e), carpeta, "panel-boton.png")
            e.zona = nil; e.dedo = nil; e.mensaje = ""; e.barraIzquierda = .desplazar; e.barraDerecha = .volumen; e.volumen = 0.12
            foto(PanelVista(e: e), carpeta, "panel-barras.png")
            let m = Modelo()
            for (i, n) in ["general", "botones", "gestos"].enumerated() {
                m.pestana = i
                foto(AjustesVista(m: m), carpeta, "ajustes-\(n).png")
            }
        }
    }

    private static func foto<V: View>(_ v: V, _ carpeta: URL, _ nombre: String) {
        let h = NSHostingView(rootView: v)
        h.frame = NSRect(origin: .zero, size: h.fittingSize)
        h.layoutSubtreeIfNeeded()
        guard let r = h.bitmapImageRepForCachingDisplay(in: h.bounds) else { return print("Sin imagen:", nombre) }
        h.cacheDisplay(in: h.bounds, to: r)
        let ok = (try? r.representation(using: .png, properties: [:])?.write(to: carpeta.appendingPathComponent(nombre))) != nil
        print("Imagen \(nombre):", ok ? "guardada" : "falló")
    }
}
