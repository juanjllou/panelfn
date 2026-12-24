// Las IA que se pueden elegir en Ajustes. Para sumar otra: agrégala aquí.
import Foundation

public enum IA: String, CaseIterable, Sendable {
    case claude = "Claude", chatgpt = "ChatGPT", gemini = "Gemini", copilot = "Copilot", perplexity = "Perplexity", grok = "Grok"

    /// Si no se reconoce el nombre, Claude.
    public static func de(_ nombre: String) -> IA { allCases.first { $0.rawValue == nombre } ?? .claude }

    /// Nombre de su app en el Mac. nil = siempre su página: hay otras apps llamadas Gemini y Copilot.
    public var app: String? {
        switch self {
        case .gemini, .copilot: return nil
        default: return rawValue
        }
    }

    public var web: URL {
        switch self {
        case .claude: return URL(string: "https://claude.ai")!
        case .chatgpt: return URL(string: "https://chatgpt.com")!
        case .gemini: return URL(string: "https://gemini.google.com")!
        case .copilot: return URL(string: "https://copilot.microsoft.com")!
        case .perplexity: return URL(string: "https://www.perplexity.ai")!
        case .grok: return URL(string: "https://grok.com")!
        }
    }
}
