//
//  PokemonTypeTheme.swift
//  CursoIOS
//
//  Centraliza la identidad visual de cada tipo elemental y estadística de Pokémon
//  (colores, degradados, íconos SF Symbols y etiquetas traducidas al español),
//  además de componentes gráficos vectoriales reutilizables como la Pokéball.
//

import SwiftUI

/// Encapsula la paleta de colores, ícono y nombre en español de un tipo elemental de Pokémon.
/// Permite adaptar dinámicamente el encabezado y las insignias del detalle según el tipo principal.
struct PokemonTypeTheme {
    /// Nombre del tipo traducido al español (ejemplo: `"Fuego"`, `"Eléctrico"`).
    let localizedName: String
    /// Color principal vibrante del tipo.
    let primaryColor: Color
    /// Color secundario complementario para crear degradados suaves.
    let secondaryColor: Color
    /// Nombre del ícono SF Symbol representativo del tipo.
    let symbolName: String

    /// Degradado listo para fondos de encabezado y tarjetas temáticas.
    var gradient: LinearGradient {
        LinearGradient(
            colors: [primaryColor, secondaryColor],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    /// Devuelve el tema correspondiente al nombre técnico en inglés devuelto por PokéAPI.
    static func theme(for apiTypeName: String) -> PokemonTypeTheme {
        switch apiTypeName.lowercased() {
        case "fire":
            return PokemonTypeTheme(
                localizedName: "Fuego",
                primaryColor: Color(red: 0.94, green: 0.36, blue: 0.24),
                secondaryColor: Color(red: 0.98, green: 0.60, blue: 0.22),
                symbolName: "flame.fill"
            )
        case "water":
            return PokemonTypeTheme(
                localizedName: "Agua",
                primaryColor: Color(red: 0.20, green: 0.56, blue: 0.94),
                secondaryColor: Color(red: 0.25, green: 0.78, blue: 0.92),
                symbolName: "drop.fill"
            )
        case "grass":
            return PokemonTypeTheme(
                localizedName: "Planta",
                primaryColor: Color(red: 0.24, green: 0.72, blue: 0.42),
                secondaryColor: Color(red: 0.50, green: 0.84, blue: 0.44),
                symbolName: "leaf.fill"
            )
        case "electric":
            return PokemonTypeTheme(
                localizedName: "Eléctrico",
                primaryColor: Color(red: 0.95, green: 0.75, blue: 0.14),
                secondaryColor: Color(red: 0.98, green: 0.58, blue: 0.16),
                symbolName: "bolt.fill"
            )
        case "psychic":
            return PokemonTypeTheme(
                localizedName: "Psíquico",
                primaryColor: Color(red: 0.92, green: 0.30, blue: 0.56),
                secondaryColor: Color(red: 0.72, green: 0.32, blue: 0.86),
                symbolName: "sparkles"
            )
        case "ice":
            return PokemonTypeTheme(
                localizedName: "Hielo",
                primaryColor: Color(red: 0.34, green: 0.78, blue: 0.86),
                secondaryColor: Color(red: 0.58, green: 0.88, blue: 0.96),
                symbolName: "snowflake"
            )
        case "dragon":
            return PokemonTypeTheme(
                localizedName: "Dragón",
                primaryColor: Color(red: 0.36, green: 0.32, blue: 0.88),
                secondaryColor: Color(red: 0.58, green: 0.30, blue: 0.90),
                symbolName: "wind"
            )
        case "dark":
            return PokemonTypeTheme(
                localizedName: "Siniestro",
                primaryColor: Color(red: 0.28, green: 0.24, blue: 0.32),
                secondaryColor: Color(red: 0.44, green: 0.36, blue: 0.48),
                symbolName: "moon.stars.fill"
            )
        case "fairy":
            return PokemonTypeTheme(
                localizedName: "Hada",
                primaryColor: Color(red: 0.94, green: 0.48, blue: 0.72),
                secondaryColor: Color(red: 0.98, green: 0.68, blue: 0.82),
                symbolName: "wand.and.stars"
            )
        case "fighting":
            return PokemonTypeTheme(
                localizedName: "Lucha",
                primaryColor: Color(red: 0.78, green: 0.24, blue: 0.22),
                secondaryColor: Color(red: 0.90, green: 0.42, blue: 0.28),
                symbolName: "figure.boxing"
            )
        case "poison":
            return PokemonTypeTheme(
                localizedName: "Veneno",
                primaryColor: Color(red: 0.60, green: 0.28, blue: 0.78),
                secondaryColor: Color(red: 0.76, green: 0.40, blue: 0.86),
                symbolName: "drop.triangle.fill"
            )
        case "ground":
            return PokemonTypeTheme(
                localizedName: "Tierra",
                primaryColor: Color(red: 0.78, green: 0.60, blue: 0.32),
                secondaryColor: Color(red: 0.88, green: 0.74, blue: 0.46),
                symbolName: "mountain.2.fill"
            )
        case "flying":
            return PokemonTypeTheme(
                localizedName: "Volador",
                primaryColor: Color(red: 0.46, green: 0.62, blue: 0.94),
                secondaryColor: Color(red: 0.66, green: 0.78, blue: 0.98),
                symbolName: "bird.fill"
            )
        case "bug":
            return PokemonTypeTheme(
                localizedName: "Bicho",
                primaryColor: Color(red: 0.56, green: 0.70, blue: 0.20),
                secondaryColor: Color(red: 0.72, green: 0.82, blue: 0.32),
                symbolName: "ant.fill"
            )
        case "rock":
            return PokemonTypeTheme(
                localizedName: "Roca",
                primaryColor: Color(red: 0.64, green: 0.54, blue: 0.36),
                secondaryColor: Color(red: 0.76, green: 0.68, blue: 0.50),
                symbolName: "hexagon.fill"
            )
        case "ghost":
            return PokemonTypeTheme(
                localizedName: "Fantasma",
                primaryColor: Color(red: 0.40, green: 0.32, blue: 0.66),
                secondaryColor: Color(red: 0.56, green: 0.46, blue: 0.82),
                symbolName: "eye.fill"
            )
        case "steel":
            return PokemonTypeTheme(
                localizedName: "Acero",
                primaryColor: Color(red: 0.48, green: 0.54, blue: 0.62),
                secondaryColor: Color(red: 0.66, green: 0.72, blue: 0.78),
                symbolName: "shield.fill"
            )
        default:
            return PokemonTypeTheme(
                localizedName: "Normal",
                primaryColor: Color(red: 0.58, green: 0.58, blue: 0.52),
                secondaryColor: Color(red: 0.74, green: 0.74, blue: 0.66),
                symbolName: "circle.fill"
            )
        }
    }
}

/// Metadatos visuales para cada estadística base de un Pokémon (nombre corto y color de barra).
struct PokemonStatStyle {
    /// Etiqueta corta en español para la fila de estadística.
    let label: String
    /// Color temático de la barra de progreso.
    let color: Color

    /// Valor de referencia máximo usado para escalar proporcionalmente las barras (máximo oficial en Pokémon = 255).
    static let maxReferenceValue: Double = 255.0

    /// Mapea el nombre técnico de PokéAPI (`"hp"`, `"special-attack"`, etc.) a su estilo en español.
    static func style(for apiStatName: String) -> PokemonStatStyle {
        switch apiStatName.lowercased() {
        case "hp":
            return PokemonStatStyle(label: "PS", color: Color(red: 0.92, green: 0.32, blue: 0.34))
        case "attack":
            return PokemonStatStyle(label: "Ataque", color: Color(red: 0.96, green: 0.52, blue: 0.22))
        case "defense":
            return PokemonStatStyle(label: "Defensa", color: Color(red: 0.94, green: 0.74, blue: 0.18))
        case "special-attack":
            return PokemonStatStyle(label: "Atq. Esp.", color: Color(red: 0.28, green: 0.56, blue: 0.96))
        case "special-defense":
            return PokemonStatStyle(label: "Def. Esp.", color: Color(red: 0.28, green: 0.74, blue: 0.46))
        case "speed":
            return PokemonStatStyle(label: "Velocidad", color: Color(red: 0.88, green: 0.34, blue: 0.64))
        default:
            return PokemonStatStyle(label: apiStatName.capitalized, color: .accentColor)
        }
    }
}

/// Ilustración vectorial minimalista de una Pokéball dibujada 100% con primitivas de SwiftUI.
/// Se reutiliza como marca de agua decorativa en tarjetas, encabezados y animaciones de carga.
struct PokeballVectorView: View {
    /// Color del trazo y relleno de la silueta.
    var color: Color = .white
    /// Grosor relativo del contorno respecto al tamaño total.
    var lineWidth: CGFloat = 10

    var body: some View {
        GeometryReader { proxy in
            let size = min(proxy.size.width, proxy.size.height)
            let centerCircleSize = size * 0.28

            ZStack {
                // Aro exterior de la Pokéball.
                Circle()
                    .stroke(color, lineWidth: lineWidth)

                // Línea divisoria horizontal central.
                Rectangle()
                    .fill(color)
                    .frame(height: lineWidth)

                // Aro del botón central (con recorte limpio usando un fondo transparente al centro).
                Circle()
                    .fill(color)
                    .frame(width: centerCircleSize, height: centerCircleSize)
                    .overlay(
                        Circle()
                            .stroke(color, lineWidth: lineWidth * 0.55)
                            .frame(width: centerCircleSize * 1.45, height: centerCircleSize * 1.45)
                    )
            }
            .frame(width: size, height: size)
        }
        // Garantiza proporción 1:1 para evitar deformaciones.
        .aspectRatio(1, contentMode: .fit)
    }
}

/// Insignia tipo cápsula que muestra el ícono y nombre en español de un tipo elemental.
struct PokemonTypeBadge: View {
    let apiTypeName: String

    private var theme: PokemonTypeTheme {
        PokemonTypeTheme.theme(for: apiTypeName)
    }

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: theme.symbolName)
                .font(.caption.weight(.bold))

            Text(theme.localizedName)
                .font(.caption.weight(.semibold))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(
            Capsule()
                .fill(theme.primaryColor)
                .overlay(
                    Capsule()
                        .strokeBorder(.white.opacity(0.35), lineWidth: 1)
                )
        )
        .shadow(color: theme.primaryColor.opacity(0.35), radius: 4, y: 2)
    }
}
