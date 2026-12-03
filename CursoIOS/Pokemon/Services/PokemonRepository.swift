//
//  PokemonRepository.swift
//  CursoIOS
//
//  Implementa el patrón Repository con estrategia "Offline-First" (Caché local + Red):
//  - Lee primero los datos persistidos en Core Data (`PokemonLocalStore`) para mostrar contenido al instante
//    e incluso sin conexión a internet.
//  - Sincroniza con PokéAPI (`PokemonService`) cuando hay conectividad y actualiza Core Data automáticamente.
//

import Foundation

/// Resultado de sincronizar una página del catálogo contra PokéAPI y persistirla en Core Data.
nonisolated struct PokemonPageSyncResult: Sendable {
    /// Catálogo consolidado leído desde Core Data tras guardar la nueva página.
    let catalog: CachedPokemonCatalog
    /// Cantidad de elementos recibidos en esta respuesta remota.
    let fetchedCount: Int
    /// Indica si PokéAPI reportó que existen más páginas disponibles.
    let hasMorePages: Bool
}

/// Contrato del repositorio de Pokémon que combina fuente remota (API) y fuente local (Core Data).
protocol PokemonRepositoryProtocol {
    /// Lee inmediatamente el catálogo guardado en Core Data (no realiza llamadas de red).
    func loadCachedCatalog() async -> CachedPokemonCatalog
    /// Descarga una página desde PokéAPI, la persiste en Core Data y devuelve el catálogo actualizado.
    func syncPokemonPage(limit: Int, offset: Int) async throws -> PokemonPageSyncResult
    /// Lee inmediatamente el detalle y especie guardados en Core Data para un Pokémon.
    func loadCachedDetail(id: Int) async -> CachedPokemonDetailBundle
    /// Descarga en paralelo el detalle y la especie desde PokéAPI y los persiste en Core Data.
    func fetchAndCacheDetail(id: Int) async throws -> CachedPokemonDetailBundle
}

/// Implementación principal del repositorio que coordina `PokemonService` y `PokemonLocalStore`.
final class PokemonRepository: PokemonRepositoryProtocol {

    /// Instancia compartida usada por defecto en los ViewModels.
    static let shared = PokemonRepository()

    private let remoteService: PokemonServiceProtocol
    private let localStore: PokemonLocalStoreProtocol

    init(
        remoteService: PokemonServiceProtocol? = nil,
        localStore: PokemonLocalStoreProtocol? = nil
    ) {
        self.remoteService = remoteService ?? PokemonService.shared
        self.localStore = localStore ?? PokemonLocalStore.shared
    }

    // MARK: - Catálogo (Listado)

    func loadCachedCatalog() async -> CachedPokemonCatalog {
        await localStore.fetchCatalog()
    }

    func syncPokemonPage(limit: Int, offset: Int) async throws -> PokemonPageSyncResult {
        // 1. Consultamos la página solicitada en PokéAPI.
        let response = try await remoteService.fetchPokemonList(limit: limit, offset: offset)

        // 2. Persistimos inmediatamente los elementos recibidos y el total global en Core Data.
        await localStore.savePokemonList(response.results, totalCount: response.count)

        // 3. Leemos el catálogo consolidado desde Core Data para mantener consistencia con páginas previas.
        let catalog = await localStore.fetchCatalog()
        let hasMore = (response.next != nil) && (catalog.items.count < catalog.totalCount)

        return PokemonPageSyncResult(
            catalog: catalog,
            fetchedCount: response.results.count,
            hasMorePages: hasMore
        )
    }

    // MARK: - Detalle y Especie

    func loadCachedDetail(id: Int) async -> CachedPokemonDetailBundle {
        await localStore.fetchDetailBundle(id: id)
    }

    func fetchAndCacheDetail(id: Int) async throws -> CachedPokemonDetailBundle {
        let existingCache = await localStore.fetchDetailBundle(id: id)

        // Ejecutamos detalle y especie en paralelo usando concurrencia estructurada (`async let`).
        async let detailTask = remoteService.fetchPokemonDetail(id: id)
        // Algunas formas especiales en PokéAPI (IDs > 10000) no tienen endpoint `/pokemon-species/{id}`.
        async let speciesTask: PokemonSpecies? = try? remoteService.fetchPokemonSpecies(id: id)

        let (fetchedDetail, fetchedSpecies) = try await (detailTask, speciesTask)

        // Guardamos ambos resultados en Core Data para consultas futuras sin conexión.
        await localStore.savePokemonDetail(fetchedDetail)
        if let fetchedSpecies {
            await localStore.savePokemonSpecies(fetchedSpecies, forPokemonID: id)
        }

        return CachedPokemonDetailBundle(
            detail: fetchedDetail,
            species: fetchedSpecies ?? existingCache.species,
            updatedAt: Date()
        )
    }
}
