import SwiftUI

struct HeroParallaxCard: View {
    let title: String
    let subtitle: String
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                heroCopy
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, minHeight: Self.height, alignment: .bottomLeading)
                    .background { surface }
            } else {
                ZStack(alignment: .bottomLeading) {
                    surface
                    heroCopy
                }
                .frame(height: Self.height)
            }
        }
        .allowsHitTesting(false)
    }

    private var surface: some View {
        RoundedRectangle(cornerRadius: Self.cornerRadius)
            .fill(
                LinearGradient(
                    colors: [NoctoTheme.card, NoctoTheme.accent.opacity(0.3)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .overlay(
                RoundedRectangle(cornerRadius: Self.cornerRadius)
                    .stroke(NoctoTheme.cardBorder, lineWidth: 1)
            )
    }

    private var heroCopy: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.headline)
                .foregroundStyle(NoctoTheme.textPrimary)
            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(NoctoTheme.textSecondary)
        }
        .padding(16)
    }

    private static let cornerRadius: CGFloat = 20
    private static let height: CGFloat = 180
}
