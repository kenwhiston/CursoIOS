//
//  CursoIOSApp.swift
//  CursoIOS
//
//  Created by Whiston Kendrick Borja Reyna on 25/11/26.
//

import CoreData
import SwiftUI

/// Punto de entrada principal de la aplicación SwiftUI.
/// El atributo `@main` indica a Swift que esta estructura arranca el ciclo de vida de la app.
@main
struct CursoIOSApp: App {

    /// Pila principal de Core Data compartida para persistencia offline de PokéAPI.
    private let persistenceController = PersistenceController.shared

    /// Define las escenas (ventanas) de la aplicación.
    var body: some Scene {
        WindowGroup {
            // Vista raíz que aloja el NavigationStack con el Home (Calculadora y Pokédex).
            ContentView()
                // Inyectamos el contexto principal de Core Data en el entorno de SwiftUI.
                .environment(\.managedObjectContext, persistenceController.container.viewContext)
        }
    }
}
