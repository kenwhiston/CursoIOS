//
//  DeviceSensorsViewModel.swift
//  CursoIOS
//
//  ViewModel encargado de leer los sensores y señales del dispositivo en tiempo real:
//  - Probables directamente en el Simulador de Xcode:
//    1. Orientación física del dispositivo (`Cmd + ← / →`)
//    2. Gesto de agitar / Shake (`Ctrl + Cmd + Z`)
//    3. Batería, Modo de Bajo Consumo y Estado Térmico (`UIDevice` / `ProcessInfo`)
//    4. Brillo de pantalla (`UIWindowScene.screen.brightness`)
//    5. Conectividad de red (`Network.NWPathMonitor`)
//  - Sensores de movimiento `CoreMotion` (`CMMotionManager`):
//    Lectura real en iPhone físico + modo de simulación interactivo en el Simulador.
//

import Combine
import CoreMotion
import Foundation
import Network
import SwiftUI
import UIKit

// MARK: - Notificación Personalizada para el Gesto de Agitar (Shake)

extension Notification.Name {
    /// Notificación emitida cuando el usuario agita el iPhone (o presiona `Ctrl + Cmd + Z` en el Simulador).
    static let deviceDidShake = Notification.Name("CursoIOS.deviceDidShake")
}

extension UIWindow {
    /// Sobrescribe `motionEnded` en `UIWindow` para capturar el evento nativo `.motionShake`
    /// y reenviarlo al resto de la aplicación mediante `NotificationCenter`.
    open override func motionEnded(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
        super.motionEnded(motion, with: event)
        if motion == .motionShake {
            NotificationCenter.default.post(name: .deviceDidShake, object: nil)
        }
    }
}

// MARK: - ViewModel de Sensores

/// ViewModel observable (`ObservableObject`) que centraliza todos los sensores del dispositivo.
@MainActor
final class DeviceSensorsViewModel: ObservableObject {

    // MARK: - 1. Orientación del Dispositivo (Testable en Simulador con Cmd + ← / →)

    @Published var orientationName: String = "Vertical"
    @Published var orientationIcon: String = "iphone"
    @Published var orientationAngle: Double = 0
    @Published var orientationChangeCount: Int = 0

    // MARK: - 2. Detector de Agitado / Shake (Testable en Simulador con Ctrl + Cmd + Z)

    @Published var shakeCount: Int = 0
    @Published var lastShakeTimeText: String = "Aún sin detectar"
    @Published var isShakeHighlighted: Bool = false

    // MARK: - 3. Batería, Modo de Bajo Consumo y Estado Térmico

    @Published var batteryLevelPercent: Int? = nil
    @Published var batteryStateText: String = "Desconocido"
    @Published var isLowPowerMode: Bool = ProcessInfo.processInfo.isLowPowerModeEnabled
    @Published var thermalStateText: String = "Nominal"
    @Published var thermalStateColor: Color = .green

    // MARK: - 4. Brillo de Pantalla

    @Published var screenBrightness: Double = 0.5

    // MARK: - 5. Conectividad de Red (NWPathMonitor)

    @Published var isNetworkConnected: Bool = true
    @Published var networkInterfaceName: String = "Verificando..."
    @Published var isExpensiveConnection: Bool = false

    // MARK: - 6. CoreMotion (Acelerómetro, Giroscopio y Nivel de Burbuja)

    /// Indica si el dispositivo tiene sensores físicos `CoreMotion` (falso en el Simulador).
    @Published var isHardwareMotionAvailable: Bool = false

    /// Activa los deslizadores interactivos para simular inclinación cuando se usa el Simulador.
    @Published var isSimulatingMotion: Bool = false

    /// Inclinación adelante/atrás en grados (`-45°` a `+45°`).
    @Published var pitchDegrees: Double = 0

    /// Inclinación izquierda/derecha en grados (`-45°` a `+45°`).
    @Published var rollDegrees: Double = 0

    /// Rotación horizontal en grados (`-180°` a `+180°`).
    @Published var yawDegrees: Double = 0

    /// Vector de aceleración aproximado en unidades `G` (ejes X, Y, Z).
    @Published var accelX: Double = 0
    @Published var accelY: Double = 0
    @Published var accelZ: Double = -1.0

    // MARK: - Dependencias Internas

    private let motionManager = CMMotionManager()
    private var pathMonitor: NWPathMonitor?
    private let networkQueue = DispatchQueue(label: "CursoIOS.Sensors.NetworkMonitor")
    private var cancellables: Set<AnyCancellable> = []

    /// Indica si el nivel de burbuja se encuentra prácticamente centrado (tolerancia de ±2°).
    var isLevelCentered: Bool {
        abs(pitchDegrees) <= 2.0 && abs(rollDegrees) <= 2.0
    }

    // MARK: - Ciclo de Vida de Monitoreo

    /// Inicia la suscripción a todos los sensores y notificaciones del sistema.
    func startMonitoring() {
        stopMonitoring()

        // 1. Habilitamos notificaciones de orientación y monitoreo de batería en UIKit.
        UIDevice.current.beginGeneratingDeviceOrientationNotifications()
        UIDevice.current.isBatteryMonitoringEnabled = true

        // Leemos estados iniciales inmediatos.
        refreshOrientation(incrementCounter: false)
        refreshBatteryAndPowerState()
        refreshScreenBrightness()

        // 2. Suscripciones reactivas con Combine a eventos de NotificationCenter.
        NotificationCenter.default.publisher(for: UIDevice.orientationDidChangeNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.refreshOrientation(incrementCounter: true)
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: .deviceDidShake)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.registerShakeEvent()
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: UIDevice.batteryLevelDidChangeNotification)
            .merge(with: NotificationCenter.default.publisher(for: UIDevice.batteryStateDidChangeNotification))
            .merge(with: NotificationCenter.default.publisher(for: Notification.Name.NSProcessInfoPowerStateDidChange))
            .merge(with: NotificationCenter.default.publisher(for: ProcessInfo.thermalStateDidChangeNotification))
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.refreshBatteryAndPowerState()
            }
            .store(in: &cancellables)

        // 3. Iniciamos el monitor de red nativo (`NWPathMonitor`).
        startNetworkMonitoring()

        // 4. Iniciamos CoreMotion si hay hardware físico; de lo contrario activamos modo simulación.
        isHardwareMotionAvailable = motionManager.isDeviceMotionAvailable
        if isHardwareMotionAvailable {
            isSimulatingMotion = false
            startHardwareMotionUpdates()
        } else {
            isSimulatingMotion = true
            updateSimulatedAcceleration()
        }
    }

    /// Detiene todos los sensores activos al salir de la pantalla para ahorrar batería y memoria.
    func stopMonitoring() {
        cancellables.removeAll()
        motionManager.stopDeviceMotionUpdates()
        pathMonitor?.cancel()
        pathMonitor = nil
        UIDevice.current.endGeneratingDeviceOrientationNotifications()
    }

    // MARK: - Acciones Interactivas (Pruebas en Simulador y Dispositivo)

    /// Ajusta el brillo de la pantalla activa desde el control deslizante.
    func setScreenBrightness(_ value: Double) {
        let clamped = min(max(value, 0.05), 1.0)
        screenBrightness = clamped
        activeWindowScreen()?.brightness = CGFloat(clamped)
    }

    /// Actualiza los valores simulados de aceleración cuando el usuario mueve los sliders en el Simulador.
    func updateSimulatedAcceleration() {
        let pitchRad = pitchDegrees * .pi / 180.0
        let rollRad = rollDegrees * .pi / 180.0

        // Proyección trigonométrica del vector de gravedad (1 G) según pitch y roll.
        accelX = sin(rollRad)
        accelY = -sin(pitchRad)
        accelZ = -cos(pitchRad) * cos(rollRad)
    }

    /// Restablece el nivel de burbuja simulado al centro (0°, 0°, 0°).
    func resetSimulatedMotion() {
        pitchDegrees = 0
        rollDegrees = 0
        yawDegrees = 0
        updateSimulatedAcceleration()
    }

    /// Permite simular un evento de agitado manualmente o comprobar el contador.
    func triggerManualShakeTest() {
        registerShakeEvent()
    }

    // MARK: - Lectura Privada de Sensores

    /// Interpreta la orientación actual reportada por `UIDevice.current.orientation`.
    private func refreshOrientation(incrementCounter: Bool) {
        let deviceOrientation = UIDevice.current.orientation
        let newName: String
        let newIcon: String
        let newAngle: Double

        switch deviceOrientation {
        case .portrait:
            newName = "Vertical (Portrait)"
            newIcon = "iphone"
            newAngle = 0
        case .portraitUpsideDown:
            newName = "Vertical invertida"
            newIcon = "iphone"
            newAngle = 180
        case .landscapeLeft:
            newName = "Horizontal izquierda"
            newIcon = "iphone.landscape"
            newAngle = -90
        case .landscapeRight:
            newName = "Horizontal derecha"
            newIcon = "iphone.landscape"
            newAngle = 90
        case .faceUp:
            newName = "Pantalla hacia arriba"
            newIcon = "iphone.gen3"
            newAngle = 0
        case .faceDown:
            newName = "Pantalla hacia abajo"
            newIcon = "iphone.gen3"
            newAngle = 180
        default:
            // Si `UIDevice` aún reporta `.unknown` al arrancar, consultamos la orientación de la interfaz.
            if let interfaceOrientation = activeWindowScene()?.interfaceOrientation {
                switch interfaceOrientation {
                case .landscapeLeft:
                    newName = "Horizontal izquierda"
                    newIcon = "iphone.landscape"
                    newAngle = -90
                case .landscapeRight:
                    newName = "Horizontal derecha"
                    newIcon = "iphone.landscape"
                    newAngle = 90
                case .portraitUpsideDown:
                    newName = "Vertical invertida"
                    newIcon = "iphone"
                    newAngle = 180
                default:
                    newName = "Vertical (Portrait)"
                    newIcon = "iphone"
                    newAngle = 0
                }
            } else {
                newName = "Vertical (Portrait)"
                newIcon = "iphone"
                newAngle = 0
            }
        }

        if incrementCounter && newName != orientationName {
            orientationChangeCount += 1
        }
        orientationName = newName
        orientationIcon = newIcon
        orientationAngle = newAngle
    }

    /// Registra un evento de agitado (`Shake`), actualiza la hora y genera respuesta háptica.
    private func registerShakeEvent() {
        shakeCount += 1
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        lastShakeTimeText = "Último: \(formatter.string(from: Date()))"

        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)

        isShakeHighlighted = true
        Task {
            try? await Task.sleep(nanoseconds: 700_000_000)
            isShakeHighlighted = false
        }
    }

    /// Lee batería, modo de bajo consumo y estado térmico del sistema operativo.
    private func refreshBatteryAndPowerState() {
        let rawLevel = UIDevice.current.batteryLevel
        // En el Simulador, `batteryLevel` devuelve `-1.0` porque no existe batería física.
        batteryLevelPercent = rawLevel >= 0 ? Int((rawLevel * 100).rounded()) : nil

        switch UIDevice.current.batteryState {
        case .unplugged:
            batteryStateText = "Con batería (desconectado)"
        case .charging:
            batteryStateText = "Cargando"
        case .full:
            batteryStateText = "Carga completa (100%)"
        case .unknown:
            batteryStateText = "No disponible (Simulador)"
        @unknown default:
            batteryStateText = "Desconocido"
        }

        isLowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled

        switch ProcessInfo.processInfo.thermalState {
        case .nominal:
            thermalStateText = "Nominal"
            thermalStateColor = .green
        case .fair:
            thermalStateText = "Moderado"
            thermalStateColor = .yellow
        case .serious:
            thermalStateText = "Alto"
            thermalStateColor = .orange
        case .critical:
            thermalStateText = "Crítico"
            thermalStateColor = .red
        @unknown default:
            thermalStateText = "Desconocido"
            thermalStateColor = .gray
        }
    }

    /// Lee el brillo actual de la pantalla usando la escena activa (evita `UIScreen.main` obsoleto).
    private func refreshScreenBrightness() {
        if let brightness = activeWindowScreen()?.brightness {
            screenBrightness = Double(brightness)
        }
    }

    /// Inicia la escucha de cambios de red en segundo plano con `NWPathMonitor`.
    private func startNetworkMonitoring() {
        let monitor = NWPathMonitor()
        monitor.pathUpdateHandler = { [weak self] path in
            let connected = path.status == .satisfied
            let expensive = path.isExpensive
            let interface: String

            if path.usesInterfaceType(.wifi) {
                interface = "Wi-Fi"
            } else if path.usesInterfaceType(.cellular) {
                interface = "Datos celulares"
            } else if path.usesInterfaceType(.wiredEthernet) {
                interface = "Ethernet / Mac Bridge"
            } else if connected {
                interface = "Red local / Loopback"
            } else {
                interface = "Sin conexión"
            }

            Task { @MainActor [weak self] in
                self?.isNetworkConnected = connected
                self?.networkInterfaceName = interface
                self?.isExpensiveConnection = expensive
            }
        }
        monitor.start(queue: networkQueue)
        pathMonitor = monitor
    }

    /// Inicia la lectura real de `CMDeviceMotion` a 20 Hz en dispositivos físicos.
    private func startHardwareMotionUpdates() {
        motionManager.deviceMotionUpdateInterval = 1.0 / 20.0
        motionManager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let motion, let self else { return }
            self.pitchDegrees = motion.attitude.pitch * 180.0 / .pi
            self.rollDegrees = motion.attitude.roll * 180.0 / .pi
            self.yawDegrees = motion.attitude.yaw * 180.0 / .pi
            self.accelX = motion.gravity.x + motion.userAcceleration.x
            self.accelY = motion.gravity.y + motion.userAcceleration.y
            self.accelZ = motion.gravity.z + motion.userAcceleration.z
        }
    }

    /// Obtiene la escena `UIWindowScene` activa actual.
    private func activeWindowScene() -> UIWindowScene? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first
    }

    /// Obtiene el objeto `UIScreen` asociado a la escena activa.
    private func activeWindowScreen() -> UIScreen? {
        activeWindowScene()?.screen
    }
}
