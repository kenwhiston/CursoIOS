//
//  AppRoute.swift
//  CursoIOS
//
//  Define todas las rutas de navegación de la aplicación de forma tipada y segura.
//  En SwiftUI moderno (iOS 16+), `NavigationStack` trabaja con valores que conforman
//  el protocolo `Hashable` para gestionar la pila de pantallas (push / pop).
//

import Foundation

/// Enumeración que centraliza los destinos navegables dentro del `NavigationStack` principal.
///
/// ¿Por qué usar un `enum` `Hashable` para navegar?
/// 1. **Seguridad de tipos**: el compilador garantiza que no existan rutas rotas ni strings mágicos.
/// 2. **Desacoplamiento**: las vistas solo emiten una ruta (`AppRoute`) sin instanciar directamente
///    la pantalla destino, facilitando el mantenimiento y los tests.
/// 3. **Navegación programática**: permite manipular la pila (`navigationPath`) desde código
///    (por ejemplo, regresar a la raíz o abrir un detalle directamente).
enum AppRoute: Hashable {
    /// Abre el módulo existente de la Calculadora.
    case calculator

    /// Abre el módulo principal de la Pokédex (listado paginado desde PokéAPI).
    case pokemonList

    /// Abre la pantalla de detalle de un Pokémon específico.
    /// Lleva como valor asociado el `PokemonListItem` para mostrar nombre, número e imagen
    /// inmediatamente mientras se descargan los detalles completos desde la API.
    case pokemonDetail(PokemonListItem)

    /// Abre el módulo de demostración de Cámara, Galería (`PhotosPicker`) y filtros `CoreImage`.
    case cameraDemo

    /// Abre el módulo de Sensores del Dispositivo (orientación, shake, CoreMotion, energía y red).
    case sensorsDemo

    /// Abre el módulo interactivo de Mapas (`MapKit`) y GPS (`CoreLocation`).
    case mapsDemo
}
