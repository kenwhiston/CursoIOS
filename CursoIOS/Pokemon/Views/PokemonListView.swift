//
//  PokemonListView.swift
//  CursoIOS
//
//  Pantalla de listado de Pokémon (Pokédex) consumiendo https://pokeapi.co/.
//  Demuestra patrones clave de SwiftUI:
//  - Navegación basada en valores (`NavigationLink(value: AppRoute.pokemonDetail(...))`)
//  - Transición Hero/Zoom nativa (`matchedTransitionSource` en iOS 18+)
//  - Animación con `matchedGeometryEffect` en la barra de filtros (Todos / Favoritos)
//  - Cambio animado entre vista de Cuadrícula (`LazyVGrid`) y Lista (`LazyVStack`)
//  - Carga de imágenes asíncronas (`AsyncImage`), búsqueda (`.searchable`),
//    paginación infinita y pull-to-refresh (`.refreshable`).
//

import SwiftUI

/// Vista principal del módulo Pokédex.
struct PokemonListView: View {

    // MARK: - Propiedades y Estado

    /// Namespace compartido desde `ContentView` para enlazar la transición zoom entre tarjeta y detalle.
    let zoomNamespace: Namespace.ID

    /// ViewModel dueño de la lógica de paginación, búsqueda y diseño.
    @StateObject private var viewModel: PokemonListViewModel

    /// Almacén compartido de favoritos inyectado mediante `@EnvironmentObject`.
    @EnvironmentObject private var favoritesStore: PokemonFavoritesStore

    /// Namespace local exclusivo para animar el indicador deslizante del filtro (`Todos` / `Favoritos`).
    @Namespace private var filterPillNamespace

    /// Definición de 2 columnas adaptables para el modo cuadrícula.
    private let gridColumns: [GridItem] = [
        GridItem(.flexible(), spacing: 14),
        GridItem(.flexible(), spacing: 14)
    ]

    /// Inicializador que permite inyectar un ViewModel precargado para las `#Preview`.
    @MainActor
    init(
        zoomNamespace: Namespace.ID,
        viewModel: PokemonListViewModel? = nil
    ) {
        self.zoomNamespace = zoomNamespace
        _viewModel = StateObject(wrappedValue: viewModel ?? PokemonListViewModel())
    }

    /// Lista ya filtrada según pestaña activa y texto de búsqueda.
    private var displayedPokemons: [PokemonListItem] {
        viewModel.filteredPokemons(favoriteIDs: favoritesStore.favoriteIDs)
    }

    // MARK: - Cuerpo Principal

    var body: some View {
        ZStack {
            // Fondo adaptable del sistema (se ajusta automáticamente a Modo Claro y Oscuro).
            Color(.systemGroupedBackground)
                .ignoresSafeArea()

            // Evaluamos los posibles estados de la pantalla: cargando, error o contenido.
            if viewModel.isLoadingInitial || (!viewModel.hasCompletedInitialLoad && viewModel.pokemons.isEmpty) {
                loadingStateView
                    .transition(.opacity.combined(with: .scale(scale: 0.94)))
            } else if let errorMessage = viewModel.errorMessage, viewModel.pokemons.isEmpty {
                errorStateView(message: errorMessage)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            } else {
                contentScrollView
                    .transition(.opacity)
            }
        }
        // Animamos suavemente el cambio entre estados (carga -> contenido / error).
        .animation(.easeInOut(duration: 0.3), value: viewModel.isLoadingInitial)
        .navigationTitle("Pokédex")
        .navigationBarTitleDisplayMode(.large)
        // Barra de búsqueda nativa integrada en la barra de navegación.
        .searchable(
            text: $viewModel.searchText,
            placement: .navigationBarDrawer(displayMode: .always),
            prompt: "Buscar por nombre o #número"
        )
        // Botón en la barra superior derecha para alternar entre Cuadrícula y Lista con animación.
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    withAnimation(.spring(response: 0.38, dampingFraction: 0.8)) {
                        viewModel.layoutMode = (viewModel.layoutMode == .grid) ? .list : .grid
                    }
                } label: {
                    Image(systemName: viewModel.layoutMode == .grid ? "list.bullet" : "square.grid.2x2")
                        .font(.body.weight(.semibold))
                        .contentTransition(.symbolEffect(.replace))
                }
                .accessibilityLabel(
                    viewModel.layoutMode == .grid ? "Cambiar a vista de lista" : "Cambiar a vista de cuadrícula"
                )
            }
        }
        // Iniciamos la carga inicial en `.onAppear` delegando la `Task` al ViewModel para evitar
        // cancelaciones transitorias de `.task` al montar `.searchable` o transicionar el `NavigationStack`.
        .onAppear {
            viewModel.loadInitialIfNeeded()
        }
    }

    // MARK: - Contenido Principal (Filtros + Cuadrícula / Lista)

    private var contentScrollView: some View {
        ScrollView {
            VStack(spacing: 16) {
                // Banner informativo cuando se muestran datos persistidos en Core Data sin conexión.
                if viewModel.isShowingOfflineData {
                    offlineBannerView
                        .transition(.move(edge: .top).combined(with: .opacity))
                }

                // Barra superior de filtros (`Todos` / `Favoritos`) y contador total.
                filterHeaderBar

                // Estado vacío cuando no hay coincidencias de búsqueda o no existen favoritos.
                if displayedPokemons.isEmpty {
                    emptyFilterStateView
                        .transition(.opacity.combined(with: .scale(scale: 0.95)))
                } else {
                    // Alternamos entre Cuadrícula (`LazyVGrid`) y Lista (`LazyVStack`) con transición suave.
                    if viewModel.layoutMode == .grid {
                        LazyVGrid(columns: gridColumns, spacing: 14) {
                            ForEach(displayedPokemons) { pokemon in
                                pokemonNavigationCard(for: pokemon, isGrid: true)
                            }
                        }
                        .transition(.asymmetric(
                            insertion: .opacity.combined(with: .scale(scale: 0.96)),
                            removal: .opacity
                        ))
                    } else {
                        LazyVStack(spacing: 12) {
                            ForEach(displayedPokemons) { pokemon in
                                pokemonNavigationCard(for: pokemon, isGrid: false)
                            }
                        }
                        .transition(.asymmetric(
                            insertion: .opacity.combined(with: .move(edge: .trailing)),
                            removal: .opacity
                        ))
                    }

                    // Indicador inferior mientras se carga la siguiente página de PokéAPI.
                    if viewModel.isLoadingMore {
                        HStack(spacing: 10) {
                            ProgressView()
                            Text("Cargando más Pokémon...")
                                .font(.footnote.weight(.medium))
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 16)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        // Permite recargar deslizando hacia abajo (Pull-to-Refresh).
        .refreshable {
            await viewModel.refresh()
        }
    }

    /// Envuelve cada celda en un `NavigationLink(value:)` para navegar a `PokemonDetailView`
    /// y dispara la paginación infinita cuando la celda entra en pantalla (`.onAppear`).
    private func pokemonNavigationCard(for pokemon: PokemonListItem, isGrid: Bool) -> some View {
        let isFavorite = favoritesStore.isFavorite(id: pokemon.id)
        let isDetailCached = viewModel.isDetailCachedOffline(id: pokemon.id)

        return NavigationLink(value: AppRoute.pokemonDetail(pokemon)) {
            if isGrid {
                PokemonGridCardView(
                    pokemon: pokemon,
                    isFavorite: isFavorite,
                    isDetailCachedOffline: isDetailCached,
                    onToggleFavorite: {
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.55)) {
                            favoritesStore.toggleFavorite(id: pokemon.id)
                        }
                    }
                )
            } else {
                PokemonListRowView(
                    pokemon: pokemon,
                    isFavorite: isFavorite,
                    isDetailCachedOffline: isDetailCached,
                    onToggleFavorite: {
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.55)) {
                            favoritesStore.toggleFavorite(id: pokemon.id)
                        }
                    }
                )
            }
        }
        .buttonStyle(PokemonCardPressStyle())
        // En iOS 18+, registra la tarjeta como origen de la transición zoom hacia el detalle.
        .applyMatchedZoomSource(id: pokemon.id, in: zoomNamespace)
        // Al aparecer una tarjeta cercana al final, solicitamos automáticamente la siguiente página.
        .onAppear {
            Task {
                await viewModel.loadNextPageIfNeeded(currentItem: pokemon)
            }
        }
    }

    // MARK: - Barra de Filtros Animada con `matchedGeometryEffect`

    /// Selector segmentado personalizado donde una cápsula se desliza suavemente al cambiar de pestaña.
    private var filterHeaderBar: some View {
        HStack(spacing: 12) {
            HStack(spacing: 4) {
                ForEach(PokemonFilterOption.allCases) { option in
                    let isSelected = viewModel.selectedFilter == option
                    let labelText: String = {
                        if option == .favorites {
                            return "\(option.rawValue) (\(favoritesStore.favoriteIDs.count))"
                        }
                        return option.rawValue
                    }()

                    Button {
                        // `withAnimation(.spring)` anima el desplazamiento de `matchedGeometryEffect`.
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.78)) {
                            viewModel.selectedFilter = option
                        }
                    } label: {
                        Text(labelText)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(isSelected ? .white : .primary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background {
                                if isSelected {
                                    Capsule()
                                        .fill(Color.red.gradient)
                                        // Comparte el mismo `id` y `namespace` para deslizarse entre opciones.
                                        .matchedGeometryEffect(id: "filterPill", in: filterPillNamespace)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(4)
            .background(
                Capsule()
                    .fill(Color(.secondarySystemGroupedBackground))
            )

            Spacer()

            // Contador informativo de cuántos Pokémon se han cargado del total de PokéAPI.
            HStack(spacing: 6) {
                if viewModel.isSyncingInBackground {
                    ProgressView()
                        .controlSize(.mini)
                }
                if viewModel.totalCount > 0 {
                    Text("\(viewModel.pokemons.count)/\(viewModel.totalCount)")
                        .font(.caption.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    /// Banner discreto que informa al usuario que está navegando los datos persistidos localmente en Core Data.
    private var offlineBannerView: some View {
        HStack(spacing: 12) {
            Image(systemName: "wifi.slash")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.orange)
                .frame(width: 30, height: 30)
                .background(Color.orange.opacity(0.14), in: Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text("Modo sin conexión")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.primary)

                Text("Mostrando \(viewModel.pokemons.count) Pokémon guardados en Core Data.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button("Reintentar") {
                Task {
                    await viewModel.refresh()
                }
            }
            .font(.caption.weight(.semibold))
            .buttonStyle(.bordered)
            .controlSize(.small)
            .tint(.orange)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.orange.opacity(0.28), lineWidth: 1)
        )
    }

    // MARK: - Estados de Carga, Error y Vacío

    /// Indicador de carga inicial con una Pokéball girando continuamente.
    private var loadingStateView: some View {
        VStack(spacing: 18) {
            SpinningPokeballLoader()
                .frame(width: 64, height: 64)

            Text("Conectando con PokéAPI...")
                .font(.headline)

            Text("Descargando el catálogo oficial de Pokémon")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(32)
    }

    /// Vista de error con botón para reintentar la petición HTTP.
    private func errorStateView(message: String) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "wifi.exclamationmark")
                .font(.system(size: 48, weight: .light))
                .foregroundStyle(.red)

            Text("No pudimos cargar la Pokédex")
                .font(.title3.weight(.semibold))

            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)

            Button {
                Task {
                    await viewModel.refresh()
                }
            } label: {
                Label("Reintentar", systemImage: "arrow.clockwise")
                    .font(.headline)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
            }
            .buttonStyle(.borderedProminent)
            .tint(.red)
        }
        .padding(24)
    }

    /// Vista vacía cuando la búsqueda, el filtro de favoritos o el catálogo no devuelven resultados.
    private var emptyFilterStateView: some View {
        let trimmedQuery = viewModel.searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let hasActiveSearch = !trimmedQuery.isEmpty

        return VStack(spacing: 12) {
            if hasActiveSearch {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 40, weight: .light))
                    .foregroundStyle(.secondary)

                Text("Sin resultados para \"\(trimmedQuery)\"")
                    .font(.headline)

                Text("Prueba buscando otro nombre o número de la Pokédex.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            } else if viewModel.selectedFilter == .favorites {
                Image(systemName: favoritesStore.favoriteIDs.isEmpty ? "heart.slash" : "heart")
                    .font(.system(size: 40, weight: .light))
                    .foregroundStyle(.secondary)

                Text(
                    favoritesStore.favoriteIDs.isEmpty
                        ? "Aún no tienes Pokémon favoritos"
                        : "Tus favoritos aún no se han cargado"
                )
                .font(.headline)

                Text(
                    favoritesStore.favoriteIDs.isEmpty
                        ? "Toca el ícono de corazón en cualquier Pokémon para guardarlo aquí."
                        : "Vuelve a \"Todos\" y desliza hacia abajo para cargar más Pokémon de la Pokédex."
                )
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            } else {
                Image(systemName: "tray")
                    .font(.system(size: 40, weight: .light))
                    .foregroundStyle(.secondary)

                Text("No hay Pokémon para mostrar")
                    .font(.headline)

                Text("Desliza hacia abajo o toca el botón para consultar nuevamente PokéAPI.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                Button {
                    Task {
                        await viewModel.refresh()
                    }
                } label: {
                    Label("Recargar", systemImage: "arrow.clockwise")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 18)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 56)
        .padding(.horizontal, 24)
    }
}

// MARK: - Tarjeta en Modo Cuadrícula

/// Tarjeta visual de un Pokémon para la cuadrícula de 2 columnas.
private struct PokemonGridCardView: View {
    let pokemon: PokemonListItem
    let isFavorite: Bool
    let isDetailCachedOffline: Bool
    let onToggleFavorite: () -> Void

    /// Paleta sutil derivada de forma determinista del ID para dar variedad visual antes de abrir el detalle.
    private var accentColor: Color {
        let palette: [Color] = [.red, .orange, .blue, .green, .purple, .teal, .indigo, .pink]
        return palette[abs(pokemon.id) % palette.count]
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            // Silueta decorativa de Pokéball en la esquina inferior derecha.
            PokeballVectorView(color: accentColor.opacity(0.08), lineWidth: 6)
                .frame(width: 92, height: 92)
                .offset(x: 18, y: 18)

            VStack(spacing: 10) {
                // Fila superior: número de Pokédex (#001), indicador de ficha offline y botón de favorito.
                HStack(spacing: 6) {
                    Text(pokemon.formattedNumber)
                        .font(.caption.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)

                    if isDetailCachedOffline {
                        Image(systemName: "arrow.down.circle.fill")
                            .font(.caption2)
                            .foregroundStyle(.green.opacity(0.85))
                            .accessibilityLabel("Ficha disponible sin conexión")
                    }

                    Spacer()

                    Button(action: onToggleFavorite) {
                        Image(systemName: isFavorite ? "heart.fill" : "heart")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(isFavorite ? .red : .secondary)
                            .scaleEffect(isFavorite ? 1.15 : 1.0)
                            .frame(width: 30, height: 30)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(isFavorite ? "Quitar de favoritos" : "Agregar a favoritos")
                }

                // Arte oficial con caché en memoria y persistencia en Core Data.
                PokemonArtworkImage(url: pokemon.artworkURL, pokemonID: pokemon.id)
                    .frame(width: 104, height: 104)

                // Nombre del Pokémon.
                Text(pokemon.displayName)
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(14)
        }
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(accentColor.opacity(0.16), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: .black.opacity(0.05), radius: 8, y: 4)
    }
}

// MARK: - Fila en Modo Lista Compacta

/// Celda horizontal utilizada cuando el usuario activa la vista de lista.
private struct PokemonListRowView: View {
    let pokemon: PokemonListItem
    let isFavorite: Bool
    let isDetailCachedOffline: Bool
    let onToggleFavorite: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            PokemonArtworkImage(url: pokemon.artworkURL, pokemonID: pokemon.id)
                .frame(width: 64, height: 64)
                .padding(6)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color(.tertiarySystemGroupedBackground))
                )

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(pokemon.formattedNumber)
                        .font(.caption.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)

                    if isDetailCachedOffline {
                        Label("Offline", systemImage: "arrow.down.circle.fill")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.green)
                    }
                }

                Text(pokemon.displayName)
                    .font(.headline)
                    .foregroundStyle(.primary)
            }

            Spacer()

            Button(action: onToggleFavorite) {
                Image(systemName: isFavorite ? "heart.fill" : "heart")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(isFavorite ? .red : .secondary)
                    .scaleEffect(isFavorite ? 1.15 : 1.0)
                    .frame(width: 36, height: 36)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)

            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
        .shadow(color: .black.opacity(0.04), radius: 6, y: 3)
    }
}

// MARK: - Componentes Visuales Auxiliares (Animaciones)

/// Animación continua de rotación 360° sobre la silueta de una Pokéball para pantallas de carga.
struct SpinningPokeballLoader: View {
    @State private var isRotating = false

    var body: some View {
        PokeballVectorView(color: .red.opacity(0.85), lineWidth: 5)
            .rotationEffect(.degrees(isRotating ? 360 : 0))
            .animation(
                .linear(duration: 1.4).repeatForever(autoreverses: false),
                value: isRotating
            )
            .onAppear {
                isRotating = true
            }
    }
}

/// Estilo de botón reutilizable que aplica un efecto de presión elástico al tocar cualquier tarjeta.
struct PokemonCardPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .animation(.spring(response: 0.25, dampingFraction: 0.72), value: configuration.isPressed)
    }
}

// MARK: - Helper de Compatibilidad para Transición Zoom (iOS 18+)

private extension View {
    /// Marca una vista como origen de la transición zoom nativa disponible desde iOS 18.
    @ViewBuilder
    func applyMatchedZoomSource(id: Int, in namespace: Namespace.ID) -> some View {
        if #available(iOS 18.0, *) {
            self.matchedTransitionSource(id: id, in: namespace)
        } else {
            self
        }
    }
}

// MARK: - Previews de Xcode

#Preview("Pokédex - Claro") {
    PreviewPokemonListWrapper()
        .preferredColorScheme(.light)
}

#Preview("Pokédex - Oscuro") {
    PreviewPokemonListWrapper()
        .preferredColorScheme(.dark)
}

/// Contenedor auxiliar para inyectar `@Namespace`, `NavigationStack` y datos mock en las `#Preview`.
private struct PreviewPokemonListWrapper: View {
    @Namespace private var previewNamespace

    var body: some View {
        NavigationStack {
            PokemonListView(
                zoomNamespace: previewNamespace,
                viewModel: PokemonListViewModel(preloadedPokemons: PokemonListItem.sampleList)
            )
        }
        .environmentObject(PokemonFavoritesStore(initialFavorites: [25, 94]))
    }
}
