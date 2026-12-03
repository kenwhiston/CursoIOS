//
//  PersistenceController.swift
//  CursoIOS
//
//  Configura y administra la pila (stack) de Core Data mediante `NSPersistentContainer`.
//  Provee:
//  - `shared`: almacén SQLite persistente en disco para producción y uso sin conexión.
//  - `preview`: almacén efímero en memoria (`/dev/null`) para `#Preview` y pruebas aisladas.
//

import CoreData
import Foundation

/// Controlador central de la pila de Core Data de la aplicación.
nonisolated final class PersistenceController: @unchecked Sendable {

    /// Instancia compartida persistida en SQLite dentro del contenedor de la app.
    static let shared = PersistenceController()

    /// Instancia en memoria precargada con datos de ejemplo para `#Preview` en Xcode.
    static let preview: PersistenceController = {
        let controller = PersistenceController(inMemory: true)
        let context = controller.container.viewContext

        for item in PokemonListItem.sampleList {
            let entity = CDPokemon(context: context)
            entity.id = Int64(item.id)
            entity.name = item.name
            entity.url = item.url
            entity.hasDetail = false
            entity.hasSpecies = false
            entity.isLegendary = false
            entity.isMythical = false
            entity.updatedAt = Date()
        }

        let metadata = CDCatalogMetadata(context: context)
        metadata.key = "pokemon_catalog"
        metadata.totalCount = Int64(PokemonListItem.sampleList.count)
        metadata.lastSyncDate = Date()

        try? context.save()
        return controller
    }()

    /// Contenedor de Core Data que vincula el modelo (`PokemonDataModel.xcdatamodeld`),
    /// el coordinador SQLite y el contexto principal (`viewContext`).
    let container: NSPersistentContainer

    /// Inicializa el contenedor de Core Data en disco (`inMemory = false`) o en memoria (`inMemory = true`).
    init(inMemory: Bool = false) {
        container = NSPersistentContainer(name: "PokemonDataModel")

        if inMemory {
            // Al apuntar a `/dev/null`, Core Data opera 100% en memoria sin tocar el disco.
            container.persistentStoreDescriptions.first?.url = URL(fileURLWithPath: "/dev/null")
        } else if let description = container.persistentStoreDescriptions.first {
            // Activamos migración ligera automática para facilitar futuras evoluciones del esquema.
            description.shouldMigrateStoreAutomatically = true
            description.shouldInferMappingModelAutomatically = true
        }

        container.loadPersistentStores { storeDescription, error in
            if let error = error as NSError? {
                // Si el almacén local estuviera corrupto, evitamos un crash fatal y registramos el diagnóstico.
                assertionFailure("Error al cargar Core Data (\(storeDescription)): \(error), \(error.userInfo)")
            }
        }

        // El contexto principal recibe automáticamente los cambios guardados en contextos de fondo.
        container.viewContext.automaticallyMergesChangesFromParent = true
        // En caso de colisión por clave única (`id` o `key`), prevalecen los valores nuevos de memoria.
        container.viewContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
    }

    /// Crea un contexto de fondo configurado para operaciones de escritura/lectura sin bloquear la UI.
    func newBackgroundContext() -> NSManagedObjectContext {
        let context = container.newBackgroundContext()
        context.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
        context.automaticallyMergesChangesFromParent = true
        return context
    }
}
