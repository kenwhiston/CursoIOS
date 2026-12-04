//
//  DeviceSensorsView.swift
//  CursoIOS
//
//  Pantalla interactiva del módulo "Uso de Sensores del Dispositivo".
//  Incluye sensores probables directamente desde el Simulador de Xcode
//  (Orientación, Shake, Energía/Térmico, Brillo, Red) y un Nivel de Burbuja
//  conectado a `CoreMotion` con simulación táctil para el emulador.
//

import SwiftUI

/// Vista principal del módulo de Sensores del Dispositivo.
struct DeviceSensorsView: View {

    // MARK: - Estado

    @StateObject private var viewModel = DeviceSensorsViewModel()

    /// Detecta en vivo el esquema de color (en el Simulador se puede alternar con `Cmd + Shift + A`).
    @Environment(\.colorScheme) private var colorScheme

    // MARK: - Cuerpo Principal

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                // 1. Guía rápida con los atajos del Simulador de Xcode.
                simulatorTipsCard

                // 2. Orientación física del dispositivo (Cmd + ← / → en Simulador).
                orientationCard

                // 3. Gesto de Agitar / Shake (Ctrl + Cmd + Z en Simulador).
                shakeCard

                // 4. Nivel de burbuja + CoreMotion (real en iPhone / interactivo en Simulador).
                motionAndBubbleLevelCard

                // 5. Batería, Modo de Bajo Consumo, Estado Térmico y Brillo de pantalla.
                powerAndDisplayCard

                // 6. Sensor de red (`NWPathMonitor`) y esquema de luz ambiental/interfaz.
                networkAndAppearanceCard
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .navigationTitle("Sensores del Dispositivo")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            viewModel.startMonitoring()
        }
        .onDisappear {
            viewModel.stopMonitoring()
        }
    }

    // MARK: - Tarjetas de Sensores

    /// Tarjeta didáctica con los atajos exactos para probar sensores en el Simulador de Xcode.
    private var simulatorTipsCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Atajos para probar en el Simulador", systemImage: "keyboard.fill")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.purple)

            VStack(alignment: .leading, spacing: 4) {
                shortcutRow(keys: "⌘ + ← / →", description: "Rotar el dispositivo (Orientación)")
                shortcutRow(keys: "⌃ + ⌘ + Z", description: "Agitar el dispositivo (Shake)")
                shortcutRow(keys: "⇧ + ⌘ + A", description: "Alternar Modo Claro / Oscuro")
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.purple.opacity(0.10))
        )
    }

    /// Fila compacta que muestra una combinación de teclas y su efecto.
    private func shortcutRow(keys: String, description: String) -> some View {
        HStack(spacing: 8) {
            Text(keys)
                .font(.caption.weight(.bold).monospaced())
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 6))

            Text(description)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    /// Tarjeta de orientación del dispositivo con animación en vivo al girar el simulador.
    private var orientationCard: some View {
        sensorCardContainer(
            title: "Orientación del Dispositivo",
            subtitle: "UIDevice.orientationDidChangeNotification",
            icon: "rotate.right.fill",
            accentColor: .indigo
        ) {
            HStack(spacing: 16) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.indigo.opacity(0.14))
                        .frame(width: 64, height: 64)

                    Image(systemName: "iphone")
                        .font(.system(size: 30, weight: .medium))
                        .foregroundStyle(.indigo)
                        .rotationEffect(.degrees(viewModel.orientationAngle))
                        .animation(.spring(response: 0.4, dampingFraction: 0.72), value: viewModel.orientationAngle)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(viewModel.orientationName)
                        .font(.headline)

                    Text("Cambios detectados: \(viewModel.orientationChangeCount)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()

                    Text("Prueba rotar con ⌘ + ← o ⌘ + →")
                        .font(.caption2)
                        .foregroundStyle(.indigo)
                }

                Spacer()
            }
        }
    }

    /// Tarjeta del detector de agitado (`motionShake`).
    private var shakeCard: some View {
        sensorCardContainer(
            title: "Detector de Agitado (Shake)",
            subtitle: "UIWindow.motionEnded(.motionShake)",
            icon: "waveform.path.ecg",
            accentColor: .pink
        ) {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(Color.pink.opacity(viewModel.isShakeHighlighted ? 0.28 : 0.14))
                        .frame(width: 60, height: 60)

                    Image(systemName: "iphone.radiowaves.left.and.right")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(.pink)
                        .scaleEffect(viewModel.isShakeHighlighted ? 1.2 : 1.0)
                        .animation(.spring(response: 0.28, dampingFraction: 0.5), value: viewModel.isShakeHighlighted)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("Agitaciones: \(viewModel.shakeCount)")
                        .font(.headline)
                        .monospacedDigit()

                    Text(viewModel.lastShakeTimeText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button("Probar") {
                    viewModel.triggerManualShakeTest()
                }
                .font(.caption.weight(.semibold))
                .buttonStyle(.bordered)
                .tint(.pink)
            }
        }
    }

    /// Tarjeta de `CoreMotion` con un Nivel de Burbuja interactivo en 2D.
    private var motionAndBubbleLevelCard: some View {
        sensorCardContainer(
            title: "Acelerómetro y Giroscopio",
            subtitle: viewModel.isHardwareMotionAvailable
                ? "CoreMotion activo en hardware real"
                : "Modo simulación interactivo (Simulador)",
            icon: "gyroscope",
            accentColor: .purple
        ) {
            VStack(spacing: 16) {
                // Nivel de burbuja circular 2D.
                ZStack {
                    Circle()
                        .stroke(
                            viewModel.isLevelCentered ? Color.green.opacity(0.6) : Color.purple.opacity(0.28),
                            lineWidth: 3
                        )
                        .frame(width: 150, height: 150)

                    // Cruz central de referencia.
                    Rectangle()
                        .fill(Color.secondary.opacity(0.25))
                        .frame(width: 150, height: 1)
                    Rectangle()
                        .fill(Color.secondary.opacity(0.25))
                        .frame(width: 1, height: 150)

                    Circle()
                        .stroke(Color.secondary.opacity(0.35), style: StrokeStyle(lineWidth: 1.5, dash: [4]))
                        .frame(width: 38, height: 38)

                    // Burbuja móvil controlada por Roll (eje X) y Pitch (eje Y).
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [
                                    (viewModel.isLevelCentered ? Color.green : Color.purple).opacity(0.95),
                                    (viewModel.isLevelCentered ? Color.mint : Color.indigo)
                                ],
                                center: .topLeading,
                                startRadius: 2,
                                endRadius: 24
                            )
                        )
                        .frame(width: 28, height: 28)
                        .shadow(color: (viewModel.isLevelCentered ? Color.green : Color.purple).opacity(0.45), radius: 6)
                        .offset(
                            x: CGFloat(max(-55, min(55, viewModel.rollDegrees * 1.2))),
                            y: CGFloat(max(-55, min(55, viewModel.pitchDegrees * 1.2)))
                        )
                        .animation(.interactiveSpring(response: 0.25, dampingFraction: 0.78), value: viewModel.rollDegrees)
                        .animation(.interactiveSpring(response: 0.25, dampingFraction: 0.78), value: viewModel.pitchDegrees)
                }
                .padding(.vertical, 4)

                // Lecturas numéricas de actitud (Pitch, Roll, Yaw) y aceleración (X, Y, Z).
                HStack(spacing: 10) {
                    metricPill(label: "Pitch", value: String(format: "%.1f°", viewModel.pitchDegrees))
                    metricPill(label: "Roll", value: String(format: "%.1f°", viewModel.rollDegrees))
                    metricPill(label: "Yaw", value: String(format: "%.0f°", viewModel.yawDegrees))
                }

                HStack(spacing: 10) {
                    metricPill(label: "Accel X", value: String(format: "%.2f G", viewModel.accelX))
                    metricPill(label: "Accel Y", value: String(format: "%.2f G", viewModel.accelY))
                    metricPill(label: "Accel Z", value: String(format: "%.2f G", viewModel.accelZ))
                }

                // Deslizadores visibles en el Simulador para probar la inclinación sin hardware físico.
                if viewModel.isSimulatingMotion {
                    VStack(spacing: 10) {
                        Divider()

                        HStack {
                            Text("Simular inclinación (CoreMotion)")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Button("Centrar") {
                                withAnimation(.spring()) {
                                    viewModel.resetSimulatedMotion()
                                }
                            }
                            .font(.caption.weight(.semibold))
                        }

                        VStack(spacing: 6) {
                            HStack {
                                Text("Pitch (Arriba / Abajo)")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text(String(format: "%.0f°", viewModel.pitchDegrees))
                                    .font(.caption2.monospacedDigit())
                            }
                            Slider(
                                value: Binding(
                                    get: { viewModel.pitchDegrees },
                                    set: {
                                        viewModel.pitchDegrees = $0
                                        viewModel.updateSimulatedAcceleration()
                                    }
                                ),
                                in: -45...45
                            )
                            .tint(.purple)

                            HStack {
                                Text("Roll (Izquierda / Derecha)")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text(String(format: "%.0f°", viewModel.rollDegrees))
                                    .font(.caption2.monospacedDigit())
                            }
                            Slider(
                                value: Binding(
                                    get: { viewModel.rollDegrees },
                                    set: {
                                        viewModel.rollDegrees = $0
                                        viewModel.updateSimulatedAcceleration()
                                    }
                                ),
                                in: -45...45
                            )
                            .tint(.purple)
                        }
                    }
                }
            }
        }
    }

    /// Tarjeta de energía, temperatura y brillo de pantalla.
    private var powerAndDisplayCard: some View {
        sensorCardContainer(
            title: "Energía, Térmico y Pantalla",
            subtitle: "UIDevice • ProcessInfo • UIScreen",
            icon: "battery.75percent",
            accentColor: .orange
        ) {
            VStack(spacing: 12) {
                HStack {
                    Label("Batería", systemImage: "bolt.batteryblock.fill")
                        .font(.subheadline)
                    Spacer()
                    Text(
                        viewModel.batteryLevelPercent.map { "\($0)% • \(viewModel.batteryStateText)" }
                            ?? viewModel.batteryStateText
                    )
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                }

                Divider()

                HStack {
                    Label("Estado térmico", systemImage: "thermometer.medium")
                        .font(.subheadline)
                    Spacer()
                    Text(viewModel.thermalStateText)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(viewModel.thermalStateColor, in: Capsule())
                }

                HStack {
                    Label("Modo bajo consumo", systemImage: "leaf.fill")
                        .font(.subheadline)
                    Spacer()
                    Text(viewModel.isLowPowerMode ? "Activado" : "Desactivado")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(viewModel.isLowPowerMode ? .orange : .secondary)
                }

                Divider()

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Label("Brillo de pantalla", systemImage: "sun.max.fill")
                            .font(.subheadline)
                        Spacer()
                        Text("\(Int((viewModel.screenBrightness * 100).rounded()))%")
                            .font(.caption.weight(.semibold).monospacedDigit())
                            .foregroundStyle(.secondary)
                    }

                    Slider(
                        value: Binding(
                            get: { viewModel.screenBrightness },
                            set: { viewModel.setScreenBrightness($0) }
                        ),
                        in: 0.05...1.0
                    )
                    .tint(.orange)
                }
            }
        }
    }

    /// Tarjeta de conectividad de red (`NWPathMonitor`) y apariencia dinámica.
    private var networkAndAppearanceCard: some View {
        sensorCardContainer(
            title: "Conectividad y Entorno",
            subtitle: "NWPathMonitor • ColorScheme",
            icon: "antenna.radiowaves.left.and.right",
            accentColor: .blue
        ) {
            VStack(spacing: 10) {
                HStack {
                    Label("Estado de red", systemImage: viewModel.isNetworkConnected ? "wifi" : "wifi.slash")
                        .font(.subheadline)
                    Spacer()
                    Text(viewModel.isNetworkConnected ? "Conectado (\(viewModel.networkInterfaceName))" : "Sin conexión")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(viewModel.isNetworkConnected ? .green : .red)
                }

                Divider()

                HStack {
                    Label("Apariencia actual", systemImage: colorScheme == .dark ? "moon.fill" : "sun.max.fill")
                        .font(.subheadline)
                    Spacer()
                    Text(colorScheme == .dark ? "Modo Oscuro" : "Modo Claro")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    // MARK: - Helpers Visuales

    /// Contenedor estándar para cada tarjeta de sensor.
    private func sensorCardContainer<Content: View>(
        title: String,
        subtitle: String,
        icon: String,
        accentColor: Color,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.headline)
                    .foregroundStyle(accentColor)
                    .frame(width: 34, height: 34)
                    .background(accentColor.opacity(0.14), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.bold))
                    Text(subtitle)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                Spacer()
            }

            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    /// Pastilla compacta para mostrar una lectura numérica de sensor.
    private func metricPill(label: String, value: String) -> some View {
        VStack(spacing: 3) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.caption.weight(.bold).monospacedDigit())
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

// MARK: - Preview de Xcode

#Preview {
    NavigationStack {
        DeviceSensorsView()
    }
}
