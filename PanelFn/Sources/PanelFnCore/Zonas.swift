// Reparte el trackpad en zonas y convierte los dedos en órdenes.
// Coordenadas: 0...1, con (0,0) abajo a la izquierda, igual que las entrega el trackpad.

public struct Punto: Codable, Equatable, Sendable {
    public var x: Double
    public var y: Double
    public init(_ x: Double, _ y: Double) { self.x = x; self.y = y }
}

public struct Dedo: Equatable, Sendable {
    public var id: Int
    public var p: Punto
    public init(id: Int, _ x: Double, _ y: Double) { self.id = id; p = Punto(x, y) }
}

public enum Zona: Equatable, Sendable {
    case izquierda, derecha, boton(Int), centro
}

public enum Distribucion {
    public static let altoBotones = 0.24      // franja de arriba
    public static let anchoSlider = 0.13      // bordes izquierdo y derecho
    public static let proporcion = 1.55       // ancho / alto de un trackpad de MacBook

    /// Engranaje de ajustes: abajo al medio. No es una zona aparte, para no quitarle espacio a los trazos.
    public static let ajustesAncho = 0.16, ajustesAlto = 0.17
    public static func esAjustes(_ p: Punto) -> Bool { abs(p.x - 0.5) <= ajustesAncho / 2 && p.y <= ajustesAlto }

    public static func zona(_ p: Punto, botones: Int) -> Zona {
        if p.y >= 1 - altoBotones, botones > 0 {
            return .boton(min(botones - 1, max(0, Int(p.x * Double(botones)))))
        }
        if p.x <= anchoSlider { return .izquierda }
        if p.x >= 1 - anchoSlider { return .derecha }
        return .centro
    }
}

public enum Orden: Equatable, Sendable {
    case empieza(Zona)
    case desliza(Zona, Double)     // cambio de nivel, -1...1
    case trazo([Punto])            // trazo en curso
    case finTrazo([Punto])
    case boton(Int)
    case ajustes
    case termina
}

/// Sigue un solo dedo: donde cae decide la zona, y la conserva hasta levantarse.
public struct Rastreador {
    public var botones: Int
    private var primerCuadro = true
    private var yaEstaba = false       // el dedo descansaba en el trackpad al abrir el panel
    private var ignorados = Set<Int>()
    private var activo: (id: Int, zona: Zona, ultimo: Punto)?
    private var puntos: [Punto] = []

    /// Recorrido del dedo que equivale a pasar de 0 a 100 %.
    static let recorrido = 0.65

    public init(botones: Int) { self.botones = botones }

    public mutating func cuadro(_ dedos: [Dedo]) -> [Orden] {
        defer { primerCuadro = false }
        ignorados.formIntersection(dedos.map(\.id))

        if let a = activo {
            guard let d = dedos.first(where: { $0.id == a.id }) else { return levantar(a.zona, a.ultimo) }
            if a.zona == .centro, dedos.count > 1 {
                // Dos dedos en el centro no son un trazo: se descarta sin hacer nada.
                ignorados.formUnion(dedos.map(\.id)); activo = nil; puntos = []
                return [.termina]
            }
            activo?.ultimo = d.p
            switch a.zona {
            case .izquierda, .derecha:
                let dy = d.p.y - a.ultimo.y
                return dy == 0 ? [] : [.desliza(a.zona, dy / Self.recorrido)]
            case .centro:
                if puntos.last != d.p { puntos.append(d.p); return [.trazo(puntos)] }
                return []
            case .boton:
                return []
            }
        }

        guard let d = dedos.first(where: { !ignorados.contains($0.id) }) else { return [] }
        let z = Distribucion.zona(d.p, botones: botones)
        if primerCuadro, case .boton = z {
            // El dedo ya estaba descansando sobre un botón al abrir el panel: no cuenta como toque.
            ignorados.insert(d.id)
            return []
        }
        yaEstaba = primerCuadro
        activo = (d.id, z, d.p)
        puntos = z == .centro ? [d.p] : []
        return [.empieza(z)]
    }

    private mutating func levantar(_ z: Zona, _ p: Punto) -> [Orden] {
        activo = nil
        defer { puntos = [] }
        switch z {
        case .boton(let i):
            // Para arrepentirse: deslizar el dedo fuera del botón antes de levantarlo.
            return Distribucion.zona(p, botones: botones) == z ? [.boton(i), .termina] : [.termina]
        case .centro:
            if !yaEstaba, let o = puntos.first, Distribucion.esAjustes(o), Distribucion.esAjustes(p), !Reconocedor.esTrazo(puntos) {
                return [.ajustes, .termina]
            }
            return [.finTrazo(puntos), .termina]
        default:
            return [.termina]
        }
    }
}
