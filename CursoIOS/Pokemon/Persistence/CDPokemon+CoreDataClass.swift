//
//  CDPokemon+CoreDataClass.swift
//  CursoIOS
//
//  Entidad Core Data (`NSManagedObject`) que persiste en SQLite local los datos de cada Pokémon
//  descargados desde PokéAPI: información del listado, detalle completo, especie e imágenes.
//  Se declara `nonisolated` para poder operar de forma segura en contextos en segundo plano
//  (`performBackgroundTask`) sin conflictos con `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`.
//

import CoreData
import Foundation

/// Entidad persistente que representa un Pokémon almacenado localmente en Core Data.
@objc(CDPokemon)
nonisolated final class CDPokemon: NSManagedObject {

    // MARK: - Atributos del Listado

    /// Identificador único del Pokémon en la Pokédex (clave de unicidad en Core Data).
    @NSManaged var id: Int64
    /// Nombre técnico tal como llega de PokéAPI (en minúsculas).
    @NSManaged var name: String
    /// URL del recurso en PokéAPI.
    @NSManaged var url: String

    // MARK: - Atributos Consultables del Detalle y Especie

    /// Altura en decímetros (valor de PokéAPI).
    @NSManaged var height: Int64
    /// Peso en hectogramos (valor de PokéAPI).
    @NSManaged var weight: Int64
    /// Experiencia base otorgada.
    @NSManaged var baseExperience: Int64
    /// Tipo elemental principal (útil para filtros, búsquedas o inspección directa en SQLite).
    @NSManaged var primaryType: String?
    /// Indica si es un Pokémon Legendario.
    @NSManaged var isLegendary: Bool
    /// Indica si es un Pokémon Singular (Mythical).
    @NSManaged var isMythical: Bool
    /// Descripción localizada en español (o inglés como respaldo).
    @NSManaged var localizedDescriptionText: String?
    /// Categoría localizada (ejemplo: `"Pokémon Ratón"`).
    @NSManaged var localizedGenus: String?
    /// Hábitat traducido al español.
    @NSManaged var localizedHabitat: String?

    // MARK: - Banderas de Disponibilidad Offline y Payloads Completos

    /// Indica si la ficha completa (`/pokemon/{id}`) ya fue descargada y guardada localmente.
    @NSManaged var hasDetail: Bool
    /// Indica si los datos de especie (`/pokemon-species/{id}`) ya fueron guardados localmente.
    @NSManaged var hasSpecies: Bool
    /// Representación JSON serializada de `PokemonDetail` (preserva tipos, stats, habilidades y sprites).
    @NSManaged var detailPayload: Data?
    /// Representación JSON serializada de `PokemonSpecies`.
    @NSManaged var speciesPayload: Data?

    // MARK: - Caché Binaria de Imágenes (con External Storage en Core Data)

    /// Bytes PNG del arte oficial normal (almacenados con `allowsExternalBinaryDataStorage`).
    @NSManaged var artworkImageData: Data?
    /// Bytes PNG del arte oficial Shiny (variocolor).
    @NSManaged var shinyArtworkImageData: Data?

    /// Fecha de última actualización de este registro local.
    @NSManaged var updatedAt: Date
}

extension CDPokemon {
    /// Solicitud tipada de Core Data para consultar registros de `CDPokemon`.
    @nonobjc nonisolated class func fetchRequest() -> NSFetchRequest<CDPokemon> {
        NSFetchRequest<CDPokemon>(entityName: "CDPokemon")
    }

    /// Convierte esta entidad administrada de Core Data al modelo de dominio `PokemonListItem`.
    nonisolated func toListItem() -> PokemonListItem {
        PokemonListItem(name: name, url: url)
    }
}
