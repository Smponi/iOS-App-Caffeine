import SwiftUI

public struct SleepRatingSheetView: View {
    let dateToRate: Date
    let onRate: (SleepQuality) -> Void
    @Environment(\.dismiss) var dismiss

    public init(dateToRate: Date, onRate: @escaping (SleepQuality) -> Void) {
        self.dateToRate = dateToRate
        self.onRate = onRate
    }

    public var body: some View {
        VStack(alignment: .center, spacing: 0) { // Centered alignment for the main VStack
            // Title Area
            Text("Wie war dein Schlaf letzte Nacht?")
                .font(.system(size: 20, weight: .semibold, design: .rounded))
                .padding(.horizontal, 20)
                .padding(.top, 30) // Increased top padding for title
                .padding(.bottom, 25)
                .frame(maxWidth: .infinity, alignment: .center) // Centered title

            // Rating Options - Horizontal Layout
            HStack(spacing: 12) { // Spacing between buttons
                ForEach(SleepQuality.allCases) { quality in
                    Button {
                        onRate(quality)
                        dismiss()
                    } label: {
                        VStack(spacing: 10) {
                            Text(quality.emoji)
                                .font(.system(size: 36)) // Slightly adjusted emoji size
                            Text(quality.description)
                                .font(.system(size: 14, weight: .medium, design: .rounded)) // Adjusted text size
                                .foregroundStyle(.primary)
                        }
                        .padding(.vertical, 15) // Adjusted padding for button content
                        .frame(maxWidth: .infinity) // Distribute space equally
                        .frame(height: 100) // Fixed height for buttons
                        .background(Color(.secondarySystemGroupedBackground))
                        .cornerRadius(12) // Rounded corners for buttons
                        .shadow(color: Color.black.opacity(0.05), radius: 3, x: 0, y: 2) // Subtle shadow
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20) // Padding for the HStack

            Spacer() // Pushes content to the top
            
            // Optional: Cancel Button if not relying on swipe to dismiss
            /*
            Button {
                dismiss()
            } label: {
                Text("Abbrechen")
                    .font(.system(size: 17, weight: .medium, design: .rounded))
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color(.secondarySystemGroupedBackground))
                    .cornerRadius(10)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20) 
            */
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground).ignoresSafeArea()) // Consistent background
    }
}

// Preview
struct SleepRatingSheetView_Previews: PreviewProvider {
    static var previews: some View {
        SleepRatingSheetView(dateToRate: Date()) { quality in
            print("Rated: \(quality.description)")
        }
        .previewLayout(.fixed(width: 375, height: 280)) // Preview with a typical sheet height
        // .preferredColorScheme(.dark) // For dark mode testing
    }
} 