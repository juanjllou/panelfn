// Pausa y reanuda los Sonos de la casa por la red local (UPnP, puerto 1400). No usa claves.
// Al reanudar, solo vuelve a sonar lo que esta app pausó: nunca prende parlantes que estaban callados.
import Foundation
import Network

final class Sonos: NSObject, NetServiceBrowserDelegate, NetServiceDelegate {
    private let buscador = NetServiceBrowser()
    private var servicios: [NetService] = []
    private var ips: [String: String] = [:]       // identificador del parlante → IP
    private var ocupado = false
    private var avisar: (String) -> Void = { _ in }
    private static let clave = "sonosPausados"

    /// Se llama desde el hilo principal; `aviso` llega en el hilo principal.
    func alternar(_ aviso: @escaping (String) -> Void) {
        guard !ocupado else { return }
        ocupado = true; avisar = aviso
        servicios = []; ips = [:]
        buscador.delegate = self
        buscador.schedule(in: .main, forMode: .common)
        buscador.searchForServices(ofType: "_sonos._tcp.", inDomain: "local.")
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { self.decidir() }
    }

    func netServiceBrowser(_ b: NetServiceBrowser, didFind s: NetService, moreComing: Bool) {
        servicios.append(s)
        s.delegate = self
        s.schedule(in: .main, forMode: .common)
        s.resolve(withTimeout: 1.5)
    }

    func netServiceDidResolveAddress(_ s: NetService) {
        for dato in s.addresses ?? [] {
            let ip: String? = dato.withUnsafeBytes { b in
                guard b.count >= MemoryLayout<sockaddr_in>.size else { return nil }
                var a = b.loadUnaligned(as: sockaddr_in.self)
                guard a.sin_family == UInt8(AF_INET) else { return nil }
                var t = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
                return inet_ntop(AF_INET, &a.sin_addr, &t, socklen_t(t.count)) == nil ? nil : String(cString: t)
            }
            if let ip { ips[s.name] = ip }
        }
    }

    private func decidir() {
        buscador.stop()
        servicios.forEach { $0.stop() }
        let ips = self.ips
        guard !ips.isEmpty else { return fin("No encontré Sonos en esta red") }
        Task {
            // 1. ¿Quién está sonando?
            var sonando: [String] = []
            await withTaskGroup(of: String?.self) { g in
                for (id, ip) in ips {
                    g.addTask { (await Self.orden(ip, "GetTransportInfo") ?? "").contains(">PLAYING<") ? id : nil }
                }
                for await id in g { if let id { sonando.append(id) } }
            }
            // 2. Si alguien suena, pausa. Los miembros de un grupo rechazan la orden; responde el que manda.
            if !sonando.isEmpty {
                let pausados = await Self.mandar("Pause", sonando.compactMap { id in ips[id].map { (id, $0) } })
                if !pausados.isEmpty { UserDefaults.standard.set(pausados, forKey: Self.clave) }
                return self.fin(pausados.isEmpty ? "Los Sonos no respondieron" : "Sonos en pausa")
            }
            // 3. Si nadie suena, sigue lo que se había pausado desde aquí.
            let antes = UserDefaults.standard.stringArray(forKey: Self.clave) ?? []
            guard !antes.isEmpty else { return self.fin("No hay nada sonando en los Sonos") }
            let vuelven = await Self.mandar("Play", antes.compactMap { id in ips[id].map { (id, $0) } }, "<Speed>1</Speed>")
            self.fin(vuelven.isEmpty ? "No pude reanudar los Sonos" : "Sonos sonando")
        }
    }

    private func fin(_ t: String) {
        DispatchQueue.main.async { self.ocupado = false; self.avisar(t) }
    }

    private static func mandar(_ accion: String, _ a: [(String, String)], _ extra: String = "") async -> [String] {
        await withTaskGroup(of: String?.self) { g in
            for (id, ip) in a { g.addTask { await orden(ip, accion, extra) != nil ? id : nil } }
            var ok: [String] = []
            for await id in g { if let id { ok.append(id) } }
            return ok
        }
    }

    /// Una orden al parlante. nil si no contesta en 3 s o la rechaza.
    private static func orden(_ ip: String, _ accion: String, _ extra: String = "") async -> String? {
        let servicio = "urn:schemas-upnp-org:service:AVTransport:1"
        let cuerpo = "<?xml version=\"1.0\"?><s:Envelope xmlns:s=\"http://schemas.xmlsoap.org/soap/envelope/\" "
            + "s:encodingStyle=\"http://schemas.xmlsoap.org/soap/encoding/\"><s:Body><u:\(accion) xmlns:u=\"\(servicio)\">"
            + "<InstanceID>0</InstanceID>\(extra)</u:\(accion)></s:Body></s:Envelope>"
        let pedido = "POST /MediaRenderer/AVTransport/Control HTTP/1.1\r\nHost: \(ip):1400\r\nConnection: close\r\n"
            + "Content-Type: text/xml; charset=\"utf-8\"\r\nSOAPACTION: \"\(servicio)#\(accion)\"\r\n"
            + "Content-Length: \(cuerpo.utf8.count)\r\n\r\n\(cuerpo)"
        return await withCheckedContinuation { cont in
            let cola = DispatchQueue(label: "co.myzima.panelfn.sonos")
            let c = NWConnection(host: NWEndpoint.Host(ip), port: 1400, using: .tcp)
            var datos = Data(), listo = false
            func cerrar() {
                guard !listo else { return }
                listo = true; c.cancel()
                let t = String(decoding: datos, as: UTF8.self)
                cont.resume(returning: t.prefix(16).contains(" 200") ? t : nil)
            }
            func leer() {
                c.receive(minimumIncompleteLength: 1, maximumLength: 65536) { d, _, final, error in
                    if let d { datos.append(d) }
                    if final || error != nil || datos.count > 1_000_000 { cerrar() } else { leer() }
                }
            }
            c.stateUpdateHandler = { e in
                switch e {
                case .ready: c.send(content: Data(pedido.utf8), completion: .contentProcessed { _ in }); leer()
                case .failed: cerrar()
                default: break
                }
            }
            c.start(queue: cola)
            cola.asyncAfter(deadline: .now() + 3) { cerrar() }
        }
    }
}
