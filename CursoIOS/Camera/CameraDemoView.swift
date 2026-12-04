//
//  CameraDemoView.swift
//  CursoIOS
//
//  Pantalla interactiva del módulo de demostración de Cámara en iOS.
//  Permite tomar fotos en un iPhone real, elegir fotos de la galería (`PhotosPicker`),
//  simular una captura en el Simulador de Xcode, aplicar filtros CoreImage y guardar en Fotos.
//

import PhotosUI
import SwiftUI

/// Vista principal del módulo "Demo de Uso de Cámara".
struct CameraDemoView: View {

    // MARK: - Estado

    /// ViewModel propietario de la lógica de cámara, filtros y permisos.
    @StateObject private var viewModel = CameraViewModel()

    /// Elemento seleccionado actualmente en el `PhotosPicker` nativo de iOS.
    @State private var selectedPickerItem: PhotosPickerItem?

    // MARK: - Cuerpo de la Vista

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 18) {
                // 1. Tarjeta con estado del hardware (físico vs. Simulador) y permiso de cámara.
                cameraStatusCard

                // 2. Visor principal de la fotografía capturada o seleccionada.
                photoPreviewCard

                // 3. Controles de lente/flash y botones principales de captura.
                controlsSection

                // 4. Barra horizontal de filtros CoreImage (visible cuando hay una foto cargada).
                if viewModel.originalImage != nil {
                    filterStripSection
                }

                // 5. Mensaje de confirmación o alerta interactiva.
                if let message = viewModel.feedbackMessage {
                    feedbackBanner(message: message, isError: viewModel.isFeedbackError)
                }

                // 6. Tira de miniaturas tomadas durante la sesión actual.
                if !viewModel.sessionPhotos.isEmpty {
                    sessionHistorySection
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .navigationTitle("Demo de Cámara")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            viewModel.refreshCapabilities()
        }
        // Presenta la cámara nativa de UIKit cuando el dispositivo físico tiene hardware disponible.
        .fullScreenCover(isPresented: $viewModel.isShowingCameraPicker) {
            CameraPickerRepresentable(
                cameraDevice: viewModel.selectedCameraDevice,
                flashMode: viewModel.selectedFlashMode
            ) { image in
                viewModel.handleCapturedImage(image)
            }
            .ignoresSafeArea()
        }
        // Observa la selección del usuario en el `PhotosPicker` (compatible con iOS 16 y iOS 17+ sin advertencias).
        .onPickerItemChanged(of: selectedPickerItem) { newItem in
            Task {
                await viewModel.loadPhoto(from: newItem)
                selectedPickerItem = nil
            }
        }
    }

    // MARK: - Subvistas

    /// Muestra información en tiempo real sobre el permiso y la disponibilidad de cámara física.
    private var cameraStatusCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(
                    viewModel.isCameraHardwareAvailable ? "Cámara física detectada" : "Ejecutando en Simulador",
                    systemImage: viewModel.isCameraHardwareAvailable ? "camera.fill" : "iphone.gen3"
                )
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(viewModel.isCameraHardwareAvailable ? .blue : .orange)

                Spacer()

                // Insignia de estado de permiso de AVFoundation.
                Text(viewModel.permissionStatusText)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(viewModel.permissionStatusColor, in: Capsule())
            }

            Text(
                viewModel.isCameraHardwareAvailable
                    ? "Puedes abrir la cámara trasera/frontal, elegir fotos de tu galería, aplicar filtros CoreImage y guardar el resultado."
                    : "El Simulador de Xcode no incluye lente físico. Puedes usar 'Simular captura' o 'Galería' para probar todo el flujo con filtros CoreImage."
            )
            .font(.caption)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)

            if viewModel.authorizationStatus == .denied || viewModel.authorizationStatus == .restricted {
                Button {
                    viewModel.openAppSettings()
                } label: {
                    Label("Abrir Configuración de iOS", systemImage: "gearshape.fill")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .tint(.red)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    /// Área principal que renderiza la imagen capturada o un estado vacío guiado.
    private var photoPreviewCard: some View {
        VStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Color(.secondarySystemGroupedBackground))
                    .frame(height: 320)

                if let image = viewModel.displayedImage {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity)
                        .frame(height: 320)
                        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                        .overlay(alignment: .topTrailing) {
                            // Etiqueta con el filtro activo sobre la fotografía.
                            Text(viewModel.selectedFilter.rawValue)
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(.black.opacity(0.55), in: Capsule())
                                .padding(12)
                        }
                } else {
                    VStack(spacing: 12) {
                        Image(systemName: "camera.viewfinder")
                            .font(.system(size: 56, weight: .light))
                            .foregroundStyle(.teal)

                        Text("Sin fotografía aún")
                            .font(.headline)

                        Text("Toma una foto, simula una captura o elige una imagen de la galería.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 28)
                    }
                }
            }

            // Metadatos básicos de la fotografía actual.
            if viewModel.displayedImage != nil {
                HStack {
                    Label(viewModel.currentSourceLabel, systemImage: "info.circle")
                    Spacer()
                    Text(viewModel.currentResolutionText)
                        .monospacedDigit()
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 6)
            }
        }
    }

    /// Controles de configuración de cámara (lente/flash) y botones de acción principales.
    private var controlsSection: some View {
        VStack(spacing: 12) {
            // Opciones de cámara (lente frontal/trasero y flash).
            HStack(spacing: 12) {
                Button {
                    viewModel.useFrontCamera.toggle()
                } label: {
                    Label(
                        viewModel.useFrontCamera ? "Lente: Frontal" : "Lente: Trasera",
                        systemImage: "arrow.triangle.2.circlepath.camera"
                    )
                    .font(.caption.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                }
                .buttonStyle(.bordered)
                .tint(.teal)

                Button {
                    viewModel.flashEnabled.toggle()
                } label: {
                    Label(
                        viewModel.flashEnabled ? "Flash: Activado" : "Flash: Apagado",
                        systemImage: viewModel.flashEnabled ? "bolt.fill" : "bolt.slash"
                    )
                    .font(.caption.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                }
                .buttonStyle(.bordered)
                .tint(viewModel.flashEnabled ? .yellow : .secondary)
            }

            // Botones de acción: Cámara física / Simulador + Galería nativa.
            HStack(spacing: 12) {
                if viewModel.isCameraHardwareAvailable {
                    Button {
                        viewModel.openCameraOrRequestPermission()
                    } label: {
                        Label("Tomar foto", systemImage: "camera.fill")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.teal)
                } else {
                    Button {
                        viewModel.captureSimulatedPhoto()
                    } label: {
                        Label("Simular captura", systemImage: "camera.shutter.button.fill")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.teal)
                }

                // Selector moderno de Fotos (`PhotosUI`), totalmente funcional en el Simulador.
                PhotosPicker(selection: $selectedPickerItem, matching: .images) {
                    Label("Galería", systemImage: "photo.on.rectangle.angled")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                }
                .buttonStyle(.bordered)
                .tint(.blue)
            }

            // Botón para guardar la foto filtrada en la biblioteca de Fotos.
            if viewModel.displayedImage != nil {
                Button {
                    viewModel.saveCurrentPhotoToLibrary()
                } label: {
                    Label("Guardar imagen en Fotos", systemImage: "square.and.arrow.down")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                }
                .buttonStyle(.bordered)
                .tint(.green)
            }
        }
    }

    /// Tira horizontal de filtros fotográficos `CoreImage`.
    private var filterStripSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Filtros CoreImage")
                .font(.caption.weight(.bold))
                .textCase(.uppercase)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(CameraPhotoFilter.allCases) { filter in
                        let isSelected = viewModel.selectedFilter == filter
                        Button {
                            withAnimation(.easeInOut(duration: 0.18)) {
                                viewModel.selectFilter(filter)
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: filter.iconName)
                                Text(filter.rawValue)
                            }
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(isSelected ? .white : .primary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .background(
                                Capsule()
                                    .fill(isSelected ? Color.teal : Color(.secondarySystemGroupedBackground))
                            )
                        }
                    }
                }
            }
        }
    }

    /// Banner de retroalimentación visual.
    private func feedbackBanner(message: String, isError: Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .foregroundStyle(isError ? .red : .green)
            Text(message)
                .font(.caption)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill((isError ? Color.red : Color.green).opacity(0.12))
        )
    }

    /// Miniaturas de las fotografías capturadas o elegidas durante la sesión.
    private var sessionHistorySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Capturas de la sesión (\(viewModel.sessionPhotos.count))")
                .font(.caption.weight(.bold))
                .textCase(.uppercase)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(viewModel.sessionPhotos) { item in
                        Button {
                            viewModel.selectSessionPhoto(item)
                        } label: {
                            Image(uiImage: item.originalImage)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 72, height: 72)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .stroke(.teal.opacity(0.5), lineWidth: 1.5)
                                )
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Helper de Compatibilidad para `onChange`

private extension View {
    /// Usa la firma moderna de `onChange` en iOS 17+ y la clásica en iOS 16 sin advertencias de compilación.
    @ViewBuilder
    func onPickerItemChanged<V: Equatable>(of value: V, perform action: @escaping (V) -> Void) -> some View {
        if #available(iOS 17.0, *) {
            self.onChange(of: value) { _, newValue in
                action(newValue)
            }
        } else {
            self.onChange(of: value) { newValue in
                action(newValue)
            }
        }
    }
}

// MARK: - Preview de Xcode

#Preview {
    NavigationStack {
        CameraDemoView()
    }
}
