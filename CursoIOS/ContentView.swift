//
//  ContentView.swift
//  CursoIOS
//
//  Vista raíz de la aplicación encargada de orquestar la navegación principal con `NavigationStack`,
//  inyectar el estado compartido (`PokemonFavoritesStore`) y coordinar las transiciones entre pantallas.
//

import SwiftUI

/// Contenedor raíz que envuelve al `HomeView` dentro de un `NavigationStack` tipado por `AppRoute`.
struct ContentView: View {

    // MARK: - Estado Global de la Aplicación

    /// Pila de navegación tipada. Cada elemento agregado representa una pantalla apilada (push).
    /// Mantenerla como `@State` permite tanto navegación declarativa (`NavigationLink(value:)`)
    /// como navegación programática (por ejemplo, `navigationPath.removeAll()` para volver al Home).
    @State private var navigationPath: [AppRoute] = []

    /// Almacén compartido de Pokémon favoritos, persistido en `UserDefaults`.
    /// Se inyecta mediante `.environmentObject(...)` para que Home, Listado y Detalle compartan la misma fuente de verdad.
    @StateObject private var favoritesStore = PokemonFavoritesStore()

    /// Preferencia de apariencia global (Automático, Claro u Oscuro) controlada desde el Home.
    @State private var selectedTheme: AppThemeOption = .system

    /// Namespace compartido entre `PokemonListView` (origen) y `PokemonDetailView` (destino)
    /// para habilitar la transición zoom nativa de iOS 18+.
    @Namespace private var pokemonZoomNamespace

    // MARK: - Cuerpo de la Vista

    var body: some View {
        NavigationStack(path: $navigationPath) {
            // Pantalla inicial de la app con acceso a Calculadora y Pokédex.
            HomeView(selectedTheme: $selectedTheme)
                // Mapeo centralizado: transforma cada valor `AppRoute` en su vista destino correspondiente.
                .navigationDestination(for: AppRoute.self) { route in
                    switch route {
                    case .calculator:
                        // Reutilizamos el módulo de Calculadora intacto e integrado limpiamente con la barra de navegación.
                        CalculatorView()
                            .navigationBarTitleDisplayMode(.inline)
                            .toolbarBackground(.hidden, for: .navigationBar)

                    case .pokemonList:
                        // Listado paginado de PokéAPI con origen registrado para transición zoom.
                        PokemonListView(zoomNamespace: pokemonZoomNamespace)

                    case .pokemonDetail(let pokemon):
                        // Detalle del Pokémon con transición zoom conectada a la tarjeta tocada.
                        PokemonDetailView(pokemon: pokemon)
                            .applyZoomNavigationTransition(sourceID: pokemon.id, in: pokemonZoomNamespace)

                    case .cameraDemo:
                        // Demostración de cámara nativa, galería PhotosUI, simulador y filtros CoreImage.
                        CameraDemoView()

                    case .sensorsDemo:
                        // Demostración de sensores del dispositivo (orientación, shake, CoreMotion, energía y red).
                        DeviceSensorsView()

                    case .mapsDemo:
                        // Demostración de MapKit y CoreLocation con seguimiento GPS, ruta y puntos de interés.
                        MapsGPSView()
                    }
                }
        }
        // Inyecta el almacén de favoritos en toda la jerarquía de vistas hijas.
        .environmentObject(favoritesStore)
        // Aplica el tema elegido globalmente (cuando es `.system`, devuelve `nil` y respeta el sistema).
        .preferredColorScheme(selectedTheme.colorScheme)
    }
}

// MARK: - Helper de Compatibilidad para Transición Zoom (iOS 18+)

private extension View {
    /// Aplica la transición de navegación tipo zoom (Hero) cuando el dispositivo ejecuta iOS 18 o superior.
    @ViewBuilder
    func applyZoomNavigationTransition(sourceID: Int, in namespace: Namespace.ID) -> some View {
        if #available(iOS 18.0, *) {
            self.navigationTransition(.zoom(sourceID: sourceID, in: namespace))
        } else {
            self
        }
    }
}

// MARK: - Previews

#Preview("App Completa - Claro") {
    ContentView()
        .preferredColorScheme(.light)
}

#Preview("App Completa - Oscuro") {
    ContentView()
        .preferredColorScheme(.dark)
}
