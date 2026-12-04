//
//  HomeView.swift
//  CursoIOS
//
//  Pantalla principal (Home) de la aplicación.
//  Presenta las opciones para navegar hacia los distintos módulos del curso:
//  1. Calculadora (módulo existente con vista previa en vivo e historial)
//  2. Pokédex (nuevo módulo conectado a https://pokeapi.co/ con listado y detalle)
//
//  Demuestra navegación declarativa con `NavigationLink(value:)`, animaciones de entrada
//  escalonadas (`spring` + `delay`), transiciones y estilos de botón táctiles personalizados.
//

import SwiftUI

/// Descriptor inmutable de cada módulo mostrado en el Home.
/// Facilita escalar el menú principal agregando nuevas tarjetas sin duplicar código de UI.
private struct HomeFeatureItem: Identifiable {
    let id: String
    let moduleTag: String
    let title: String
    let subtitle: String
    let highlights: [String]
    let iconName: String
    let gradientColors: [Color]
    let route: AppRoute
    let showsPokeballWatermark: Bool
}

/// Vista de inicio que conecta los distintos módulos de la app mediante `NavigationStack`.
struct HomeView: View {

    // MARK: - Propiedades y Estado

    /// Enlace bidireccional (`@Binding`) hacia el tema global administrado por `ContentView`.
    @Binding var selectedTheme: AppThemeOption

    /// Acceso al almacén compartido de favoritos para mostrar un contador en vivo en la tarjeta de Pokédex.
    @EnvironmentObject private var favoritesStore: PokemonFavoritesStore

    /// Controla la animación de entrada escalonada cuando la pantalla aparece por primera vez.
    @State private var hasAppeared: Bool = false

    /// Controla una animación sutil de pulso en el ícono de bienvenida.
    @State private var isHeaderGlowing: Bool = false

    /// Catálogo de módulos navegables desde la pantalla principal.
    private let features: [HomeFeatureItem] = [
        HomeFeatureItem(
            id: "calculator",
            moduleTag: "MÓDULO 01",
            title: "Calculadora",
            subtitle: "Operaciones en tiempo real, teclado científico desplegable, historial y modo claro/oscuro.",
            highlights: ["MVVM", "Motor matemático", "Animaciones"],
            iconName: "plus.forwardslash.minus",
            gradientColors: [
                Color(red: 0.90, green: 0.72, blue: 0.12),
                Color(red: 0.78, green: 0.56, blue: 0.10)
            ],
            route: .calculator,
            showsPokeballWatermark: false
        ),
        HomeFeatureItem(
            id: "pokedex",
            moduleTag: "MÓDULO 02",
            title: "Pokédex",
            subtitle: "Explora el catálogo oficial de PokéAPI con persistencia offline en Core Data, búsqueda y ficha detallada.",
            highlights: ["PokéAPI REST", "Core Data Offline", "Async / Await"],
            iconName: "sparkles",
            gradientColors: [
                Color(red: 0.88, green: 0.22, blue: 0.28),
                Color(red: 0.68, green: 0.14, blue: 0.36)
            ],
            route: .pokemonList,
            showsPokeballWatermark: true
        ),
        HomeFeatureItem(
            id: "camera",
            moduleTag: "MÓDULO 03",
            title: "Demo de Cámara",
            subtitle: "Captura con cámara nativa o simulada, selector PhotosUI, filtros CoreImage en vivo y guardado en galería.",
            highlights: ["AVFoundation", "PhotosUI", "CoreImage"],
            iconName: "camera.fill",
            gradientColors: [
                Color(red: 0.08, green: 0.56, blue: 0.64),
                Color(red: 0.06, green: 0.36, blue: 0.54)
            ],
            route: .cameraDemo,
            showsPokeballWatermark: false
        ),
        HomeFeatureItem(
            id: "sensors",
            moduleTag: "MÓDULO 04",
            title: "Sensores del Dispositivo",
            subtitle: "Orientación en vivo, detector de agitado (Shake), nivel de burbuja CoreMotion, batería, brillo y red.",
            highlights: ["CoreMotion", "Shake & Rotación", "Simulador"],
            iconName: "gyroscope",
            gradientColors: [
                Color(red: 0.46, green: 0.24, blue: 0.78),
                Color(red: 0.28, green: 0.16, blue: 0.58)
            ],
            route: .sensorsDemo,
            showsPokeballWatermark: false
        ),
        HomeFeatureItem(
            id: "maps",
            moduleTag: "MÓDULO 05",
            title: "Mapas y GPS",
            subtitle: "Ubicación en tiempo real con CoreLocation, trazado de recorrido, geocodificación inversa y distancias.",
            highlights: ["MapKit", "CoreLocation", "Rutas GPS"],
            iconName: "map.fill",
            gradientColors: [
                Color(red: 0.14, green: 0.62, blue: 0.38),
                Color(red: 0.08, green: 0.42, blue: 0.32)
            ],
            route: .mapsDemo,
            showsPokeballWatermark: false
        )
    ]

    // MARK: - Cuerpo Principal

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 24) {
                // 1. Encabezado de bienvenida con entrada suave.
                welcomeHeader
                    .opacity(hasAppeared ? 1 : 0)
                    .offset(y: hasAppeared ? 0 : -14)
                    .animation(.spring(response: 0.55, dampingFraction: 0.85), value: hasAppeared)

                // 2. Sección de módulos disponibles.
                VStack(alignment: .leading, spacing: 14) {
                    Text("Módulos disponibles")
                        .font(.footnote.weight(.bold))
                        .textCase(.uppercase)
                        .tracking(1.1)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 4)

                    // Renderizamos cada tarjeta con retraso escalonado (`delay`) para un efecto fluido.
                    ForEach(Array(features.enumerated()), id: \.element.id) { index, feature in
                        // `NavigationLink(value:)` empuja la ruta `AppRoute` dentro del `NavigationStack` padre.
                        NavigationLink(value: feature.route) {
                            HomeFeatureCardView(
                                feature: feature,
                                badgeCounterText: feature.route == .pokemonList && !favoritesStore.favoriteIDs.isEmpty
                                    ? "\(favoritesStore.favoriteIDs.count) fav"
                                    : nil
                            )
                        }
                        .buttonStyle(HomeCardPressStyle())
                        .opacity(hasAppeared ? 1 : 0)
                        .offset(y: hasAppeared ? 0 : 28)
                        .animation(
                            .spring(response: 0.62, dampingFraction: 0.8)
                                .delay(0.10 + Double(index) * 0.12),
                            value: hasAppeared
                        )
                    }
                }

                // 3. Tarjeta informativa didáctica con los conceptos técnicos aplicados en el proyecto.
                architectureFooterCard
                    .opacity(hasAppeared ? 1 : 0)
                    .offset(y: hasAppeared ? 0 : 20)
                    .animation(.spring(response: 0.65, dampingFraction: 0.85).delay(0.35), value: hasAppeared)
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 32)
        }
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .navigationTitle("Curso iOS")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            // Menú superior derecho para alternar el esquema de color de toda la app.
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Section("Apariencia global") {
                        ForEach(AppThemeOption.allCases) { option in
                            Button {
                                withAnimation(.easeInOut(duration: 0.25)) {
                                    selectedTheme = option
                                }
                            } label: {
                                Label(
                                    option.rawValue,
                                    systemImage: selectedTheme == option ? "checkmark" : option.iconName
                                )
                            }
                        }
                    }
                } label: {
                    Image(systemName: selectedTheme.iconName)
                        .font(.body.weight(.semibold))
                }
                .accessibilityLabel("Cambiar tema de apariencia")
            }
        }
        .onAppear {
            // Activamos las animaciones de entrada una sola vez al aparecer el Home.
            if !hasAppeared {
                hasAppeared = true
            }
        }
    }

    // MARK: - Subvistas del Home

    /// Cabecera visual con descripción breve de la aplicación.
    private var welcomeHeader: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [.blue, .indigo],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 54, height: 54)
                    .shadow(
                        color: .indigo.opacity(isHeaderGlowing ? 0.45 : 0.18),
                        radius: isHeaderGlowing ? 12 : 6,
                        y: 4
                    )

                Image(systemName: "swift")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(.white)
            }
            .onAppear {
                withAnimation(.easeInOut(duration: 2.0).repeatForever(autoreverses: true)) {
                    isHeaderGlowing = true
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Laboratorio SwiftUI")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.primary)

                Text("Selecciona un módulo para explorar UI, API REST, cámara, sensores y mapas GPS.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    /// Nota resumida al pie del Home destacando la arquitectura utilizada.
    private var architectureFooterCard: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "layers.fill")
                .font(.title3)
                .foregroundStyle(.indigo)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 4) {
                Text("Arquitectura declarativa")
                    .font(.subheadline.weight(.semibold))
                Text("Este proyecto combina NavigationStack tipado, MVVM, consumo asíncrono de PokéAPI, Core Data offline, Cámara, Sensores del dispositivo y MapKit con GPS.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }
}

// MARK: - Tarjeta Interactiva de Módulo

/// Tarjeta principal para cada opción del Home (Calculadora y Pokédex).
private struct HomeFeatureCardView: View {
    let feature: HomeFeatureItem
    let badgeCounterText: String?

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            // Fondo con degradado vibrante propio de cada módulo.
            LinearGradient(
                colors: feature.gradientColors,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            // Marca de agua decorativa específica para reforzar la identidad visual de cada tarjeta.
            if feature.showsPokeballWatermark {
                PokeballVectorView(color: .white.opacity(0.15), lineWidth: 8)
                    .frame(width: 150, height: 150)
                    .rotationEffect(.degrees(-18))
                    .offset(x: 34, y: 34)
            } else {
                Image(systemName: feature.iconName)
                    .font(.system(size: 112, weight: .bold))
                    .foregroundStyle(.white.opacity(0.14))
                    .rotationEffect(.degrees(-12))
                    .offset(x: 20, y: 24)
            }

            // Contenido principal de la tarjeta.
            VStack(alignment: .leading, spacing: 14) {
                // Fila superior: etiqueta de módulo, contador opcional y botón circular de flecha.
                HStack {
                    Text(feature.moduleTag)
                        .font(.caption2.weight(.heavy))
                        .tracking(1.0)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(.white.opacity(0.22), in: Capsule())

                    if let badgeCounterText {
                        Label(badgeCounterText, systemImage: "heart.fill")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(.black.opacity(0.22), in: Capsule())
                            .transition(.scale.combined(with: .opacity))
                    }

                    Spacer()

                    Image(systemName: "arrow.up.right")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 34, height: 34)
                        .background(.white.opacity(0.22), in: Circle())
                }

                // Título con ícono y descripción.
                HStack(alignment: .center, spacing: 10) {
                    Image(systemName: feature.iconName)
                        .font(.title2.weight(.bold))
                        .foregroundStyle(.white)

                    Text(feature.title)
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                }

                Text(feature.subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.92))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)

                // Etiquetas (chips) de características clave del módulo.
                HStack(spacing: 8) {
                    ForEach(feature.highlights, id: \.self) { tag in
                        Text(tag)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(.black.opacity(0.18), in: Capsule())
                    }
                }
                .padding(.top, 2)
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(
            color: (feature.gradientColors.first ?? .black).opacity(0.32),
            radius: 14,
            y: 8
        )
    }
}

// MARK: - Estilo de Pulsación Táctil

/// Estilo de botón personalizado que brinda sensación física al presionar las tarjetas del Home.
private struct HomeCardPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .brightness(configuration.isPressed ? -0.03 : 0)
            .animation(.spring(response: 0.26, dampingFraction: 0.72), value: configuration.isPressed)
    }
}

// MARK: - Previews de Xcode

#Preview("Home - Claro") {
    NavigationStack {
        HomeView(selectedTheme: .constant(.light))
    }
    .environmentObject(PokemonFavoritesStore(initialFavorites: [1, 25]))
    .preferredColorScheme(.light)
}

#Preview("Home - Oscuro") {
    NavigationStack {
        HomeView(selectedTheme: .constant(.dark))
    }
    .environmentObject(PokemonFavoritesStore(initialFavorites: [1, 25]))
    .preferredColorScheme(.dark)
}
