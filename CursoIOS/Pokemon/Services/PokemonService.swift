//
//  PokemonService.swift
//  CursoIOS
//
//  Capa de red (Networking) responsable de consumir la API pública https://pokeapi.co/api/v2/.
//  Utiliza `URLSession` con Swift Concurrency (`async`/`await`) y un caché ligero en memoria
//  para evitar descargas repetidas al volver a abrir el detalle de un Pokémon.
//

import Foundation

/// Errores tipados del servicio de PokéAPI con mensajes claros para mostrar en la interfaz.
enum PokemonServiceError: LocalizedError {
    /// No se pudo construir una URL válida para el endpoint solicitado.
    case invalidURL
    /// El servidor devolvió una respuesta HTTP no válida o fuera del rango 200...299.
    case invalidResponse(statusCode: Int)
    /// El Pokémon consultado no existe (HTTP 404).
    case notFound
    /// Falló la decodificación del JSON a nuestros modelos `Decodable`.
    case decodingError
    /// Error de conectividad (sin internet, tiempo agotado, etc.).
    case networkError(Error)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "La dirección del servicio no es válida."
        case .invalidResponse(let statusCode):
            return "El servidor respondió con un error inesperado (código \(statusCode))."
        case .notFound:
            return "No se encontró el Pokémon solicitado."
        case .decodingError:
            return "No pudimos interpretar los datos recibidos de PokéAPI."
        case .networkError:
            return "No hay conexión a internet o el servidor tardó demasiado en responder."
        }
    }
}

/// Contrato del servicio de Pokémon.
/// Definir un protocolo facilita inyectar datos simulados (mocks) en pruebas unitarias o `#Preview`.
protocol PokemonServiceProtocol {
    /// Obtiene una página del listado de Pokémon (`limit` elementos desde `offset`).
    func fetchPokemonList(limit: Int, offset: Int) async throws -> PokemonListResponse
    /// Obtiene los detalles completos de un Pokémon por su ID numérico.
    func fetchPokemonDetail(id: Int) async throws -> PokemonDetail
    /// Obtiene los datos de especie (descripción en español, categoría, hábitat) por ID.
    func fetchPokemonSpecies(id: Int) async throws -> PokemonSpecies
}

/// Implementación real que se conecta a `https://pokeapi.co/api/v2/`.
final class PokemonService: PokemonServiceProtocol {

    /// Instancia compartida (singleton ligero) para reutilizar el caché entre pantallas.
    static let shared = PokemonService()

    /// URL base oficial de PokéAPI v2.
    private let baseURL = "https://pokeapi.co/api/v2"

    /// Sesión HTTP utilizada para realizar las peticiones de red.
    private let session: URLSession

    /// Decodificador JSON reutilizable.
    private let decoder = JSONDecoder()

    /// Caché en memoria para respuestas de detalle (clave: ID del Pokémon).
    private var detailCache: [Int: PokemonDetail] = [:]

    /// Caché en memoria para respuestas de especie (clave: ID del Pokémon).
    private var speciesCache: [Int: PokemonSpecies] = [:]

    /// Inicializador con `URLSession` inyectable (por defecto usa `.shared`).
    init(session: URLSession = .shared) {
        self.session = session
    }

    // MARK: - Endpoints Públicos

    /// Consulta el listado paginado: `GET /api/v2/pokemon?limit={limit}&offset={offset}`.
    func fetchPokemonList(limit: Int = 20, offset: Int = 0) async throws -> PokemonListResponse {
        // `URLComponents` construye parámetros de consulta (?limit=...&offset=...) de forma segura.
        guard var components = URLComponents(string: "\(baseURL)/pokemon") else {
            throw PokemonServiceError.invalidURL
        }
        components.queryItems = [
            URLQueryItem(name: "limit", value: String(limit)),
            URLQueryItem(name: "offset", value: String(offset))
        ]

        guard let url = components.url else {
            throw PokemonServiceError.invalidURL
        }

        return try await performRequest(url: url, as: PokemonListResponse.self)
    }

    /// Consulta el detalle de un Pokémon: `GET /api/v2/pokemon/{id}`.
    /// Si ya fue descargado previamente en esta sesión, lo devuelve al instante desde `detailCache`.
    func fetchPokemonDetail(id: Int) async throws -> PokemonDetail {
        if let cached = detailCache[id] {
            return cached
        }

        guard let url = URL(string: "\(baseURL)/pokemon/\(id)") else {
            throw PokemonServiceError.invalidURL
        }

        let detail = try await performRequest(url: url, as: PokemonDetail.self)
        detailCache[id] = detail
        return detail
    }

    /// Consulta la especie de un Pokémon: `GET /api/v2/pokemon-species/{id}`.
    /// Usa `speciesCache` para acelerar visitas repetidas.
    func fetchPokemonSpecies(id: Int) async throws -> PokemonSpecies {
        if let cached = speciesCache[id] {
            return cached
        }

        guard let url = URL(string: "\(baseURL)/pokemon-species/\(id)") else {
            throw PokemonServiceError.invalidURL
        }

        let species = try await performRequest(url: url, as: PokemonSpecies.self)
        speciesCache[id] = species
        return species
    }

    // MARK: - Método Genérico de Petición HTTP

    /// Ejecuta una petición GET genérica, valida el código HTTP y decodifica el cuerpo JSON al tipo `T`.
    /// Al usar genéricos (`<T: Decodable>`), evitamos duplicar el código de red en cada endpoint.
    private func performRequest<T: Decodable>(url: URL, as type: T.Type) async throws -> T {
        let data: Data
        let response: URLResponse

        do {
            // `try await session.data(from:)` suspende la tarea sin bloquear el hilo principal de la UI.
            (data, response) = try await session.data(from: url)
        } catch {
            // Propagamos cancelaciones explícitas de Swift Concurrency sin envolverlas como error de red.
            if error is CancellationError || (error as NSError).code == NSURLErrorCancelled {
                throw error
            }
            throw PokemonServiceError.networkError(error)
        }

        // Validamos que la respuesta sea HTTP y tenga código de éxito (200...299).
        guard let httpResponse = response as? HTTPURLResponse else {
            throw PokemonServiceError.invalidResponse(statusCode: -1)
        }

        if httpResponse.statusCode == 404 {
            throw PokemonServiceError.notFound
        }

        guard (200...299).contains(httpResponse.statusCode) else {
            throw PokemonServiceError.invalidResponse(statusCode: httpResponse.statusCode)
        }

        // Decodificamos los bytes JSON en nuestra estructura Swift.
        do {
            return try decoder.decode(T.self, from: data)
        } catch {
            throw PokemonServiceError.decodingError
        }
    }
}
