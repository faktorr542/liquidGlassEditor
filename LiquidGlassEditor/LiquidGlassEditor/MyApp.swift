import SwiftUI

@main
struct MyApp: App {
    init() {
        // CLI-режим обрабатывается до создания окна. Если аргументов нет,
        // приложение запускается как обычно.
        MainActor.assumeIsolated {
            CLIRunner.runIfNeeded()
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        // Без явного размера окно подстраивается под самую длинную строку
        // сгенерированного кода и может вырасти шире экрана.
        .defaultSize(width: 1240, height: 820)
        .windowResizability(.contentMinSize)
    }
}
