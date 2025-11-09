import Foundation

enum Timeframe {
    case threeDays
    case week
    case twoWeeks
    case month

    var days: Int {
        switch self {
        case .threeDays: return 3
        case .week: return 7
        case .twoWeeks: return 14
        case .month: return 30
        }
    }

    var title: String {
        switch self {
        case .threeDays: return "3 Days"
        case .week: return "Week"
        case .twoWeeks: return "2 Weeks"
        case .month: return "Month"
        }
    }
}

struct CalendarEvent: Identifiable {
    let id: String
    let title: String
    let startDate: Date
    let endDate: Date
    let calendar: String
    let notes: String?

    var duration: TimeInterval {
        endDate.timeIntervalSince(startDate)
    }

    var durationHours: Double {
        duration / 3600
    }
}

struct FreeBlock: Identifiable, Equatable {
    let id: UUID
    let startDate: Date
    let endDate: Date
    var aiSuggestion: String?

    init(startDate: Date, endDate: Date, aiSuggestion: String? = nil) {
        self.id = UUID()
        self.startDate = startDate
        self.endDate = endDate
        self.aiSuggestion = aiSuggestion
    }

    static func == (lhs: FreeBlock, rhs: FreeBlock) -> Bool {
        lhs.id == rhs.id &&
        lhs.startDate == rhs.startDate &&
        lhs.endDate == rhs.endDate &&
        lhs.aiSuggestion == rhs.aiSuggestion
    }

    var duration: TimeInterval {
        endDate.timeIntervalSince(startDate)
    }

    var durationHours: Double {
        duration / 3600
    }

    var formattedTime: String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return "\(formatter.string(from: startDate)) - \(formatter.string(from: endDate))"
    }

    var formattedDuration: String {
        let hours = Int(durationHours)
        let minutes = Int((duration.truncatingRemainder(dividingBy: 3600)) / 60)

        if hours > 0 && minutes > 0 {
            return "\(hours)h \(minutes)m"
        } else if hours > 0 {
            return "\(hours)h"
        } else {
            return "\(minutes)m"
        }
    }

    var isToday: Bool {
        Calendar.current.isDateInToday(startDate)
    }

    var dayOfWeek: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE"
        return formatter.string(from: startDate)
    }
}

enum RecommendationType {
    case deepWork
    case meetings
    case breaks
    case planning

    var icon: String {
        switch self {
        case .deepWork: return "brain.head.profile"
        case .meetings: return "person.2"
        case .breaks: return "cup.and.saucer"
        case .planning: return "list.bullet.clipboard"
        }
    }

    var title: String {
        switch self {
        case .deepWork: return "Deep Work"
        case .meetings: return "Schedule Meetings"
        case .breaks: return "Take a Break"
        case .planning: return "Planning Time"
        }
    }
}

struct Recommendation: Identifiable {
    let id = UUID()
    let type: RecommendationType
    let message: String
    let timeBlock: FreeBlock?
}
