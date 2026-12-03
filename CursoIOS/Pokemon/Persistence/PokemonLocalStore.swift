//
//  PokemonLocalStore.swift
//  CursoIOS
//
//  Capa de acceso a datos locales (DAO / Local Data Source) sobre Core Data.
//  Encapsula todas las operaciones CRUD de lectura y escritura en contextos de fondo
//  (`NSManagedObjectContext.perform`), manteniendo los ViewModels y vistas completamente
//  desacoplados de `NSManagedObject`.
//

import CoreData
import Foundation

/// Instantánea del catálogo de Pokémon almacenado localmente en Core Data.
nonisolated struct CachedPokemonCatalog: Sendable {
    /// Lista ordenada de Pokémon persistidos.
    let items: [PokemonListItem]
    /// Total de Pokémon reportado en la última sincronización con PokéAPI.
    let totalCount: Int
    /// Fecha de la última sincronización exitosa.
    let lastSyncDate: Date?
    /// Conjunto de IDs que ya cuentan con su ficha detallada guardada offline.
    let cachedDetailIDs: Set<Int>
}

/// Instantánea del detalle y especie de un Pokémon recuperados desde Core Data.
nonisolated struct CachedPokemonDetailBundle: Sendable {
    let detail: PokemonDetail?
    let species: PokemonSpecies?
    let updatedAt: Date?
}

/// Contrato del almacén local de Pokémon para facilitar inyección de dependencias y pruebas.
nonisolated protocol PokemonLocalStoreProtocol: Sendable {
    /// Recupera todo el catálogo guardado en Core Data ordenado por ID ascendente.
    func fetchCatalog() async -> CachedPokemonCatalog
    /// Inserta o actualiza (upsert) una página del listado de Pokémon y actualiza los metadatos globales.
    func savePokemonList(_ items: [PokemonListItem], totalCount: Int) async
    /// Recupera el detalle y especie guardados localmente para un Pokémon específico.
    func fetchDetailBundle(id: Int) async -> CachedPokemonDetailBundle
    /// Guarda o actualiza el detalle completo (`/pokemon/{id}`) de un Pokémon en Core Data.
    func savePokemonDetail(_ detail: PokemonDetail) async
    /// Guarda o actualiza la información de especie (`/pokemon-species/{id}`) en Core Data.
    func savePokemonSpecies(_ species: PokemonSpecies, forPokemonID id: Int) async
    /// Recupera los bytes de imagen (normal o shiny) almacenados en Core Data para un Pokémon.
    func fetchArtworkData(forPokemonID id: Int, isShiny: Bool) async -> Data?
    /// Persiste los bytes de imagen descargados para permitir su visualización sin conexión.
    func saveArtworkData(_ data: Data, forPokemonID id: Int, isShiny: Bool) async
}

/// Implementación de `PokemonLocalStoreProtocol` respaldada por Core Data (`PersistenceController`).
nonisolated final class PokemonLocalStore: PokemonLocalStoreProtocol, @unchecked Sendable {

    /// Instancia compartida conectada a `PersistenceController.shared`.
    static let shared = PokemonLocalStore()

    private let persistenceController: PersistenceController
    private let catalogMetadataKey = "pokemon_catalog"

    init(persistenceController: PersistenceController = .shared) {
        self.persistenceController = persistenceController
    }

    // MARK: - Lectura del Catálogo

    func fetchCatalog() async -> CachedPokemonCatalog {
        let context = persistenceController.newBackgroundContext()

        return await context.perform {
            let pokemonRequest = CDPokemon.fetchRequest()
            pokemonRequest.sortDescriptors = [NSSortDescriptor(key: "id", ascending: true)]

            let entities = (try? context.fetch(pokemonRequest)) ?? []
            let items = entities.map { $0.toListItem() }
            let detailIDs = Set(entities.filter(\.hasDetail).map { Int($0.id) })

            let metadataRequest = CDCatalogMetadata.fetchRequest()
            metadataRequest.predicate = NSPredicate(format: "key == %@", self.catalogMetadataKey)
            metadataRequest.fetchLimit = 1
            let metadata = try? context.fetch(metadataRequest).first

            let storedTotal = Int(metadata?.totalCount ?? 0)
            let effectiveTotal = max(storedTotal, items.count)

            return CachedPokemonCatalog(
                items: items,
                totalCount: effectiveTotal,
                lastSyncDate: metadata?.lastSyncDate,
                cachedDetailIDs: detailIDs
            )
        }
    }

    // MARK: - Guardado (Upsert) del Listado

    func savePokemonList(_ items: [PokemonListItem], totalCount: Int) async {
        let context = persistenceController.newBackgroundContext()
        let now = Date()

        await context.perform {
            let ids = items.map { Int64($0.id) }
            let existingByID = self.fetchPokemonEntities(ids: ids, in: context)

            for item in items {
                let entityID = Int64(item.id)
                let entity = existingByID[entityID] ?? CDPokemon(context: context)
                entity.id = entityID
                entity.name = item.name
                entity.url = item.url
                entity.updatedAt = now
            }

            // Actualizamos los metadatos globales del catálogo.
            let metadata = self.fetchOrCreateMetadata(in: context)
            if totalCount > 0 {
                metadata.totalCount = Int64(totalCount)
            }
            metadata.lastSyncDate = now

            self.saveIfNeeded(context)
        }
    }

    // MARK: - Lectura y Guardado de Detalle / Especie

    func fetchDetailBundle(id: Int) async -> CachedPokemonDetailBundle {
        let context = persistenceController.newBackgroundContext()

        return await context.perform {
            guard let entity = self.fetchPokemonEntity(id: Int64(id), in: context) else {
                return CachedPokemonDetailBundle(detail: nil, species: nil, updatedAt: nil)
            }

            let decoder = JSONDecoder()
            let detail: PokemonDetail? = entity.detailPayload.flatMap {
                try? decoder.decode(PokemonDetail.self, from: $0)
            }
            let species: PokemonSpecies? = entity.speciesPayload.flatMap {
                try? decoder.decode(PokemonSpecies.self, from: $0)
            }

            return CachedPokemonDetailBundle(
                detail: detail,
                species: species,
                updatedAt: entity.updatedAt
            )
        }
    }

    func savePokemonDetail(_ detail: PokemonDetail) async {
        let context = persistenceController.newBackgroundContext()
        let now = Date()

        await context.perform {
            let entityID = Int64(detail.id)
            let entity = self.fetchPokemonEntity(id: entityID, in: context) ?? CDPokemon(context: context)

            entity.id = entityID
            entity.name = detail.name
            if entity.url.isEmpty {
                entity.url = "https://pokeapi.co/api/v2/pokemon/\(detail.id)/"
            }

            // Guardamos atributos escalares consultables directamente en Core Data.
            entity.height = Int64(detail.height)
            entity.weight = Int64(detail.weight)
            entity.baseExperience = Int64(detail.baseExperience ?? 0)
            entity.primaryType = detail.primaryTypeName
            entity.hasDetail = true
            entity.updatedAt = now

            // Serializamos el detalle completo para reconstruir tipos, stats, habilidades y sprites sin pérdida.
            let encoder = JSONEncoder()
            if let encoded = try? encoder.encode(detail) {
                entity.detailPayload = encoded
            }

            self.saveIfNeeded(context)
        }
    }

    func savePokemonSpecies(_ species: PokemonSpecies, forPokemonID id: Int) async {
        let context = persistenceController.newBackgroundContext()
        let now = Date()

        await context.perform {
            let entityID = Int64(id)
            let entity = self.fetchPokemonEntity(id: entityID, in: context) ?? CDPokemon(context: context)

            entity.id = entityID
            if entity.url.isEmpty {
                entity.url = "https://pokeapi.co/api/v2/pokemon/\(id)/"
            }

            entity.isLegendary = species.isLegendary
            entity.isMythical = species.isMythical
            entity.localizedDescriptionText = species.localizedDescription
            entity.localizedGenus = species.localizedGenus
            entity.localizedHabitat = species.localizedHabitat
            entity.hasSpecies = true
            entity.updatedAt = now

            let encoder = JSONEncoder()
            if let encoded = try? encoder.encode(species) {
                entity.speciesPayload = encoded
            }

            self.saveIfNeeded(context)
        }
    }

    // MARK: - Caché de Imágenes en Core Data

    func fetchArtworkData(forPokemonID id: Int, isShiny: Bool) async -> Data? {
        let context = persistenceController.newBackgroundContext()

        return await context.perform {
            guard let entity = self.fetchPokemonEntity(id: Int64(id), in: context) else {
                return nil
            }
            return isShiny ? entity.shinyArtworkImageData : entity.artworkImageData
        }
    }

    func saveArtworkData(_ data: Data, forPokemonID id: Int, isShiny: Bool) async {
        let context = persistenceController.newBackgroundContext()

        await context.perform {
            guard let entity = self.fetchPokemonEntity(id: Int64(id), in: context) else {
                return
            }

            if isShiny {
                entity.shinyArtworkImageData = data
            } else {
                entity.artworkImageData = data
            }

            self.saveIfNeeded(context)
        }
    }

    // MARK: - Helpers Privados de Core Data

    private func fetchPokemonEntity(id: Int64, in context: NSManagedObjectContext) -> CDPokemon? {
        let request = CDPokemon.fetchRequest()
        request.predicate = NSPredicate(format: "id == %lld", id)
        request.fetchLimit = 1
        return try? context.fetch(request).first
    }

    private func fetchPokemonEntities(ids: [Int64], in context: NSManagedObjectContext) -> [Int64: CDPokemon] {
        guard !ids.isEmpty else { return [:] }
        let request = CDPokemon.fetchRequest()
        request.predicate = NSPredicate(format: "id IN %@", ids)
        let fetched = (try? context.fetch(request)) ?? []
        return Dictionary(uniqueKeysWithValues: fetched.map { ($0.id, $0) })
    }

    private func fetchOrCreateMetadata(in context: NSManagedObjectContext) -> CDCatalogMetadata {
        let request = CDCatalogMetadata.fetchRequest()
        request.predicate = NSPredicate(format: "key == %@", catalogMetadataKey)
        request.fetchLimit = 1

        if let existing = try? context.fetch(request).first {
            return existing
        }

        let created = CDCatalogMetadata(context: context)
        created.key = catalogMetadataKey
        return created
    }

    private func saveIfNeeded(_ context: NSManagedObjectContext) {
        guard context.hasChanges else { return }
        do {
            try context.save()
        } catch {
            context.rollback()
            assertionFailure("Error guardando cambios en Core Data: \(error)")
        }
    }
}
