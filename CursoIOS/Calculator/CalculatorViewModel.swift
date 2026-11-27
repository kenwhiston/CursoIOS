//
//  CalculatorViewModel.swift
//  CursoIOS
//
//  ViewModel encargado de gestionar el estado reactivo de la calculadora,
//  la lógica de entrada de botones, la vista previa en vivo y el historial.
//  Usa `ObservableObject` y `@Published` para garantizar compatibilidad desde iOS 15 en adelante.
//

import Combine
import Foundation
#if canImport(UIKit)
import UIKit
#endif

/// Controlador de estado observable (`ObservableObject`) que conecta la vista SwiftUI con el motor matemático.
/// Se marca con `@MainActor` para garantizar que todas las actualizaciones de interfaz ocurran en el hilo principal.
@MainActor
final class CalculatorViewModel: ObservableObject {

    // MARK: - Propiedades de Estado (Publicadas para SwiftUI)

    /// Expresión matemática visible en la línea principal superior (ejemplo: "89+25").
    @Published var expression: String

    /// Vista previa del resultado calculado en tiempo real (ejemplo: "114").
    @Published var previewResult: String

    /// Mensaje de error puntual si ocurre una operación inválida (ejemplo: división entre cero).
    @Published var errorMessage: String?

    /// Lista de operaciones pasadas ordenadas desde la más reciente.
    @Published var history: [CalculationHistoryItem] = []

    /// Controla si la hoja modal del historial está visible.
    @Published var isHistoryPresented: Bool = false

    /// Controla si la fila científica extra (`√`, `π`, `^`, `±`) está desplegada.
    @Published var isScientificExpanded: Bool = false

    /// Preferencia de tema seleccionada por el usuario desde el menú superior derecho.
    @Published var selectedTheme: AppThemeOption = .system

    // MARK: - Propiedades Privadas de Control

    /// Indica si el usuario acaba de pulsar `=` y la pantalla muestra un resultado recién calculado.
    private var justEvaluated: Bool = false

    /// Conjunto de operadores binarios básicos para validar reemplazos y reglas de escritura.
    private let binaryOperators: Set<Character> = ["+", "−", "×", "÷", "^"]

    // MARK: - Inicialización

    /// Inicializa la calculadora. Permite inyectar una expresión inicial para las `#Preview` de Xcode.
    init(initialExpression: String = "") {
        self.expression = initialExpression
        self.previewResult = CalculatorEngine.previewResult(for: initialExpression) ?? ""
    }

    // MARK: - Acciones de Botones

    /// Punto de entrada único cuando el usuario pulsa cualquier botón del teclado.
    func handleTap(on button: CalculatorButton) {
        // Generamos una respuesta táctil ligera compatible con todas las versiones de iOS.
        triggerHapticFeedback()

        // Si había un error en pantalla y el usuario pulsa otro botón, limpiamos el estado de error.
        if errorMessage != nil {
            errorMessage = nil
            expression = ""
            previewResult = ""
        }

        switch button {
        case .clear:
            clearAll()
        case .backspace:
            deleteLastCharacter()
        case .equals:
            evaluateFinalExpression()
        case .parentheses:
            insertSmartParenthesis()
        case .decimal:
            insertDecimalPoint()
        case .percent:
            insertPercent()
        case .add, .subtract, .multiply, .divide, .power:
            insertOperator(button.rawValue)
        case .squareRoot:
            insertSquareRoot()
        case .pi:
            insertPi()
        case .toggleSign:
            toggleCurrentSign()
        case .zero, .one, .two, .three, .four, .five, .six, .seven, .eight, .nine:
            insertDigit(button.rawValue)
        }
    }

    /// Carga una operación del historial de vuelta a la pantalla principal.
    func selectHistoryItem(_ item: CalculationHistoryItem) {
        expression = item.result
        previewResult = ""
        errorMessage = nil
        justEvaluated = true
        isHistoryPresented = false
    }

    /// Elimina todos los registros guardados en el historial.
    func clearHistory() {
        history.removeAll()
    }

    // MARK: - Lógica Privada de Edición de la Expresión

    /// Produce una vibración háptica sutil usando UIKit (compatible desde iOS 10+).
    private func triggerHapticFeedback() {
        #if canImport(UIKit)
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.impactOccurred()
        #endif
    }

    /// Restablece por completo la expresión y el resultado preliminar (botón "AC").
    private func clearAll() {
        expression = ""
        previewResult = ""
        errorMessage = nil
        justEvaluated = false
    }

    /// Borra el último carácter escrito (botón "⌫").
    private func deleteLastCharacter() {
        guard !expression.isEmpty else { return }
        expression.removeLast()
        justEvaluated = false
        updateLivePreview()
    }

    /// Inserta un dígito numérico (`0` al `9`).
    private func insertDigit(_ digit: String) {
        // Si venimos de presionar '=', empezar a escribir un número nuevo inicia un cálculo fresco.
        if justEvaluated {
            expression = ""
            justEvaluated = false
        }

        // Evitamos múltiples ceros iniciales innecesarios (ejemplo: "00" -> "0").
        let currentSegment = currentNumberSegment()
        if currentSegment == "0" {
            if digit == "0" {
                return
            } else {
                expression.removeLast()
            }
        }

        expression.append(digit)
        updateLivePreview()
    }

    /// Inserta el punto decimal verificando que el número actual no tenga ya un punto.
    private func insertDecimalPoint() {
        if justEvaluated {
            expression = "0."
            justEvaluated = false
            updateLivePreview()
            return
        }

        // Si el segmento numérico actual ya contiene un punto, ignoramos la pulsación.
        if currentNumberSegment().contains(".") {
            return
        }

        // Si estamos al inicio o justo después de un operador/paréntesis, anteponemos "0.".
        if let last = expression.last, last.isNumber {
            expression.append(".")
        } else {
            expression.append("0.")
        }

        updateLivePreview()
    }

    /// Inserta un operador binario (`+`, `−`, `×`, `÷`, `^`) evitando operadores duplicados.
    private func insertOperator(_ symbol: String) {
        justEvaluated = false

        // Caso especial: permitir signo negativo al comienzo o justo después de '('.
        if expression.isEmpty {
            if symbol == "−" {
                expression.append(symbol)
            }
            return
        }

        guard let last = expression.last else { return }

        // Si el último carácter ya es un operador binario, lo reemplazamos por el nuevo.
        if binaryOperators.contains(last) {
            // Evitamos sobreescribir un signo negativo solitario al inicio con otro operador.
            if expression.count == 1 && last == "−" {
                return
            }
            expression.removeLast()
            expression.append(symbol)
            updateLivePreview()
            return
        }

        // Después de '(' o '√' solo se permite el signo negativo.
        if last == "(" || last == "√" {
            if symbol == "−" {
                expression.append(symbol)
            }
            return
        }

        // Si el último carácter es un punto suelto (ej. "5."), lo limpiamos antes de añadir el operador.
        if last == "." {
            expression.removeLast()
        }

        expression.append(symbol)
        updateLivePreview()
    }

    /// Inserta el símbolo de porcentaje `%` solo cuando precede un número, paréntesis de cierre o `π`.
    private func insertPercent() {
        justEvaluated = false
        guard let last = expression.last else { return }

        if last.isNumber || last == ")" || last == "π" {
            expression.append("%")
            updateLivePreview()
        }
    }

    /// Inserta automáticamente `(` o `)` analizando el balance de paréntesis abiertos y el último carácter.
    private func insertSmartParenthesis() {
        if justEvaluated {
            expression = "("
            justEvaluated = false
            updateLivePreview()
            return
        }

        let openCount = expression.filter { $0 == "(" }.count
        let closeCount = expression.filter { $0 == ")" }.count

        guard let last = expression.last else {
            // Expresión vacía -> abrimos paréntesis.
            expression.append("(")
            updateLivePreview()
            return
        }

        let canClose = openCount > closeCount && (last.isNumber || last == ")" || last == "%" || last == "π")
        if canClose {
            expression.append(")")
        } else {
            expression.append("(")
        }

        updateLivePreview()
    }

    /// Inserta el operador de raíz cuadrada `√`.
    private func insertSquareRoot() {
        if justEvaluated {
            expression = "√"
            justEvaluated = false
            updateLivePreview()
            return
        }
        expression.append("√")
        updateLivePreview()
    }

    /// Inserta la constante matemática `π`.
    private func insertPi() {
        if justEvaluated {
            expression = "π"
            justEvaluated = false
            updateLivePreview()
            return
        }
        expression.append("π")
        updateLivePreview()
    }

    /// Alterna el signo positivo/negativo de la expresión actual o del último número escrito.
    private func toggleCurrentSign() {
        guard !expression.isEmpty else {
            expression = "−"
            return
        }

        if expression.hasPrefix("−") && !expression.dropFirst().contains(where: { binaryOperators.contains($0) }) {
            expression.removeFirst()
        } else if !expression.contains(where: { binaryOperators.contains($0) }) {
            expression = "−" + expression
        } else if expression.hasSuffix("(−") {
            expression.removeLast(2)
        } else {
            expression.append("(−")
        }

        justEvaluated = false
        updateLivePreview()
    }

    /// Evalúa la expresión definitiva al pulsar el botón amarillo `=`.
    private func evaluateFinalExpression() {
        guard !expression.isEmpty else { return }

        // Cerramos automáticamente cualquier paréntesis que el usuario haya dejado abierto.
        var finalExpression = expression
        let openCount = finalExpression.filter { $0 == "(" }.count
        let closeCount = finalExpression.filter { $0 == ")" }.count
        if openCount > closeCount {
            finalExpression.append(String(repeating: ")", count: openCount - closeCount))
        }

        do {
            let numericResult = try CalculatorEngine.evaluate(finalExpression)
            let formattedResult = CalculatorEngine.formatResult(numericResult)

            // Guardamos en el historial solo si hubo un cálculo real distinto del resultado simple.
            if finalExpression != formattedResult {
                let item = CalculationHistoryItem(expression: finalExpression, result: formattedResult)
                history.insert(item, at: 0)
            }

            // Mostramos el resultado como la nueva expresión principal y limpiamos la vista previa.
            expression = formattedResult
            previewResult = ""
            errorMessage = nil
            justEvaluated = true
        } catch CalculatorError.divisionByZero {
            errorMessage = "No se puede dividir entre 0"
            previewResult = ""
        } catch {
            errorMessage = "Error de formato"
            previewResult = ""
        }
    }

    /// Recalcula la vista previa en tiempo real (ejemplo: muestra "114" debajo de "89+25").
    private func updateLivePreview() {
        errorMessage = nil
        previewResult = CalculatorEngine.previewResult(for: expression) ?? ""
    }

    /// Devuelve el fragmento numérico más reciente al final de la expresión (útil para validar puntos y ceros).
    private func currentNumberSegment() -> String {
        var segment = ""
        for char in expression.reversed() {
            if char.isNumber || char == "." {
                segment.insert(char, at: segment.startIndex)
            } else {
                break
            }
        }
        return segment
    }
}
