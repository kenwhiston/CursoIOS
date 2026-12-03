//
//  PokemonModel.swift
//  CursoIOS
//
//  Modelos de datos (DTOs) que mapean las respuestas JSON de la API pública PokéAPI:
//  https://pokeapi.co/api/v2/
//
//  Todos los modelos conforman `Decodable` para decodificar JSON automáticamente
//  con `JSONDecoder`, además de `Identifiable` y `Hashable` cuando se muestran en
//  listas o se pasan por navegación (`NavigationStack`).
//

import Foundation

// MARK: - 1. Respuesta del Listado Paginado (/api/v2/pokemon)

/// Representa la respuesta raíz del endpoint `GET /api/v2/pokemon?limit=20&offset=0`.
/// PokéAPI usa paginación basada en `limit` (cantidad por página) y `offset` (desplazamiento).
nonisolated struct PokemonListResponse: Codable, Sendable {
    /// Cantidad total de Pokémon disponibles en la API.
    let count: Int
    /// URL de la siguiente página (es `nil` cuando ya llegamos al final).
    let next: String?
    /// URL de la página anterior (es `nil` en la primera página).
    let previous: String?
    /// Arreglo con los elementos básicos de esta página (nombre y URL de detalle).
    let results: [PokemonListItem]
}

/// Representa un elemento resumido del listado de Pokémon.
/// Conforma `Identifiable` (requerido por `ForEach`) y `Hashable` (requerido por `NavigationLink(value:)`).
nonisolated struct PokemonListItem: Identifiable, Hashable, Codable, Sendable {
    /// Nombre del Pokémon tal como viene de la API en minúsculas (ejemplo: "bulbasaur", "mr-mime").
    let name: String
    /// URL completa hacia su detalle (ejemplo: "https://pokeapi.co/api/v2/pokemon/1/").
    let url: String

    /// Identificador numérico único extraído del segmento final de la `url`.
    /// Ejemplo: de `"https://pokeapi.co/api/v2/pokemon/25/"` extraemos `25`.
    var id: Int {
        let components = url.split(separator: "/").compactMap { Int($0) }
        return components.last ?? name.hashValue
    }

    /// Nombre formateado para mostrar en la UI (reemplaza guiones por espacios y capitaliza cada palabra).
    /// Ejemplo: `"mr-mime"` -> `"Mr Mime"`, `"pikachu"` -> `"Pikachu"`.
    var displayName: String {
        name
            .replacingOccurrences(of: "-", with: " ")
            .capitalized
    }

    /// Número de la Pokédex con relleno de ceros a 3 dígitos (ejemplo: `"#001"`, `"#025"`).
    var formattedNumber: String {
        String(format: "#%03d", id)
    }

    /// URL del arte oficial en alta resolución alojado en el repositorio oficial de sprites de PokéAPI.
    /// Esto nos permite mostrar imágenes nítidas en el listado sin tener que hacer 20 llamadas extra al detalle.
    var artworkURL: URL? {
        URL(string: "https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/other/official-artwork/\(id).png")
    }

    /// URL alternativa del sprite clásico en píxeles (útil como respaldo).
    var spriteURL: URL? {
        URL(string: "https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/\(id).png")
    }
}

// MARK: - 2. Respuesta del Detalle Completo (/api/v2/pokemon/{id})

/// Representa toda la información detallada de un Pokémon individual desde `GET /api/v2/pokemon/{id}`.
nonisolated struct PokemonDetail: Identifiable, Codable, Sendable {
    /// Número identificador único en la Pokédex.
    let id: Int
    /// Nombre técnico en minúsculas.
    let name: String
    /// Altura expresada en decímetros según la especificación de PokéAPI (10 dm = 1 m).
    let height: Int
    /// Peso expresado en hectogramos según la especificación de PokéAPI (10 hg = 1 kg).
    let weight: Int
    /// Experiencia base otorgada al derrotar a este Pokémon (puede ser opcional en algunos registros).
    let baseExperience: Int?
    /// Lista de tipos elementales del Pokémon (ejemplo: Eléctrico, Fuego/Volador).
    let types: [PokemonTypeSlot]
    /// Estadísticas base de combate (PS, Ataque, Defensa, Atq. Esp., Def. Esp., Velocidad).
    let stats: [PokemonStatSlot]
    /// Habilidades normales y ocultas del Pokémon.
    let abilities: [PokemonAbilitySlot]
    /// Conjunto de imágenes (sprites normales, shiny y arte oficial).
    let sprites: PokemonSprites

    /// Mapeo explícito entre las claves `snake_case` del JSON y propiedades `camelCase` de Swift.
    enum CodingKeys: String, CodingKey {
        case id
        case name
        case height
        case weight
        case baseExperience = "base_experience"
        case types
        case stats
        case abilities
        case sprites
    }

    /// Nombre listo para la interfaz de usuario.
    var displayName: String {
        name
            .replacingOccurrences(of: "-", with: " ")
            .capitalized
    }

    /// Número formateado estilo Pokédex (`#025`).
    var formattedNumber: String {
        String(format: "#%03d", id)
    }

    /// Altura convertida a metros con un decimal (ejemplo: `4` dm -> `"0.4 m"`).
    var heightInMeters: String {
        String(format: "%.1f m", Double(height) / 10.0)
    }

    /// Peso convertido a kilogramos con un decimal (ejemplo: `60` hg -> `"6.0 kg"`).
    var weightInKilograms: String {
        String(format: "%.1f kg", Double(weight) / 10.0)
    }

    /// Tipos ordenados por su posición (`slot`: 1 primero, 2 segundo).
    var sortedTypes: [PokemonTypeSlot] {
        types.sorted { $0.slot < $1.slot }
    }

    /// Tipo principal del Pokémon (se usa para pintar el tema visual del encabezado del detalle).
    var primaryTypeName: String {
        sortedTypes.first?.type.name ?? "normal"
    }

    /// Suma total de todas las estadísticas base (indicador clásico del poder total del Pokémon).
    var totalBaseStats: Int {
        stats.reduce(0) { $0 + $1.baseStat }
    }

    /// URL del arte oficial normal (con fallback al arte por ID si faltara en el JSON).
    var officialArtworkURL: URL? {
        if let urlString = sprites.other?.officialArtwork?.frontDefault,
           let url = URL(string: urlString) {
            return url
        }
        return URL(string: "https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/other/official-artwork/\(id).png")
    }

    /// URL del arte oficial en versión Shiny (variocolor) para el botón interactivo 3D del detalle.
    var shinyArtworkURL: URL? {
        if let urlString = sprites.other?.officialArtwork?.frontShiny,
           let url = URL(string: urlString) {
            return url
        }
        if let fallbackShiny = sprites.frontShiny,
           let url = URL(string: fallbackShiny) {
            return url
        }
        return URL(string: "https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/other/official-artwork/shiny/\(id).png")
    }
}

/// Representa un recurso nombrado reutilizado en múltiples nodos de PokéAPI (`{ "name": "...", "url": "..." }`).
nonisolated struct NamedAPIResource: Codable, Hashable, Sendable {
    let name: String
    let url: String
}

/// Ranura de tipo elemental de un Pokémon (por ejemplo, slot 1: Planta, slot 2: Veneno).
nonisolated struct PokemonTypeSlot: Codable, Identifiable, Hashable, Sendable {
    let slot: Int
    let type: NamedAPIResource

    var id: Int { slot }
}

/// Ranura de estadística base (ejemplo: `base_stat: 55`, `stat.name: "attack"`).
nonisolated struct PokemonStatSlot: Codable, Identifiable, Hashable, Sendable {
    let baseStat: Int
    let effort: Int
    let stat: NamedAPIResource

    var id: String { stat.name }

    enum CodingKeys: String, CodingKey {
        case baseStat = "base_stat"
        case effort
        case stat
    }
}

/// Ranura de habilidad del Pokémon (indica además si es una habilidad oculta).
nonisolated struct PokemonAbilitySlot: Codable, Identifiable, Hashable, Sendable {
    let isHidden: Bool
    let slot: Int
    let ability: NamedAPIResource

    var id: String { "\(slot)-\(ability.name)" }

    /// Nombre formateado de la habilidad para lectura amigable.
    var displayName: String {
        ability.name
            .replacingOccurrences(of: "-", with: " ")
            .capitalized
    }

    enum CodingKeys: String, CodingKey {
        case isHidden = "is_hidden"
        case slot
        case ability
    }
}

/// Contenedor de sprites devueltos por PokéAPI.
nonisolated struct PokemonSprites: Codable, Sendable {
    let frontDefault: String?
    let frontShiny: String?
    let other: PokemonOtherSprites?

    enum CodingKeys: String, CodingKey {
        case frontDefault = "front_default"
        case frontShiny = "front_shiny"
        case other
    }
}

/// Subcontenedor `sprites.other` donde vive el arte oficial en alta calidad.
nonisolated struct PokemonOtherSprites: Codable, Sendable {
    let officialArtwork: PokemonOfficialArtwork?

    enum CodingKeys: String, CodingKey {
        case officialArtwork = "official-artwork"
    }
}

/// URLs del arte oficial normal y shiny (`sprites.other["official-artwork"]`).
nonisolated struct PokemonOfficialArtwork: Codable, Sendable {
    let frontDefault: String?
    let frontShiny: String?

    enum CodingKeys: String, CodingKey {
        case frontDefault = "front_default"
        case frontShiny = "front_shiny"
    }
}

// MARK: - 3. Respuesta de Especie (/api/v2/pokemon-species/{id})

/// Información narrativa y taxonómica obtenida desde `GET /api/v2/pokemon-species/{id}`.
/// Permite mostrar la descripción de la Pokédex en español, su categoría y si es legendario o singular.
nonisolated struct PokemonSpecies: Codable, Sendable {
    /// Descripciones históricas de la Pokédex en distintos idiomas y versiones de juegos.
    let flavorTextEntries: [PokemonFlavorTextEntry]
    /// Categorías de la especie en distintos idiomas (ejemplo: `"Pokémon Ratón"`).
    let genera: [PokemonGenus]
    /// Hábitat natural del Pokémon (ejemplo: `"forest"`, `"sea"`), puede ser `nil`.
    let habitat: NamedAPIResource?
    /// Indica si es un Pokémon Legendario.
    let isLegendary: Bool
    /// Indica si es un Pokémon Singular (Mythical).
    let isMythical: Bool

    enum CodingKeys: String, CodingKey {
        case flavorTextEntries = "flavor_text_entries"
        case genera
        case habitat
        case isLegendary = "is_legendary"
        case isMythical = "is_mythical"
    }

    /// Devuelve la descripción limpia priorizando el idioma español (`"es"`) y usando inglés (`"en"`) como respaldo.
    /// PokéAPI incluye saltos de línea `\n` y saltos de página `\u{000C}` heredados de los cartuchos de Game Boy;
    /// aquí los normalizamos a espacios simples para una lectura impecable.
    var localizedDescription: String {
        let entry = flavorTextEntries.first(where: { $0.language.name == "es" })
            ?? flavorTextEntries.first(where: { $0.language.name == "en" })

        guard let rawText = entry?.flavorText else {
            return "Sin descripción disponible en la Pokédex."
        }

        return rawText
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\u{000C}", with: " ")
            .replacingOccurrences(of: "  ", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Devuelve la categoría de especie en español (ejemplo: `"Pokémon Semilla"`).
    var localizedGenus: String? {
        let entry = genera.first(where: { $0.language.name == "es" })
            ?? genera.first(where: { $0.language.name == "en" })
        return entry?.genus
    }

    /// Nombre traducido y amigable del hábitat natural si está presente.
    var localizedHabitat: String? {
        guard let raw = habitat?.name else { return nil }
        switch raw {
        case "cave": return "Cueva"
        case "forest": return "Bosque"
        case "grassland": return "Pradera"
        case "mountain": return "Montaña"
        case "rare": return "Raro"
        case "rough-terrain": return "Terreno escarpado"
        case "sea": return "Mar"
        case "urban": return "Urbano"
        case "waters-edge": return "Orilla del agua"
        default: return raw.replacingOccurrences(of: "-", with: " ").capitalized
        }
    }
}

/// Entrada individual de texto descriptivo junto a su idioma.
nonisolated struct PokemonFlavorTextEntry: Codable, Sendable {
    let flavorText: String
    let language: NamedAPIResource

    enum CodingKeys: String, CodingKey {
        case flavorText = "flavor_text"
        case language
    }
}

/// Categoría (genus) en un idioma específico.
nonisolated struct PokemonGenus: Codable, Sendable {
    let genus: String
    let language: NamedAPIResource
}

// MARK: - Datos de Ejemplo para `#Preview` en Xcode

nonisolated extension PokemonListItem {
    /// Instancia de ejemplo de Pikachu para previsualizaciones rápidas sin depender de internet.
    static let samplePikachu = PokemonListItem(
        name: "pikachu",
        url: "https://pokeapi.co/api/v2/pokemon/25/"
    )

    /// Lista de ejemplo con los iniciales clásicos y Pikachu para las `#Preview`.
    static let sampleList: [PokemonListItem] = [
        PokemonListItem(name: "bulbasaur", url: "https://pokeapi.co/api/v2/pokemon/1/"),
        PokemonListItem(name: "charmander", url: "https://pokeapi.co/api/v2/pokemon/4/"),
        PokemonListItem(name: "squirtle", url: "https://pokeapi.co/api/v2/pokemon/7/"),
        PokemonListItem(name: "pikachu", url: "https://pokeapi.co/api/v2/pokemon/25/"),
        PokemonListItem(name: "gengar", url: "https://pokeapi.co/api/v2/pokemon/94/"),
        PokemonListItem(name: "eevee", url: "https://pokeapi.co/api/v2/pokemon/133/")
    ]
}

nonisolated extension PokemonDetail {
    /// Detalle de ejemplo de Pikachu para renderizar `#Preview` al instante.
    static let samplePikachu = PokemonDetail(
        id: 25,
        name: "pikachu",
        height: 4,
        weight: 60,
        baseExperience: 112,
        types: [
            PokemonTypeSlot(
                slot: 1,
                type: NamedAPIResource(name: "electric", url: "")
            )
        ],
        stats: [
            PokemonStatSlot(baseStat: 35, effort: 0, stat: NamedAPIResource(name: "hp", url: "")),
            PokemonStatSlot(baseStat: 55, effort: 0, stat: NamedAPIResource(name: "attack", url: "")),
            PokemonStatSlot(baseStat: 40, effort: 0, stat: NamedAPIResource(name: "defense", url: "")),
            PokemonStatSlot(baseStat: 50, effort: 0, stat: NamedAPIResource(name: "special-attack", url: "")),
            PokemonStatSlot(baseStat: 50, effort: 0, stat: NamedAPIResource(name: "special-defense", url: "")),
            PokemonStatSlot(baseStat: 90, effort: 2, stat: NamedAPIResource(name: "speed", url: ""))
        ],
        abilities: [
            PokemonAbilitySlot(isHidden: false, slot: 1, ability: NamedAPIResource(name: "static", url: "")),
            PokemonAbilitySlot(isHidden: true, slot: 3, ability: NamedAPIResource(name: "lightning-rod", url: ""))
        ],
        sprites: PokemonSprites(
            frontDefault: "https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/25.png",
            frontShiny: "https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/shiny/25.png",
            other: PokemonOtherSprites(
                officialArtwork: PokemonOfficialArtwork(
                    frontDefault: "https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/other/official-artwork/25.png",
                    frontShiny: "https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/other/official-artwork/shiny/25.png"
                )
            )
        )
    )
}

nonisolated extension PokemonSpecies {
    /// Especie de ejemplo de Pikachu para `#Preview`.
    static let samplePikachu = PokemonSpecies(
        flavorTextEntries: [
            PokemonFlavorTextEntry(
                flavorText: "Cuando se enfada, este Pokémon descarga la energía que almacena en el interior de las bolsas de las mejillas.",
                language: NamedAPIResource(name: "es", url: "")
            )
        ],
        genera: [
            PokemonGenus(
                genus: "Pokémon Ratón",
                language: NamedAPIResource(name: "es", url: "")
            )
        ],
        habitat: NamedAPIResource(name: "forest", url: ""),
        isLegendary: false,
        isMythical: false
    )
}
