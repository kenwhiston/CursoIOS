//
//  ContentView.swift
//  CursoIOS
//
//  Created by Whiston Kendrick Borja Reyna on 25/11/26.
//

import SwiftUI

/// Vista raíz cargada al iniciar la aplicación.
/// Delega toda la interfaz al módulo `CalculatorView` para mantener una arquitectura limpia.
struct ContentView: View {
    var body: some View {
        CalculatorView()
    }
}

// MARK: - Previews

#Preview("Claro") {
    ContentView()
        .preferredColorScheme(.light)
}

#Preview("Oscuro") {
    ContentView()
        .preferredColorScheme(.dark)
}
