//
//  CameraPickerRepresentable.swift
//  CursoIOS
//
//  Puente entre UIKit y SwiftUI (`UIViewControllerRepresentable`) para presentar
//  la cámara nativa de iOS (`UIImagePickerController`) en dispositivos físicos.
//

import SwiftUI
import UIKit

/// Envuelve `UIImagePickerController` para usarlo de forma declarativa dentro de SwiftUI.
struct CameraPickerRepresentable: UIViewControllerRepresentable {

    /// Cámara inicial seleccionada (trasera o frontal).
    let cameraDevice: UIImagePickerController.CameraDevice

    /// Modo de flash deseado (`auto`, `on`, `off`).
    let flashMode: UIImagePickerController.CameraFlashMode

    /// Closure que devuelve la imagen capturada al ViewModel.
    let onImageCaptured: (UIImage) -> Void

    /// Acción de entorno para cerrar la vista modal al terminar o cancelar.
    @Environment(\.dismiss) private var dismiss

    /// Crea y configura el controlador de cámara nativo de UIKit.
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        picker.allowsEditing = false

        // Configuramos la cámara trasera/frontal solo si el hardware la soporta.
        if UIImagePickerController.isCameraDeviceAvailable(cameraDevice) {
            picker.cameraDevice = cameraDevice
        }

        // Configuramos el flash únicamente si la cámara elegida cuenta con flash físico.
        if UIImagePickerController.isFlashAvailable(for: picker.cameraDevice) {
            picker.cameraFlashMode = flashMode
        }

        return picker
    }

    /// No requiere actualizaciones dinámicas mientras la cámara está abierta.
    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    /// Crea el `Coordinator` que actuará como delegado (`delegate`) de UIKit.
    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    // MARK: - Coordinator (Delegado de UIImagePickerController)

    /// Clase puente que recibe los eventos de captura o cancelación desde UIKit.
    final class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        private let parent: CameraPickerRepresentable

        init(parent: CameraPickerRepresentable) {
            self.parent = parent
        }

        /// Se invoca cuando el usuario toma una foto y presiona "Usar foto".
        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            if let image = info[.originalImage] as? UIImage {
                parent.onImageCaptured(image)
            }
            parent.dismiss()
        }

        /// Se invoca cuando el usuario presiona "Cancelar" dentro de la cámara.
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}
