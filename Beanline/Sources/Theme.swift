import SwiftUI

struct Theme {
    static let accent = Color("AccentColor")
    static let gradientStart = Color("GradientStart")
    
    static let gradient = LinearGradient(
        gradient: Gradient(colors: [gradientStart, accent]),
        startPoint: .top,
        endPoint: .bottom
    )
} 