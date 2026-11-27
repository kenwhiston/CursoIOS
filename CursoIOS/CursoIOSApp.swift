//
//  CursoIOSApp.swift
//  CursoIOS
//
//  Created by Whiston Kendrick Borja Reyna on 25/11/26.
//

import SwiftUI

/// Punto de entrada principal de la aplicación SwiftUI.
/// El atributo `@main` indica a Swift que esta estructura arranca el ciclo de vida de la app.
@main
struct CursoIOSApp: App {

    /// Define las escenas (ventanas) de la aplicación.
    var body: some Scene {
        WindowGroup {
            // Vista inicial que renderiza nuestra calculadora.
            ContentView()
        }
    }
}
