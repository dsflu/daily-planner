import Foundation
import EventKit

class CalendarService: ObservableObject {
    static let shared = CalendarService()

    @Published var isAuthorized = false
    @Published var isLoading = false
    @Published var isGeneratingAI = false
    @Published var events: [CalendarEvent] = []
    @Published var freeBlocks: [FreeBlock] = []
    @Published var recommendations: [Recommendation] = []
    @Published var aiRecommendations: String = ""
    @Published var aiError: String?
    @Published var availableCalendars: [EKCalendar] = []
    @Published var selectedCalendarIds: Set<String> = []

    private let eventStore = EKEventStore()
    private let openAIService = OpenAIService.shared
    private var currentTimeframe: Timeframe = .week

    private init() {
        // Initialize selected calendars on first launch
        checkAuthorization()
    }

    // Working hours for analysis (9 AM to 5 PM, with lunch 12-1 PM)
    private let workDayStart = 9
    private let workDayEnd = 17
    private let lunchStart = 12
    private let lunchEnd = 13

    func checkAuthorization() {
        let status = EKEventStore.authorizationStatus(for: .event)
        isAuthorized = (status == .authorized)

        if isAuthorized {
            loadAvailableCalendars()
            loadEvents()
        }
    }

    private func loadAvailableCalendars() {
        let calendars = eventStore.calendars(for: .event)
        print("📅 Loaded \(calendars.count) calendars from EventStore")
        calendars.forEach { print("  - \($0.title) [\($0.source.title)]") }

        DispatchQueue.main.async {
            self.availableCalendars = calendars
            print("📅 Published \(self.availableCalendars.count) calendars to UI")

            // Load saved selection - NO DEFAULT SELECTION
            if let saved = UserDefaults.standard.array(forKey: "selected_calendar_ids") as? [String] {
                self.selectedCalendarIds = Set(saved)
                print("📅 Restored \(saved.count) selected calendars from UserDefaults")
            } else {
                // First launch - no calendars selected
                self.selectedCalendarIds = Set()
                print("📅 First launch - no calendars selected (user must choose)")
            }
        }
    }

    func saveCalendarSelection() {
        UserDefaults.standard.set(Array(selectedCalendarIds), forKey: "selected_calendar_ids")
        loadEvents()
    }

    func requestAccess() {
        eventStore.requestAccess(to: .event) { [weak self] granted, error in
            DispatchQueue.main.async {
                self?.isAuthorized = granted
                if granted {
                    self?.loadAvailableCalendars()
                    self?.loadEvents()
                }
            }
        }
    }

    func updateTimeframe(_ timeframe: Timeframe) {
        print("🔄 Timeframe changed to: \(timeframe.title)")
        currentTimeframe = timeframe
        // Don't clear AI suggestions when changing timeframe
        // Just reload events and free blocks
        loadEvents()
    }

    func refresh() {
        print("🔄 Refresh called")
        // Don't clear AI suggestions on refresh - keep them
        // Just reload calendar events
        loadEvents()
    }

    private func loadEvents() {
        guard isAuthorized else {
            print("❌ Not authorized to load events")
            return
        }

        isLoading = true
        print("📅 Loading events...")

        DispatchQueue.global(qos: .userInitiated).async {
            [weak self] in
            guard let self = self else { return }

            // Filter to only selected calendars
            let allCalendars = self.eventStore.calendars(for: .event)
            print("📅 All calendars: \(allCalendars.count)")
            print("📅 Selected calendar IDs: \(Array(self.selectedCalendarIds))")

            // If no calendars selected, don't load any events
            if self.selectedCalendarIds.isEmpty {
                print("📅 No calendars selected - showing empty state")
                DispatchQueue.main.async {
                    self.events = []
                    self.freeBlocks = []
                    self.recommendations = []
                    self.isLoading = false
                }
                return
            }

            let calendars = allCalendars.filter { self.selectedCalendarIds.contains($0.calendarIdentifier) }
            print("📅 Filtered to \(calendars.count) selected calendars")

            let startDate = Calendar.current.startOfDay(for: Date())
            let endDate = Calendar.current.date(
                byAdding: .day,
                value: self.currentTimeframe.days,
                to: startDate
            ) ?? startDate

            // Use selected calendars
            // Note: calendars should never be empty after initialization
            let calendarsToUse = calendars

            let predicate = self.eventStore.predicateForEvents(
                withStart: startDate,
                end: endDate,
                calendars: calendarsToUse
            )

            let ekEvents = self.eventStore.events(matching: predicate)
            print("📅 Found \(ekEvents.count) events")

            let calendarEvents = ekEvents.map { event in
                CalendarEvent(
                    id: event.eventIdentifier,
                    title: event.title ?? "Untitled",
                    startDate: event.startDate,
                    endDate: event.endDate,
                    calendar: event.calendar.title,
                    notes: event.notes
                )
            }

            let freeBlocks = self.calculateFreeBlocks(
                from: calendarEvents,
                startDate: startDate,
                endDate: endDate
            )

            let recommendations = self.generateRecommendations(
                freeBlocks: freeBlocks,
                events: calendarEvents
            )

            DispatchQueue.main.async {
                self.events = calendarEvents
                self.freeBlocks = freeBlocks
                self.recommendations = recommendations
                self.isLoading = false

                print("✅ Loaded: \(calendarEvents.count) events, \(freeBlocks.count) free blocks")
                let todayBlocks = freeBlocks.filter { $0.isToday }
                print("✅ Today's free blocks: \(todayBlocks.count)")

                // Don't auto-generate AI - let user trigger it manually
            }
        }
    }

    func generateAIRecommendations(userContext: String? = nil) async {
        guard openAIService.hasAPIKey else { return }

        await MainActor.run {
            self.isGeneratingAI = true
            self.aiError = nil
        }

        do {
            let aiPlan = try await openAIService.generateDailyPlan(
                events: events,
                freeBlocks: freeBlocks,
                timeframe: currentTimeframe,
                userContext: userContext
            )

            await MainActor.run {
                self.aiRecommendations = aiPlan
                print("🤖 AI Response:\n\(aiPlan)")
                print("🤖 Parsing suggestions for \(self.freeBlocks.filter { $0.isToday }.count) today's blocks")
                self.parseAndMatchAISuggestions(aiPlan)
                print("🤖 After parsing: \(self.freeBlocks.filter { $0.aiSuggestion != nil }.count) blocks have suggestions")
                self.isGeneratingAI = false
            }
        } catch {
            await MainActor.run {
                self.aiError = error.localizedDescription
                self.isGeneratingAI = false
            }
        }
    }

    private func parseAndMatchAISuggestions(_ aiResponse: String) {
        // Parse AI response format: "HH:MM: Task - Reason"
        let lines = aiResponse.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        print("🤖 AI Full Response:")
        print(aiResponse)
        print("🤖 Parsing \(lines.count) lines from AI")

        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"

        print("🤖 Today's blocks to match:")
        for (index, block) in freeBlocks.enumerated() where block.isToday {
            let time = formatter.string(from: block.startDate)
            print("  [\(index)] \(time) - \(block.formattedDuration)")
        }

        // Create NEW blocks with suggestions (don't mutate existing ones)
        var updatedBlocks: [FreeBlock] = []

        for (index, block) in freeBlocks.enumerated() {
            if !block.isToday {
                // Keep non-today blocks as-is
                updatedBlocks.append(block)
                continue
            }

            let blockStartTime = formatter.string(from: block.startDate)
            // Also try format without leading zero (e.g., "9:00")
            let alternateTime = blockStartTime.starts(with: "0") ? String(blockStartTime.dropFirst()) : blockStartTime

            print("🤖 Looking for match for block [\(index)]: \(blockStartTime) or \(alternateTime)")

            var matchedSuggestion: String? = nil

            for (lineNum, line) in lines.enumerated() {
                // Look for lines that start with time pattern like "09:00:" or "9:00:"
                // Format: "09:00: Task - Reason" or "9:00: Task - Reason"
                if let regex = try? NSRegularExpression(pattern: "^(\\d{1,2}:\\d{2}):\\s*(.+)$", options: []) {
                    let nsLine = line as NSString
                    if let match = regex.firstMatch(in: line, options: [], range: NSRange(location: 0, length: nsLine.length)) {
                        let timeRange = match.range(at: 1)
                        let suggestionRange = match.range(at: 2)

                        if timeRange.location != NSNotFound && suggestionRange.location != NSNotFound {
                            let timeString = nsLine.substring(with: timeRange)
                            let suggestion = nsLine.substring(with: suggestionRange)

                            print("  Line \(lineNum): Found time '\(timeString)' in line")

                            // Normalize times for comparison (remove leading zeros)
                            let normalizedBlockTime = blockStartTime.replacingOccurrences(of: "^0", with: "", options: .regularExpression)
                            let normalizedLineTime = timeString.replacingOccurrences(of: "^0", with: "", options: .regularExpression)

                            // Check if this time matches the block's start time
                            if timeString == blockStartTime || timeString == alternateTime ||
                               normalizedLineTime == normalizedBlockTime {
                                print("🤖 ✅ MATCHED block [\(index)] \(blockStartTime) -> \(suggestion)")
                                matchedSuggestion = suggestion
                                break
                            }
                        }
                    }
                }
            }

            // Create NEW FreeBlock with the suggestion
            let newBlock = FreeBlock(
                startDate: block.startDate,
                endDate: block.endDate,
                aiSuggestion: matchedSuggestion
            )
            updatedBlocks.append(newBlock)
        }

        let blocksWithSuggestions = updatedBlocks.filter { $0.aiSuggestion != nil }
        print("🤖 Final result: \(blocksWithSuggestions.count) blocks have suggestions")

        if blocksWithSuggestions.isEmpty {
            print("⚠️ WARNING: No suggestions were matched! Check AI response format.")
        }

        // Replace entire array to trigger SwiftUI update
        self.freeBlocks = updatedBlocks
        print("🤖 Published updated blocks to UI")
        print("🤖 Verify: \(self.freeBlocks.filter { $0.aiSuggestion != nil }.count) blocks in published array have suggestions")
    }

    private func calculateFreeBlocks(
        from events: [CalendarEvent],
        startDate: Date,
        endDate: Date
    ) -> [FreeBlock] {
        var freeBlocks: [FreeBlock] = []
        let calendar = Calendar.current

        var currentDate = startDate
        while currentDate < endDate {
            let dayStart = calendar.date(
                bySettingHour: workDayStart,
                minute: 0,
                second: 0,
                of: currentDate
            ) ?? currentDate
            let dayEnd = calendar.date(
                bySettingHour: workDayEnd,
                minute: 0,
                second: 0,
                of: currentDate
            ) ?? currentDate

            // Get events for this day
            let dayEvents = events
                .filter { event in
                    event.startDate >= dayStart && event.startDate < dayEnd
                }
                .sorted { $0.startDate < $1.startDate }

            // Define lunch break
            let lunchStartTime = calendar.date(
                bySettingHour: lunchStart,
                minute: 0,
                second: 0,
                of: currentDate
            ) ?? currentDate
            let lunchEndTime = calendar.date(
                bySettingHour: lunchEnd,
                minute: 0,
                second: 0,
                of: currentDate
            ) ?? currentDate

            // Find gaps between events (excluding lunch time)
            var lastEndTime = dayStart

            for event in dayEvents {
                if event.startDate > lastEndTime {
                    // Check if gap overlaps with lunch
                    if lastEndTime >= lunchEndTime || event.startDate <= lunchStartTime {
                        // Gap doesn't overlap lunch
                        let block = FreeBlock(
                            startDate: lastEndTime,
                            endDate: event.startDate,
                            aiSuggestion: nil
                        )
                        if block.duration >= 1800 {
                            freeBlocks.append(block)
                        }
                    } else {
                        // Gap overlaps lunch - split it
                        // Morning part (before lunch)
                        if lastEndTime < lunchStartTime {
                            let morningBlock = FreeBlock(
                                startDate: lastEndTime,
                                endDate: min(event.startDate, lunchStartTime),
                                aiSuggestion: nil
                            )
                            if morningBlock.duration >= 1800 {
                                freeBlocks.append(morningBlock)
                            }
                        }
                        // Afternoon part (after lunch)
                        if event.startDate > lunchEndTime {
                            let afternoonBlock = FreeBlock(
                                startDate: max(lastEndTime, lunchEndTime),
                                endDate: event.startDate,
                                aiSuggestion: nil
                            )
                            if afternoonBlock.duration >= 1800 {
                                freeBlocks.append(afternoonBlock)
                            }
                        }
                    }
                }
                lastEndTime = max(lastEndTime, event.endDate)
            }

            // Check for free time after last event (excluding lunch)
            if lastEndTime < dayEnd {
                if lastEndTime >= lunchEndTime || dayEnd <= lunchStartTime {
                    // No lunch overlap
                    let block = FreeBlock(
                        startDate: lastEndTime,
                        endDate: dayEnd,
                        aiSuggestion: nil
                    )
                    if block.duration >= 1800 {
                        freeBlocks.append(block)
                    }
                } else {
                    // Split around lunch
                    if lastEndTime < lunchStartTime {
                        let morningBlock = FreeBlock(
                            startDate: lastEndTime,
                            endDate: lunchStartTime,
                            aiSuggestion: nil
                        )
                        if morningBlock.duration >= 1800 {
                            freeBlocks.append(morningBlock)
                        }
                    }
                    if dayEnd > lunchEndTime {
                        let afternoonBlock = FreeBlock(
                            startDate: max(lastEndTime, lunchEndTime),
                            endDate: dayEnd,
                            aiSuggestion: nil
                        )
                        if afternoonBlock.duration >= 1800 {
                            freeBlocks.append(afternoonBlock)
                        }
                    }
                }
            }

            currentDate = calendar.date(
                byAdding: .day,
                value: 1,
                to: currentDate
            ) ?? currentDate
        }

        return freeBlocks
    }

    private func generateRecommendations(
        freeBlocks: [FreeBlock],
        events: [CalendarEvent]
    ) -> [Recommendation] {
        var recommendations: [Recommendation] = []

        // Find blocks suitable for deep work (2+ hours)
        let deepWorkBlocks = freeBlocks.filter { $0.durationHours >= 2 }
        if let bestBlock = deepWorkBlocks.first {
            recommendations.append(
                Recommendation(
                    type: .deepWork,
                    message: """
                    Perfect time for focused work. \
                    \(bestBlock.formattedDuration) available.
                    """,
                    timeBlock: bestBlock
                )
            )
        }

        // Check if day is too packed
        let todayEvents = events.filter {
            Calendar.current.isDateInToday($0.startDate)
        }

        if todayEvents.count >= 5 {
            recommendations.append(
                Recommendation(
                    type: .breaks,
                    message: """
                    You have \(todayEvents.count) events today. \
                    Remember to take breaks!
                    """,
                    timeBlock: nil
                )
            )
        }

        // Morning planning time
        let morningBlocks = freeBlocks.filter { block in
            let hour = Calendar.current.component(.hour, from: block.startDate)
            return hour >= 8 && hour < 10 && block.durationHours >= 0.5
        }

        if let morningBlock = morningBlocks.first,
           Calendar.current.isDateInToday(morningBlock.startDate) {
            recommendations.append(
                Recommendation(
                    type: .planning,
                    message: """
                    Good time to plan your day at \
                    \(morningBlock.formattedTime)
                    """,
                    timeBlock: morningBlock
                )
            )
        }

        // Suggest meeting slots (1-2 hour blocks)
        let meetingBlocks = freeBlocks.filter {
            $0.durationHours >= 1 && $0.durationHours < 2
        }

        if !meetingBlocks.isEmpty && recommendations.count < 3 {
            recommendations.append(
                Recommendation(
                    type: .meetings,
                    message: """
                    \(meetingBlocks.count) good slots for meetings available
                    """,
                    timeBlock: meetingBlocks.first
                )
            )
        }

        return recommendations
    }
}
