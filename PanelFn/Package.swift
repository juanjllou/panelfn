// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "PanelFn",
    platforms: [.macOS(.v13)],
    targets: [
        // Lógica pura (sin pantalla ni permisos): se puede probar sola.
        .target(name: "PanelFnCore"),
        // La app de barra de menú.
        .executableTarget(name: "PanelFn", dependencies: ["PanelFnCore"]),
        // Pruebas de la lógica. Se corren con: swift run pruebas
        .executableTarget(name: "pruebas", dependencies: ["PanelFnCore"]),
    ]
)
