//
//  MapsLocationViewModel.swift
//  CursoIOS
//
//  ViewModel del módulo "Mapas y GPS".
//  Gestiona permisos y lecturas de `CoreLocation` (`CLLocationManager`),
//  cálculo de distancias, registro de ruta (polyline), puntos de interés predefinidos
//  y geocodificación inversa (coordenadas -> dirección legible).
//

import Combine
import CoreLocation
import Foundation
import MapKit
import SwiftUI
import UIKit

/// Estilo visual seleccionable para el mapa.
enum MapDisplayStyle: String, CaseIterable, Identifiable {
    case standard = "Estándar"
    case satellite = "Satélite"
    case hybrid = "Híbrido"

    var id: String { rawValue }
}

/// Punto de interés (POI) mostrado como marcador en el mapa.
struct MapLandmark: Identifiable, Hashable {
    let id: String
    let name: String
    let subtitle: String
    let iconName: String
    let tintColorName: String
    let latitude: Double
    let longitude: Double

    /// Coordenada geográfica lista para `MapKit` y `CoreLocation`.
    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    /// Instancia `CLLocation` para calcular distancias reales en metros/kilómetros.
    var location: CLLocation {
        CLLocation(latitude: latitude, longitude: longitude)
    }

    /// Color SwiftUI del marcador.
    var tintColor: Color {
        switch tintColorName {
        case "emerald": return .green
        case "blue": return .blue
        case "orange": return .orange
        case "purple": return .purple
        default: return .red
        }
    }

    /// Catálogo de ubicaciones icónicas para explorar y calcular distancias desde el GPS actual.
    static let defaults: [MapLandmark] = [
        MapLandmark(
            id: "lima-plaza",
            name: "Plaza Mayor de Lima",
            subtitle: "Centro Histórico, Perú",
            iconName: "building.columns.fill",
            tintColorName: "orange",
            latitude: -12.046374,
            longitude: -77.042793
        ),
        MapLandmark(
            id: "miraflores",
            name: "Parque Kennedy",
            subtitle: "Miraflores, Lima",
            iconName: "leaf.fill",
            tintColorName: "emerald",
            latitude: -12.121944,
            longitude: -77.030556
        ),
        MapLandmark(
            id: "machu-picchu",
            name: "Machu Picchu",
            subtitle: "Cusco, Perú",
            iconName: "mountain.2.fill",
            tintColorName: "purple",
            latitude: -13.163141,
            longitude: -72.544963
        ),
        MapLandmark(
            id: "apple-park",
            name: "Apple Park",
            subtitle: "Cupertino, California (ubicación por defecto del Simulador)",
            iconName: "apple.logo",
            tintColorName: "blue",
            latitude: 37.334606,
            longitude: -122.009102
        )
    ]
}

/// ViewModel observable (`ObservableObject`) conectado a `CLLocationManager`.
@MainActor
final class MapsLocationViewModel: NSObject, ObservableObject {

    // MARK: - Estado Publicado del GPS y Mapa

    /// Estado actual de autorización de ubicación (`CLAuthorizationStatus`).
    @Published var authorizationStatus: CLAuthorizationStatus = .notDetermined

    /// Última lectura GPS recibida desde `CoreLocation`.
    @Published var currentLocation: CLLocation?

    /// Indica si el seguimiento continuo de GPS está activo.
    @Published var isTracking: Bool = false

    /// Dirección legible obtenida mediante geocodificación inversa (calle, distrito, ciudad).
    @Published var addressDescription: String = "Sin lectura GPS aún"

    /// Historial de coordenadas registradas para dibujar la ruta recorrida sobre el mapa.
    @Published var routeCoordinates: [CLLocationCoordinate2D] = []

    /// Región visible del mapa (usada tanto en iOS 16 como para sincronizar la cámara en iOS 17+).
    @Published var region: MKCoordinateRegion = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: -12.046374, longitude: -77.042793),
        span: MKCoordinateSpan(latitudeDelta: 0.04, longitudeDelta: 0.04)
    )

    /// Incrementa cada vez que debemos animar la cámara hacia una nueva región programáticamente.
    @Published var cameraMoveTrigger: Int = 0

    /// Estilo visual del mapa (Estándar, Satélite o Híbrido).
    @Published var selectedMapStyle: MapDisplayStyle = .standard

    /// Punto de interés seleccionado actualmente en el carrusel inferior.
    @Published var selectedLandmark: MapLandmark?

    /// Puntos de interés disponibles (incluye los predefinidos y cualquier pin que el usuario agregue).
    @Published var landmarks: [MapLandmark] = MapLandmark.defaults

    /// Mensaje de error puntual de CoreLocation (por ejemplo, permiso denegado o señal débil).
    @Published var errorMessage: String?

    // MARK: - Dependencias Internas

    private let locationManager = CLLocationManager()
    private let geocoder = CLGeocoder()
    private var lastGeocodedLocation: CLLocation?

    // MARK: - Inicialización

    override init() {
        super.init()
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyBest
        locationManager.distanceFilter = 5 // Actualiza cada 5 metros de desplazamiento.
        authorizationStatus = locationManager.authorizationStatus
    }

    // MARK: - Propiedades Calculadas para UI

    /// Texto descriptivo del permiso de ubicación.
    var permissionStatusText: String {
        switch authorizationStatus {
        case .authorizedWhenInUse:
            return "Autorizado (en uso)"
        case .authorizedAlways:
            return "Autorizado (siempre)"
        case .notDetermined:
            return "Sin solicitar"
        case .denied:
            return "Denegado"
        case .restricted:
            return "Restringido"
        @unknown default:
            return "Desconocido"
        }
    }

    /// Color del distintivo de permiso.
    var permissionStatusColor: Color {
        switch authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways:
            return .green
        case .notDetermined:
            return .orange
        case .denied, .restricted:
            return .red
        @unknown default:
            return .gray
        }
    }

    /// Latitud formateada con 6 decimales.
    var formattedLatitude: String {
        guard let lat = currentLocation?.coordinate.latitude else { return "--" }
        return String(format: "%.6f°", lat)
    }

    /// Longitud formateada con 6 decimales.
    var formattedLongitude: String {
        guard let lon = currentLocation?.coordinate.longitude else { return "--" }
        return String(format: "%.6f°", lon)
    }

    /// Velocidad convertida de m/s a km/h.
    var formattedSpeed: String {
        guard let speed = currentLocation?.speed, speed >= 0 else { return "0.0 km/h" }
        return String(format: "%.1f km/h", speed * 3.6)
    }

    /// Altitud en metros sobre el nivel del mar.
    var formattedAltitude: String {
        guard let altitude = currentLocation?.altitude else { return "--" }
        return String(format: "%.0f m", altitude)
    }

    /// Precisión horizontal estimada del GPS en metros.
    var formattedAccuracy: String {
        guard let accuracy = currentLocation?.horizontalAccuracy, accuracy >= 0 else { return "--" }
        return String(format: "±%.0f m", accuracy)
    }

    // MARK: - Acciones del Usuario

    /// Solicita permisos de ubicación y comienza el seguimiento GPS en tiempo real.
    func startLocationTracking() {
        errorMessage = nil
        authorizationStatus = locationManager.authorizationStatus

        switch authorizationStatus {
        case .notDetermined:
            locationManager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            isTracking = true
            locationManager.startUpdatingLocation()
        case .denied, .restricted:
            isTracking = false
            errorMessage = "Permiso de ubicación denegado. Actívalo en Configuración de iOS."
        @unknown default:
            break
        }
    }

    /// Detiene las lecturas GPS al pausar o salir de la pantalla para conservar batería.
    func stopLocationTracking() {
        isTracking = false
        locationManager.stopUpdatingLocation()
    }

    /// Centra la cámara del mapa en la última coordenada GPS del usuario.
    func centerOnUserLocation() {
        guard let location = currentLocation else {
            startLocationTracking()
            return
        }
        selectedLandmark = nil
        moveCamera(to: location.coordinate, delta: 0.012)
    }

    /// Enfoca la cámara del mapa sobre un punto de interés seleccionado.
    func focus(on landmark: MapLandmark) {
        selectedLandmark = landmark
        moveCamera(to: landmark.coordinate, delta: 0.025)
    }

    /// Guarda la posición GPS actual como un nuevo marcador personalizado en el mapa.
    func dropPinAtCurrentLocation() {
        guard let location = currentLocation else {
            errorMessage = "Activa el GPS primero para guardar un marcador en tu ubicación actual."
            return
        }

        let pinNumber = landmarks.count - MapLandmark.defaults.count + 1
        let newPin = MapLandmark(
            id: "custom-\(UUID().uuidString)",
            name: "Mi Pin #\(pinNumber)",
            subtitle: addressDescription,
            iconName: "mappin.circle.fill",
            tintColorName: "red",
            latitude: location.coordinate.latitude,
            longitude: location.coordinate.longitude
        )
        landmarks.insert(newPin, at: 0)
        focus(on: newPin)
    }

    /// Limpia la polilínea del recorrido acumulado.
    func clearRouteTrail() {
        routeCoordinates.removeAll()
    }

    /// Calcula la distancia real desde el GPS actual hasta un punto de interés (en m o km).
    func formattedDistance(to landmark: MapLandmark) -> String? {
        guard let currentLocation else { return nil }
        let meters = currentLocation.distance(from: landmark.location)
        if meters < 1000 {
            return String(format: "%.0f m", meters)
        } else {
            return String(format: "%.1f km", meters / 1000.0)
        }
    }

    /// Abre Configuración de iOS para modificar permisos de ubicación.
    func openAppSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    // MARK: - Helpers Privados

    /// Actualiza la región del mapa y notifica a la vista para mover la cámara con animación.
    private func moveCamera(to coordinate: CLLocationCoordinate2D, delta: CLLocationDegrees) {
        region = MKCoordinateRegion(
            center: coordinate,
            span: MKCoordinateSpan(latitudeDelta: delta, longitudeDelta: delta)
        )
        cameraMoveTrigger += 1
    }

    /// Procesa una nueva lectura recibida desde `CLLocationManager`.
    private func handleUpdatedLocations(_ locations: [CLLocation]) {
        guard let latest = locations.last else { return }

        let isFirstFix = (currentLocation == nil)
        currentLocation = latest
        errorMessage = nil

        // Agregamos la coordenada al historial de ruta para dibujar el recorrido en el mapa.
        routeCoordinates.append(latest.coordinate)

        // En la primera lectura GPS, movemos la cámara automáticamente hacia el usuario.
        if isFirstFix {
            moveCamera(to: latest.coordinate, delta: 0.015)
        }

        // Geocodificamos solo si nos hemos movido al menos 50 metros para no saturar el servicio de Apple.
        if let last = lastGeocodedLocation, latest.distance(from: last) < 50 {
            return
        }
        lastGeocodedLocation = latest
        reverseGeocode(location: latest)
    }

    /// Convierte coordenadas (latitud/longitud) en una dirección legible.
    private func reverseGeocode(location: CLLocation) {
        geocoder.cancelGeocode()
        geocoder.reverseGeocodeLocation(location) { [weak self] placemarks, _ in
            let formattedAddress: String
            if let placemark = placemarks?.first {
                let parts = [
                    placemark.thoroughfare,
                    placemark.subLocality,
                    placemark.locality,
                    placemark.country
                ].compactMap { $0 }
                formattedAddress = parts.isEmpty ? "Ubicación identificada" : parts.joined(separator: ", ")
            } else {
                formattedAddress = "Coordenadas activas"
            }

            Task { @MainActor [weak self] in
                self?.addressDescription = formattedAddress
            }
        }
    }
}

// MARK: - CLLocationManagerDelegate

extension MapsLocationViewModel: CLLocationManagerDelegate {
    /// Notifica cuando el usuario acepta o rechaza el diálogo de permisos de ubicación.
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.authorizationStatus = status
            if status == .authorizedWhenInUse || status == .authorizedAlways {
                self.isTracking = true
                self.locationManager.startUpdatingLocation()
            } else if status == .denied || status == .restricted {
                self.isTracking = false
                self.errorMessage = "Permiso de ubicación denegado. Puedes activarlo en Configuración."
            }
        }
    }

    /// Recibe nuevas coordenadas GPS emitidas por el sistema o por la ruta simulada en Xcode.
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        Task { @MainActor [weak self] in
            self?.handleUpdatedLocations(locations)
        }
    }

    /// Captura errores de lectura de ubicación (por ejemplo, si el Simulador tiene Location = None).
    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        let description = error.localizedDescription
        Task { @MainActor [weak self] in
            self?.errorMessage = "No se pudo obtener ubicación: \(description). En el Simulador elige Features > Location > Apple o City Run."
        }
    }
}
