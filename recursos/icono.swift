// Dibuja el ícono propio de PanelFn. Uso: icono <carpeta.iconset>
import AppKit

let carpeta = URL(fileURLWithPath: CommandLine.arguments[1])
let acento = NSColor(srgbRed: 0, green: 0.42, blue: 0.878, alpha: 1)
let fondo = NSColor(srgbRed: 0.04, green: 0.07, blue: 0.13, alpha: 1)

func dibujar(_ px: Int) -> Data? {
    guard let r = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4,
                                   hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
          let c = NSGraphicsContext(bitmapImageRep: r) else { return nil }
    NSGraphicsContext.current = c
    c.cgContext.scaleBy(x: Double(px) / 1024, y: Double(px) / 1024)
    func caja(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ radio: Double, _ color: NSColor) {
        color.setFill()
        NSBezierPath(roundedRect: NSRect(x: x, y: y, width: w, height: h), xRadius: radio, yRadius: radio).fill()
    }
    caja(100, 100, 824, 824, 185, fondo)
    let tenue = NSColor.white.withAlphaComponent(0.16)
    for i in 0..<4 { caja(200 + Double(i) * 160, 690, 144, 124, 30, i == 0 ? acento : tenue) }
    caja(200, 210, 84, 450, 30, tenue); caja(200, 210, 84, 290, 30, acento)
    caja(740, 210, 84, 450, 30, tenue); caja(740, 210, 84, 180, 30, acento)
    let z = NSBezierPath()
    z.move(to: NSPoint(x: 385, y: 580)); z.line(to: NSPoint(x: 640, y: 580))
    z.line(to: NSPoint(x: 385, y: 290)); z.line(to: NSPoint(x: 640, y: 290))
    z.lineWidth = 62; z.lineCapStyle = .round; z.lineJoinStyle = .round
    NSColor.white.setStroke(); z.stroke()
    return r.representation(using: .png, properties: [:])
}

for t in [16, 32, 128, 256, 512] {
    try dibujar(t)?.write(to: carpeta.appendingPathComponent("icon_\(t)x\(t).png"))
    try dibujar(t * 2)?.write(to: carpeta.appendingPathComponent("icon_\(t)x\(t)@2x.png"))
}
