// El panel que aparece en pantalla mientras se mantiene la tecla: un mapa del trackpad.
import AppKit
import SwiftUI
import PanelFnCore

extension Color {
    static let acento = Color(red: 0, green: 0.42, blue: 0.878)      // azul Zima, #006BE0
    static let fondoPanel = Color(red: 0.04, green: 0.07, blue: 0.13)
}

final class EstadoPanel: ObservableObject {
    @Published var botones: [Boton] = []
    @Published var barraIzquierda: Barra = .brillo
    @Published var barraDerecha: Barra = .volumen
    @Published var brillo: Double?
    @Published var volumen: Double?
    @Published var zona: Zona?
    @Published var dedo: Punto?
    @Published var trazo: [Punto] = []
    @Published var mensaje = ""
    @Published var tecla: TeclaPanel = .fn
    @Published var grabando: String?
}

struct PanelVista: View {
    @ObservedObject var e: EstadoPanel
    static let ancho = 620.0, alto = ancho / Distribucion.proporcion
    private var altoBotones: Double { Self.alto * Distribucion.altoBotones }
    private var anchoSlider: Double { Self.ancho * Distribucion.anchoSlider }

    var body: some View {
        VStack(spacing: 10) {
            ZStack(alignment: .topLeading) {
                VStack(spacing: 0) {
                    HStack(spacing: 0) {
                        ForEach(Array(e.botones.enumerated()), id: \.element.id) { i, b in boton(i, b) }
                    }
                    .frame(height: altoBotones)
                    HStack(spacing: 0) {
                        barra(e.barraIzquierda, .izquierda)
                        centro
                        barra(e.barraDerecha, .derecha)
                    }
                }
                engranaje
                trazo
                if let d = e.dedo {
                    Circle().fill(Color.acento.opacity(0.35))
                        .overlay(Circle().stroke(Color.white, lineWidth: 2))
                        .frame(width: 26, height: 26)
                        .position(x: d.x * Self.ancho, y: (1 - d.y) * Self.alto)
                }
            }
            .frame(width: Self.ancho, height: Self.alto)
            Text("Suelta \(e.tecla.nombre) o presiona Esc para salir")
                .font(.system(size: 12)).foregroundStyle(.white.opacity(0.6))
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 28).fill(Color.fondoPanel.opacity(0.94)))
        .overlay(RoundedRectangle(cornerRadius: 28).stroke(Color.acento.opacity(0.35), lineWidth: 1))
        .environment(\.colorScheme, .dark)
    }

    private var engranaje: some View {
        VStack(spacing: 3) {
            Image(systemName: "gearshape.fill").font(.system(size: 18))
            Text("Ajustes").font(.system(size: 11))
        }
        .foregroundStyle(.white.opacity(0.75))
        .frame(width: Self.ancho * Distribucion.ajustesAncho, height: Self.alto * Distribucion.ajustesAlto - 14)
        .background(RoundedRectangle(cornerRadius: 12).fill(.white.opacity(0.09)))
        .position(x: Self.ancho / 2, y: Self.alto * (1 - Distribucion.ajustesAlto / 2) - 3)
    }

    private func boton(_ i: Int, _ b: Boton) -> some View {
        let on = e.zona == .boton(i)
        return VStack(spacing: 6) {
            Image(systemName: b.icono).font(.system(size: 24, weight: .medium))
            Text(b.titulo).font(.system(size: 12, weight: .medium)).lineLimit(1).minimumScaleFactor(0.8)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RoundedRectangle(cornerRadius: 14).fill(on ? Color.acento : .white.opacity(0.09)))
        .padding(4)
    }

    private func barra(_ b: Barra, _ z: Zona) -> some View {
        let on = e.zona == z && b != .ninguna
        let v = b == .brillo ? e.brillo : b == .volumen ? e.volumen : nil
        let lleno = v ?? (on ? 1 : 0)
        return GeometryReader { g in
            ZStack(alignment: .bottom) {
                RoundedRectangle(cornerRadius: 14).fill(.white.opacity(0.09))
                Rectangle().fill(Color.acento.opacity(on ? 1 : 0.8)).frame(height: g.size.height * lleno)
                rotulo(b, v).foregroundStyle(.white)
            }
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
        .padding(4)
        .frame(width: anchoSlider)
    }

    private func rotulo(_ b: Barra, _ v: Double?) -> some View {
        VStack(spacing: 5) {
            if b == .brillo || b == .volumen {
                Text(v.map { "\(Int(($0 * 100).rounded()))" } ?? "—").font(.system(size: 17, weight: .semibold)).monospacedDigit()
            }
            Image(systemName: b.icono).font(.system(size: 17))
            Text(b.nombre).font(.system(size: 11))
        }
        .padding(.bottom, 12)
        .opacity(b == .ninguna ? 0 : 1)
    }

    private var centro: some View {
        RoundedRectangle(cornerRadius: 14)
            .strokeBorder(Color.white.opacity(0.18), style: StrokeStyle(lineWidth: 1, dash: [5, 5]))
            .overlay {
                if let l = e.grabando, e.trazo.isEmpty, e.mensaje.isEmpty {
                    Text("Traza tu \(l)").font(.system(size: 22, weight: .semibold)).foregroundStyle(Color.acento)
                } else if !e.mensaje.isEmpty {
                    Text(e.mensaje).font(.system(size: 20, weight: .semibold)).foregroundStyle(.white)
                        .multilineTextAlignment(.center).padding(20)
                } else if e.trazo.isEmpty {
                    Text("Traza una letra").font(.system(size: 15)).foregroundStyle(.white.opacity(0.45))
                }
            }
            .padding(4)
    }

    private var trazo: some View {
        Path { p in
            for (i, q) in e.trazo.enumerated() {
                let c = CGPoint(x: q.x * Self.ancho, y: (1 - q.y) * Self.alto)
                if i == 0 { p.move(to: c) } else { p.addLine(to: c) }
            }
        }
        .stroke(Color.acento, style: StrokeStyle(lineWidth: 7, lineCap: .round, lineJoin: .round))
    }
}

/// Ventana flotante que no roba el foco ni recibe clics.
final class VentanaPanel: NSPanel {
    init(_ e: EstadoPanel) {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        isOpaque = false; backgroundColor = .clear; hasShadow = true
        level = .statusBar; ignoresMouseEvents = true; hidesOnDeactivate = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        contentView = NSHostingView(rootView: PanelVista(e: e))
    }

    func mostrar() {
        guard let v = contentView else { return }
        let m = NSEvent.mouseLocation
        let s = NSScreen.screens.first { $0.frame.contains(m) } ?? NSScreen.main
        guard let f = s?.visibleFrame else { return }
        let t = v.fittingSize
        setFrame(NSRect(x: f.midX - t.width / 2, y: f.minY + 40, width: t.width, height: t.height), display: true)
        alphaValue = 1
        orderFrontRegardless()
    }
}
