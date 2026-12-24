// Pruebas de la lógica: no abren ventanas, no piden permisos y no tocan el trackpad.
import Foundation
@testable import PanelFnCore

var fallos = 0, total = 0
func espera(_ ok: Bool, _ que: String) {
    total += 1
    if !ok { fallos += 1; print("  FALLA:", que) }
}

// 1. Máquina de estados: nunca se queda pegada
do {
    var m = Maquina()
    espera(m.recibir(.teclaAbajo) == .armar, "tecla abajo arma")
    espera(m.recibir(.demoraCumplida) == .activar, "demora activa")
    espera(m.recibir(.teclaArriba) == .desactivar && m.estado == .reposo, "soltar desactiva")
    _ = m.recibir(.teclaAbajo); _ = m.recibir(.demoraCumplida)
    espera(m.recibir(.esc) == .desactivar, "Esc desactiva")
    espera(m.recibir(.demoraCumplida) == .nada, "tras Esc no se reactiva sola")
    espera(m.recibir(.teclaArriba) == .nada && m.estado == .reposo, "soltar tras Esc vuelve a reposo")
    _ = m.recibir(.teclaAbajo)
    espera(m.recibir(.otraTecla) == .desarmar, "Fn+otra tecla no abre el panel")

    // 200.000 eventos al azar: cada activación tiene su desactivación y soltar siempre libera.
    var g = SystemRandomNumberGenerator()
    var x = Maquina(), capturado = false, bien = true
    for _ in 0..<200_000 {
        let e = Maquina.Evento.allCases.randomElement(using: &g)!
        switch x.recibir(e) {
        case .activar: if capturado { bien = false }; capturado = true
        case .desactivar: if !capturado { bien = false }; capturado = false
        default: break
        }
        if capturado != (x.estado == .activo) { bien = false }
        if [.teclaArriba, .esc, .emergencia].contains(e), capturado { bien = false }
    }
    espera(bien, "eventos al azar: soltar, Esc y emergencia siempre liberan")
}

// 2. Zonas y dedos
do {
    espera(Distribucion.zona(Punto(0.02, 0.4), botones: 6) == .izquierda, "borde izquierdo")
    espera(Distribucion.zona(Punto(0.98, 0.4), botones: 6) == .derecha, "borde derecho")
    espera(Distribucion.zona(Punto(0.5, 0.4), botones: 6) == .centro, "centro")
    espera(Distribucion.zona(Punto(0, 1), botones: 6) == .boton(0), "esquina izquierda = botón 1")
    espera(Distribucion.zona(Punto(1, 1), botones: 6) == .boton(5), "esquina derecha = botón 6")

    var r = Rastreador(botones: 6)
    _ = r.cuadro([])
    espera(r.cuadro([Dedo(id: 1, 0.98, 0.2)]) == [.empieza(.derecha)], "empieza volumen")
    if case .desliza(.derecha, let d)? = r.cuadro([Dedo(id: 1, 0.80, 0.525)]).first {
        espera(abs(d - 0.5) < 1e-9, "medio recorrido = 50 % y conserva la zona aunque el dedo se corra")
    } else { espera(false, "desliza volumen") }
    espera(r.cuadro([]) == [.termina], "levantar termina")
    _ = r.cuadro([Dedo(id: 2, 0.05, 0.9)])
    espera(r.cuadro([]) == [.boton(0), .termina], "toque en botón")
    _ = r.cuadro([Dedo(id: 3, 0.05, 0.9)]); _ = r.cuadro([Dedo(id: 3, 0.5, 0.4)])
    espera(r.cuadro([]) == [.termina], "salirse del botón lo cancela")
    _ = r.cuadro([Dedo(id: 4, 0.5, 0.5)])
    espera(r.cuadro([Dedo(id: 4, 0.5, 0.5), Dedo(id: 5, 0.6, 0.5)]) == [.termina], "dos dedos cancelan el trazo")
    espera(r.cuadro([Dedo(id: 5, 0.6, 0.6)]) == [], "el dedo que queda no arranca otro trazo")

    // Engranaje de ajustes: solo un toque corto; un trazo que empieza ahí sigue siendo trazo.
    _ = r.cuadro([]); _ = r.cuadro([Dedo(id: 6, 0.5, 0.05)])
    espera(r.cuadro([]) == [.ajustes, .termina], "toque en el engranaje abre ajustes")
    _ = r.cuadro([Dedo(id: 7, 0.5, 0.05)]); _ = r.cuadro([Dedo(id: 7, 0.5, 0.7)])
    espera(r.cuadro([]) == [.finTrazo([Punto(0.5, 0.05), Punto(0.5, 0.7)]), .termina], "una letra puede empezar en el engranaje")
    _ = r.cuadro([Dedo(id: 8, 0.5, 0.5)])
    espera(r.cuadro([]) == [.finTrazo([Punto(0.5, 0.5)]), .termina], "un toque en el centro no abre ajustes")
    var a = Rastreador(botones: 6)
    _ = a.cuadro([Dedo(id: 1, 0.5, 0.05)])
    espera(!a.cuadro([]).contains(.ajustes), "dedo que ya descansaba en el engranaje no lo oprime")

    var q = Rastreador(botones: 6)
    espera(q.cuadro([Dedo(id: 1, 0.5, 0.95)]) == [] && q.cuadro([]) == [], "dedo que ya estaba sobre un botón no lo oprime")
}

// 3. Letras: plantillas deformadas como las haría una mano (tamaño, giro, estirado y temblor)
do {
    var semilla: UInt64 = 42
    func azar(_ a: Double, _ b: Double) -> Double {
        semilla = semilla &* 6364136223846793005 &+ 1442695040888963407
        return a + (b - a) * Double(semilla >> 33) / Double(UInt64(1) << 31)
    }
    let r = Reconocedor()
    for letra in Reconocedor.letras {
        var bien = 0, mal = 0, dudas = 0
        let n = 400
        for _ in 0..<n {
            let bases = Reconocedor.fabrica(letra)
            var t = Reconocedor.remuestrear(bases[Int(azar(0, Double(bases.count) - 0.001))])
            if azar(0, 1) < 0.3 { t.reverse() }
            let giro = azar(-0.22, 0.22), ex = azar(0.25, 0.5), ey = azar(0.3, 0.55)
            let f1 = azar(0, 6.28), f2 = azar(0, 6.28), a = azar(0, 0.05)
            t = Reconocedor.girar(t, giro).enumerated().map { i, p in
                let s = Double(i) / 47 * 6.28
                return Punto(0.3 + (p.x + a * sin(2 * s + f1) + azar(-0.012, 0.012)) * ex,
                             0.2 + (p.y + a * sin(2 * s + f2) + azar(-0.012, 0.012)) * ey)
            }
            switch r.reconocer(t)?.letra {
            case letra?: bien += 1
            case nil: dudas += 1
            default: mal += 1
            }
        }
        print("  \(letra): \(bien * 100 / n) % bien, \(dudas) sin decidir, \(mal) equivocadas de \(n)")
        espera(bien * 100 / n >= 90, "\(letra) se reconoce al menos 90 %")
        espera(mal * 100 / n <= 2, "\(letra) se confunde máximo 2 %")
    }
    espera(r.reconocer([Punto(0.5, 0.5), Punto(0.51, 0.5)]) == nil, "un toque no es letra")
    let raya = (0..<30).map { Punto(0.2 + Double($0) * 0.02, 0.5) }
    espera(r.reconocer(raya) == nil, "una raya no es letra")
    let propia = Reconocedor(usar: ["L", "V"], propias: ["L": raya])
    espera(propia.reconocer(raya)?.letra == "L", "un trazo grabado reemplaza al de fábrica")
}

// 4. Configuración y teclas
do {
    espera(Combinacion("cmd+shift+5") == Combinacion("⇧ + ⌘ + 5"), "teclas en dos notaciones")
    espera(Combinacion("cmd+shift+5")?.codigo == 23, "código de 5")
    espera(Combinacion("cmd+") == nil && Combinacion("cmd+foo") == nil && Combinacion("a+b") == nil, "teclas inválidas")
    espera(NombreApp.enDisco("Notas") == "Notes" && NombreApp.enDisco(" calendario ") == "Calendar", "nombres en español de las apps de Apple")
    espera(NombreApp.enDisco("Música") == "Music" && NombreApp.enDisco("musica") == "Music", "con o sin tilde")
    espera(NombreApp.enDisco("chrome") == "Google Chrome" && NombreApp.enDisco("Ajustes") == "System Settings", "nombres cortos comunes")
    espera(NombreApp.enDisco("Spotify.app") == "Spotify" && NombreApp.enDisco("Mi App") == "Mi App", "los demás nombres quedan igual")
    var c = Config(); c.botones = []; c.demora = 99; c.gestos = [Gesto("Z", Accion(.app, "Mail"))]
    let s = c.saneada()
    espera(s.botones.count == 4 && s.demora == 1 && s.gestos.count == 10, "config dañada se corrige")
    espera(s.gestos.last?.accion.valor == "Mail", "config conserva lo del usuario")
    let g = Config().gestos
    espera(g.first { $0.letra == "G" }?.accion == Accion(.app, "Google Chrome"), "G abre Chrome")
    espera(g.first { $0.letra == "S" }?.accion == Accion(.app, "Spotify"), "S abre Spotify")
    let usadas = Reconocedor(usar: g.filter { $0.accion.tipo != .ninguna }.map(\.letra))
    espera(Reconocedor.fabrica("G").first.map { usadas.reconocer($0)?.letra == "G" } ?? false, "la G de fábrica se reconoce")
    espera(usadas.reconocer(Reconocedor.fabrica("C")[0])?.letra == "C", "la C no se confunde con la G")
    espera(Config.navegador(hayChrome: true).accion == Accion(.app, "Google Chrome"), "con Chrome, el primer botón es Chrome")
    espera(Config.navegador(hayChrome: false).accion == Accion(.app, "Safari"), "sin Chrome, el primer botón es Safari")
    espera(Config().botones.map(\.titulo) == [Config.navegador().titulo, "Mail", "Notas", "Calendario", "Claude", "Captura"], "botones de fábrica")
    espera(Config().botones[4].accion == Accion(.ia, "Claude"), "el botón de IA abre Claude de fábrica")
    var bi = Config().botones[4]; bi.cambiar(Accion(.ia, "ChatGPT"))
    espera(bi.titulo == "ChatGPT" && bi.accion.valor == "ChatGPT", "al elegir otra IA cambia también el nombre")
    bi.titulo = "Mi IA"; bi.cambiar(Accion(.ia, "Gemini"))
    espera(bi.titulo == "Mi IA" && bi.accion.valor == "Gemini", "un nombre propio se respeta")
    var bs = Boton("Notas", "note.text", Accion(.app, "Notes")); bs.cambiar(Accion(.ia, "Notes"))
    espera(bs.accion == Accion(.ia, "Claude"), "una IA desconocida queda en Claude")
    bs.cambiar(Accion(.app, "Spotify")); espera(bs.accion == Accion(.app, "Spotify"), "las otras acciones no cambian")
    espera(IA.allCases.allSatisfy { $0.web.scheme == "https" }, "todas las IA tienen página")
    var l = Config()
    espera(l.agregarLetra(" b ") == "B" && l.gestos.last?.letra == "B", "agrega una letra nueva")
    espera(l.agregarLetra("b") == nil && l.agregarLetra("G") == nil, "no repite letras")
    espera(l.agregarLetra("") == nil && l.agregarLetra("AB") == nil && l.agregarLetra("?") == nil, "solo una letra o número")
    let guardada = try! JSONDecoder().decode(Config.self, from: JSONEncoder().encode(l)).saneada()
    espera(guardada.gestos.map(\.letra) == l.gestos.map(\.letra), "la letra nueva se conserva al reabrir")
    l.gestos.append(Gesto("B", Accion(.ninguna))); l.gestos.append(Gesto("??", Accion(.ninguna)))
    espera(l.saneada().gestos.count == 11, "letras repetidas o inválidas se descartan")
    let be = [Punto(0.3, 0.2), Punto(0.3, 0.8), Punto(0.5, 0.65), Punto(0.3, 0.5), Punto(0.55, 0.35), Punto(0.3, 0.2)]
    espera(Reconocedor(usar: ["B", "C", "G"], propias: ["B": be]).reconocer(be)?.letra == "B", "letra nueva grabada se reconoce")
    espera(Config().barraIzquierda == .brillo && Config().barraDerecha == .volumen, "barras de fábrica")
    var b = Config(); b.barraIzquierda = .desplazar; b.barraDerecha = .ninguna
    let bg = try! JSONDecoder().decode(Config.self, from: JSONEncoder().encode(b)).saneada()
    espera(bg.barraIzquierda == .desplazar && bg.barraDerecha == .ninguna, "las barras elegidas se conservan")
    let vieja = try? JSONDecoder().decode(Config.self, from: Data(#"{"tecla":"option"}"#.utf8))
    espera(vieja?.tecla == .option && vieja?.botones.count == 6, "un archivo de una versión anterior conserva lo que tenía")
    let ida = try! JSONDecoder().decode(Config.self, from: JSONEncoder().encode(Config()))
    espera(ida.saneada().botones.count == 6, "config va y vuelve de JSON")
}

print(fallos == 0 ? "OK: \(total) pruebas" : "\(fallos) de \(total) pruebas fallaron")
exit(fallos == 0 ? 0 : 1)
