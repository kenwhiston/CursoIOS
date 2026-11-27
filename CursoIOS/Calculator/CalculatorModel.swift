//
//  CalculatorModel.swift
//  CursoIOS
//
//  Modelos de datos para los botones, historial y tema de la calculadora.
//

import Foundation
import SwiftUI

/// Define el estilo visual de cada botón de la calculadora.
/// Permite agrupar los colores exactos del diseño en modo claro y modo oscuro.
enum CalculatorButtonStyle {
    /// Botones de acción destacada en amarillo brillante ("AC" y "=").
    case accent
    /// Botones de operadores y funciones en tono oliva/arena ("( )", "%", "÷", "×", "−", "+").
    case operation
    /// Botones numéricos y utilidades en gris cálido (claro) o carbón oscuro (oscuro).
    case number
    /// Botones compactos de la fila científica expandible ("√", "π", "^", "±").
    case scientific
}

/// Representa cada botón disponible en la calculadora.
/// Conforma `Identifiable` y `Hashable` para poder renderizarlo fácilmente con `ForEach` en SwiftUI.
enum CalculatorButton: String, Identifiable, Hashable {
    // MARK: - Fila 1 (Funciones superiores y división)
    case clear = "AC"
    case parentheses = "( )"
    case percent = "%"
    case divide = "÷"

    // MARK: - Fila 2
    case seven = "7"
    case eight = "8"
    case nine = "9"
    case multiply = "×"

    // MARK: - Fila 3
    case four = "4"
    case five = "5"
    case six = "6"
    case subtract = "−"

    // MARK: - Fila 4
    case one = "1"
    case two = "2"
    case three = "3"
    case add = "+"

    // MARK: - Fila 5
    case zero = "0"
    case decimal = "."
    case backspace = "backspace"
    case equals = "="

    // MARK: - Fila científica opcional (se muestra al pulsar el botón ⌄/⌃)
    case squareRoot = "√"
    case pi = "π"
    case power = "^"
    case toggleSign = "±"

    /// Identificador único requerido por `Identifiable` (usa el texto crudo del enum).
    var id: String { rawValue }

    /// Texto que se dibuja dentro del botón (si el botón usa un símbolo SF, devuelve `nil`).
    var label: String? {
        switch self {
        case .backspace:
            // El botón de borrado se dibuja con un ícono SF Symbol en lugar de texto.
            return nil
        default:
            return rawValue
        }
    }

    /// Nombre del ícono SF Symbol cuando el botón se representa de forma gráfica.
    var systemImageName: String? {
        switch self {
        case .backspace:
            return "delete.left"
        default:
            return nil
        }
    }

    /// Etiqueta descriptiva para accesibilidad (VoiceOver).
    var accessibilityLabel: String {
        switch self {
        case .clear: return "Borrar todo"
        case .parentheses: return "Paréntesis"
        case .percent: return "Porcentaje"
        case .divide: return "Dividir"
        case .multiply: return "Multiplicar"
        case .subtract: return "Restar"
        case .add: return "Sumar"
        case .decimal: return "Punto decimal"
        case .backspace: return "Borrar último carácter"
        case .equals: return "Igual"
        case .squareRoot: return "Raíz cuadrada"
        case .pi: return "Pi"
        case .power: return "Potencia"
        case .toggleSign: return "Cambiar signo"
        default: return rawValue
        }
    }

    /// Devuelve el estilo visual correspondiente a cada botón según el diseño de referencia.
    var style: CalculatorButtonStyle {
        switch self {
        case .clear, .equals:
            return .accent
        case .parentheses, .percent, .divide, .multiply, .subtract, .add:
            return .operation
        case .squareRoot, .pi, .power, .toggleSign:
            return .scientific
        default:
            return .number
        }
    }

    /// Distribución oficial de las 5 filas x 4 columnas del teclado principal.
    static let mainRows: [[CalculatorButton]] = [
        [.clear, .parentheses, .percent, .divide],
        [.seven, .eight, .nine, .multiply],
        [.four, .five, .six, .subtract],
        [.one, .two, .three, .add],
        [.zero, .decimal, .backspace, .equals]
    ]

    /// Fila extra de funciones científicas que se despliega al tocar las flechas ⌃/⌄.
    static let scientificRow: [CalculatorButton] = [
        .squareRoot, .pi, .power, .toggleSign
    ]
}

/// Representa un registro guardado en el historial de cálculos realizados.
struct CalculationHistoryItem: Identifiable, Hashable {
    /// Identificador único para la lista de historial.
    let id = UUID()
    /// Expresión matemática evaluada (ejemplo: "89+25").
    let expression: String
    /// Resultado obtenido formateado (ejemplo: "114").
    let result: String
    /// Fecha y hora en que se realizó el cálculo.
    let date: Date = Date()
}

/// Opciones disponibles en el menú superior derecho para controlar el tema de color.
enum AppThemeOption: String, CaseIterable, Identifiable {
    case system = "Automático"
    case light = "Modo Claro"
    case dark = "Modo Oscuro"

    var id: String { rawValue }

    /// Convierte la opción seleccionada al `ColorScheme` que entiende SwiftUI.
    /// Devuelve `nil` cuando se deja en modo automático (sigue la configuración de iOS).
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    /// Ícono SF Symbol representativo para mostrar en el menú.
    var iconName: String {
        switch self {
        case .system: return "circle.lefthalf.filled"
        case .light: return "sun.max"
        case .dark: return "moon"
        }
    }
}
