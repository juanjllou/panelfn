// Reconoce letras trazadas con un dedo comparando el trazo con plantillas.
// Cada trazo se lleva a la misma cantidad de puntos y al mismo tamaño, y se mide la distancia media.
import Foundation

public struct Reconocedor {
    public struct Resultado: Equatable { public let letra: String; public let distancia: Double }

    static let muestras = 48
    static let distanciaMaxima = 0.15
    static let margen = 0.015
    static let largoMinimo = 0.30     // en alturas de trackpad; menos que esto es un toque

    private var plantillas: [(letra: String, puntos: [Punto])] = []

    /// Letras que vienen de fábrica.
    public static let letras = ["C", "G", "L", "M", "N", "O", "S", "V", "W", "Z"]

    /// - Parameters:
    ///   - usar: letras con una acción asignada; las demás no compiten.
    ///   - propias: trazos grabados por el usuario; reemplazan a la plantilla de fábrica.
    public init(usar: [String] = Reconocedor.letras, propias: [String: [Punto]] = [:]) {
        for letra in usar {
            let bases: [[Punto]]
            if let mia = propias[letra], Self.largo(Self.aProporcion(mia)) >= Self.largoMinimo {
                bases = [Self.aProporcion(mia)]
            } else {
                bases = Self.fabrica(letra)
            }
            for b in bases {
                plantillas.append((letra, Self.normalizar(b)))
                plantillas.append((letra, Self.normalizar(b.reversed())))
            }
        }
    }

    /// `trazo` en coordenadas del trackpad (0...1).
    public func reconocer(_ trazo: [Punto]) -> Resultado? {
        let t = Self.aProporcion(trazo)
        guard Self.largo(t) >= Self.largoMinimo else { return nil }
        var mejor: [String: Double] = [:]
        for giro in [-0.2, 0, 0.2] {
            let n = Self.normalizar(Self.girar(t, giro))
            for p in plantillas {
                mejor[p.letra] = min(mejor[p.letra] ?? .infinity, Self.distancia(n, p.puntos))
            }
        }
        let orden = mejor.sorted { $0.value < $1.value }
        guard let g = orden.first, g.value <= Self.distanciaMaxima else { return nil }
        if orden.count > 1, orden[1].value - g.value < Self.margen { return nil }  // dudoso: mejor no hacer nada
        return Resultado(letra: g.key, distancia: g.value)
    }

    public static func esTrazo(_ t: [Punto]) -> Bool { largo(aProporcion(t)) >= largoMinimo }

    // MARK: Geometría

    static func aProporcion(_ t: [Punto]) -> [Punto] { t.map { Punto($0.x * Distribucion.proporcion, $0.y) } }

    static func largo(_ t: [Punto]) -> Double {
        zip(t, t.dropFirst()).reduce(0) { $0 + hypot($1.1.x - $1.0.x, $1.1.y - $1.0.y) }
    }

    static func distancia(_ a: [Punto], _ b: [Punto]) -> Double {
        zip(a, b).reduce(0) { $0 + hypot($1.1.x - $1.0.x, $1.1.y - $1.0.y) } / Double(max(1, min(a.count, b.count)))
    }

    static func girar(_ t: [Punto], _ r: Double) -> [Punto] {
        r == 0 ? t : t.map { Punto($0.x * cos(r) - $0.y * sin(r), $0.x * sin(r) + $0.y * cos(r)) }
    }

    /// Reparte `muestras` puntos a distancias iguales a lo largo del trazo.
    static func remuestrear(_ t: [Punto]) -> [Punto] {
        guard let primero = t.first, let ultimo = t.last else { return [] }
        let total = largo(t)
        guard total > 0 else { return Array(repeating: primero, count: muestras) }
        let paso = total / Double(muestras - 1)
        var salida = [primero]
        var recorrido = 0.0
        for (a, b) in zip(t, t.dropFirst()) {
            let tramo = hypot(b.x - a.x, b.y - a.y)
            while tramo > 0, salida.count < muestras - 1, recorrido + tramo >= paso * Double(salida.count) {
                let f = (paso * Double(salida.count) - recorrido) / tramo
                salida.append(Punto(a.x + (b.x - a.x) * f, a.y + (b.y - a.y) * f))
            }
            recorrido += tramo
        }
        while salida.count < muestras { salida.append(ultimo) }
        return salida
    }

    static func normalizar(_ t: [Punto]) -> [Punto] {
        let r = remuestrear(t)
        guard !r.isEmpty else { return [] }
        let xs = r.map(\.x), ys = r.map(\.y)
        let ancho = xs.max()! - xs.min()!, alto = ys.max()! - ys.min()!
        let mayor = max(ancho, alto, 1e-6)
        // Un trazo casi recto no se estira: si no, una raya se volvería cualquier letra.
        let recto = min(ancho, alto) / mayor < 0.3
        let ex = recto ? mayor : max(ancho, 1e-6), ey = recto ? mayor : max(alto, 1e-6)
        let cx = xs.reduce(0, +) / Double(r.count), cy = ys.reduce(0, +) / Double(r.count)
        return r.map { Punto(($0.x - cx) / ex, ($0.y - cy) / ey) }
    }

    // MARK: Plantillas propias

    static func arco(_ cx: Double, _ cy: Double, _ rx: Double, _ ry: Double, _ desde: Double, _ hasta: Double) -> [Punto] {
        (0...24).map { i in
            let a = (desde + (hasta - desde) * Double(i) / 24) * .pi / 180
            return Punto(cx + rx * cos(a), cy + ry * sin(a))
        }
    }

    static func fabrica(_ letra: String) -> [[Punto]] {
        switch letra {
        case "C": return [arco(0.5, 0.5, 0.45, 0.5, 50, 310)]
        case "G": return [arco(0.5, 0.5, 0.45, 0.5, 50, 350) + [Punto(0.94, 0.45), Punto(0.5, 0.45)]]
        case "L": return [[Punto(0, 1), Punto(0, 0), Punto(0.6, 0)]]
        case "M": return [[Punto(0, 0), Punto(0.12, 1), Punto(0.5, 0.25), Punto(0.88, 1), Punto(1, 0)]]
        case "N": return [[Punto(0, 0), Punto(0, 1), Punto(0.8, 0), Punto(0.8, 1)]]
        case "O": return stride(from: 0.0, to: 360, by: 30).map { arco(0.5, 0.5, 0.45, 0.5, $0, $0 + 360) }
        case "S": return [arco(0.5, 0.75, 0.35, 0.25, 40, 270) + arco(0.5, 0.25, 0.35, 0.25, 90, -140)]
        case "V": return [[Punto(0, 1), Punto(0.4, 0), Punto(0.8, 1)]]
        case "W": return [[Punto(0, 1), Punto(0.25, 0), Punto(0.5, 0.75), Punto(0.75, 0), Punto(1, 1)]]
        case "Z": return [[Punto(0, 1), Punto(0.8, 1), Punto(0, 0), Punto(0.8, 0)]]
        default: return []
        }
    }
}
