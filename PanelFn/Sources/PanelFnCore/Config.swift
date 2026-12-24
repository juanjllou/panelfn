import Foundation

public enum TeclaPanel: String, Codable, CaseIterable, Sendable {
    case fn, option
    public var nombre: String { self == .fn ? "Fn 🌐" : "Option ⌥" }
}

/// Lo que hace cada borde del trackpad. Para sumar una barra nueva: agrégala aquí y en Modelo.mover().
public enum Barra: String, Codable, CaseIterable, Sendable {
    case brillo, volumen, desplazar, ninguna
    public var nombre: String {
        switch self {
        case .brillo: return "Brillo"
        case .volumen: return "Volumen"
        case .desplazar: return "Desplazar"
        case .ninguna: return "Sin barra"
        }
    }
    public var icono: String {
        switch self {
        case .brillo: return "sun.max.fill"
        case .volumen: return "speaker.wave.2.fill"
        case .desplazar: return "arrow.up.and.down"
        case .ninguna: return "minus"
        }
    }
}

public struct Accion: Codable, Equatable, Sendable {
    public enum Tipo: String, Codable, CaseIterable, Sendable {
        case ninguna, app, ia, enlace, atajo, teclas, terminal, sonos
        public var nombre: String {
            switch self {
            case .ninguna: return "Sin acción"
            case .app: return "Abrir app"
            case .ia: return "Abrir mi IA"
            case .enlace: return "Abrir enlace"
            case .atajo: return "Correr un Atajo de Apple"
            case .teclas: return "Oprimir teclas"
            case .terminal: return "Terminal nueva"
            case .sonos: return "Sonos: pausa / seguir"
            }
        }
        /// Texto de ayuda del campo; nil = no necesita valor.
        public var ayuda: String? {
            switch self {
            case .app: return "Nombre de la app, p. ej. Spotify"
            case .enlace: return "https://…"
            case .atajo: return "Nombre exacto del atajo"
            case .teclas: return "p. ej. cmd+shift+5"
            default: return nil
            }
        }
    }
    public var tipo: Tipo
    public var valor: String
    public init(_ tipo: Tipo, _ valor: String = "") { self.tipo = tipo; self.valor = valor }
}

public struct Boton: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var titulo: String
    public var icono: String       // nombre de SF Symbol
    public var accion: Accion
    public init(_ titulo: String, _ icono: String, _ accion: Accion) {
        id = UUID(); self.titulo = titulo; self.icono = icono; self.accion = accion
    }

    /// Cambia la acción. Con una IA, el nombre del botón la sigue, salvo que la persona le haya puesto uno propio.
    public mutating func cambiar(_ nueva: Accion) {
        accion = nueva
        guard nueva.tipo == .ia else { return }
        let ia = IA.de(nueva.valor)
        accion.valor = ia.rawValue
        if ["", "Nuevo"].contains(titulo) || IA(rawValue: titulo) != nil { titulo = ia.rawValue }
    }
}

public struct Gesto: Codable, Equatable, Identifiable, Sendable {
    public var letra: String
    public var accion: Accion
    public var trazo: [Punto]?     // trazo propio, si el usuario lo grabó
    public var id: String { letra }
    public init(_ letra: String, _ accion: Accion) { self.letra = letra; self.accion = accion }
}

public struct Config: Codable, Equatable, Sendable {
    public static let minBotones = 4, maxBotones = 6

    public var tecla: TeclaPanel = .fn
    /// Segundos que hay que sostener la tecla. Deja pasar combinaciones rápidas como Fn+flecha.
    public var demora: Double = 0.18
    public var barraIzquierda: Barra = .brillo
    public var barraDerecha: Barra = .volumen
    /// Chrome si está instalado; si no, Safari, que viene en todos los Mac.
    public static func navegador(hayChrome: Bool = FileManager.default.fileExists(atPath: "/Applications/Google Chrome.app")) -> Boton {
        hayChrome ? Boton("Chrome", "globe", Accion(.app, "Google Chrome")) : Boton("Safari", "safari.fill", Accion(.app, "Safari"))
    }
    public var botones: [Boton] = [
        Config.navegador(),
        Boton("Mail", "envelope.fill", Accion(.app, "Mail")),
        Boton("Notas", "note.text", Accion(.app, "Notes")),
        Boton("Calendario", "calendar", Accion(.app, "Calendar")),
        Boton("Claude", "sparkles", Accion(.ia, "Claude")),
        Boton("Captura", "camera.viewfinder", Accion(.teclas, "cmd+shift+5")),
    ]
    public var gestos: [Gesto] = [
        Gesto("C", Accion(.app, "Calendar")),
        Gesto("G", Accion(.app, "Google Chrome")),
        Gesto("L", Accion(.ninguna)),
        Gesto("M", Accion(.app, "Mail")),
        Gesto("N", Accion(.app, "Notes")),
        Gesto("O", Accion(.ninguna)),
        Gesto("S", Accion(.app, "Spotify")),
        Gesto("V", Accion(.ninguna)),
        Gesto("W", Accion(.app, "WhatsApp")),
        Gesto("Z", Accion(.ninguna)),
    ]
    public init() {}

    /// Lo que falte en el archivo queda de fábrica: así una versión nueva no borra los ajustes de la anterior.
    public init(from d: Decoder) throws {
        self.init()
        let c = try d.container(keyedBy: CodingKeys.self)
        tecla = try c.decodeIfPresent(TeclaPanel.self, forKey: .tecla) ?? tecla
        demora = try c.decodeIfPresent(Double.self, forKey: .demora) ?? demora
        barraIzquierda = try c.decodeIfPresent(Barra.self, forKey: .barraIzquierda) ?? barraIzquierda
        barraDerecha = try c.decodeIfPresent(Barra.self, forKey: .barraDerecha) ?? barraDerecha
        botones = try c.decodeIfPresent([Boton].self, forKey: .botones) ?? botones
        gestos = try c.decodeIfPresent([Gesto].self, forKey: .gestos) ?? gestos
    }

    /// Corrige un archivo editado a mano para que la app siempre arranque.
    public func saneada() -> Config {
        var c = self
        let base = Config()
        c.demora = demora.isFinite ? min(1, max(0.05, demora)) : base.demora
        c.botones = Array(botones.prefix(Self.maxBotones))
        while c.botones.count < Self.minBotones { c.botones.append(base.botones[c.botones.count]) }
        c.gestos = base.gestos.map { g in gestos.first { $0.letra == g.letra } ?? g }
        // Letras que agregó el usuario: válidas y sin repetir.
        var vistas = Set(base.gestos.map(\.letra))
        c.gestos += gestos.filter { Self.letraValida($0.letra) == $0.letra && vistas.insert($0.letra).inserted }
        return c
    }

    /// Una sola letra o número, en mayúscula; nil si no sirve.
    static func letraValida(_ texto: String) -> String? {
        let l = texto.trimmingCharacters(in: .whitespaces).uppercased()
        guard l.count == 1, let c = l.first, c.isLetter || c.isNumber else { return nil }
        return l
    }

    /// Agrega una letra sin acción. Devuelve la letra, o nil si no sirve o ya existe.
    public mutating func agregarLetra(_ texto: String) -> String? {
        guard let l = Self.letraValida(texto), !gestos.contains(where: { $0.letra == l }) else { return nil }
        gestos.append(Gesto(l, Accion(.ninguna)))
        return l
    }
}

/// "cmd+shift+5" → código de tecla y modificadores.
public struct Combinacion: Equatable, Sendable {
    public struct Mods: OptionSet, Sendable {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }
        public static let cmd = Mods(rawValue: 1), shift = Mods(rawValue: 2), opt = Mods(rawValue: 4), ctrl = Mods(rawValue: 8)
    }
    public let codigo: UInt16
    public let mods: Mods

    static let codigos: [String: UInt16] = [
        "a": 0, "s": 1, "d": 2, "f": 3, "h": 4, "g": 5, "z": 6, "x": 7, "c": 8, "v": 9, "b": 11, "q": 12, "w": 13,
        "e": 14, "r": 15, "y": 16, "t": 17, "1": 18, "2": 19, "3": 20, "4": 21, "6": 22, "5": 23, "9": 25, "7": 26,
        "8": 28, "0": 29, "o": 31, "u": 32, "i": 34, "p": 35, "enter": 36, "l": 37, "j": 38, "k": 40, "n": 45, "m": 46,
        "tab": 48, "espacio": 49, "space": 49, "esc": 53, "izquierda": 123, "derecha": 124, "abajo": 125, "arriba": 126,
    ]

    public init?(_ texto: String) {
        var m: Mods = []
        var k: UInt16?
        for parte in texto.lowercased().split(separator: "+").map({ $0.trimmingCharacters(in: .whitespaces) }) {
            switch parte {
            case "cmd", "command", "⌘": m.insert(.cmd)
            case "shift", "mayus", "⇧": m.insert(.shift)
            case "opt", "option", "alt", "⌥": m.insert(.opt)
            case "ctrl", "control", "⌃": m.insert(.ctrl)
            default:
                guard k == nil, let c = Self.codigos[parte] else { return nil }
                k = c
            }
        }
        guard let k else { return nil }
        codigo = k; mods = m
    }
}
