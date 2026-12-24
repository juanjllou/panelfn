// Traduce el nombre que escribe la persona al nombre del archivo de la app.
import Foundation

public enum NombreApp {
    private static let conocidos = [
        "notas": "Notes", "calendario": "Calendar", "correo": "Mail", "mensajes": "Messages", "fotos": "Photos", "musica": "Music",
        "recordatorios": "Reminders", "mapas": "Maps", "calculadora": "Calculator", "vista previa": "Preview", "contactos": "Contacts",
        "ajustes": "System Settings", "ajustes del sistema": "System Settings", "atajos": "Shortcuts", "libros": "Books", "reloj": "Clock",
        "chrome": "Google Chrome", "word": "Microsoft Word", "excel": "Microsoft Excel", "powerpoint": "Microsoft PowerPoint",
        "outlook": "Microsoft Outlook", "teams": "Microsoft Teams", "zoom": "zoom.us", "code": "Visual Studio Code", "vscode": "Visual Studio Code",
    ]

    /// Sin tildes ni mayúsculas, para comparar.
    public static func simple(_ t: String) -> String {
        t.trimmingCharacters(in: .whitespaces).folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "es"))
    }

    public static func enDisco(_ texto: String) -> String {
        var n = texto.trimmingCharacters(in: .whitespaces)
        if n.lowercased().hasSuffix(".app") { n = String(n.dropLast(4)) }
        return conocidos[simple(n)] ?? n
    }
}
