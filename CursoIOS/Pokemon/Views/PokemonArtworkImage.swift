//
//  PokemonArtworkImage.swift
//  CursoIOS
//
//  Componente de imagen reutilizable con caché en tres niveles para soporte sin conexión:
//  1. Caché en memoria (`NSCache`) para scroll ultra fluido a 60/120 fps.
//  2. Persistencia local en Core Data (`CDPokemon.artworkImageData` / `shinyArtworkImageData`
//     con External Binary Storage) para mostrar imágenes incluso en modo avión.
//  3. Descarga remota desde GitHub/PokéAPI (`URLSession`) que guarda los bytes automáticamente en Core Data.
//

import Foundation
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Caché compartida en memoria para evitar decodificar `UIImage` repetidamente durante el scroll.
#if canImport(UIKit)
@MainActor
private final class PokemonImageMemoryCache {
    static let shared = PokemonImageMemoryCache()

    private let cache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 180
        return cache
    }()

    func image(forKey key: String) -> UIImage? {
        cache.object(forKey: key as NSString)
    }

    func setImage(_ image: UIImage, forKey key: String) {
        cache.setObject(image, forKey: key as NSString)
    }
}
#endif

/// Muestra el arte oficial de un Pokémon leyendo primero desde memoria/Core Data y descargando solo si hace falta.
struct PokemonArtworkImage: View {

    let url: URL?
    let pokemonID: Int?
    let isShiny: Bool

    #if canImport(UIKit)
    @State private var loadedImage: UIImage?
    @State private var didFail: Bool = false
    #endif

    init(url: URL?, pokemonID: Int? = nil, isShiny: Bool = false) {
        self.url = url
        self.pokemonID = pokemonID
        self.isShiny = isShiny
    }

    private var cacheKey: String {
        if let pokemonID {
            return "pokemon-\(pokemonID)-\(isShiny ? "shiny" : "normal")"
        }
        return url?.absoluteString ?? "unknown"
    }

    var body: some View {
        #if canImport(UIKit)
        ZStack {
            if let loadedImage {
                Image(uiImage: loadedImage)
                    .resizable()
                    .scaledToFit()
                    .transition(.opacity.combined(with: .scale(scale: 0.88)))
            } else if didFail {
                Image(systemName: "photo")
                    .font(.title2)
                    .foregroundStyle(.tertiary)
            } else {
                ZStack {
                    PokeballVectorView(color: .secondary.opacity(0.18), lineWidth: 4)
                        .padding(14)
                    ProgressView()
                        .controlSize(.small)
                }
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.82), value: loadedImage != nil)
        .task(id: cacheKey) {
            await loadImage()
        }
        #else
        AsyncImage(url: url) { phase in
            switch phase {
            case .success(let image):
                image.resizable().scaledToFit()
            case .failure:
                Image(systemName: "photo")
                    .font(.title2)
                    .foregroundStyle(.tertiary)
            default:
                ProgressView()
            }
        }
        #endif
    }

    #if canImport(UIKit)
    @MainActor
    private func loadImage() async {
        didFail = false

        // Nivel 1: Caché rápida en memoria RAM.
        if let memoryImage = PokemonImageMemoryCache.shared.image(forKey: cacheKey) {
            loadedImage = memoryImage
            return
        }

        loadedImage = nil

        // Nivel 2: Imagen persistida en Core Data (permite visualización 100% offline).
        if let pokemonID,
           let cachedData = await PokemonLocalStore.shared.fetchArtworkData(forPokemonID: pokemonID, isShiny: isShiny),
           let diskImage = UIImage(data: cachedData) {
            guard !Task.isCancelled else { return }
            PokemonImageMemoryCache.shared.setImage(diskImage, forKey: cacheKey)
            loadedImage = diskImage
            return
        }

        // Nivel 3: Descarga remota desde la URL y guardado automático en Core Data.
        guard let url else {
            didFail = true
            return
        }

        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard !Task.isCancelled else { return }

            if let httpResponse = response as? HTTPURLResponse,
               !(200...299).contains(httpResponse.statusCode) {
                didFail = true
                return
            }

            guard let downloadedImage = UIImage(data: data) else {
                didFail = true
                return
            }

            PokemonImageMemoryCache.shared.setImage(downloadedImage, forKey: cacheKey)
            loadedImage = downloadedImage

            // Persistimos en Core Data en segundo plano para próximas aperturas sin conexión.
            if let pokemonID {
                await PokemonLocalStore.shared.saveArtworkData(data, forPokemonID: pokemonID, isShiny: isShiny)
            }
        } catch {
            guard !Task.isCancelled else { return }
            didFail = true
        }
    }
    #endif
}
