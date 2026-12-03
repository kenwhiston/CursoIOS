//
//  NetworkMonitor.swift
//  CursoIOS
//
//  Observador reactivo de conectividad de red basado en el framework nativo `Network` (`NWPathMonitor`).
//  Permite que las pantallas detecten cambios entre modo en línea y sin conexión en tiempo real.
//

import Combine
import Foundation
import Network

/// Monitor compartido del estado de conexión a internet del dispositivo.
@MainActor
final class NetworkMonitor: ObservableObject {

    /// Instancia compartida para evitar abrir múltiples monitores de red simultáneamente.
    static let shared = NetworkMonitor()

    /// Indica si el sistema reporta una ruta de red disponible (Wi-Fi, datos móviles o Ethernet).
    @Published private(set) var isConnected: Bool = true

    private let monitor: NWPathMonitor
    private let queue = DispatchQueue(label: "com.jassgroup.CursoIOS.NetworkMonitor", qos: .utility)

    init(startMonitoring: Bool = true) {
        self.monitor = NWPathMonitor()
        guard startMonitoring else { return }

        monitor.pathUpdateHandler = { [weak self] path in
            let connected = (path.status == .satisfied)
            Task { @MainActor [weak self] in
                guard let self, self.isConnected != connected else { return }
                self.isConnected = connected
            }
        }
        monitor.start(queue: queue)
    }

    deinit {
        monitor.cancel()
    }
}
