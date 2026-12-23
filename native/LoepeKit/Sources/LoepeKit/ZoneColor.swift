#if canImport(SwiftUI)
import SwiftUI

extension Zone {
    public var color: Color {
        Color(
            red: Double(hex >> 16 & 0xFF) / 255,
            green: Double(hex >> 8 & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255)
    }

    /// Lesbar tekstfarge oppå `color`.
    public var textColor: Color { usesDarkText ? Color(white: 0.07) : .white }
}
#endif
