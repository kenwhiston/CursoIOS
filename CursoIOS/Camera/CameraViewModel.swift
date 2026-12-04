//
//  CameraViewModel.swift
//  CursoIOS
//
//  ViewModel del módulo de Cámara.
//  Gestiona permisos de `AVFoundation`, detección de hardware vs. Simulador,
//  selección desde la galería (`PhotosUI`), captura simulada para el emulador,
//  aplicación de filtros `CoreImage` y guardado en el carrete de Fotos.
//

import AVFoundation
import Combine
import CoreImage
import Foundation
import PhotosUI
import SwiftUI
import UIKit

/// Filtros fotográficos implementados con `CoreImage` (`CIFilter`).
enum CameraPhotoFilter: String, CaseIterable, Identifiable {
    case original = "Original"
    case mono = "B&N"
    case sepia = "Sepia"
    case chrome = "Cromo"
    case vibrant = "Vibrante"

    var id: String { rawValue }

    /// Ícono SF Symbol representativo del filtro.
    var iconName: String {
        switch self {
        case .original: return "camera.filters"
        case .mono: return "circle.lefthalf.filled"
        case .sepia: return "sun.dust.fill"
        case .chrome: return "sparkles"
        case .vibrant: return "paintpalette.fill"
        }
    }
}

/// Elemento guardado en el historial de capturas de la sesión actual.
struct CapturedPhotoItem: Identifiable {
    let id = UUID()
    let originalImage: UIImage
    let sourceLabel: String
    let capturedAt: Date
    let resolutionText: String
}

/// ViewModel observable (`ObservableObject`) para el módulo de demostración de cámara.
@MainActor
final class CameraViewModel: ObservableObject {

    // MARK: - Propiedades Publicadas

    /// Estado actual del permiso de cámara en iOS (`AVAuthorizationStatus`).
    @Published var authorizationStatus: AVAuthorizationStatus = AVCaptureDevice.authorizationStatus(for: .video)

    /// Indica si el dispositivo actual posee cámara física (será `false` en el Simulador de Xcode).
    @Published var isCameraHardwareAvailable: Bool = UIImagePickerController.isSourceTypeAvailable(.camera)

    /// Controla si se presenta la hoja modal con la cámara nativa de UIKit.
    @Published var isShowingCameraPicker: Bool = false

    /// Cámara seleccionada: trasera (`.rear`) o frontal (`.front`).
    @Published var useFrontCamera: Bool = false

    /// Modo de flash seleccionado para la cámara física.
    @Published var flashEnabled: Bool = false

    /// Fotografía original seleccionada o capturada actualmente.
    @Published var originalImage: UIImage?

    /// Fotografía con el filtro `CoreImage` aplicado para vista previa.
    @Published var displayedImage: UIImage?

    /// Filtro actualmente seleccionado.
    @Published var selectedFilter: CameraPhotoFilter = .original

    /// Historial de fotos tomadas o importadas durante esta sesión.
    @Published var sessionPhotos: [CapturedPhotoItem] = []

    /// Origen de la foto actual (ej. "Cámara trasera", "Galería", "Captura simulada").
    @Published var currentSourceLabel: String = ""

    /// Resolución en píxeles de la imagen actual.
    @Published var currentResolutionText: String = ""

    /// Mensaje temporal de confirmación o aviso mostrado al usuario.
    @Published var feedbackMessage: String?

    /// Indica si el mensaje de retroalimentación corresponde a un error.
    @Published var isFeedbackError: Bool = false

    /// Contador interno para numerar las capturas simuladas en el emulador.
    private var simulatedShotCounter: Int = 0

    /// Contexto reutilizable de `CoreImage` (costoso de crear, por eso se instancia una sola vez).
    private let ciContext = CIContext()

    /// Auxiliar de guardado en la fototeca para recibir el callback de UIKit de forma segura.
    private var photoSaver: PhotoAlbumSaver?

    // MARK: - Propiedades Calculadas

    /// Descripción amigable del estado de permisos de cámara.
    var permissionStatusText: String {
        switch authorizationStatus {
        case .authorized:
            return "Autorizado"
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

    /// Color semántico asociado al permiso actual.
    var permissionStatusColor: Color {
        switch authorizationStatus {
        case .authorized:
            return .green
        case .notDetermined:
            return .orange
        case .denied, .restricted:
            return .red
        @unknown default:
            return .gray
        }
    }

    /// Devuelve el dispositivo de cámara de UIKit según el selector del usuario.
    var selectedCameraDevice: UIImagePickerController.CameraDevice {
        useFrontCamera ? .front : .rear
    }

    /// Devuelve el modo de flash de UIKit según el botón de flash.
    var selectedFlashMode: UIImagePickerController.CameraFlashMode {
        flashEnabled ? .on : .off
    }

    // MARK: - Permisos y Apertura de Cámara

    /// Refresca el estado de permisos y hardware (útil en `.onAppear`).
    func refreshCapabilities() {
        authorizationStatus = AVCaptureDevice.authorizationStatus(for: .video)
        isCameraHardwareAvailable = UIImagePickerController.isSourceTypeAvailable(.camera)
    }

    /// Solicita acceso a la cámara usando `AVCaptureDevice.requestAccess` y abre el visor si está disponible.
    func openCameraOrRequestPermission() {
        refreshCapabilities()

        // En el Simulador de Xcode no existe cámara física; informamos claramente al estudiante.
        guard isCameraHardwareAvailable else {
            showFeedback(
                "El Simulador no tiene cámara física. Usa 'Simular captura' o 'Galería' para probar el flujo completo.",
                isError: false
            )
            return
        }

        switch authorizationStatus {
        case .authorized:
            isShowingCameraPicker = true

        case .notDetermined:
            // Solicitamos permiso de forma asíncrona (Swift Concurrency).
            Task {
                let granted = await AVCaptureDevice.requestAccess(for: .video)
                authorizationStatus = AVCaptureDevice.authorizationStatus(for: .video)
                if granted {
                    isShowingCameraPicker = true
                } else {
                    showFeedback("Permiso de cámara denegado. Puedes activarlo en Configuración.", isError: true)
                }
            }

        case .denied, .restricted:
            showFeedback("Activa el acceso a la cámara en Configuración del sistema.", isError: true)

        @unknown default:
            break
        }
    }

    /// Abre la pantalla de Configuración de iOS para que el usuario habilite permisos manualmente.
    func openAppSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    // MARK: - Carga de Imágenes (Cámara, Galería y Simulador)

    /// Procesa una imagen recibida desde `UIImagePickerController` (cámara física).
    func handleCapturedImage(_ image: UIImage) {
        let lens = useFrontCamera ? "Cámara frontal" : "Cámara trasera"
        registerNewPhoto(image, sourceLabel: lens)
    }

    /// Carga de forma asíncrona una imagen elegida desde el selector moderno `PhotosPicker` (funciona en Simulador).
    func loadPhoto(from pickerItem: PhotosPickerItem?) async {
        guard let pickerItem else { return }

        do {
            if let data = try await pickerItem.loadTransferable(type: Data.self),
               let image = UIImage(data: data) {
                registerNewPhoto(image, sourceLabel: "Galería de Fotos")
            } else {
                showFeedback("No se pudo decodificar la imagen seleccionada.", isError: true)
            }
        } catch {
            showFeedback("Error al cargar imagen: \(error.localizedDescription)", isError: true)
        }
    }

    /// Genera una fotografía sintética realista con marca de tiempo para probar el flujo de captura en el Simulador.
    func captureSimulatedPhoto() {
        simulatedShotCounter += 1
        let size = CGSize(width: 1080, height: 1350)
        let renderer = UIGraphicsImageRenderer(size: size)

        // Alternamos paletas vibrantes entre cada captura simulada.
        let palettes: [[UIColor]] = [
            [UIColor(red: 0.08, green: 0.36, blue: 0.58, alpha: 1), UIColor(red: 0.14, green: 0.68, blue: 0.65, alpha: 1)],
            [UIColor(red: 0.78, green: 0.28, blue: 0.22, alpha: 1), UIColor(red: 0.94, green: 0.62, blue: 0.18, alpha: 1)],
            [UIColor(red: 0.28, green: 0.18, blue: 0.56, alpha: 1), UIColor(red: 0.64, green: 0.26, blue: 0.58, alpha: 1)]
        ]
        let chosenPalette = palettes[(simulatedShotCounter - 1) % palettes.count]

        let image = renderer.image { context in
            let cgContext = context.cgContext
            let colors = chosenPalette.map { $0.cgColor } as CFArray
            let colorSpace = CGColorSpaceCreateDeviceRGB()

            // Fondo con degradado diagonal simulando una escena iluminada.
            if let gradient = CGGradient(colorsSpace: colorSpace, colors: colors, locations: [0.0, 1.0]) {
                cgContext.drawLinearGradient(
                    gradient,
                    start: CGPoint(x: 0, y: 0),
                    end: CGPoint(x: size.width, y: size.height),
                    options: []
                )
            }

            // Círculos decorativos de bokeh fotográfico.
            UIColor.white.withAlphaComponent(0.14).setFill()
            cgContext.fillEllipse(in: CGRect(x: 120, y: 180, width: 320, height: 320))
            cgContext.fillEllipse(in: CGRect(x: 640, y: 780, width: 360, height: 360))

            // Cuadrícula de regla de tercios (estilo visor profesional de cámara).
            UIColor.white.withAlphaComponent(0.28).setStroke()
            cgContext.setLineWidth(2)
            for i in 1...2 {
                let x = size.width * CGFloat(i) / 3.0
                let y = size.height * CGFloat(i) / 3.0
                cgContext.move(to: CGPoint(x: x, y: 60))
                cgContext.addLine(to: CGPoint(x: x, y: size.height - 60))
                cgContext.move(to: CGPoint(x: 60, y: y))
                cgContext.addLine(to: CGPoint(x: size.width - 60, y: y))
            }
            cgContext.strokePath()

            // Marco de enfoque central amarillo.
            UIColor.systemYellow.withAlphaComponent(0.9).setStroke()
            cgContext.setLineWidth(6)
            cgContext.stroke(CGRect(x: size.width / 2 - 140, y: size.height / 2 - 140, width: 280, height: 280))

            // Textos informativos de la captura simulada.
            let titleAttributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 64, weight: .bold),
                .foregroundColor: UIColor.white
            ]
            let subtitleAttributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.monospacedSystemFont(ofSize: 34, weight: .medium),
                .foregroundColor: UIColor.white.withAlphaComponent(0.92)
            ]

            let title = "CAPTURA #\(simulatedShotCounter)" as NSString
            title.draw(at: CGPoint(x: 90, y: 95), withAttributes: titleAttributes)

            let formatter = DateFormatter()
            formatter.dateFormat = "dd/MM/yyyy HH:mm:ss"
            let lensLabel = useFrontCamera ? "FRONTAL" : "TRASERA"
            let flashLabel = flashEnabled ? "FLASH ON" : "FLASH OFF"
            let metadata = "SIMULADOR • \(lensLabel) • \(flashLabel)\n\(formatter.string(from: Date()))" as NSString
            metadata.draw(at: CGPoint(x: 90, y: size.height - 190), withAttributes: subtitleAttributes)
        }

        registerNewPhoto(image, sourceLabel: "Captura simulada (#\(simulatedShotCounter))")
    }

    /// Selecciona una fotografía previa desde la tira de capturas de la sesión.
    func selectSessionPhoto(_ item: CapturedPhotoItem) {
        originalImage = item.originalImage
        currentSourceLabel = item.sourceLabel
        currentResolutionText = item.resolutionText
        applySelectedFilter()
    }

    // MARK: - Filtros con CoreImage

    /// Cambia el filtro activo y vuelve a procesar la fotografía mostrada.
    func selectFilter(_ filter: CameraPhotoFilter) {
        selectedFilter = filter
        applySelectedFilter()
    }

    /// Aplica el filtro `CoreImage` elegido sobre `originalImage` preservando la orientación original.
    private func applySelectedFilter() {
        guard let source = originalImage else {
            displayedImage = nil
            return
        }

        // Si es `.original`, no es necesario procesar píxeles.
        guard selectedFilter != .original else {
            displayedImage = source
            return
        }

        guard let ciInput = CIImage(image: source) else {
            displayedImage = source
            return
        }

        let outputCIImage: CIImage?

        switch selectedFilter {
        case .original:
            outputCIImage = ciInput
        case .mono:
            let filter = CIFilter(name: "CIPhotoEffectMono")
            filter?.setValue(ciInput, forKey: kCIInputImageKey)
            outputCIImage = filter?.outputImage
        case .sepia:
            let filter = CIFilter(name: "CISepiaTone")
            filter?.setValue(ciInput, forKey: kCIInputImageKey)
            filter?.setValue(0.85, forKey: kCIInputIntensityKey)
            outputCIImage = filter?.outputImage
        case .chrome:
            let filter = CIFilter(name: "CIPhotoEffectChrome")
            filter?.setValue(ciInput, forKey: kCIInputImageKey)
            outputCIImage = filter?.outputImage
        case .vibrant:
            let filter = CIFilter(name: "CIColorControls")
            filter?.setValue(ciInput, forKey: kCIInputImageKey)
            filter?.setValue(1.45, forKey: kCIInputSaturationKey)
            filter?.setValue(1.08, forKey: kCIInputContrastKey)
            outputCIImage = filter?.outputImage
        }

        if let output = outputCIImage,
           let cgImage = ciContext.createCGImage(output, from: output.extent) {
            displayedImage = UIImage(cgImage: cgImage, scale: source.scale, orientation: source.imageOrientation)
        } else {
            displayedImage = source
        }
    }

    // MARK: - Guardado en Galería

    /// Guarda la fotografía actual (con el filtro aplicado) en el álbum de Fotos del dispositivo/simulador.
    func saveCurrentPhotoToLibrary() {
        guard let imageToSave = displayedImage else {
            showFeedback("Primero toma o selecciona una fotografía.", isError: true)
            return
        }

        let saver = PhotoAlbumSaver { [weak self] error in
            Task { @MainActor in
                if let error {
                    self?.showFeedback("No se pudo guardar: \(error.localizedDescription)", isError: true)
                } else {
                    self?.showFeedback("Fotografía guardada en la galería de Fotos.", isError: false)
                }
            }
        }
        photoSaver = saver
        saver.save(image: imageToSave)
    }

    // MARK: - Helpers Privados

    /// Registra la nueva foto como activa, calcula su resolución y la agrega al historial de sesión.
    private func registerNewPhoto(_ image: UIImage, sourceLabel: String) {
        let pixelWidth = Int(image.size.width * image.scale)
        let pixelHeight = Int(image.size.height * image.scale)
        let resolution = "\(pixelWidth) × \(pixelHeight) px"

        originalImage = image
        currentSourceLabel = sourceLabel
        currentResolutionText = resolution

        let item = CapturedPhotoItem(
            originalImage: image,
            sourceLabel: sourceLabel,
            capturedAt: Date(),
            resolutionText: resolution
        )
        sessionPhotos.insert(item, at: 0)
        applySelectedFilter()
        showFeedback("Imagen cargada desde \(sourceLabel).", isError: false)
    }

    /// Muestra un mensaje de estado temporal al usuario.
    private func showFeedback(_ message: String, isError: Bool) {
        feedbackMessage = message
        isFeedbackError = isError
    }
}

// MARK: - Auxiliar de Guardado en Fotos

/// Envoltorio `NSObject` necesario para recibir el selector `@objc` de `UIImageWriteToSavedPhotosAlbum`.
private final class PhotoAlbumSaver: NSObject {
    private let completion: (Error?) -> Void

    init(completion: @escaping (Error?) -> Void) {
        self.completion = completion
    }

    func save(image: UIImage) {
        UIImageWriteToSavedPhotosAlbum(image, self, #selector(saveCompleted(_:didFinishSavingWithError:contextInfo:)), nil)
    }

    @objc
    private func saveCompleted(
        _ image: UIImage,
        didFinishSavingWithError error: Error?,
        contextInfo: UnsafeRawPointer
    ) {
        completion(error)
    }
}
