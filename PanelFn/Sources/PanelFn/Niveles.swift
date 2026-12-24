// Volumen (CoreAudio) y brillo (DisplayServices, framework privado cargado en tiempo de ejecución).
import AppKit
import AudioToolbox
import CoreAudio

enum Volumen {
    private static func direccion(_ s: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: s, mScope: kAudioDevicePropertyScopeOutput, mElement: kAudioObjectPropertyElementMain)
    }

    private static func salida() -> AudioDeviceID? {
        var a = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice,
                                           mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        var id = AudioDeviceID(0), n = UInt32(MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &a, 0, nil, &n, &id) == noErr, id != 0 else { return nil }
        return id
    }

    /// nil = la salida actual no deja cambiar el volumen (pasa con algunos monitores HDMI).
    static func leer() -> Double? {
        guard let d = salida() else { return nil }
        var a = direccion(kAudioHardwareServiceDeviceProperty_VirtualMainVolume)
        var sePuede = DarwinBoolean(false)
        guard AudioObjectHasProperty(d, &a), AudioObjectIsPropertySettable(d, &a, &sePuede) == noErr, sePuede.boolValue else { return nil }
        var v = Float32(0), n = UInt32(MemoryLayout<Float32>.size)
        return AudioObjectGetPropertyData(d, &a, 0, nil, &n, &v) == noErr ? Double(v) : nil
    }

    static func poner(_ v: Double) {
        guard let d = salida() else { return }
        var a = direccion(kAudioHardwareServiceDeviceProperty_VirtualMainVolume)
        var x = Float32(min(1, max(0, v)))
        AudioObjectSetPropertyData(d, &a, 0, nil, UInt32(MemoryLayout<Float32>.size), &x)
        var m = direccion(kAudioDevicePropertyMute)
        var mudo: UInt32 = x < 0.005 ? 1 : 0
        if AudioObjectHasProperty(d, &m) { AudioObjectSetPropertyData(d, &m, 0, nil, UInt32(MemoryLayout<UInt32>.size), &mudo) }
    }
}

enum Brillo {
    private typealias FnLeer = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    private typealias FnPoner = @convention(c) (CGDirectDisplayID, Float) -> Int32
    private static let marco = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_NOW)
    private static let fLeer = marco.flatMap { dlsym($0, "DisplayServicesGetBrightness") }.map { unsafeBitCast($0, to: FnLeer.self) }
    private static let fPoner = marco.flatMap { dlsym($0, "DisplayServicesSetBrightness") }.map { unsafeBitCast($0, to: FnPoner.self) }

    private static func pantalla() -> CGDirectDisplayID {
        var ids = [CGDirectDisplayID](repeating: 0, count: 8), n: UInt32 = 0
        CGGetActiveDisplayList(8, &ids, &n)
        return ids.prefix(Int(n)).first { CGDisplayIsBuiltin($0) != 0 } ?? CGMainDisplayID()
    }

    static func leer() -> Double? {
        var v: Float = 0
        guard let fLeer, fLeer(pantalla(), &v) == 0, v.isFinite else { return nil }
        return Double(min(1, max(0, v)))
    }

    /// Mínimo 2 %: la pantalla nunca queda negra.
    static func poner(_ v: Double) { _ = fPoner?(pantalla(), Float(min(1, max(0.02, v)))) }
}
