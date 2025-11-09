import SwiftUI

struct ContentView: View {
    @ObservedObject private var calendarService = CalendarService.shared
    @ObservedObject private var openAIService = OpenAIService.shared
    @State private var selectedTimeframe: Timeframe = .week
    @State private var showSettings = false
    @State private var showCalendarSelection = false

    var body: some View {
        VStack(spacing: 0) {
            // Modern Header
            VStack(spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Daily Planner")
                            .font(.system(size: 18, weight: .bold))
                        Text(
                            calendarService.isAuthorized
                                ? "AI-Powered Scheduling"
                                : "Calendar Not Connected"
                        )
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                    }

                    Spacer()

                    if calendarService.isAuthorized {
                        Button(action: { showCalendarSelection = true }) {
                            Image(systemName: "calendar.badge.checkmark")
                                .font(.system(size: 16))
                                .foregroundColor(.secondary)
                        }
                        .buttonStyle(.plain)
                        .help("Select calendars")
                    }

                    Button(action: { showSettings = true }) {
                        Image(systemName: "gearshape.fill")
                            .font(.system(size: 16))
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }

                if calendarService.isAuthorized {
                    Picker("Timeframe", selection: $selectedTimeframe) {
                        Text("3 Days").tag(Timeframe.threeDays)
                        Text("Week").tag(Timeframe.week)
                        Text("2 Weeks").tag(Timeframe.twoWeeks)
                        Text("Month").tag(Timeframe.month)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }
            }
            .padding()

            Divider()

            // Content Area
            if calendarService.isAuthorized {
                ScrollView {
                    VStack(spacing: 16) {
                        // AI Control Card with brief summary
                        if openAIService.hasAPIKey {
                            AIControlCard(
                                isGenerating: calendarService.isGeneratingAI,
                                hasRecommendations: !calendarService.aiRecommendations.isEmpty,
                                error: calendarService.aiError,
                                summary: calendarService.aiRecommendations,
                                onGenerate: {
                                    Task {
                                        await calendarService.generateAIRecommendations()
                                    }
                                }
                            )
                        } else {
                            AISetupPromptCard(showSettings: $showSettings)
                        }

                        // Show stats and content only if calendars are selected
                        if !calendarService.selectedCalendarIds.isEmpty {
                            // Calculate today's data once
                            let todayEvents = calendarService.events.filter {
                                Calendar.current.isDateInToday($0.startDate)
                            }
                            let todayFreeBlocks = calendarService.freeBlocks.filter { $0.isToday }
                            let totalFreeHours = todayFreeBlocks.reduce(0.0) { $0 + $1.durationHours }

                            // Today's Overview Stats
                            TodayStatsCard(
                                eventCount: todayEvents.count,
                                freeBlockCount: todayFreeBlocks.count,
                                totalFreeHours: totalFreeHours
                            )
                        }

                        // Show content only if calendars are selected
                        if calendarService.selectedCalendarIds.isEmpty {
                            // No calendars selected - show prompt
                            VStack(spacing: 16) {
                                Image(systemName: "calendar.badge.plus")
                                    .font(.system(size: 48))
                                    .foregroundColor(.blue)

                                Text("Select Calendars to Get Started")
                                    .font(.system(size: 16, weight: .semibold))

                                Text("Choose which calendars to include in your daily planner by clicking the calendar icon above.")
                                    .font(.system(size: 12))
                                    .foregroundColor(.secondary)
                                    .multilineTextAlignment(.center)
                                    .padding(.horizontal, 40)

                                Button(action: { showCalendarSelection = true }) {
                                    HStack {
                                        Image(systemName: "calendar.badge.checkmark")
                                        Text("Select Calendars")
                                    }
                                    .font(.system(size: 13, weight: .medium))
                                    .padding(.horizontal, 20)
                                    .padding(.vertical, 10)
                                }
                                .buttonStyle(.borderedProminent)
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .padding()
                        } else {
                            // Calendars selected - show normal content
                            let todayEvents = calendarService.events.filter {
                                Calendar.current.isDateInToday($0.startDate)
                            }
                            let todayFreeBlocks = calendarService.freeBlocks.filter { $0.isToday }

                            // Free Time Blocks - TODAY ONLY (Primary focus)
                            if !todayFreeBlocks.isEmpty {
                                FreeBlocksSection(
                                    blocks: todayFreeBlocks
                                )
                            } else if calendarService.freeBlocks.isEmpty {
                                // No free blocks at all
                            } else {
                                // Has future blocks but no today blocks
                                VStack(spacing: 8) {
                                    Text("No free time blocks today")
                                        .font(.system(size: 12))
                                        .foregroundColor(.secondary)
                                    Text("Check back tomorrow for new opportunities!")
                                        .font(.system(size: 11))
                                        .foregroundColor(.secondary)
                                }
                                .padding()
                                .frame(maxWidth: .infinity)
                                .background(Color.secondary.opacity(0.03))
                                .cornerRadius(12)
                            }

                            // Today's Schedule (Secondary - for context)
                            if !todayEvents.isEmpty {
                                TodayScheduleSection(events: todayEvents)
                            }
                        }
                    }
                    .padding()
                }
            } else {
                // Calendar Permission View
                CalendarPermissionView(
                    onRequestAccess: {
                        calendarService.requestAccess()
                    }
                )
            }

            Divider()

            // Footer
            HStack(spacing: 12) {
                if calendarService.isLoading {
                    ProgressView()
                        .scaleEffect(0.7)
                        .frame(width: 16, height: 16)
                }

                // Only show refresh if calendars are selected
                if !calendarService.selectedCalendarIds.isEmpty {
                    Button(action: {
                        calendarService.refresh()
                    }) {
                        Label(
                            calendarService.isLoading ? "Loading..." : "Refresh",
                            systemImage: "arrow.clockwise"
                        )
                        .font(.system(size: 11, weight: .medium))
                    }
                    .buttonStyle(.plain)
                    .disabled(calendarService.isLoading)
                }

                Spacer()

                Button(action: {
                    NSApplication.shared.terminate(nil)
                }) {
                    Text("Quit")
                        .font(.system(size: 11))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal)
            .padding(.vertical, 10)
        }
        .frame(width: 420, height: 700)
        .background(Color(NSColor.windowBackgroundColor))
        .onAppear {
            // Service is already initialized as singleton
            // Only load on first appearance if authorized and has calendars selected but no data
            if calendarService.isAuthorized &&
               !calendarService.selectedCalendarIds.isEmpty &&
               calendarService.events.isEmpty {
                calendarService.refresh()
            }
        }
        .onChange(of: selectedTimeframe) { newValue in
            calendarService.updateTimeframe(newValue)
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
        }
        .sheet(isPresented: $showCalendarSelection) {
            CalendarSelectionView(calendarService: calendarService)
        }
    }
}

// MARK: - AI Control Card

struct AIControlCard: View {
    let isGenerating: Bool
    let hasRecommendations: Bool
    let error: String?
    let summary: String
    let onGenerate: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Image(systemName: "sparkles")
                    .foregroundColor(.purple)
                    .font(.system(size: 16))

                if isGenerating {
                    Text("Analyzing your schedule...")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                    Spacer()
                    ProgressView()
                        .scaleEffect(0.6)
                } else if let error = error {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("AI Error")
                            .font(.system(size: 12, weight: .medium))
                        Text(error)
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Button(action: onGenerate) {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 12))
                    }
                    .buttonStyle(.plain)
                } else if hasRecommendations {
                    Text("AI Daily Summary")
                        .font(.system(size: 12, weight: .semibold))
                    Spacer()
                    Button(action: onGenerate) {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 12))
                    }
                    .buttonStyle(.plain)
                    .help("Regenerate suggestions")
                } else {
                    Text("Get AI suggestions for your free time")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                    Spacer()
                    Button(action: onGenerate) {
                        HStack(spacing: 4) {
                            Image(systemName: "sparkles")
                            Text("Generate")
                        }
                        .font(.system(size: 11, weight: .medium))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.purple)
                }
            }

            // Brief summary section
            if hasRecommendations && !summary.isEmpty {
                Divider()

                ScrollView {
                    Text(generateBriefSummary(from: summary))
                        .font(.system(size: 11))
                        .foregroundColor(.primary)
                        .lineSpacing(3)
                        .textSelection(.enabled)
                }
                .frame(maxHeight: 80)

                Text("Detailed suggestions shown in time blocks below")
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
            }
        }
        .padding()
        .background(Color.purple.opacity(0.05))
        .cornerRadius(10)
    }

    private func generateBriefSummary(from fullText: String) -> String {
        // Extract everything before the "---" separator or first time block
        let lines = fullText.components(separatedBy: .newlines)

        var summaryLines: [String] = []
        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            // Stop at separator or time blocks
            if trimmed == "---" || trimmed.range(of: "^\\d{1,2}:\\d{2}:", options: .regularExpression) != nil {
                break
            }
            if !trimmed.isEmpty {
                summaryLines.append(trimmed)
            }
        }

        let summary = summaryLines.joined(separator: "\n")

        if summary.isEmpty {
            // Fallback: take first 3 lines
            return fullText.components(separatedBy: .newlines)
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
                .prefix(3)
                .joined(separator: "\n")
        }

        return summary
    }
}

// MARK: - AI Recommendations Card (Legacy - keeping for reference)

struct AIRecommendationsCard: View {
    let isGenerating: Bool
    let recommendations: String
    let error: String?
    let onRegenerateWithContext: (String) -> Void

    @State private var showFeedback = false
    @State private var userContext = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "sparkles")
                    .foregroundColor(.purple)
                Text("AI Recommendations")
                    .font(.system(size: 14, weight: .semibold))
                Spacer()

                if !recommendations.isEmpty && !isGenerating {
                    Button(action: { showFeedback.toggle() }) {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("Refine recommendations")
                }

                if isGenerating {
                    ProgressView()
                        .scaleEffect(0.6)
                }
            }

            if let error = error {
                HStack {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(.orange)
                    Text(error)
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
                .padding(8)
                .background(Color.orange.opacity(0.1))
                .cornerRadius(6)
            } else if isGenerating {
                HStack {
                    ProgressView()
                        .scaleEffect(0.7)
                    Text("Analyzing your schedule...")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding()
            } else if !recommendations.isEmpty {
                ScrollView {
                    Text(recommendations)
                        .font(.system(size: 12))
                        .lineSpacing(4)
                        .textSelection(.enabled)
                }
                .frame(maxHeight: 200)

                if showFeedback {
                    VStack(alignment: .leading, spacing: 8) {
                        Divider()

                        Text("Refine Recommendations")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.secondary)

                        Text(
                            """
                            Tell the AI what's actually important or \
                            what constraints you have:
                            """
                        )
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)

                        TextField(
                            "e.g., Friday's demo is critical, need 6h prep time",
                            text: $userContext,
                            axis: .vertical
                        )
                        .textFieldStyle(.plain)
                        .font(.system(size: 11))
                        .padding(8)
                        .background(Color.secondary.opacity(0.05))
                        .cornerRadius(6)
                        .lineLimit(3)

                        Button(action: {
                            onRegenerateWithContext(userContext)
                            showFeedback = false
                            userContext = ""
                        }) {
                            Text("Regenerate with Context")
                                .font(.system(size: 11, weight: .medium))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.purple)
                        .disabled(userContext.isEmpty)
                    }
                    .padding(.top, 8)
                }
            } else {
                VStack(spacing: 12) {
                    Text("Ready to analyze your schedule and suggest what to work on.")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)

                    Button(action: {
                        onRegenerateWithContext("")
                    }) {
                        HStack {
                            Image(systemName: "sparkles")
                            Text("Generate AI Plan")
                        }
                        .font(.system(size: 12, weight: .medium))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.purple)
                }
                .padding()
            }
        }
        .padding()
        .background(
            LinearGradient(
                colors: [
                    Color.purple.opacity(0.05),
                    Color.blue.opacity(0.05)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.purple.opacity(0.2), lineWidth: 1)
        )
    }
}

// MARK: - AI Setup Prompt Card

struct AISetupPromptCard: View {
    @Binding var showSettings: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: "wand.and.stars")
                    .foregroundColor(.purple)
                Text("Unlock AI Recommendations")
                    .font(.system(size: 14, weight: .semibold))
            }

            Text(
                """
                Get personalized, intelligent scheduling advice powered \
                by OpenAI. Configure your API key to enable this feature.
                """
            )
            .font(.system(size: 11))
            .foregroundColor(.secondary)

            Button(action: { showSettings = true }) {
                Text("Set Up AI")
                    .font(.system(size: 12, weight: .medium))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .tint(.purple)
        }
        .padding()
        .background(Color.purple.opacity(0.05))
        .cornerRadius(12)
    }
}

// MARK: - Today's Stats

struct TodayStatsCard: View {
    let eventCount: Int
    let freeBlockCount: Int
    let totalFreeHours: Double

    var body: some View {
        HStack(spacing: 16) {
            StatItem(
                icon: "calendar.badge.clock",
                value: "\(eventCount)",
                label: "Events Today",
                color: .blue
            )

            Divider()
                .frame(height: 30)

            StatItem(
                icon: "clock.fill",
                value: "\(freeBlockCount)",
                label: "Free Blocks",
                color: .green
            )

            Divider()
                .frame(height: 30)

            StatItem(
                icon: "hourglass",
                value: String(format: "%.1fh", totalFreeHours),
                label: "Free Time",
                color: .orange
            )
        }
        .padding(.vertical, 12)
        .padding(.horizontal)
        .background(Color.secondary.opacity(0.03))
        .cornerRadius(12)
    }
}

struct StatItem: View {
    let icon: String
    let value: String
    let label: String
    let color: Color

    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 14))
                .foregroundColor(color)

            Text(value)
                .font(.system(size: 15, weight: .semibold))

            Text(label)
                .font(.system(size: 9))
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Free Blocks Section

struct FreeBlocksSection: View {
    let blocks: [FreeBlock]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: "clock.badge.checkmark")
                    .foregroundColor(.green)
                Text("Today's Available Time")
                    .font(.system(size: 14, weight: .semibold))
            }

            ForEach(blocks) { block in
                ModernFreeBlockCard(block: block)
            }
        }
        .padding()
        .background(Color.secondary.opacity(0.03))
        .cornerRadius(12)
    }
}

struct ModernFreeBlockCard: View {
    let block: FreeBlock

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Circle()
                    .fill(blockColor)
                    .frame(width: 6, height: 6)

                Text(block.formattedTime)
                    .font(.system(size: 12, weight: .medium))

                Spacer()

                Text(block.formattedDuration)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(blockColor)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(blockColor.opacity(0.1))
                    .cornerRadius(4)
            }

            // AI Suggestion
            if let suggestion = block.aiSuggestion {
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 10))
                        .foregroundColor(.purple)

                    Text(suggestion)
                        .font(.system(size: 11))
                        .foregroundColor(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.purple.opacity(0.05))
                .cornerRadius(6)
            } else {
                Text("No AI suggestion yet - click Generate above")
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
                    .italic()
            }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 10)
        .background(block.aiSuggestion != nil ? Color.purple.opacity(0.02) : Color.secondary.opacity(0.02))
        .cornerRadius(8)
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(block.aiSuggestion != nil ? Color.purple.opacity(0.2) : Color.clear, lineWidth: 1)
        )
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

// MARK: - Today's Schedule Section

struct TodayScheduleSection: View {
    let events: [CalendarEvent]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: "calendar.circle.fill")
                    .foregroundColor(.blue)
                Text("Today's Schedule")
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
                Text("\(events.count) events")
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
            }

            ForEach(events.prefix(8)) { event in
                ScheduledEventCard(event: event)
            }

            if events.count > 8 {
                Text("+ \(events.count - 8) more events")
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
                    .padding(.leading, 4)
            }
        }
        .padding()
        .background(Color.secondary.opacity(0.02))
        .cornerRadius(12)
    }
}

struct ScheduledEventCard: View {
    let event: CalendarEvent

    var body: some View {
        HStack(spacing: 10) {
            Rectangle()
                .fill(Color.blue.opacity(0.6))
                .frame(width: 3)

            VStack(alignment: .leading, spacing: 3) {
                Text(event.title)
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(1)

                HStack(spacing: 6) {
                    Text(formattedTime)
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)

                    if event.durationHours >= 0.5 {
                        Text("•")
                            .font(.system(size: 8))
                            .foregroundColor(.secondary)

                        Text(formattedDuration)
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                    }
                }
            }

            Spacer()
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 8)
        .background(Color.blue.opacity(0.03))
        .cornerRadius(6)
    }

    private var formattedTime: String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: event.startDate)
    }

    private var formattedDuration: String {
        let hours = Int(event.durationHours)
        let minutes = Int((event.duration.truncatingRemainder(dividingBy: 3600)) / 60)

        if hours > 0 && minutes > 0 {
            return "\(hours)h \(minutes)m"
        } else if hours > 0 {
            return "\(hours)h"
        } else {
            return "\(minutes)m"
        }
    }
}

// MARK: - Quick Insights

struct QuickInsightsSection: View {
    let recommendations: [Recommendation]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: "lightbulb")
                    .foregroundColor(.yellow)
                Text("Quick Insights")
                    .font(.system(size: 14, weight: .semibold))
            }

            ForEach(recommendations.prefix(3)) { rec in
                ModernRecommendationCard(recommendation: rec)
            }
        }
        .padding()
        .background(Color.secondary.opacity(0.03))
        .cornerRadius(12)
    }
}

struct ModernRecommendationCard: View {
    let recommendation: Recommendation

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: recommendation.type.icon)
                .font(.system(size: 14))
                .foregroundColor(iconColor)
                .frame(width: 20)

            VStack(alignment: .leading, spacing: 3) {
                Text(recommendation.type.title)
                    .font(.system(size: 11, weight: .semibold))

                Text(recommendation.message)
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
                    .lineLimit(2)
            }

            Spacer()
        }
        .padding(10)
        .background(iconColor.opacity(0.05))
        .cornerRadius(8)
    }

    private var iconColor: Color {
        switch recommendation.type {
        case .deepWork: return .purple
        case .meetings: return .blue
        case .breaks: return .green
        case .planning: return .orange
        }
    }
}

// MARK: - Calendar Permission View

struct CalendarPermissionView: View {
    let onRequestAccess: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "calendar.badge.exclamationmark")
                .font(.system(size: 48))
                .foregroundColor(.orange)

            VStack(spacing: 8) {
                Text("Calendar Access Required")
                    .font(.system(size: 16, weight: .semibold))

                Text(
                    """
                    Daily Planner needs access to your calendar to \
                    analyze your schedule and provide intelligent \
                    recommendations.
                    """
                )
                .multilineTextAlignment(.center)
                .font(.system(size: 12))
                .foregroundColor(.secondary)
                .padding(.horizontal)
            }

            Button(action: onRequestAccess) {
                Text("Grant Calendar Access")
                    .font(.system(size: 13, weight: .medium))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
            }
            .buttonStyle(.borderedProminent)
            .padding(.horizontal, 40)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
