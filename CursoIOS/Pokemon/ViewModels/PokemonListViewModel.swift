//
//  PokemonListViewModel.swift
//  CursoIOS
//
//  ViewModel de la pantalla de listado de Pokémon (arquitectura MVVM).
//  Coordina la estrategia "Offline-First" a través de `PokemonRepository`:
//  1. Muestra inmediatamente los Pokémon guardados en Core Data (incluso sin conexión).
//  2. Sincroniza en segundo plano con PokéAPI y persiste cada nueva página descargada.
//  3. Gestiona búsqueda local, filtro de favoritos, vista cuadrícula/lista y estado de conectividad.
//

import Combine
import Foundation

/// Modos de presentación disponibles en el listado de Pokémon.
enum PokemonLayoutMode: String, CaseIterable, Identifiable {
    case grid = "Cuadrícula"
    case list = "Lista"

    var id: String { rawValue }

    /// Ícono SF Symbol para el botón alternador de la barra de navegación.
    var iconName: String {
        switch self {
        case .grid: return "square.grid.2x2"
        case .list: return "list.bullet"
        }
    }
}

/// Filtros rápidos disponibles en la barra superior de la Pokédex.
enum PokemonFilterOption: String, CaseIterable, Identifiable {
    case all = "Todos"
    case favorites = "Favoritos"

    var id: String { rawValue }
}

/// Controlador observable que alimenta a `PokemonListView`.
/// Usa `@MainActor` para asegurar que toda mutación de `@Published` ocurra en el hilo principal.
@MainActor
final class PokemonListViewModel: ObservableObject {

    // MARK: - Estado Publicado para SwiftUI

    /// Lista completa de Pokémon disponibles (sincronizados y persistidos en Core Data).
    @Published private(set) var pokemons: [PokemonListItem] = []

    /// Texto ingresado por el usuario en la barra `.searchable`.
    @Published var searchText: String = ""

    /// Filtro activo (`Todos` o `Favoritos`).
    @Published var selectedFilter: PokemonFilterOption = .all

    /// Diseño actual de la vista (`Cuadrícula` de 2 columnas o `Lista` compacta).
    @Published var layoutMode: PokemonLayoutMode = .grid

    /// Indica si se está realizando la primera carga sin datos locales previos.
    @Published private(set) var isLoadingInitial: Bool = false

    /// Indica si se está sincronizando en segundo plano mientras ya se muestran datos de Core Data.
    @Published private(set) var isSyncingInBackground: Bool = false

    /// Indica si ya finalizó al menos un intento de carga inicial (local o remoto).
    @Published private(set) var hasCompletedInitialLoad: Bool = false

    /// Indica si se está descargando una página adicional al hacer scroll (paginación infinita).
    @Published private(set) var isLoadingMore: Bool = false

    /// Indica si actualmente se están mostrando datos desde Core Data sin conexión a internet.
    @Published private(set) var isShowingOfflineData: Bool = false

    /// Fecha de la última sincronización exitosa guardada en Core Data.
    @Published private(set) var lastSyncDate: Date?

    /// IDs de Pokémon cuya ficha completa (`/pokemon/{id}`) ya está disponible sin conexión.
    @Published private(set) var cachedDetailIDs: Set<Int> = []

    /// Mensaje de error amigable cuando no hay datos en Core Data y falla la petición a PokéAPI.
    @Published private(set) var errorMessage: String?

    /// Total reportado por PokéAPI para saber cuántos Pokémon existen en total.
    @Published private(set) var totalCount: Int = 0

    /// Indica si aún quedan más páginas por descargar en PokéAPI.
    @Published private(set) var hasMorePages: Bool = true

    // MARK: - Dependencias y Control de Paginación

    /// Repositorio offline-first que coordina PokéAPI + Core Data.
    private let repository: PokemonRepositoryProtocol

    /// Monitor reactivo de conectividad de red (`NWPathMonitor`).
    private let networkMonitor: NetworkMonitor

    /// Cantidad de Pokémon solicitados por página.
    private let pageSize: Int = 30

    /// Desplazamiento actual (`offset`) para solicitar la siguiente página a PokéAPI.
    private var currentOffset: Int = 0

    /// Tarea activa de carga inicial o refresco gestionada por el ViewModel.
    private var firstPageTask: Task<Void, Never>?

    /// Identificador único de la solicitud activa para evitar condiciones de carrera.
    private var activeLoadRequestID: UUID?

    /// Indica si esta instancia usa datos estáticos precargados (por ejemplo, en `#Preview`).
    private let isPreviewMode: Bool

    /// Suscripciones Combine (por ejemplo, cambios de conectividad).
    private var cancellables: Set<AnyCancellable> = []

    // MARK: - Inicialización

    /// Inicializador estándar con inyección de dependencias.
    /// Permite inyectar `preloadedPokemons` para usar en `#Preview` sin tocar red ni disco.
    init(
        repository: PokemonRepositoryProtocol? = nil,
        networkMonitor: NetworkMonitor? = nil,
        preloadedPokemons: [PokemonListItem] = [],
        isOfflinePreview: Bool = false
    ) {
        self.repository = repository ?? PokemonRepository.shared
        self.networkMonitor = networkMonitor ?? NetworkMonitor.shared
        self.pokemons = preloadedPokemons
        self.isPreviewMode = !preloadedPokemons.isEmpty

        if !preloadedPokemons.isEmpty {
            self.currentOffset = preloadedPokemons.count
            self.totalCount = preloadedPokemons.count
            self.hasMorePages = false
            self.isLoadingInitial = false
            self.hasCompletedInitialLoad = true
            self.isShowingOfflineData = isOfflinePreview
            self.cachedDetailIDs = Set(preloadedPokemons.prefix(2).map(\.id))
        } else {
            self.isLoadingInitial = true
            self.hasCompletedInitialLoad = false
            observeConnectivityChanges()
        }
    }

    // MARK: - Lista Filtrada (Propiedad Derivada)

    /// Devuelve los Pokémon que coinciden con el filtro (`Todos`/`Favoritos`) y el texto de búsqueda.
    /// Soporta buscar por nombre (`"pika"`) o por número (`"25"` o `"#025"`).
    func filteredPokemons(favoriteIDs: Set<Int>) -> [PokemonListItem] {
        let baseList: [PokemonListItem]
        switch selectedFilter {
        case .all:
            baseList = pokemons
        case .favorites:
            baseList = pokemons.filter { favoriteIDs.contains($0.id) }
        }

        let trimmedQuery = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmedQuery.isEmpty else {
            return baseList
        }

        let normalizedQuery = trimmedQuery.replacingOccurrences(of: "#", with: "")

        return baseList.filter { item in
            item.name.lowercased().contains(normalizedQuery)
            || item.displayName.lowercased().contains(normalizedQuery)
            || String(item.id) == normalizedQuery
            || item.formattedNumber.lowercased().contains(trimmedQuery)
        }
    }

    /// Indica si el detalle completo de un Pokémon ya está persistido en Core Data.
    func isDetailCachedOffline(id: Int) -> Bool {
        cachedDetailIDs.contains(id)
    }

    // MARK: - Acciones Asíncronas (Carga Offline-First y Paginación)

    /// Inicia la carga inicial leyendo primero Core Data y luego sincronizando con PokéAPI.
    func loadInitialIfNeeded() {
        guard !isPreviewMode else { return }

        if hasCompletedInitialLoad {
            // Al volver desde la pantalla de detalle, actualizamos los badges de fichas cacheadas.
            Task { [weak self] in
                await self?.refreshCachedMetadataOnly()
            }
            return
        }

        guard pokemons.isEmpty, firstPageTask == nil else { return }
        startInitialLoad()
    }

    /// Fuerza una sincronización con PokéAPI (pull-to-refresh o botón Reintentar).
    /// Si no hay internet pero ya existen datos en Core Data, conserva el catálogo local y muestra aviso offline.
    func refresh() async {
        guard !isPreviewMode else { return }
        firstPageTask?.cancel()
        let task = startRemoteSync(showFullScreenLoader: pokemons.isEmpty)
        await task.value
    }

    /// Carga la siguiente página automáticamente cuando el usuario se acerca al final del listado.
    func loadNextPageIfNeeded(currentItem: PokemonListItem) async {
        guard !isPreviewMode,
              selectedFilter == .all,
              searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              hasMorePages,
              !isLoadingInitial,
              !isLoadingMore else {
            return
        }

        let thresholdIndex = max(pokemons.count - 4, 0)
        guard let itemIndex = pokemons.firstIndex(where: { $0.id == currentItem.id }),
              itemIndex >= thresholdIndex else {
            return
        }

        await fetchNextPage()
    }

    // MARK: - Observación de Conectividad

    private func observeConnectivityChanges() {
        networkMonitor.$isConnected
            .dropFirst()
            .removeDuplicates()
            .sink { [weak self] isConnected in
                guard let self else { return }
                if !isConnected {
                    if !self.pokemons.isEmpty {
                        self.isShowingOfflineData = true
                    }
                } else if self.isShowingOfflineData || (self.pokemons.isEmpty && self.errorMessage != nil) {
                    // Al recuperar internet, sincronizamos automáticamente en segundo plano.
                    Task { [weak self] in
                        await self?.refresh()
                    }
                }
            }
            .store(in: &cancellables)
    }

    // MARK: - Métodos Privados de Sincronización

    /// Fase inicial offline-first: lee Core Data al instante y luego intenta actualizar desde PokéAPI.
    @discardableResult
    private func startInitialLoad() -> Task<Void, Never> {
        let requestID = UUID()
        activeLoadRequestID = requestID
        isLoadingInitial = true
        errorMessage = nil

        let task = Task { [weak self] in
            guard let self else { return }
            await self.performInitialOfflineFirstLoad(requestID: requestID)
        }
        firstPageTask = task
        return task
    }

    private func performInitialOfflineFirstLoad(requestID: UUID) async {
        defer {
            if activeLoadRequestID == requestID {
                isLoadingInitial = false
                isSyncingInBackground = false
                firstPageTask = nil
            }
        }

        // 1. Leemos primero el catálogo persistido en Core Data para respuesta instantánea.
        let cached = await repository.loadCachedCatalog()
        guard activeLoadRequestID == requestID else { return }

        if !cached.items.isEmpty {
            applyCatalog(cached, hasMoreOverride: nil)
            isLoadingInitial = false
            hasCompletedInitialLoad = true
            errorMessage = nil

            // Si ya sabemos que no hay conexión, mostramos los datos locales de inmediato sin esperar timeout.
            if !networkMonitor.isConnected {
                isShowingOfflineData = true
                return
            }

            // Si hay conexión, refrescamos la primera página en segundo plano para mantener Core Data al día.
            isSyncingInBackground = true
            await syncFirstPageWithFallback(requestID: requestID)
        } else {
            // Core Data aún está vacío (primera apertura): necesitamos descargar de PokéAPI.
            await syncFirstPageWithFallback(requestID: requestID)
        }
    }

    /// Crea y registra la tarea de sincronización remota explícita (pull-to-refresh o reintento).
    @discardableResult
    private func startRemoteSync(showFullScreenLoader: Bool) -> Task<Void, Never> {
        let requestID = UUID()
        activeLoadRequestID = requestID

        if showFullScreenLoader {
            isLoadingInitial = true
        } else {
            isSyncingInBackground = true
        }
        errorMessage = nil

        let task = Task { [weak self] in
            guard let self else { return }
            defer {
                if self.activeLoadRequestID == requestID {
                    self.isLoadingInitial = false
                    self.isSyncingInBackground = false
                    self.firstPageTask = nil
                }
            }
            await self.syncFirstPageWithFallback(requestID: requestID)
        }
        firstPageTask = task
        return task
    }

    /// Descarga la página 0 desde PokéAPI, la guarda en Core Data y cae con gracia al caché local si falla la red.
    private func syncFirstPageWithFallback(requestID: UUID) async {
        do {
            let syncResult = try await repository.syncPokemonPage(limit: pageSize, offset: 0)
            guard activeLoadRequestID == requestID else { return }

            applyCatalog(
                syncResult.catalog,
                hasMoreOverride: syncResult.catalog.items.count < syncResult.catalog.totalCount
            )
            isShowingOfflineData = false
            errorMessage = nil
            hasCompletedInitialLoad = true
        } catch is CancellationError {
            guard activeLoadRequestID == requestID, !Task.isCancelled else { return }
            await handleSyncFailure(
                message: "La conexión fue interrumpida. Intenta nuevamente.",
                requestID: requestID
            )
        } catch {
            guard activeLoadRequestID == requestID else { return }
            if (error as NSError).code == NSURLErrorCancelled && Task.isCancelled {
                return
            }
            await handleSyncFailure(
                message: error.localizedDescription,
                requestID: requestID
            )
        }
    }

    /// Si existe información local en Core Data, se mantiene visible en modo offline; si no, se muestra error.
    private func handleSyncFailure(message: String, requestID: UUID) async {
        if pokemons.isEmpty {
            let cached = await repository.loadCachedCatalog()
            guard activeLoadRequestID == requestID else { return }

            if !cached.items.isEmpty {
                applyCatalog(cached, hasMoreOverride: nil)
                isShowingOfflineData = true
                errorMessage = nil
                hasCompletedInitialLoad = true
                return
            }
            errorMessage = message
        } else {
            isShowingOfflineData = true
            errorMessage = nil
        }
        hasCompletedInitialLoad = true
    }

    /// Descarga la siguiente página desde PokéAPI y la persiste automáticamente en Core Data.
    private func fetchNextPage() async {
        guard networkMonitor.isConnected else {
            isShowingOfflineData = true
            return
        }

        isLoadingMore = true
        defer { isLoadingMore = false }

        do {
            let syncResult = try await repository.syncPokemonPage(limit: pageSize, offset: currentOffset)
            applyCatalog(syncResult.catalog, hasMoreOverride: syncResult.hasMorePages)
            isShowingOfflineData = false
        } catch is CancellationError {
            // Ignoramos cancelaciones controladas.
        } catch {
            if (error as NSError).code != NSURLErrorCancelled {
                isShowingOfflineData = true
                if pokemons.isEmpty {
                    errorMessage = error.localizedDescription
                }
            }
        }
    }

    /// Refresca solo la lista de IDs con ficha detallada guardada (útil al volver de `PokemonDetailView`).
    private func refreshCachedMetadataOnly() async {
        let cached = await repository.loadCachedCatalog()
        cachedDetailIDs = cached.cachedDetailIDs
        if let syncDate = cached.lastSyncDate {
            lastSyncDate = syncDate
        }
    }

    /// Aplica en memoria una instantánea del catálogo leída desde Core Data.
    private func applyCatalog(_ catalog: CachedPokemonCatalog, hasMoreOverride: Bool?) {
        pokemons = catalog.items
        currentOffset = catalog.items.count
        totalCount = catalog.totalCount
        lastSyncDate = catalog.lastSyncDate
        cachedDetailIDs = catalog.cachedDetailIDs
        hasMorePages = hasMoreOverride ?? (catalog.totalCount == 0 || catalog.items.count < catalog.totalCount)
    }
}
