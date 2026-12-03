//
//  CDCatalogMetadata+CoreDataClass.swift
//  CursoIOS
//
//  Entidad Core Data que guarda metadatos globales del catálogo de PokéAPI,
//  como la cantidad total reportada por el servidor (`count`) y la fecha de la última sincronización.
//

import CoreData
import Foundation

/// Entidad persistente para metadatos de sincronización del catálogo de Pokémon.
@objc(CDCatalogMetadata)
nonisolated final class CDCatalogMetadata: NSManagedObject {

    /// Clave única del registro de metadatos (por defecto `"pokemon_catalog"`).
    @NSManaged var key: String
    /// Total de Pokémon existentes reportados por PokéAPI (`PokemonListResponse.count`).
    @NSManaged var totalCount: Int64
    /// Fecha y hora de la última sincronización exitosa contra la API.
    @NSManaged var lastSyncDate: Date?
}

extension CDCatalogMetadata {
    /// Solicitud tipada de Core Data para consultar `CDCatalogMetadata`.
    @nonobjc nonisolated class func fetchRequest() -> NSFetchRequest<CDCatalogMetadata> {
        NSFetchRequest<CDCatalogMetadata>(entityName: "CDCatalogMetadata")
    }
}
