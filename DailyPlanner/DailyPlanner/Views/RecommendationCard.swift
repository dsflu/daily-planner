import SwiftUI

struct RecommendationCard: View {
    let recommendation: Recommendation

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: recommendation.type.icon)
                .foregroundColor(iconColor)
                .frame(width: 24)

            VStack(alignment: .leading, spacing: 4) {
                Text(recommendation.type.title)
                    .font(.subheadline)
                    .fontWeight(.semibold)

                Text(recommendation.message)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer()
        }
        .padding(.horizontal)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(backgroundColor)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(iconColor.opacity(0.3), lineWidth: 1)
        )
        .padding(.horizontal)
    }

    private var iconColor: Color {
        switch recommendation.type {
        case .deepWork: return .purple
        case .meetings: return .blue
        case .breaks: return .green
        case .planning: return .orange
        }
    }

    private var backgroundColor: Color {
        iconColor.opacity(0.1)
    }
}
