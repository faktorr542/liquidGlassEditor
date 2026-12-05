import SwiftUI

extension Color {
    /// Системный фон окна. Используется в динамических фонах.
    static var platformTextBackground: Color {
        Color(nsColor: .windowBackgroundColor)
    }
}
