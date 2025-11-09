import SwiftUI
import EventKit

struct CalendarSelectionView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var calendarService: CalendarService

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text("Select Calendars")
                    .font(.system(size: 18, weight: .semibold))
                Spacer()
                Button(action: { dismiss() }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 20))
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }
            .padding()

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Choose which calendars to include in your daily planner. Birthdays and holidays are excluded by default.")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                        .padding(.bottom, 8)

                    if calendarService.availableCalendars.isEmpty {
                        Text("No calendars found. Make sure you've granted calendar access.")
                            .font(.system(size: 12))
                            .foregroundColor(.orange)
                            .padding()
                    }

                    ForEach(calendarService.availableCalendars, id: \.calendarIdentifier) { calendar in
                        CalendarRow(
                            calendar: calendar,
                            isSelected: calendarService.selectedCalendarIds.contains(calendar.calendarIdentifier),
                            onToggle: {
                                if calendarService.selectedCalendarIds.contains(calendar.calendarIdentifier) {
                                    calendarService.selectedCalendarIds.remove(calendar.calendarIdentifier)
                                } else {
                                    calendarService.selectedCalendarIds.insert(calendar.calendarIdentifier)
                                }
                            }
                        )
                    }
                }
                .padding()
            }

            Divider()

            // Footer
            HStack {
                Text("\(calendarService.availableCalendars.count) calendars")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)

                Spacer()

                Button("Select All") {
                    calendarService.selectedCalendarIds = Set(calendarService.availableCalendars.map { $0.calendarIdentifier })
                }
                .buttonStyle(.plain)
                .font(.system(size: 12))

                Button("Save") {
                    calendarService.saveCalendarSelection()
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .font(.system(size: 12, weight: .medium))
            }
            .padding()
        }
        .frame(width: 400, height: 500)
    }
}

struct CalendarRow: View {
    let calendar: EKCalendar
    let isSelected: Bool
    let onToggle: () -> Void

    var body: some View {
        Button(action: onToggle) {
            HStack(spacing: 12) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundColor(isSelected ? .blue : .secondary)
                    .font(.system(size: 18))

                Circle()
                    .fill(Color(cgColor: calendar.cgColor))
                    .frame(width: 12, height: 12)

                VStack(alignment: .leading, spacing: 2) {
                    Text(calendar.title)
                        .font(.system(size: 13, weight: .medium))
                    Text(calendar.source.title)
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }

                Spacer()
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 12)
            .background(isSelected ? Color.blue.opacity(0.05) : Color.clear)
            .cornerRadius(8)
        }
        .buttonStyle(.plain)
    }
}
