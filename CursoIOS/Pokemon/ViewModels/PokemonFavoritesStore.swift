//
//  PokemonFavoritesStore.swift
//  CursoIOS
//
//  Almacén compartido de Pokémon favoritos inyectado mediante `@EnvironmentObject`.
//  Permite sincronizar en tiempo real el estado de favorito entre la pantalla de listado
//  y la pantalla de detalle, además de persistirlo localmente en `UserDefaults`.
//

import Combine
import Foundation
#if canImport(UIKit)
import UIKit
#endif

/// Gestiona el conjunto de IDs de Pokémon marcados como favoritos por el usuario.
/// Se marca con `@MainActor` para garantizar actualizaciones seguras sobre la UI.
@MainActor
final class PokemonFavoritesStore: ObservableObject {

    /// Conjunto publicado de IDs favoritos. Cada cambio notifica automáticamente a las vistas suscritas.
    @Published private(set) var favoriteIDs: Set<Int>

    /// Clave utilizada para guardar y restaurar los favoritos en `UserDefaults`.
    private let storageKey = "curso_ios_pokemon_favorites"

    /// Inicializa el almacén cargando los IDs previamente guardados (o aceptando IDs iniciales para `#Preview`).
    init(initialFavorites: Set<Int>? = nil) {
        if let initialFavorites {
            self.favoriteIDs = initialFavorites
        } else {
            let saved = UserDefaults.standard.array(forKey: storageKey) as? [Int] ?? []
            self.favoriteIDs = Set(saved)
        }
    }

    /// Consulta rápida en tiempo constante O(1) para saber si un Pokémon es favorito.
    func isFavorite(id: Int) -> Bool {
        favoriteIDs.contains(id)
    }

    /// Alterna el estado de favorito de un Pokémon, guarda el cambio y dispara una vibración háptica sutil.
    func toggleFavorite(id: Int) {
        if favoriteIDs.contains(id) {
            favoriteIDs.remove(id)
        } else {
            favoriteIDs.insert(id)
        }

        // Persistimos los cambios como arreglo ordenado en `UserDefaults`.
        UserDefaults.standard.set(Array(favoriteIDs), forKey: storageKey)

        // Retroalimentación háptica ligera al tocar el corazón.
        #if canImport(UIKit)
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.impactOccurred()
        #endif
    }
}
