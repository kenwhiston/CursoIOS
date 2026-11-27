//
//  CalculatorTheme.swift
//  CursoIOS
//
//  Paleta de colores adaptable para Modo Claro y Modo Oscuro,
//  fiel al diseño de la calculadora de referencia.
//

import SwiftUI

/// Centraliza todos los colores de la interfaz según el esquema de color actual (`light` o `dark`).
struct CalculatorTheme {
    /// Esquema de color activo inyectado desde el entorno de SwiftUI (`@Environment(\.colorScheme)`).
    let colorScheme: ColorScheme

    /// Indica si la app se está renderizando actualmente en modo oscuro.
    private var isDark: Bool {
        colorScheme == .dark
    }

    // MARK: - Colores de fondo y textos

    /// Fondo principal de la pantalla:
    /// - Claro: crema cálido suave (`#F3F2E7`)
    /// - Oscuro: negro carbón profundo (`#121211`)
    var background: Color {
        isDark
            ? Color(red: 0.071, green: 0.071, blue: 0.067)
            : Color(red: 0.953, green: 0.949, blue: 0.906)
    }

    /// Color del texto de la expresión principal (ejemplo: "89+25").
    var primaryText: Color {
        isDark
            ? Color(red: 0.953, green: 0.953, blue: 0.937)
            : Color(red: 0.098, green: 0.098, blue: 0.086)
    }

    /// Color del texto de vista previa del resultado (ejemplo: "114") e íconos secundarios.
    var secondaryText: Color {
        isDark
            ? Color(red: 0.580, green: 0.580, blue: 0.549)
            : Color(red: 0.459, green: 0.455, blue: 0.420)
    }

    /// Color de los íconos superiores (historial, menú y selector de fila científica).
    var toolbarIcon: Color {
        isDark
            ? Color(red: 0.850, green: 0.850, blue: 0.820)
            : Color(red: 0.300, green: 0.298, blue: 0.275)
    }

    // MARK: - Colores de botones

    /// Fondo de los botones destacados ("AC" y "="): amarillo dorado vibrante.
    var accentButtonBackground: Color {
        Color(red: 0.937, green: 0.824, blue: 0.114)
    }

    /// Color del texto sobre los botones amarillos (siempre oscuro para máximo contraste).
    var accentButtonForeground: Color {
        Color(red: 0.094, green: 0.094, blue: 0.078)
    }

    /// Fondo de los botones de operación y funciones superiores ("( )", "%", "÷", "×", "−", "+"):
    /// tono oliva/arena cálido que se mantiene reconocible en ambos modos.
    var operationButtonBackground: Color {
        isDark
            ? Color(red: 0.804, green: 0.788, blue: 0.635)
            : Color(red: 0.796, green: 0.780, blue: 0.631)
    }

    /// Color del texto sobre los botones de operación (siempre oscuro para buena legibilidad).
    var operationButtonForeground: Color {
        Color(red: 0.102, green: 0.102, blue: 0.086)
    }

    /// Fondo de los botones numéricos ("0"-"9", ".", "⌫"):
    /// - Claro: gris piedra cálido suave (`#DBDACF`)
    /// - Oscuro: gris carbón oscuro (`#262624`)
    var numberButtonBackground: Color {
        isDark
            ? Color(red: 0.149, green: 0.149, blue: 0.141)
            : Color(red: 0.859, green: 0.855, blue: 0.812)
    }

    /// Color del texto sobre los botones numéricos.
    var numberButtonForeground: Color {
        isDark
            ? Color(red: 0.953, green: 0.953, blue: 0.937)
            : Color(red: 0.106, green: 0.106, blue: 0.094)
    }

    /// Fondo de los botones de la fila científica expandible.
    var scientificButtonBackground: Color {
        isDark
            ? Color(red: 0.196, green: 0.196, blue: 0.184)
            : Color(red: 0.902, green: 0.898, blue: 0.847)
    }

    /// Devuelve el color de fondo adecuado para un estilo de botón específico.
    func backgroundColor(for style: CalculatorButtonStyle) -> Color {
        switch style {
        case .accent:
            return accentButtonBackground
        case .operation:
            return operationButtonBackground
        case .number:
            return numberButtonBackground
        case .scientific:
            return scientificButtonBackground
        }
    }

    /// Devuelve el color de texto/ícono adecuado para un estilo de botón específico.
    func foregroundColor(for style: CalculatorButtonStyle) -> Color {
        switch style {
        case .accent:
            return accentButtonForeground
        case .operation:
            return operationButtonForeground
        case .number, .scientific:
            return numberButtonForeground
        }
    }
}
