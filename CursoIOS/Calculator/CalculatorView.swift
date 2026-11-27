//
//  CalculatorView.swift
//  CursoIOS
//
//  Interfaz principal de la calculadora en SwiftUI.
//  Replica fielmente el diseño en Modo Claro y Modo Oscuro de la imagen de referencia:
//  barra superior minimalista, pantalla con vista previa en vivo, botón desplegable
//  y teclado de botones circulares en 5 filas x 4 columnas.
//  Compatible con iOS 15.0 y versiones superiores.
//

import SwiftUI

/// Vista principal de la calculadora.
struct CalculatorView: View {

    // MARK: - Propiedades

    /// ViewModel propietario del estado de la calculadora (`@StateObject` compatible desde iOS 14+).
    @StateObject private var viewModel: CalculatorViewModel

    /// Esquema de color actual del sistema o sobrescrito por `preferredColorScheme`.
    @Environment(\.colorScheme) private var colorScheme

    /// Inicializador que permite pasar una expresión inicial (ideal para las `#Preview` de Xcode).
    @MainActor
    init(initialExpression: String = "") {
        _viewModel = StateObject(wrappedValue: CalculatorViewModel(initialExpression: initialExpression))
    }

    /// Paleta de colores calculada dinámicamente según el modo claro u oscuro activo.
    private var theme: CalculatorTheme {
        CalculatorTheme(colorScheme: colorScheme)
    }

    // MARK: - Cuerpo de la Vista

    var body: some View {
        ZStack {
            // Fondo de pantalla completo que cubre también las áreas seguras (notch / barra inferior).
            theme.background
                .ignoresSafeArea()

            VStack(spacing: 0) {
                // 1. Barra superior con botón de historial (izquierda) y menú de opciones (derecha).
                topToolbar

                Spacer(minLength: 16)

                // 2. Zona de pantalla: expresión principal y resultado preliminar en tiempo real.
                displayArea

                Spacer(minLength: 12)

                // 3. Botón de flechas (⌃/⌄) para desplegar funciones científicas opcionales.
                scientificToggleBar

                // 4. Fila científica animada (oculta por defecto para mantener el diseño limpio de la imagen).
                if viewModel.isScientificExpanded {
                    scientificButtonsRow
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                        .padding(.bottom, 10)
                }

                // 5. Teclado principal de 5 filas x 4 columnas con botones circulares.
                keypadGrid
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 16)
        }
        // Aplica el tema elegido por el usuario (Claro, Oscuro o Automático del sistema).
        .preferredColorScheme(viewModel.selectedTheme.colorScheme)
        // Hoja modal deslizable que muestra el historial de cálculos realizados.
        .sheet(isPresented: $viewModel.isHistoryPresented) {
            HistorySheetView(viewModel: viewModel, theme: theme)
                .applySheetPresentationStyle()
        }
    }

    // MARK: - Subvistas

    /// Barra superior minimalista con acceso al historial y menú de apariencia.
    private var topToolbar: some View {
        HStack {
            // Botón de historial (reloj con flecha hacia atrás).
            Button {
                viewModel.isHistoryPresented = true
            } label: {
                Image(systemName: "clock.arrow.circlepath")
                    .font(.system(size: 20, weight: .regular))
                    .foregroundStyle(theme.toolbarIcon)
                    .frame(width: 40, height: 40, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Historial de cálculos")

            Spacer()

            // Menú de tres puntos verticales para cambiar entre Modo Claro, Oscuro o Automático.
            Menu {
                Section("Apariencia") {
                    ForEach(AppThemeOption.allCases) { option in
                        Button {
                            withAnimation(.easeInOut(duration: 0.25)) {
                                viewModel.selectedTheme = option
                            }
                        } label: {
                            Label(
                                option.rawValue,
                                systemImage: viewModel.selectedTheme == option ? "checkmark" : option.iconName
                            )
                        }
                    }
                }

                if !viewModel.history.isEmpty {
                    Divider()
                    Button(role: .destructive) {
                        viewModel.clearHistory()
                    } label: {
                        Label("Limpiar historial", systemImage: "trash")
                    }
                }
            } label: {
                // Rotamos el ícono `ellipsis` 90° para obtener exactamente los 3 puntos verticales de la imagen.
                Image(systemName: "ellipsis")
                    .font(.system(size: 18, weight: .medium))
                    .rotationEffect(.degrees(90))
                    .foregroundStyle(theme.toolbarIcon)
                    .frame(width: 40, height: 40, alignment: .trailing)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Más opciones")
        }
    }

    /// Área de visualización de la expresión ingresada y su resultado preliminar.
    private var displayArea: some View {
        VStack(alignment: .trailing, spacing: 10) {
            // GeometryReader + ScrollView horizontal: alinea expresiones cortas a la derecha
            // y permite desplazar horizontalmente expresiones largas (compatible desde iOS 15+).
            GeometryReader { geometry in
                ScrollViewReader { proxy in
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 0) {
                            Spacer(minLength: 0)
                            Text(viewModel.expression.isEmpty ? "0" : viewModel.expression)
                                .font(.system(size: 64, weight: .regular, design: .default))
                                .foregroundStyle(
                                    viewModel.expression.isEmpty ? theme.secondaryText : theme.primaryText
                                )
                                .lineLimit(1)
                                .monospacedDigit()
                                .id("expressionEnd")
                        }
                        .frame(minWidth: geometry.size.width, alignment: .trailing)
                    }
                    .onExpressionChange(of: viewModel.expression) {
                        // Desplaza automáticamente hacia el último carácter escrito.
                        proxy.scrollTo("expressionEnd", anchor: .trailing)
                    }
                }
            }
            .frame(height: 78)

            // Línea inferior: muestra el resultado en tiempo real (ej. "114") o un mensaje de error.
            Group {
                if let errorMessage = viewModel.errorMessage {
                    Text(errorMessage)
                        .font(.system(size: 22, weight: .regular))
                        .foregroundStyle(.red.opacity(0.85))
                } else {
                    Text(viewModel.previewResult.isEmpty ? " " : viewModel.previewResult)
                        .font(.system(size: 36, weight: .regular, design: .default))
                        .foregroundStyle(theme.secondaryText)
                        .monospacedDigit()
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .trailing)
            .animation(.easeInOut(duration: 0.15), value: viewModel.previewResult)
        }
        .padding(.horizontal, 4)
    }

    /// Pequeño botón con flechas arriba/abajo ubicado sobre la columna de "AC".
    private var scientificToggleBar: some View {
        HStack {
            Button {
                withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                    viewModel.isScientificExpanded.toggle()
                }
            } label: {
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(theme.toolbarIcon)
                    .frame(width: 36, height: 32, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .padding(.leading, 8)
            .accessibilityLabel(
                viewModel.isScientificExpanded ? "Ocultar funciones científicas" : "Mostrar funciones científicas"
            )

            Spacer()
        }
        .padding(.bottom, 10)
    }

    /// Fila compacta de botones científicos (`√`, `π`, `^`, `±`).
    private var scientificButtonsRow: some View {
        HStack(spacing: 10) {
            ForEach(CalculatorButton.scientificRow) { button in
                Button {
                    viewModel.handleTap(on: button)
                } label: {
                    Text(button.label ?? "")
                        .font(.system(size: 22, weight: .regular))
                        .foregroundStyle(theme.foregroundColor(for: button.style))
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(
                            Capsule()
                                .fill(theme.backgroundColor(for: button.style))
                        )
                }
                .buttonStyle(CalculatorPressButtonStyle())
                .accessibilityLabel(button.accessibilityLabel)
            }
        }
    }

    /// Cuadrícula principal de 5 filas x 4 columnas con botones perfectamente circulares.
    private var keypadGrid: some View {
        VStack(spacing: 10) {
            ForEach(CalculatorButton.mainRows, id: \.self) { row in
                HStack(spacing: 10) {
                    ForEach(row) { button in
                        CalculatorCircleButton(
                            button: button,
                            theme: theme
                        ) {
                            viewModel.handleTap(on: button)
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Componente de Botón Circular

/// Botón circular reutilizable que se adapta proporcionalmente al ancho disponible.
private struct CalculatorCircleButton: View {
    let button: CalculatorButton
    let theme: CalculatorTheme
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                // Fondo circular con el color correspondiente al tipo de botón.
                Circle()
                    .fill(theme.backgroundColor(for: button.style))

                // Contenido interior: símbolo SF (para borrar) o texto tipográfico limpio.
                if let systemImageName = button.systemImageName {
                    Image(systemName: systemImageName)
                        .font(.system(size: 24, weight: .light))
                        .foregroundStyle(theme.foregroundColor(for: button.style))
                } else if let label = button.label {
                    Text(label)
                        .font(.system(size: fontSize(for: button), weight: fontWeight(for: button)))
                        .foregroundStyle(theme.foregroundColor(for: button.style))
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                }
            }
            // Garantiza que cada botón mantenga una proporción exacta 1:1 (círculo perfecto).
            .aspectRatio(1, contentMode: .fit)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(CalculatorPressButtonStyle())
        .accessibilityLabel(button.accessibilityLabel)
    }

    /// Ajusta el tamaño de fuente según el símbolo para lograr balance óptico idéntico a la imagen.
    private func fontSize(for button: CalculatorButton) -> CGFloat {
        switch button {
        case .clear, .parentheses:
            return 28
        case .percent:
            return 30
        case .divide, .multiply, .subtract, .add, .equals:
            return 36
        default:
            return 32
        }
    }

    /// Ajusta el grosor tipográfico para distinguir suavemente operadores y dígitos.
    private func fontWeight(for button: CalculatorButton) -> Font.Weight {
        switch button {
        case .divide, .multiply, .subtract, .add:
            return .light
        case .equals:
            return .regular
        default:
            return .regular
        }
    }
}

// MARK: - Estilo de Pulsación (Animación táctil)

/// Estilo de botón personalizado que reduce ligeramente la escala y atenúa la opacidad al tocarlo.
private struct CalculatorPressButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.93 : 1.0)
            .opacity(configuration.isPressed ? 0.82 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

// MARK: - Hoja Modal de Historial

/// Vista presentada al tocar el ícono de reloj superior izquierdo.
private struct HistorySheetView: View {
    @ObservedObject var viewModel: CalculatorViewModel
    let theme: CalculatorTheme

    var body: some View {
        // Usamos NavigationStack en iOS 16+ y NavigationView como respaldo en iOS 15.
        if #available(iOS 16.0, *) {
            NavigationStack {
                historyContent
            }
        } else {
            NavigationView {
                historyContent
            }
            .navigationViewStyle(.stack)
        }
    }

    /// Contenido reutilizable de la pantalla de historial.
    private var historyContent: some View {
        Group {
            if viewModel.history.isEmpty {
                // Estado vacío compatible con todas las versiones desde iOS 15+.
                VStack(spacing: 12) {
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.system(size: 44, weight: .light))
                        .foregroundStyle(theme.secondaryText)

                    Text("Sin historial")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(theme.primaryText)

                    Text("Las operaciones que calcules con '=' aparecerán aquí.")
                        .font(.subheadline)
                        .foregroundStyle(theme.secondaryText)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(viewModel.history) { item in
                    Button {
                        viewModel.selectHistoryItem(item)
                    } label: {
                        VStack(alignment: .trailing, spacing: 4) {
                            Text(item.expression)
                                .font(.title3)
                                .foregroundStyle(theme.secondaryText)
                            Text("= \(item.result)")
                                .font(.title2.weight(.medium))
                                .foregroundStyle(theme.primaryText)
                        }
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .padding(.vertical, 4)
                    }
                    .listRowBackground(theme.background)
                }
                .listStyle(.plain)
            }
        }
        .background(theme.background)
        .navigationTitle("Historial")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if !viewModel.history.isEmpty {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Limpiar", role: .destructive) {
                        viewModel.clearHistory()
                    }
                }
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("Cerrar") {
                    viewModel.isHistoryPresented = false
                }
            }
        }
    }
}

// MARK: - Helpers de Compatibilidad de Versiones de iOS

private extension View {
    /// Observa cambios de valor usando la API moderna en iOS 17+ y la API clásica en iOS 15–16
    /// para compilar sin errores ni advertencias de obsolescencia.
    @ViewBuilder
    func onExpressionChange<V: Equatable>(of value: V, perform action: @escaping () -> Void) -> some View {
        if #available(iOS 17.0, *) {
            self.onChange(of: value) { _, _ in
                action()
            }
        } else {
            self.onChange(of: value) { _ in
                action()
            }
        }
    }

    /// Aplica alturas intermedias (`presentationDetents`) cuando el dispositivo corre iOS 16 o superior.
    @ViewBuilder
    func applySheetPresentationStyle() -> some View {
        if #available(iOS 16.0, *) {
            self
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        } else {
            self
        }
    }
}

// MARK: - Previews de Xcode (Modo Claro y Modo Oscuro como la imagen)

#Preview("Modo Claro (89+25)") {
    CalculatorView(initialExpression: "89+25")
        .preferredColorScheme(.light)
}

#Preview("Modo Oscuro (89+25)") {
    CalculatorView(initialExpression: "89+25")
        .preferredColorScheme(.dark)
}
