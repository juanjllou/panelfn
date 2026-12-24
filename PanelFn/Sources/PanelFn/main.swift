import AppKit
import SwiftUI
import PanelFnCore

final class Delegado: NSObject, NSApplicationDelegate, NSMenuDelegate, NSWindowDelegate {
    private let modelo = Modelo()
    private var barra: NSStatusItem!
    private var ajustes: NSWindow?

    func applicationDidFinishLaunching(_ n: Notification) {
        barra = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        barra.button?.image = NSImage(systemSymbolName: "rectangle.and.hand.point.up.left.fill", accessibilityDescription: "PanelFn")
        let m = NSMenu(); m.delegate = self
        barra.menu = m
        modelo.abrirAjustes = { [weak self] in self?.abrirAjustes() }
        modelo.revisarPermisos()
        if !modelo.listo { abrirAjustes() }
    }

    func applicationWillTerminate(_ n: Notification) { modelo.guardian.liberar(); modelo.guardarYa() }

    /// Volver a abrir la app desde Aplicaciones muestra los ajustes.
    func applicationShouldHandleReopen(_ s: NSApplication, hasVisibleWindows: Bool) -> Bool { abrirAjustes(); return false }

    func menuNeedsUpdate(_ m: NSMenu) {
        m.removeAllItems()
        let texto = !modelo.listo ? "Faltan permisos" : modelo.guardian.pausado ? "En pausa" : "Mantén \(modelo.config.tecla.nombre) para abrir el panel"
        m.addItem(NSMenuItem(title: texto, action: nil, keyEquivalent: ""))
        m.addItem(.separator())
        func item(_ t: String, _ s: Selector, _ k: String = "") -> NSMenuItem {
            let i = NSMenuItem(title: t, action: s, keyEquivalent: k); i.target = self; m.addItem(i); return i
        }
        _ = item(modelo.guardian.pausado ? "Reanudar" : "Pausar", #selector(pausar))
        _ = item("Ver el panel", #selector(demo))
        _ = item("Ajustes…", #selector(abrirAjustes), ",")
        m.addItem(.separator())
        _ = item("Salir de PanelFn", #selector(salir), "q")
    }

    @objc private func pausar() { modelo.guardian.pausado.toggle(); barra.button?.appearsDisabled = modelo.guardian.pausado }
    @objc private func demo() { modelo.demo() }
    @objc private func salir() { NSApp.terminate(nil) }

    @objc private func abrirAjustes() {
        modelo.revisarPermisos()
        if ajustes == nil {
            let w = NSWindow(contentViewController: NSHostingController(rootView: AjustesVista(m: modelo)))
            w.title = "PanelFn"; w.styleMask = [.titled, .closable, .miniaturizable]
            w.isReleasedWhenClosed = false; w.delegate = self
            w.center()
            ajustes = w
        }
        NSApp.activate(ignoringOtherApps: true)
        ajustes?.makeKeyAndOrderFront(nil)
        ajustes?.orderFrontRegardless()
    }

    func windowWillClose(_ n: Notification) { modelo.grabando = nil }
}

if CommandLine.arguments.contains("--diagnostico") {
    Diagnostico.correr(CommandLine.arguments)
} else {
    let app = NSApplication.shared
    let delegado = Delegado()
    app.delegate = delegado
    app.setActivationPolicy(.accessory)
    app.run()
}
