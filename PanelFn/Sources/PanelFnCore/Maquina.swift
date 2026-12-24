// Decide cuándo el trackpad es panel y cuándo es normal.
// Regla de oro: desde cualquier estado, soltar la tecla devuelve todo a la normalidad.

public struct Maquina: Sendable {
    public enum Estado: Sendable { case reposo, esperando, activo, bloqueado }
    public enum Evento: CaseIterable, Sendable {
        case teclaAbajo, teclaArriba, demoraCumplida, otraTecla, clic, esc, emergencia
    }
    public enum Efecto: Sendable { case nada, armar, desarmar, activar, desactivar }

    public private(set) var estado: Estado = .reposo
    public init() {}

    public mutating func recibir(_ e: Evento) -> Efecto {
        switch (estado, e) {
        case (.reposo, .teclaAbajo), (.bloqueado, .teclaAbajo):
            // `bloqueado` también acepta una pulsación nueva: así nunca se queda pegado
            // aunque se pierda el aviso de que la tecla se soltó.
            estado = .esperando; return .armar
        case (.esperando, .demoraCumplida):
            estado = .activo; return .activar
        case (.esperando, .teclaArriba):
            estado = .reposo; return .desarmar
        case (.esperando, .otraTecla), (.esperando, .clic), (.esperando, .esc), (.esperando, .emergencia):
            estado = .bloqueado; return .desarmar
        case (.activo, .teclaArriba):
            estado = .reposo; return .desactivar
        case (.activo, .esc), (.activo, .otraTecla), (.activo, .emergencia):
            estado = .bloqueado; return .desactivar
        case (.bloqueado, .teclaArriba):
            estado = .reposo; return .nada
        default:
            return .nada
        }
    }
}
