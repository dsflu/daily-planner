import SwiftUI

struct FreeBlockCard: View {
    let block: FreeBlock

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "clock")
                .foregroundColor(.blue)
                .frame(width: 24)

            VStack(alignment: .leading, spacing: 4) {
                Text(block.formattedTime)
                    .font(.subheadline)
                    .fontWeight(.medium)

                HStack {
                    if !block.isToday {
                        Text(block.dayOfWeek)
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Text("•")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    Text(block.formattedDuration)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            Spacer()

            // Visual indicator for block size
            Circle()
                .fill(blockColor)
                .frame(width: 8, height: 8)
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.secondary.opacity(0.05))
        )
        .padding(.horizontal)
    }

    private var blockColor: Color {
        if block.durationHours >= 2 {
            return .green
        } else if block.durationHours >= 1 {
            return .blue
        } else {
            return .orange
        }
    }
}
