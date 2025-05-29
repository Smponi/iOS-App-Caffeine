import SwiftUI

struct CaffeineRingView: View {
    var currentValue: Double
    var maxValue: Double
    var lineWidth: CGFloat = 18 // Slightly thicker for better visual
    var ringSize: CGFloat = 150 // Slightly larger for more space
    let maxRings = 3 // Display up to 3 full rings (e.g., 0-100%, 100-200%, 200-300%)

    private func progressForRing(_ ringIndex: Int) -> Double {
        guard maxValue > 0 else { return 0 }
        let overallProgress = currentValue / maxValue
        let progressInThisRing = overallProgress - Double(ringIndex)
        return min(max(progressInThisRing, 0), 1.0) // Clamp between 0 and 1 for this specific ring layer
    }

    private func colorForRing(_ ringIndex: Int, progressInRing: Double) -> Color {
        if ringIndex == 0 {
            // Base ring: Green -> Yellow -> Orange -> Red
            if progressInRing <= 0 { return .green.opacity(0.8) }
            if progressInRing <= 0.6 {
                return Color(hue: 0.33 - (progressInRing * 0.33), saturation: 0.8, brightness: 0.8)
            } else if progressInRing <= 0.8 {
                return Color(hue: 0.16 - ((progressInRing - 0.6) * 0.4), saturation: 0.9, brightness: 0.9)
            } else {
                return Color(hue: 0.08 - ((progressInRing - 0.8) * 0.4), saturation: 1.0, brightness: 1.0)
            }
        } else if ringIndex == 1 {
            return .red.opacity(0.8) // First overflow: Darker Red
        } else if ringIndex == 2 {
            return .red.opacity(0.6) // Second overflow: Even Darker Red
        }
        return .gray // Fallback for rings beyond maxRings, should not happen with current logic
    }

    var body: some View {
        ZStack {
            // Background for all rings (light gray)
            Circle()
                .stroke(Color.gray.opacity(0.20), lineWidth: lineWidth)
                .frame(width: ringSize, height: ringSize)

            ForEach(0..<maxRings, id: \.self) { ringIndex in
                let currentRingProgress = progressForRing(ringIndex)
                if currentRingProgress > 0 {
                    let ringColor = colorForRing(ringIndex, progressInRing: currentRingProgress)
                    
                    Circle()
                        .trim(from: 0, to: CGFloat(currentRingProgress))
                        .stroke(ringColor, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                        .frame(width: ringSize, height: ringSize)
                        .rotationEffect(.degrees(-90))
                        .animation(.smooth(duration: 0.7), value: currentValue) // Animate based on overall value change
                        .shadow(color: ringIndex > 0 ? .black.opacity(0.3) : .clear, radius: ringIndex > 0 ? 3 : 0, x: 0, y: ringIndex > 0 ? 2 : 0)
                }
            }
        }
        .frame(width: ringSize, height: ringSize)
    }
}

#Preview {
    ScrollView {
        VStack(spacing: 40) {
            Text("Multi-Layer Ring Styles").font(.title).padding(.top)
            
            Group {
                Text("Ring 1 Progress")
                CaffeineRingView(currentValue: 0, maxValue: 100)
                CaffeineRingView(currentValue: 30, maxValue: 100) // Greenish
                CaffeineRingView(currentValue: 70, maxValue: 100) // Yellow-Orange
                CaffeineRingView(currentValue: 100, maxValue: 100) // Red
            }
            
            Divider()
            
            Group {
                Text("Ring 2 Progress (Overflow)")
                CaffeineRingView(currentValue: 100, maxValue: 100)
                CaffeineRingView(currentValue: 130, maxValue: 100) // +30% on 2nd ring
                CaffeineRingView(currentValue: 180, maxValue: 100) // +80% on 2nd ring
                CaffeineRingView(currentValue: 200, maxValue: 100) // Full 2nd ring
            }
            
            Divider()
            
            Group {
                Text("Ring 3 Progress (Further Overflow)")
                CaffeineRingView(currentValue: 200, maxValue: 100)
                CaffeineRingView(currentValue: 230, maxValue: 100) // +30% on 3rd ring
                CaffeineRingView(currentValue: 290, maxValue: 100) // +90% on 3rd ring
                CaffeineRingView(currentValue: 300, maxValue: 100) // Full 3rd ring
                CaffeineRingView(currentValue: 350, maxValue: 100) // Exceeds maxRings, shows 3 full rings
            }
            
            Divider()
            
            Group {
                Text("High Values (Max Limit 400mg)")
                CaffeineRingView(currentValue: 50, maxValue: 400)
                CaffeineRingView(currentValue: 380, maxValue: 400) // Nearing end of 1st ring
                CaffeineRingView(currentValue: 450, maxValue: 400) // Into 2nd ring (400 + 50)
                CaffeineRingView(currentValue: 850, maxValue: 400) // Into 3rd ring (400 + 400 + 50)
            }
        }
        .padding()
    }
    .preferredColorScheme(.dark)
} 