import SwiftUI

struct CaffeineRingView: View {
    var currentValue: Double
    var maxValue: Double
    var lineWidth: CGFloat = 18
    var ringSize: CGFloat = 150
    let maxRings = 3

    // --- Color Definitions ---
    static let ring0InitialGreen = Color(hue: 0.33, saturation: 0.9, brightness: 0.85)
    static let ring0MidOrange = Color(hue: 0.08, saturation: 1.0, brightness: 0.95) // Orange pivot point
    static let ring0EndRed = Color(hue: 0.0, saturation: 1.0, brightness: 1.0) // Vibrant Red

    static let ring1GradientEnd = Color(hue: 0.0, saturation: 1.0, brightness: 0.88) // "Heller Dunkelrot" - Step 1
    static let ring2GradientEnd = Color(hue: 0.0, saturation: 1.0, brightness: 0.76) // "Heller Dunkelrot" - Step 2 (darker than step 1, but brighter than before)
    // --- End Color Definitions ---

    private func progressForRing(_ ringIndex: Int) -> Double {
        guard maxValue > 0 else { return 0 }
        let overallProgress = currentValue / maxValue
        let progressInThisRing = overallProgress - Double(ringIndex)
        return min(max(progressInThisRing, 0), 1.0)
    }

    // Helper to get HSB components (approximated for standard Colors if not directly available)
    // For simplicity, we are defining colors with HSB directly where needed.

    private func interpolateColor(from color1: Color, to color2: Color, factor: Double) -> Color {
        // This is a simplified interpolation and works best if Color instances hold accessible RGB or HSB.
        // For robust HSB interpolation, you'd ideally extract HSB from both and interpolate each component.
        // Given SwiftUI's Color opacity, true component interpolation is complex without more tools.
        // We will rely on the gradient for smooth visual transition where exact component math is hard.
        
        // Crude interpolation for the demo - gradients will do the heavy lifting for smoothness.
        if factor <= 0 { return color1 }
        if factor >= 1 { return color2 }
        
        // Fallback to stepping for non-gradient path if precise interpolation isn't clean
        // For Ring 0, we'll use segments with defined end-colors and let gradient handle the actual smooth transition if possible
        // or rely on the visual steps if not using a gradient for Ring 0.
        return factor < 0.5 ? color1 : color2 // Basic switch, not a true interpolation
    }

    private func strokeStyle(forRingIndex ringIndex: Int, progressInRing: Double) -> AnyShapeStyle {
        let startAngle = Angle.degrees(-90)
        let endAngleForGradient = Angle.degrees(270) // Full circle for gradient definition

        if ringIndex == 0 {
            // Ring 0: Dynamic color change from Green to Orange to Red
            // This will be a segmented approach for color definition, not a single gradient for the whole ring 0.
            let color: Color
            if progressInRing <= 0 {
                color = Self.ring0InitialGreen.opacity(0.7)
            } else if progressInRing <= 0.6 { // Green to Orange segment
                let factor = progressInRing / 0.6
                // Conceptual interpolation for the first segment (Green -> Orange)
                // For actual smooth transition, an AngularGradient could be used here too, or rely on animation.
                // Let's define it as tending towards Orange.
                 color = interpolateColor(from: Self.ring0InitialGreen, to: Self.ring0MidOrange, factor: factor)
            } else { // Orange to Red segment
                let factor = (progressInRing - 0.6) / 0.4
                color = interpolateColor(from: Self.ring0MidOrange, to: Self.ring0EndRed, factor: factor)
            }
            return AnyShapeStyle(color) // Ring 0 uses solid (though changing) color
        }
        // Overflow rings use AngularGradient
        else if ringIndex == 1 {
            let gradient = AngularGradient(
                gradient: Gradient(colors: [Self.ring0EndRed, Self.ring1GradientEnd]),
                center: .center,
                startAngle: startAngle,
                endAngle: endAngleForGradient
            )
            return AnyShapeStyle(gradient)
        } else if ringIndex == 2 {
            let gradient = AngularGradient(
                gradient: Gradient(colors: [Self.ring1GradientEnd, Self.ring2GradientEnd]),
                center: .center,
                startAngle: startAngle,
                endAngle: endAngleForGradient
            )
            return AnyShapeStyle(gradient)
        }
        return AnyShapeStyle(Color.gray) // Fallback
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.gray.opacity(0.20), lineWidth: lineWidth)
                .frame(width: ringSize, height: ringSize)

            ForEach(0..<maxRings, id: \.self) { ringIndex in
                let currentRingProgress = progressForRing(ringIndex)
                if currentRingProgress > 0 {
                    let style = strokeStyle(forRingIndex: ringIndex, progressInRing: currentRingProgress)
                    
                    Circle()
                        .trim(from: 0, to: CGFloat(currentRingProgress))
                        .stroke(style, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                        .frame(width: ringSize, height: ringSize)
                        .rotationEffect(.degrees(-90))
                        .animation(.smooth(duration: 0.7), value: currentValue)
                        .shadow(color: ringIndex > 0 ? .black.opacity(0.5) : .clear, 
                                radius: ringIndex > 0 ? 4.5 : 0,   
                                x: 0, 
                                y: ringIndex > 0 ? 3 : 0)
                }
            }
        }
        .frame(width: ringSize, height: ringSize)
    }
}

#Preview {
    ScrollView {
        VStack(spacing: 30) {
            Text("Angular Gradient Overflow Rings").font(.title).padding(.top)
            
            Group {
                Text("Ring 1 (0-100%): Green -> Orange -> Red")
                HStack {
                    CaffeineRingView(currentValue: 0, maxValue: 100)
                    CaffeineRingView(currentValue: 30, maxValue: 100)
                    CaffeineRingView(currentValue: 70, maxValue: 100)
                    CaffeineRingView(currentValue: 100, maxValue: 100)
                }
            }
            Divider()
            Group {
                Text("Ring 2 (100-200%): Gradient Red -> Darker Red 1")
                 HStack {
                    CaffeineRingView(currentValue: 100, maxValue: 100)
                    CaffeineRingView(currentValue: 130, maxValue: 100)
                    CaffeineRingView(currentValue: 170, maxValue: 100)
                    CaffeineRingView(currentValue: 200, maxValue: 100)
                }
            }
            Divider()
            Group {
                Text("Ring 3 (200-300%): Gradient Darker Red 1 -> Darker Red 2")
                HStack {
                    CaffeineRingView(currentValue: 200, maxValue: 100)
                    CaffeineRingView(currentValue: 230, maxValue: 100)
                    CaffeineRingView(currentValue: 270, maxValue: 100)
                    CaffeineRingView(currentValue: 300, maxValue: 100)
                }
            }
            Divider()
            Text("High Values (Daily Limit 400mg)").font(.headline)
            HStack {
                 CaffeineRingView(currentValue: 380, maxValue: 400)
                 CaffeineRingView(currentValue: 450, maxValue: 400) 
                 CaffeineRingView(currentValue: 850, maxValue: 400)
            }
            Spacer()
        }
        .padding()
    }
    .preferredColorScheme(.dark)
} 