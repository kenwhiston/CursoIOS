//
//  PokemonDetailViewModel.swift
//  CursoIOS
//
//  ViewModel de la pantalla de detalle de un Pokémon con soporte offline mediante Core Data.
//  - Consulta primero el detalle y la especie guardados localmente en Core Data (`PokemonRepository`).
//  - Si ya existen en caché local, se muestran al instante (incluso en modo avión).
//  - Si hay conexión a internet, descarga o actualiza en paralelo (`/pokemon/{id}` y `/pokemon-species/{id}`)
//    usando `async let` y guarda el resultado en Core Data.
//

import Combine
import Foundation

/// Pestañas disponibles dentro de la ficha de detalle del Pokémon.
enum PokemonDetailTab: String, CaseIterable, Identifiable {
    case about = "Acerca de"
    case stats = "Estadísticas"
    case abilities = "Habilidades"

    var id: String { rawValue }
}

/// Controlador observable del estado de `PokemonDetailView`.
@MainActor
final class PokemonDetailViewModel: ObservableObject {

    // MARK: - Estado Publicado

    /// Información básica recibida desde el listado (disponible de inmediato al navegar).
    let listItem: PokemonListItem

    /// Detalle completo obtenido desde Core Data o `GET /api/v2/pokemon/{id}`.
    @Published private(set) var detail: PokemonDetail?

    /// Información narrativa obtenida desde Core Data o `GET /api/v2/pokemon-species/{id}`.
    @Published private(set) var species: PokemonSpecies?

    /// Indica si se está cargando el detalle sin datos locales previos.
    @Published private(set) var isLoading: Bool = false

    /// Indica si ya concluyó al menos un intento de carga del detalle.
    @Published private(set) var hasCompletedInitialLoad: Bool = false

    /// Indica si los datos mostrados provienen de Core Data sin conexión activa a internet.
    @Published private(set) var isShowingOfflineData: Bool = false

    /// Fecha de la última actualización local guardada para este Pokémon.
    @Published private(set) var lastUpdatedAt: Date?

    /// Mensaje de error cuando el Pokémon no está en caché local y falla la red.
    @Published private(set) var errorMessage: String?

    /// Pestaña seleccionada actualmente en el selector animado (`Acerca de`, `Estadísticas`, `Habilidades`).
    @Published var selectedTab: PokemonDetailTab = .about

    /// Controla si se muestra la versión Shiny (variocolor) del Pokémon con animación 3D.
    @Published var isShowingShiny: Bool = false

    // MARK: - Dependencias

    private let repository: PokemonRepositoryProtocol
    private let networkMonitor: NetworkMonitor
    private let isPreviewMode: Bool
    private var loadTask: Task<Void, Never>?
    private var activeRequestID: UUID?

    // MARK: - Inicialización

    /// Inicializa el ViewModel con el ítem del listado y permite inyectar datos precargados para `#Preview`.
    init(
        listItem: PokemonListItem,
        repository: PokemonRepositoryProtocol? = nil,
        networkMonitor: NetworkMonitor? = nil,
        preloadedDetail: PokemonDetail? = nil,
        preloadedSpecies: PokemonSpecies? = nil,
        isOfflinePreview: Bool = false
    ) {
        self.listItem = listItem
        self.repository = repository ?? PokemonRepository.shared
        self.networkMonitor = networkMonitor ?? NetworkMonitor.shared
        self.detail = preloadedDetail
        self.species = preloadedSpecies
        self.isPreviewMode = (preloadedDetail != nil)
        self.isLoading = (preloadedDetail == nil)
        self.hasCompletedInitialLoad = (preloadedDetail != nil)
        self.isShowingOfflineData = isOfflinePreview
    }

    // MARK: - Propiedades Computadas para la UI

    /// Tema visual derivado del tipo principal del Pokémon (usa "normal" mientras carga).
    var primaryTheme: PokemonTypeTheme {
        PokemonTypeTheme.theme(for: detail?.primaryTypeName ?? "normal")
    }

    /// URL de la imagen que debe mostrarse según el modo Normal o Shiny activo.
    var displayedArtworkURL: URL? {
        if isShowingShiny {
            return detail?.shinyArtworkURL ?? listItem.artworkURL
        }
        return detail?.officialArtworkURL ?? listItem.artworkURL
    }

    // MARK: - Carga Offline-First y Concurrencia con `async let`

    /// Carga el detalle priorizando Core Data para visualización inmediata/offline y sincronizando con PokéAPI.
    func loadDetailIfNeeded() {
        guard !isPreviewMode, detail == nil, !hasCompletedInitialLoad, loadTask == nil else { return }
        startFetch(forceRemoteOnly: false)
    }

    /// Reintenta la descarga completa desde PokéAPI (útil cuando el usuario recupera conexión).
    func retry() async {
        guard !isPreviewMode else { return }
        loadTask?.cancel()
        let task = startFetch(forceRemoteOnly: true)
        await task.value
    }

    @discardableResult
    private func startFetch(forceRemoteOnly: Bool) -> Task<Void, Never> {
        let requestID = UUID()
        activeRequestID = requestID
        if detail == nil {
            isLoading = true
        }
        errorMessage = nil

        let task = Task { [weak self] in
            guard let self else { return }
            await self.fetchAllData(requestID: requestID, forceRemoteOnly: forceRemoteOnly)
        }
        loadTask = task
        return task
    }

    private func fetchAllData(requestID: UUID, forceRemoteOnly: Bool) async {
        defer {
            if activeRequestID == requestID {
                isLoading = false
                loadTask = nil
            }
        }

        // 1. Consultamos Core Data primero para pintar al instante si ya fue visitado anteriormente.
        if !forceRemoteOnly {
            let cached = await repository.loadCachedDetail(id: listItem.id)
            guard activeRequestID == requestID else { return }

            if let cachedDetail = cached.detail {
                self.detail = cachedDetail
                self.species = cached.species
                self.lastUpdatedAt = cached.updatedAt
                self.isLoading = false
                self.hasCompletedInitialLoad = true
                self.errorMessage = nil

                // Si no hay conexión, nos quedamos directamente con la ficha persistida en Core Data.
                if !networkMonitor.isConnected {
                    self.isShowingOfflineData = true
                    return
                }
            }
        }

        // 2. Si no hay conexión y tampoco había caché, informamos claramente al usuario.
        if !networkMonitor.isConnected && detail == nil {
            self.isShowingOfflineData = true
            self.errorMessage = "Sin conexión a internet. Este Pokémon aún no está guardado en Core Data; conéctate una vez para descargarlo y poder verlo sin conexión."
            self.hasCompletedInitialLoad = true
            return
        }

        // 3. Descargamos desde PokéAPI y persistimos automáticamente en Core Data.
        do {
            let freshBundle = try await repository.fetchAndCacheDetail(id: listItem.id)
            guard activeRequestID == requestID else { return }

            self.detail = freshBundle.detail
            self.species = freshBundle.species
            self.lastUpdatedAt = freshBundle.updatedAt
            self.isShowingOfflineData = false
            self.errorMessage = nil
            self.hasCompletedInitialLoad = true
        } catch is CancellationError {
            guard activeRequestID == requestID, !Task.isCancelled else { return }
            if self.detail == nil {
                self.errorMessage = "La conexión fue interrumpida. Intenta nuevamente."
            } else {
                self.isShowingOfflineData = true
            }
            self.hasCompletedInitialLoad = true
        } catch {
            guard activeRequestID == requestID else { return }
            if (error as NSError).code == NSURLErrorCancelled && Task.isCancelled {
                return
            }

            if self.detail != nil {
                // Conservamos la ficha local de Core Data si falla la actualización silenciosa.
                self.isShowingOfflineData = true
                self.errorMessage = nil
            } else {
                self.isShowingOfflineData = !networkMonitor.isConnected
                self.errorMessage = error.localizedDescription
            }
            self.hasCompletedInitialLoad = true
        }
    }
}
