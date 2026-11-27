//
//  CalculatorEngine.swift
//  CursoIOS
//
//  Motor matemático seguro basado en un analizador sintáctico de descenso recursivo
//  (Recursive Descent Parser). Evalúa expresiones con precedencia de operadores,
//  paréntesis, porcentajes, decimales, potencias y raíces sin riesgo de cierres inesperados.
//

import Foundation

/// Errores posibles durante el análisis o la evaluación de una expresión matemática.
enum CalculatorError: Error, Equatable {
    /// La expresión está incompleta o mal formada (por ejemplo: "8+" o "()").
    case invalidSyntax
    /// Se intentó dividir entre cero.
    case divisionByZero
    /// El resultado no es un número real válido (ejemplo: raíz cuadrada de un número negativo o desbordamiento).
    case mathDomainError
}

/// Motor puro (sin estado mutable) encargado de evaluar expresiones y formatear resultados.
struct CalculatorEngine {

    // MARK: - API Pública

    /// Evalúa una expresión en formato de texto (ejemplo: "89+25", "(10+5)×2", "50%", "√16")
    /// y devuelve el resultado numérico `Double`.
    static func evaluate(_ rawExpression: String) throws -> Double {
        // 1. Limpiamos espacios innecesarios.
        let cleaned = rawExpression.replacingOccurrences(of: " ", with: "")
        guard !cleaned.isEmpty else {
            throw CalculatorError.invalidSyntax
        }

        // 2. Convertimos la cadena en una secuencia de tokens matemáticos.
        let tokens = try tokenize(cleaned)
        guard !tokens.isEmpty else {
            throw CalculatorError.invalidSyntax
        }

        // 3. Ejecutamos el parser respetando la precedencia matemática estándar.
        var parser = ExpressionParser(tokens: tokens)
        let value = try parser.parseExpression()

        // Verificamos que se hayan consumido todos los tokens (no quedó basura al final).
        guard parser.isAtEnd else {
            throw CalculatorError.invalidSyntax
        }

        // Validamos que el resultado sea finito y no NaN.
        guard value.isFinite, !value.isNaN else {
            throw CalculatorError.mathDomainError
        }

        return value
    }

    /// Intenta evaluar la expresión para mostrar una vista previa en tiempo real (como "114" debajo de "89+25").
    /// Si la expresión está incompleta o aún no contiene operadores, devuelve `nil` sin mostrar error.
    static func previewResult(for expression: String) -> String? {
        // Solo mostramos vista previa si la expresión contiene algún operador o símbolo calculable.
        let calculableSymbols: Set<Character> = ["+", "−", "-", "×", "÷", "%", "^", "√", "π", "("]
        let hasOperation = expression.contains { calculableSymbols.contains($0) }
        guard hasOperation else { return nil }

        // Cerramos temporalmente paréntesis abiertos para ofrecer vista previa fluida mientras escribe.
        var balanced = expression
        let openCount = balanced.filter { $0 == "(" }.count
        let closeCount = balanced.filter { $0 == ")" }.count
        if openCount > closeCount {
            balanced.append(String(repeating: ")", count: openCount - closeCount))
        }

        guard let value = try? evaluate(balanced) else {
            return nil
        }

        return formatResult(value)
    }

    /// Formatea un `Double` a una cadena limpia para pantalla:
    /// - Elimina decimales innecesarios (`114.0` -> `"114"`).
    /// - Corrige ruido de punto flotante (`0.1 + 0.2` -> `"0.3"`).
    /// - Usa notación científica para números extremadamente grandes o pequeños.
    static func formatResult(_ value: Double) -> String {
        // Evitamos mostrar "-0".
        let normalized = value == 0 ? 0 : value
        let absValue = abs(normalized)

        // Si el número es muy grande o muy cercano a cero, usamos notación científica compacta.
        if absValue != 0 && (absValue >= 1e12 || absValue < 1e-8) {
            let scientificFormatter = NumberFormatter()
            scientificFormatter.numberStyle = .scientific
            scientificFormatter.maximumSignificantDigits = 8
            scientificFormatter.locale = Locale(identifier: "en_US_POSIX")
            return scientificFormatter.string(from: NSNumber(value: normalized)) ?? "\(normalized)"
        }

        // Redondeamos a 10 cifras decimales significativas para evitar errores binarios como 0.30000000000000004.
        let rounded = (normalized * 1e10).rounded() / 1e10

        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.maximumFractionDigits = 10
        formatter.minimumFractionDigits = 0
        formatter.locale = Locale(identifier: "en_US_POSIX")

        return formatter.string(from: NSNumber(value: rounded)) ?? "\(rounded)"
    }

    // MARK: - Tokenizador (Análisis Léxico)

    /// Unidades léxicas que entiende el analizador matemático.
    private enum Token: Equatable {
        case number(Double)
        case plus           // +
        case minus          // − o -
        case multiply       // ×
        case divide         // ÷
        case percent        // %
        case power          // ^
        case squareRoot     // √
        case leftParen      // (
        case rightParen     // )
    }

    /// Convierte el texto de la expresión en una lista de `Token`.
    /// También inserta multiplicaciones implícitas cuando corresponde (ejemplo: `2(3+4)` -> `2 × (3+4)` o `2π` -> `2 × π`).
    private static func tokenize(_ expression: String) throws -> [Token] {
        var tokens: [Token] = []
        let characters = Array(expression)
        var index = 0

        /// Inserta un token `.multiply` automáticamente si el token anterior es un valor cerrado
        /// (número, paréntesis de cierre o porcentaje).
        func insertImplicitMultiplyIfNeeded() {
            guard let last = tokens.last else { return }
            switch last {
            case .number, .rightParen, .percent:
                tokens.append(.multiply)
            default:
                break
            }
        }

        while index < characters.count {
            let char = characters[index]

            // Si encontramos un dígito o punto decimal, leemos el número completo.
            if char.isNumber || char == "." {
                insertImplicitMultiplyIfNeeded()
                var numberString = ""
                var hasDecimalPoint = false

                while index < characters.count {
                    let current = characters[index]
                    if current.isNumber {
                        numberString.append(current)
                        index += 1
                    } else if current == "." {
                        // Un mismo número no puede contener dos puntos decimales.
                        if hasDecimalPoint {
                            throw CalculatorError.invalidSyntax
                        }
                        hasDecimalPoint = true
                        numberString.append(current)
                        index += 1
                    } else {
                        break
                    }
                }

                guard let value = Double(numberString) else {
                    throw CalculatorError.invalidSyntax
                }
                tokens.append(.number(value))
                continue
            }

            // Procesamos operadores y símbolos especiales.
            switch char {
            case "+":
                tokens.append(.plus)
            case "−", "-":
                tokens.append(.minus)
            case "×", "*":
                tokens.append(.multiply)
            case "÷", "/":
                tokens.append(.divide)
            case "%":
                tokens.append(.percent)
            case "^":
                tokens.append(.power)
            case "√":
                insertImplicitMultiplyIfNeeded()
                tokens.append(.squareRoot)
            case "π":
                insertImplicitMultiplyIfNeeded()
                tokens.append(.number(Double.pi))
            case "(":
                insertImplicitMultiplyIfNeeded()
                tokens.append(.leftParen)
            case ")":
                tokens.append(.rightParen)
            default:
                throw CalculatorError.invalidSyntax
            }

            index += 1
        }

        return tokens
    }

    // MARK: - Parser de Descenso Recursivo (Gramática Matemática)

    /// Gramática implementada de menor a mayor precedencia:
    /// 1. `expression` -> `term (('+' | '−') term)*`
    /// 2. `term`       -> `power (('×' | '÷') power)*`
    /// 3. `power`      -> `unary ('^' power)?`
    /// 4. `unary`      -> `('+' | '−' | '√') unary | postfix`
    /// 5. `postfix`    -> `primary ('%')*`
    /// 6. `primary`    -> `NUMBER | '(' expression ')'`
    private struct ExpressionParser {
        let tokens: [Token]
        var position: Int = 0

        /// Indica si ya se procesaron todos los tokens.
        var isAtEnd: Bool {
            position >= tokens.count
        }

        /// Observa el token actual sin avanzar el puntero.
        var current: Token? {
            isAtEnd ? nil : tokens[position]
        }

        /// Avanza al siguiente token.
        mutating func advance() {
            position += 1
        }

        /// Nivel 1: Sumas y restas.
        mutating func parseExpression() throws -> Double {
            var left = try parseTerm()

            while let token = current {
                switch token {
                case .plus:
                    advance()
                    let right = try parseTerm()
                    left += right
                case .minus:
                    advance()
                    let right = try parseTerm()
                    left -= right
                default:
                    return left
                }
            }

            return left
        }

        /// Nivel 2: Multiplicaciones y divisiones.
        mutating func parseTerm() throws -> Double {
            var left = try parsePower()

            while let token = current {
                switch token {
                case .multiply:
                    advance()
                    let right = try parsePower()
                    left *= right
                case .divide:
                    advance()
                    let right = try parsePower()
                    guard right != 0 else {
                        throw CalculatorError.divisionByZero
                    }
                    left /= right
                default:
                    return left
                }
            }

            return left
        }

        /// Nivel 3: Potencias (asociativas a la derecha, ej: 2^3^2 = 2^9).
        mutating func parsePower() throws -> Double {
            let base = try parseUnary()

            if current == .power {
                advance()
                let exponent = try parsePower()
                let result = pow(base, exponent)
                guard result.isFinite, !result.isNaN else {
                    throw CalculatorError.mathDomainError
                }
                return result
            }

            return base
        }

        /// Nivel 4: Operadores prefijos unarios (+, −, √).
        mutating func parseUnary() throws -> Double {
            guard let token = current else {
                throw CalculatorError.invalidSyntax
            }

            switch token {
            case .plus:
                advance()
                return try parseUnary()
            case .minus:
                advance()
                return -(try parseUnary())
            case .squareRoot:
                advance()
                let operand = try parseUnary()
                guard operand >= 0 else {
                    throw CalculatorError.mathDomainError
                }
                return sqrt(operand)
            default:
                return try parsePostfix()
            }
        }

        /// Nivel 5: Operador posfijo de porcentaje (`%` divide entre 100).
        mutating func parsePostfix() throws -> Double {
            var value = try parsePrimary()

            while current == .percent {
                advance()
                value /= 100.0
            }

            return value
        }

        /// Nivel 6: Números literales y subexpresiones entre paréntesis.
        mutating func parsePrimary() throws -> Double {
            guard let token = current else {
                throw CalculatorError.invalidSyntax
            }

            switch token {
            case .number(let value):
                advance()
                return value
            case .leftParen:
                advance() // Consume '('
                let innerValue = try parseExpression()
                guard current == .rightParen else {
                    throw CalculatorError.invalidSyntax
                }
                advance() // Consume ')'
                return innerValue
            default:
                throw CalculatorError.invalidSyntax
            }
        }
    }
}
