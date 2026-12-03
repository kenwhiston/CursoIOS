//
//  PokemonDetailView.swift
//  CursoIOS
//
//  Pantalla de detalle de un Pokémon con carga concurrente (`async let`) desde PokéAPI.
//  Destaca múltiples técnicas de animación y transición en SwiftUI:
//  - Cambio animado de tema cromático según el tipo principal del Pokémon
//  - Rotación continua decorativa (Pokéball de fondo) y flotación suave del arte oficial
//  - Volteo 3D (`rotation3DEffect`) al alternar entre forma Normal y Shiny (variocolor)
//  - Pestañas animadas con `matchedGeometryEffect` y transiciones asimétricas (`.asymmetric`)
//  - Barras de estadísticas con animación escalonada (staggered spring animation).
//

import SwiftUI

/// Vista detallada de un Pokémon individual.
struct PokemonDetailView: View {

    // MARK: - Propiedades y Estado

    /// ViewModel encargado de descargar el detalle técnico y la especie en paralelo.
    @StateObject private var viewModel: PokemonDetailViewModel

    /// Almacén compartido de favoritos (sincronizado con `PokemonListView`).
    @EnvironmentObject private var favoritesStore: PokemonFavoritesStore

    /// Namespace para deslizar suavemente la cápsula del selector de pestañas.
    @Namespace private var tabIndicatorNamespace

    /// Controla la animación continua de flotación vertical de la imagen del Pokémon.
    @State private var isArtworkFloating: Bool = false

    /// Controla la rotación ambiental lenta de la Pokéball detrás de la imagen.
    @State private var isWatermarkRotating: Bool = false

    /// Ángulo de giro en el eje Y para el efecto 3D al alternar Normal <-> Shiny.
    @State private var shinyFlipDegrees: Double = 0

    /// Dispara la animación progresiva de las barras de estadísticas al abrir esa pestaña.
    @State private var animateStatBars: Bool = false

    /// Inicializador principal que recibe el `PokemonListItem` navegado y permite mock para `#Preview`.
    @MainActor
    init(
        pokemon: PokemonListItem,
        viewModel: PokemonDetailViewModel? = nil
    ) {
        _viewModel = StateObject(
            wrappedValue: viewModel ?? PokemonDetailViewModel(listItem: pokemon)
        )
    }

    private var isFavorite: Bool {
        favoritesStore.isFavorite(id: viewModel.listItem.id)
    }

    // MARK: - Cuerpo de la Vista

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                // 1. Encabezado inmersivo con degradado dinámico del tipo y arte oficial animado.
                heroHeaderSection

                // 2. Tarjeta principal de contenido que se superpone ligeramente al encabezado.
                detailContentCard
                    .offset(y: -24)
            }
        }
        .background(Color(.systemGroupedBackground))
        // Permite que el degradado del encabezado se extienda hasta el borde superior de la pantalla.
        .ignoresSafeArea(edges: .top)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.55)) {
                        favoritesStore.toggleFavorite(id: viewModel.listItem.id)
                    }
                } label: {
                    Image(systemName: isFavorite ? "heart.fill" : "heart")
                        .font(.body.weight(.bold))
                        .foregroundStyle(isFavorite ? .red : .white)
                        .scaleEffect(isFavorite ? 1.18 : 1.0)
                        .padding(8)
                        .background(.ultraThinMaterial, in: Circle())
                }
                .accessibilityLabel(isFavorite ? "Quitar de favoritos" : "Agregar a favoritos")
            }
        }
        // Animamos suavemente el cambio de color cuando llegan los tipos desde la API.
        .animation(.easeInOut(duration: 0.45), value: viewModel.detail?.primaryTypeName)
        .onAppear {
            viewModel.loadDetailIfNeeded()
        }
    }

    // MARK: - 1. Encabezado Hero Temático

    private var heroHeaderSection: some View {
        ZStack {
            // Fondo con degradado dinámico acorde al tipo principal del Pokémon.
            viewModel.primaryTheme.gradient

            // Marca de agua de Pokéball girando muy despacio para dar profundidad visual.
            PokeballVectorView(color: .white.opacity(0.14), lineWidth: 10)
                .frame(width: 240, height: 240)
                .rotationEffect(.degrees(isWatermarkRotating ? 360 : 0))
                .offset(x: 95, y: 18)
                .onAppear {
                    withAnimation(.linear(duration: 28).repeatForever(autoreverses: false)) {
                        isWatermarkRotating = true
                    }
                }

            VStack(spacing: 12) {
                // Espacio superior para respetar el área de la barra de navegación y Dynamic Island.
                Spacer().frame(height: 92)

                // Fila superior: número de Pokédex e insignia especial si es Legendario o Singular.
                HStack(spacing: 8) {
                    Text(viewModel.listItem.formattedNumber)
                        .font(.subheadline.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(.white.opacity(0.9))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(.white.opacity(0.2), in: Capsule())

                    if viewModel.species?.isLegendary == true {
                        specialBadge(title: "Legendario", icon: "crown.fill")
                    } else if viewModel.species?.isMythical == true {
                        specialBadge(title: "Singular", icon: "sparkles")
                    }
                }

                // Nombre principal y categoría en español (ejemplo: "Pokémon Ratón").
                VStack(spacing: 4) {
                    Text(viewModel.listItem.displayName)
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)

                    if let genus = viewModel.species?.localizedGenus {
                        Text(genus)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.white.opacity(0.85))
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }

                // Insignias de los tipos elementales (aparecen con transición de escala al cargar).
                if let types = viewModel.detail?.sortedTypes {
                    HStack(spacing: 10) {
                        ForEach(types) { slot in
                            PokemonTypeBadge(apiTypeName: slot.type.name)
                        }
                    }
                    .transition(.scale.combined(with: .opacity))
                }

                // Ilustración principal del Pokémon con flotación suave, caché offline en Core Data y volteo 3D Shiny.
                PokemonArtworkImage(
                    url: viewModel.displayedArtworkURL,
                    pokemonID: viewModel.listItem.id,
                    isShiny: viewModel.isShowingShiny
                )
                    .frame(width: 215, height: 215)
                    .shadow(color: .black.opacity(0.28), radius: 18, y: 12)
                    // Flotación vertical sutil continua.
                    .offset(y: isArtworkFloating ? -7 : 7)
                    // Rotación 3D en el eje Y al pulsar el botón Shiny.
                    .rotation3DEffect(
                        .degrees(shinyFlipDegrees),
                        axis: (x: 0, y: 1, z: 0),
                        perspective: 0.55
                    )
                    .onAppear {
                        withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) {
                            isArtworkFloating = true
                        }
                    }

                // Botón interactivo para alternar entre sprite Normal y Shiny (variocolor).
                Button {
                    withAnimation(.spring(response: 0.55, dampingFraction: 0.72)) {
                        viewModel.isShowingShiny.toggle()
                        shinyFlipDegrees += 360
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: viewModel.isShowingShiny ? "sparkles" : "sparkle")
                        Text(viewModel.isShowingShiny ? "Forma Shiny activa" : "Ver forma Shiny")
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(
                        Capsule()
                            .fill(viewModel.isShowingShiny ? Color.yellow.opacity(0.35) : Color.white.opacity(0.2))
                            .overlay(
                                Capsule()
                                    .strokeBorder(.white.opacity(0.4), lineWidth: 1)
                            )
                    )
                }
                .buttonStyle(PokemonCardPressStyle())
                .padding(.bottom, 42)
            }
            .padding(.horizontal, 20)
        }
        .clipped()
    }

    private func specialBadge(title: String, icon: String) -> some View {
        Label(title, systemImage: icon)
            .font(.caption.weight(.bold))
            .foregroundStyle(.yellow)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(.black.opacity(0.3), in: Capsule())
    }

    // MARK: - 2. Tarjeta de Contenido Detallado

    private var detailContentCard: some View {
        VStack(spacing: 22) {
            // Indicador decorativo superior tipo "sheet".
            Capsule()
                .fill(Color.secondary.opacity(0.25))
                .frame(width: 40, height: 5)
                .padding(.top, 12)

            if (viewModel.isLoading || !viewModel.hasCompletedInitialLoad) && viewModel.detail == nil {
                VStack(spacing: 14) {
                    SpinningPokeballLoader()
                        .frame(width: 48, height: 48)
                    Text("Cargando datos de PokéAPI...")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 48)
            } else if let errorMessage = viewModel.errorMessage, viewModel.detail == nil {
                VStack(spacing: 14) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.largeTitle)
                        .foregroundStyle(.orange)
                    Text(errorMessage)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    Button("Reintentar") {
                        Task { await viewModel.retry() }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(viewModel.primaryTheme.primaryColor)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 40)
            } else if let detail = viewModel.detail {
                // Banner informativo cuando la ficha se está mostrando desde Core Data sin conexión.
                if viewModel.isShowingOfflineData {
                    HStack(spacing: 10) {
                        Image(systemName: "wifi.slash")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.orange)

                        Text("Sin conexión · Ficha guardada en Core Data")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)

                        Spacer()

                        Button("Sincronizar") {
                            Task { await viewModel.retry() }
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(viewModel.primaryTheme.primaryColor)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Color(.secondarySystemGroupedBackground))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(Color.orange.opacity(0.25), lineWidth: 1)
                    )
                }

                // Selector de pestañas con cápsula deslizante (`matchedGeometryEffect`).
                animatedTabSelector

                // Contenido de la pestaña activa con transición deslizante asimétrica.
                Group {
                    switch viewModel.selectedTab {
                    case .about:
                        aboutSection(detail: detail)
                            .transition(.asymmetric(
                                insertion: .move(edge: .leading).combined(with: .opacity),
                                removal: .opacity
                            ))
                    case .stats:
                        statsSection(detail: detail)
                            .transition(.asymmetric(
                                insertion: .move(edge: .trailing).combined(with: .opacity),
                                removal: .opacity
                            ))
                    case .abilities:
                        abilitiesSection(detail: detail)
                            .transition(.asymmetric(
                                insertion: .move(edge: .trailing).combined(with: .opacity),
                                removal: .opacity
                            ))
                    }
                }
                .animation(.spring(response: 0.4, dampingFraction: 0.85), value: viewModel.selectedTab)
            }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 32)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(Color(.systemGroupedBackground))
        )
    }

    // MARK: - Selector de Pestañas con `matchedGeometryEffect`

    private var animatedTabSelector: some View {
        HStack(spacing: 6) {
            ForEach(PokemonDetailTab.allCases) { tab in
                let isSelected = viewModel.selectedTab == tab

                Button {
                    withAnimation(.spring(response: 0.36, dampingFraction: 0.78)) {
                        viewModel.selectedTab = tab
                    }
                } label: {
                    Text(tab.rawValue)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(isSelected ? .white : .secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(viewModel.primaryTheme.primaryColor)
                                    // Desliza la cápsula de color suavemente hacia la pestaña pulsada.
                                    .matchedGeometryEffect(id: "detailTabIndicator", in: tabIndicatorNamespace)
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
    }

    // MARK: - Pestaña 1: Acerca de

    private func aboutSection(detail: PokemonDetail) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            // Descripción narrativa de la Pokédex en español.
            if let description = viewModel.species?.localizedDescription {
                VStack(alignment: .leading, spacing: 8) {
                    Label("Descripción Pokédex", systemImage: "book.closed.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(viewModel.primaryTheme.primaryColor)

                    Text(description)
                        .font(.body)
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Color(.secondarySystemGroupedBackground))
                )
            }

            // Cuadrícula de métricas físicas (Altura, Peso, Experiencia Base y Hábitat).
            LazyVGrid(
                columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)],
                spacing: 12
            ) {
                metricCard(
                    title: "Altura",
                    value: detail.heightInMeters,
                    icon: "ruler.fill"
                )
                metricCard(
                    title: "Peso",
                    value: detail.weightInKilograms,
                    icon: "scalemass.fill"
                )
                metricCard(
                    title: "Exp. Base",
                    value: detail.baseExperience.map { "\($0) XP" } ?? "N/D",
                    icon: "star.fill"
                )
                metricCard(
                    title: "Hábitat",
                    value: viewModel.species?.localizedHabitat ?? "Desconocido",
                    icon: "leaf.arrow.triangle.circlepath"
                )
            }
        }
    }

    private func metricCard(title: String, value: String, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(viewModel.primaryTheme.primaryColor)
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            Text(value)
                .font(.title3.weight(.bold))
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    // MARK: - Pestaña 2: Estadísticas con Animación Escalonada (Staggered Spring)

    private func statsSection(detail: PokemonDetail) -> some View {
        VStack(spacing: 14) {
            ForEach(Array(detail.stats.enumerated()), id: \.element.id) { index, statSlot in
                let style = PokemonStatStyle.style(for: statSlot.stat.name)
                let targetProgress = min(Double(statSlot.baseStat) / PokemonStatStyle.maxReferenceValue, 1.0)

                HStack(spacing: 12) {
                    Text(style.label)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 78, alignment: .leading)

                    Text("\(statSlot.baseStat)")
                        .font(.subheadline.weight(.bold))
                        .monospacedDigit()
                        .frame(width: 36, alignment: .trailing)

                    // Barra animada que se llena de izquierda a derecha usando `GeometryReader`.
                    GeometryReader { proxy in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Color(.tertiarySystemGroupedBackground))

                            Capsule()
                                .fill(style.color.gradient)
                                .frame(width: animateStatBars ? proxy.size.width * targetProgress : 0)
                                // Retraso incremental por índice para lograr un efecto cascada (staggered).
                                .animation(
                                    .spring(response: 0.65, dampingFraction: 0.78)
                                        .delay(Double(index) * 0.06),
                                    value: animateStatBars
                                )
                        }
                    }
                    .frame(height: 10)
                }
            }

            Divider()
                .padding(.vertical, 4)

            // Resumen del poder base total.
            HStack {
                Text("Total Base")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(detail.totalBaseStats)")
                    .font(.title3.weight(.heavy))
                    .monospacedDigit()
                    .foregroundStyle(viewModel.primaryTheme.primaryColor)
            }
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
        // Reiniciamos y activamos la animación cada vez que el usuario entra a la pestaña de estadísticas.
        .onAppear {
            animateStatBars = false
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                animateStatBars = true
            }
        }
        .onDisappear {
            animateStatBars = false
        }
    }

    // MARK: - Pestaña 3: Habilidades

    private func abilitiesSection(detail: PokemonDetail) -> some View {
        VStack(spacing: 12) {
            ForEach(detail.abilities) { slot in
                HStack(spacing: 14) {
                    ZStack {
                        Circle()
                            .fill(viewModel.primaryTheme.primaryColor.opacity(0.15))
                            .frame(width: 42, height: 42)

                        Image(systemName: slot.isHidden ? "eye.slash.fill" : "bolt.shield.fill")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(viewModel.primaryTheme.primaryColor)
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text(slot.displayName)
                            .font(.headline)
                            .foregroundStyle(.primary)

                        Text(slot.isHidden ? "Habilidad oculta" : "Habilidad principal (Ranura \(slot.slot))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    if slot.isHidden {
                        Text("Oculta")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(viewModel.primaryTheme.primaryColor)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(
                                Capsule()
                                    .fill(viewModel.primaryTheme.primaryColor.opacity(0.14))
                            )
                    }
                }
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Color(.secondarySystemGroupedBackground))
                )
            }
        }
    }
}

// MARK: - Previews de Xcode

#Preview("Detalle Pikachu - Claro") {
    NavigationStack {
        PokemonDetailView(
            pokemon: .samplePikachu,
            viewModel: PokemonDetailViewModel(
                listItem: .samplePikachu,
                preloadedDetail: .samplePikachu,
                preloadedSpecies: .samplePikachu
            )
        )
    }
    .environmentObject(PokemonFavoritesStore(initialFavorites: [25]))
    .preferredColorScheme(.light)
}

#Preview("Detalle Pikachu - Oscuro") {
    NavigationStack {
        PokemonDetailView(
            pokemon: .samplePikachu,
            viewModel: PokemonDetailViewModel(
                listItem: .samplePikachu,
                preloadedDetail: .samplePikachu,
                preloadedSpecies: .samplePikachu
            )
        )
    }
    .environmentObject(PokemonFavoritesStore())
    .preferredColorScheme(.dark)
}
