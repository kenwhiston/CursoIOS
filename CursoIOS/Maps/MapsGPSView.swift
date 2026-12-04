//
//  MapsGPSView.swift
//  CursoIOS
//
//  Pantalla interactiva del módulo "Mapas y GPS".
//  Integra `MapKit` y `CoreLocation` con soporte para seguimiento en vivo,
//  trazado de recorrido (`MapPolyline`), selector de estilo de mapa,
//  geocodificación inversa, cálculo de distancias y puntos de interés.
//  Usa la API moderna de MapKit en iOS 17+ con respaldo limpio para iOS 16.
//

import CoreLocation
import MapKit
import SwiftUI

/// Vista principal del módulo "Mapas y GPS".
struct MapsGPSView: View {

    // MARK: - Estado

    @StateObject private var viewModel = MapsLocationViewModel()

    // MARK: - Cuerpo Principal

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                // 1. Mapa interactivo con controles flotantes de cámara y estilo.
                mapSection

                // 2. Selector de estilo de mapa (Estándar / Satélite / Híbrido) y botones GPS.
                mapActionsBar

                // 3. Panel de telemetría GPS en tiempo real (latitud, longitud, precisión, velocidad y dirección).
                gpsTelemetryCard

                // 4. Carrusel de puntos de interés con cálculo de distancia real desde el GPS actual.
                landmarksSection

                // 5. Guía práctica para simular rutas GPS en el Simulador de Xcode.
                simulatorLocationTipCard
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .navigationTitle("Mapas y GPS")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            viewModel.startLocationTracking()
        }
        .onDisappear {
            viewModel.stopLocationTracking()
        }
    }

    // MARK: - Sección de Mapa (Compatible con iOS 16 y iOS 17+)

    private var mapSection: some View {
        ZStack(alignment: .topTrailing) {
            Group {
                if #available(iOS 17.0, *) {
                    ModernMapKitCanvas(viewModel: viewModel)
                } else {
                    LegacyMapKitCanvas(viewModel: viewModel)
                }
            }
            .frame(height: 320)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(Color.primary.opacity(0.08), lineWidth: 1)
            )

            // Controles flotantes sobre la esquina superior derecha del mapa.
            VStack(spacing: 10) {
                Button {
                    viewModel.centerOnUserLocation()
                } label: {
                    Image(systemName: viewModel.isTracking ? "location.fill" : "location")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                        .background(.green, in: Circle())
                        .shadow(color: .black.opacity(0.22), radius: 6, y: 3)
                }
                .accessibilityLabel("Centrar en mi ubicación")

                Button {
                    viewModel.dropPinAtCurrentLocation()
                } label: {
                    Image(systemName: "mappin.and.ellipse")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .frame(width: 40, height: 40)
                        .background(.ultraThinMaterial, in: Circle())
                        .shadow(color: .black.opacity(0.16), radius: 5, y: 2)
                }
                .accessibilityLabel("Guardar marcador aquí")

                if !viewModel.routeCoordinates.isEmpty {
                    Button {
                        viewModel.clearRouteTrail()
                    } label: {
                        Image(systemName: "trash")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.red)
                            .frame(width: 40, height: 40)
                            .background(.ultraThinMaterial, in: Circle())
                            .shadow(color: .black.opacity(0.16), radius: 5, y: 2)
                    }
                    .accessibilityLabel("Limpiar ruta recorrida")
                }
            }
            .padding(12)
        }
    }

    /// Barra de selector de estilo de mapa e interruptor de seguimiento GPS.
    private var mapActionsBar: some View {
        VStack(spacing: 10) {
            // El selector de estilo aplica a la API moderna de MapKit (iOS 17+).
            Picker("Estilo de mapa", selection: $viewModel.selectedMapStyle) {
                ForEach(MapDisplayStyle.allCases) { style in
                    Text(style.rawValue).tag(style)
                }
            }
            .pickerStyle(.segmented)

            HStack(spacing: 10) {
                Button {
                    if viewModel.isTracking {
                        viewModel.stopLocationTracking()
                    } else {
                        viewModel.startLocationTracking()
                    }
                } label: {
                    Label(
                        viewModel.isTracking ? "Pausar GPS" : "Activar GPS",
                        systemImage: viewModel.isTracking ? "pause.circle.fill" : "location.circle.fill"
                    )
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                }
                .buttonStyle(.borderedProminent)
                .tint(viewModel.isTracking ? .orange : .green)

                Button {
                    viewModel.dropPinAtCurrentLocation()
                } label: {
                    Label("Marcar punto", systemImage: "pin.fill")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                }
                .buttonStyle(.bordered)
                .tint(.blue)
            }
        }
    }

    /// Panel con coordenadas GPS en vivo, precisión, velocidad, altitud y dirección geocodificada.
    private var gpsTelemetryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Telemetría GPS", systemImage: "antenna.radiowaves.left.and.right")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.green)

                Spacer()

                Text(viewModel.permissionStatusText)
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(viewModel.permissionStatusColor, in: Capsule())
            }

            // Dirección aproximada obtenida por geocodificación inversa.
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "signpost.right.fill")
                    .foregroundStyle(.secondary)
                Text(viewModel.addressDescription)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // Rejilla de lecturas numéricas.
            HStack(spacing: 10) {
                telemetryTile(title: "Latitud", value: viewModel.formattedLatitude)
                telemetryTile(title: "Longitud", value: viewModel.formattedLongitude)
            }

            HStack(spacing: 10) {
                telemetryTile(title: "Precisión", value: viewModel.formattedAccuracy)
                telemetryTile(title: "Altitud", value: viewModel.formattedAltitude)
                telemetryTile(title: "Velocidad", value: viewModel.formattedSpeed)
            }

            // Contador de puntos registrados en el recorrido.
            if !viewModel.routeCoordinates.isEmpty {
                HStack {
                    Label(
                        "Puntos trazados en ruta: \(viewModel.routeCoordinates.count)",
                        systemImage: "point.topleft.down.curvedto.point.bottomright.up"
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    Spacer()
                }
            }

            // Mensaje de error o botón rápido para abrir Configuración si se denegó el permiso.
            if let errorMessage = viewModel.errorMessage {
                VStack(alignment: .leading, spacing: 8) {
                    Text(errorMessage)
                        .font(.caption)
                        .foregroundStyle(.red)

                    if viewModel.authorizationStatus == .denied || viewModel.authorizationStatus == .restricted {
                        Button {
                            viewModel.openAppSettings()
                        } label: {
                            Label("Abrir Configuración", systemImage: "gearshape.fill")
                                .font(.caption.weight(.semibold))
                        }
                        .buttonStyle(.bordered)
                        .tint(.red)
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    /// Carrusel horizontal de puntos de interés para navegar el mapa y medir distancias reales.
    private var landmarksSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Puntos de interés y distancias")
                .font(.caption.weight(.bold))
                .textCase(.uppercase)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(viewModel.landmarks) { landmark in
                        let isSelected = viewModel.selectedLandmark?.id == landmark.id
                        Button {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                viewModel.focus(on: landmark)
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Image(systemName: landmark.iconName)
                                        .font(.headline)
                                        .foregroundStyle(landmark.tintColor)
                                    Spacer()
                                    if let distance = viewModel.formattedDistance(to: landmark) {
                                        Text(distance)
                                            .font(.caption2.weight(.bold).monospacedDigit())
                                            .foregroundStyle(.secondary)
                                    }
                                }

                                Text(landmark.name)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)

                                Text(landmark.subtitle)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                            }
                            .padding(14)
                            .frame(width: 178, alignment: .leading)
                            .background(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .fill(Color(.secondarySystemGroupedBackground))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .stroke(isSelected ? landmark.tintColor : .clear, lineWidth: 2)
                            )
                        }
                    }
                }
            }
        }
    }

    /// Guía práctica para simular ubicaciones y recorridos GPS dentro del Simulador de Xcode.
    private var simulatorLocationTipCard: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "map.circle.fill")
                .font(.title3)
                .foregroundStyle(.green)

            VStack(alignment: .leading, spacing: 4) {
                Text("Cómo simular GPS en el Simulador")
                    .font(.subheadline.weight(.semibold))
                Text("En la barra superior del Simulador ve a Features → Location y selecciona 'Apple', 'City Run' (para ver cómo se dibuja la ruta en movimiento) o 'Custom Location' con cualquier latitud y longitud.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.green.opacity(0.10))
        )
    }

    /// Celda compacta de telemetría GPS.
    private func telemetryTile(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.caption.weight(.bold).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

// MARK: - Mapa Moderno para iOS 17+ (`MapCameraPosition`, `Marker`, `MapPolyline`)

@available(iOS 17.0, *)
private struct ModernMapKitCanvas: View {
    @ObservedObject var viewModel: MapsLocationViewModel
    @State private var cameraPosition: MapCameraPosition = .region(
        MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: -12.046374, longitude: -77.042793),
            span: MKCoordinateSpan(latitudeDelta: 0.04, longitudeDelta: 0.04)
        )
    )

    /// Traduce el estilo seleccionado al `MapStyle` nativo de MapKit.
    private var currentMapStyle: MapStyle {
        switch viewModel.selectedMapStyle {
        case .standard:
            return .standard(elevation: .realistic)
        case .satellite:
            return .imagery(elevation: .realistic)
        case .hybrid:
            return .hybrid(elevation: .realistic)
        }
    }

    var body: some View {
        Map(position: $cameraPosition) {
            // Punto azul nativo con la ubicación GPS del dispositivo.
            UserAnnotation()

            // Marcadores de puntos de interés y pines personalizados.
            ForEach(viewModel.landmarks) { landmark in
                Marker(landmark.name, systemImage: landmark.iconName, coordinate: landmark.coordinate)
                    .tint(landmark.tintColor)
            }

            // Polilínea verde que dibuja el recorrido GPS acumulado.
            if viewModel.routeCoordinates.count >= 2 {
                MapPolyline(coordinates: viewModel.routeCoordinates)
                    .stroke(.green, lineWidth: 4)
            }
        }
        .mapStyle(currentMapStyle)
        .onChange(of: viewModel.cameraMoveTrigger) { _, _ in
            withAnimation(.easeInOut(duration: 0.6)) {
                cameraPosition = .region(viewModel.region)
            }
        }
    }
}

// MARK: - Mapa de Respaldo para iOS 16

private struct LegacyMapKitCanvas: View {
    @ObservedObject var viewModel: MapsLocationViewModel

    var body: some View {
        Map(
            coordinateRegion: $viewModel.region,
            showsUserLocation: true,
            annotationItems: viewModel.landmarks
        ) { landmark in
            MapMarker(coordinate: landmark.coordinate, tint: landmark.tintColor)
        }
    }
}

// MARK: - Preview de Xcode

#Preview {
    NavigationStack {
        MapsGPSView()
    }
}
