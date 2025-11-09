import Foundation

// MARK: - Response Models

struct OpenAIResponse: Codable {
    let choices: [Choice]

    struct Choice: Codable {
        let message: Message
    }

    struct Message: Codable {
        let content: String
    }
}

// MARK: - Model Configuration

struct OpenAIModel {
    let id: String
    let name: String
    let description: String
    let costEstimate: String

    static let availableModels = [
        OpenAIModel(
            id: "gpt-4o-mini",
            name: "GPT-4o Mini 🎯",
            description: "Fast & affordable (recommended)",
            costEstimate: "$0.15 per 1M tokens"
        ),
        OpenAIModel(
            id: "gpt-4o",
            name: "GPT-4o ⚡",
            description: "Better reasoning & planning",
            costEstimate: "$2.50 per 1M tokens"
        ),
        OpenAIModel(
            id: "gpt-4.1-nano",
            name: "GPT-4.1 Nano 💨",
            description: "Ultra-fast & budget-friendly",
            costEstimate: "Very low cost"
        )
    ]
}

// MARK: - OpenAI Service

class OpenAIService: ObservableObject {
    static let shared = OpenAIService()

    private let baseURL = "https://api.openai.com/v1/chat/completions"
    private let defaultModel = "gpt-4o-mini"

    @Published var hasAPIKey: Bool = false

    private init() {
        hasAPIKey = UserDefaults.standard.string(forKey: "openai_api_key") != nil
    }

    var hasValidConfiguration: Bool {
        return getAPIKey() != nil
    }

    // MARK: - API Key Management

    func saveAPIKey(_ apiKey: String) -> Bool {
        UserDefaults.standard.set(apiKey, forKey: "openai_api_key")
        hasAPIKey = true
        return true
    }

    func getAPIKey() -> String? {
        return UserDefaults.standard.string(forKey: "openai_api_key")
    }

    func deleteAPIKey() -> Bool {
        UserDefaults.standard.removeObject(forKey: "openai_api_key")
        hasAPIKey = false
        return true
    }

    // MARK: - Model Management

    func saveSelectedModel(_ modelId: String) -> Bool {
        UserDefaults.standard.set(modelId, forKey: "openai_selected_model")
        return true
    }

    func getSelectedModel() -> String {
        return UserDefaults.standard.string(forKey: "openai_selected_model") ?? defaultModel
    }

    func deleteAllConfiguration() -> Bool {
        UserDefaults.standard.removeObject(forKey: "openai_api_key")
        UserDefaults.standard.removeObject(forKey: "openai_selected_model")
        hasAPIKey = false
        return true
    }

    // MARK: - Daily Planning

    func generateDailyPlan(
        events: [CalendarEvent],
        freeBlocks: [FreeBlock],
        timeframe: Timeframe,
        userContext: String? = nil
    ) async throws -> String {
        guard let apiKey = getAPIKey() else {
            throw OpenAIError.noAPIKey
        }

        let selectedModel = getSelectedModel()
        let prompt = buildPlanningPrompt(
            events: events,
            freeBlocks: freeBlocks,
            timeframe: timeframe,
            userContext: userContext
        )

        var request = URLRequest(url: URL(string: baseURL)!)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue(
            "application/json",
            forHTTPHeaderField: "Content-Type"
        )

        let systemPrompt = loadSystemPrompt()

        // o1 models don't support system messages or temperature/max_tokens
        let isO1Model = selectedModel.hasPrefix("o1-")

        var messages: [[String: String]] = []
        if isO1Model {
            // o1 models: Combine system prompt into user message
            messages = [
                [
                    "role": "user",
                    "content": """
                    \(systemPrompt)

                    ---

                    \(prompt)
                    """
                ]
            ]
        } else {
            // Standard models: Use system/user format
            messages = [
                [
                    "role": "system",
                    "content": systemPrompt
                ],
                [
                    "role": "user",
                    "content": prompt
                ]
            ]
        }

        var requestBody: [String: Any] = [
            "model": selectedModel,
            "messages": messages
        ]

        // o1 models don't support these parameters
        if !isO1Model {
            requestBody["max_tokens"] = 1200
            requestBody["temperature"] = 0.7
        }

        request.httpBody = try JSONSerialization.data(
            withJSONObject: requestBody
        )

        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw OpenAIError.networkError(error.localizedDescription)
        }

        guard let httpResponse = response as? HTTPURLResponse else {
            throw OpenAIError.invalidResponse
        }

        if httpResponse.statusCode == 401 {
            throw OpenAIError.invalidAPIKey
        }

        guard httpResponse.statusCode == 200 else {
            if let errorData = try? JSONSerialization.jsonObject(
                with: data
            ) as? [String: Any] {
                print("API Error Response: \(errorData)")
            }
            throw OpenAIError.requestFailed(statusCode: httpResponse.statusCode)
        }

        let openAIResponse = try JSONDecoder().decode(
            OpenAIResponse.self,
            from: data
        )

        guard let content = openAIResponse.choices.first?.message.content else {
            throw OpenAIError.noContent
        }

        return content
    }

    // MARK: - Prompt Loading

    private func loadSystemPrompt() -> String {
        guard let url = Bundle.main.url(forResource: "AIPrompt", withExtension: "md"),
              let content = try? String(contentsOf: url),
              let systemSection = extractSection(from: content, header: "## System Prompt") else {
            // Fallback to embedded prompt if file not found
            return getDefaultSystemPrompt()
        }
        return systemSection
    }

    private func loadUserInstructions() -> String {
        guard let url = Bundle.main.url(forResource: "AIPrompt", withExtension: "md"),
              let content = try? String(contentsOf: url),
              let instructionsSection = extractSection(from: content, header: "## User Instructions Template") else {
            // Fallback to embedded instructions if file not found
            return getDefaultUserInstructions()
        }
        return instructionsSection
    }

    private func extractSection(from content: String, header: String) -> String? {
        let lines = content.components(separatedBy: .newlines)
        guard let startIndex = lines.firstIndex(where: { $0.hasPrefix(header) }) else {
            return nil
        }

        var section = ""
        var foundContent = false

        for i in (startIndex + 1)..<lines.count {
            let line = lines[i]

            // Stop at next main header (##) or horizontal rule at end
            if line.hasPrefix("##") && i > startIndex + 1 {
                break
            }
            if line.hasPrefix("---") && foundContent {
                break
            }

            if !line.isEmpty || foundContent {
                foundContent = true
                section += line + "\n"
            }
        }

        return section.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func getDefaultSystemPrompt() -> String {
        return """
        You are a smart daily planner assistant. \
        Your job is to analyze the user's week and suggest the \
        MOST STRATEGIC use of today's free time.

        IMPORTANT CONTEXT:
        - Normal working hours: 9:00 AM - 5:00 PM
        - Lunch break: 12:00 PM - 1:00 PM (not available for work)
        - Free blocks exclude lunch time automatically

        SMART PRIORITIZATION FRAMEWORK:
        Use the WORKLOAD ANALYSIS to make smart decisions:

        **Priority 1 - URGENT (Always first):**
        - Events happening TODAY or TOMORROW
        - Incomplete work due very soon

        **Priority 2 - STRATEGIC PREP (Check workload first):**
        Look at the workload analysis:
        - If next 2-3 days are 🔴 PACKED or 🟡 BUSY:
          → Start prepping events 3-7 days out TODAY
        - If next 2-3 days are 🟢 Light:
          → Wait to prep, use today for deep work instead

        **Priority 3 - DEEP WORK (Default when no urgency):**
        - If no urgent tasks AND future days have capacity:
          → Focus on important non-urgent work
          → Strategic thinking, planning, important projects
        - DON'T suggest vague tasks like "catch up on pending items"
        - BE SPECIFIC about what deep work means

        **CRITICAL RULES:**
        1. Always use WORKLOAD ANALYSIS to justify your decision
        2. Explain WHY this task, WHY now (reference workload density)
        3. Be specific - name the exact event you're prepping for
        4. Never suggest work on events AFTER they already happened
        5. If suggesting deep work, be specific about the type

        **DECISION EXAMPLES:**
        - "Monday 🔴 PACKED + important demo Thursday → Prep demo materials"
        - "Next 3 days 🟢 Light → Focus on strategic planning for next quarter"
        - "Tomorrow packed + event day after → Prep tomorrow's meetings"

        Be concise and explain your reasoning in 1 sentence.
        """
    }

    private func getDefaultUserInstructions() -> String {
        return """

        ## 🎯 YOUR JOB:

        1. **ANALYZE THE WORKLOAD** - Look at the density indicators (🔴/🟡/🟢)
        2. **DECIDE STRATEGY** - Should we prep future work or do deep work today?
        3. **SUGGEST TASKS** - Provide specific, actionable suggestions with clear reasoning

        **OUTPUT FORMAT (CRITICAL - Follow exactly):**

        [1-2 sentence summary referencing the workload analysis]

        ---

        09:00: [Specific task] - [Why now, referencing workload if relevant]
        13:00: [Specific task] - [Why now, referencing workload if relevant]

        **STRATEGIC DECISION RULES:**

        **STEP 1 - Check for URGENT work (TODAY/TOMORROW):**
        - If YES → Prioritize these first
        - If NO → Move to Step 2

        **STEP 2 - Analyze WORKLOAD for next 2-3 days:**
        - If next 2-3 days are 🔴 PACKED or 🟡 BUSY:
          → Use today to prep for events 3-7 days out
          → Explain: "Next 2 days packed, prepping [event] now"
        - If next 2-3 days are 🟢 Light:
          → Save future prep for later, do deep work today
          → Explain: "Light week ahead, focusing on [strategic work]"

        **STEP 3 - If no urgent prep needed, suggest DEEP WORK:**
        - Strategic planning for upcoming projects
        - Working on important non-urgent initiatives
        - Professional development or learning
        - BE SPECIFIC - don't say "catch up on pending items"
        - Examples: "Plan Q1 strategy", "Review architecture docs", "Research new tools"

        **CRITICAL RULES:**
        1. ALWAYS reference the workload analysis in your reasoning
        2. NEVER suggest work on events AFTER they already happened
        3. DON'T make up specific tasks you don't know about
        4. DON'T suggest vague "catch up" or "pending items" - be specific
        5. If prepping for an event, name it specifically

        **TIMING LOGIC:**
        - Event at 14:00, free block at 09:00 → ✅ Can prep
        - Event at 14:00, free block at 15:00 → ❌ Don't suggest prep (already happened)

        **FORMAT RULES:**
        - Use ONLY start time in HH:MM format (e.g., 09:00 or 13:00)
        - Provide suggestion for EVERY free block TODAY
        - ONE line per time block
        - NO headers, NO numbering, NO extra text after suggestions
        - Keep reasoning to ONE sentence max
        """
    }

    // MARK: - Helper Functions

    private func buildPlanningPrompt(
        events: [CalendarEvent],
        freeBlocks: [FreeBlock],
        timeframe: Timeframe,
        userContext: String? = nil
    ) -> String {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "EEE MMM d, h:mm a"
        let dayFormatter = DateFormatter()
        dayFormatter.dateFormat = "EEEE, MMM d"

        let today = Calendar.current.startOfDay(for: Date())
        let todayEvents = events.filter {
            Calendar.current.isDate($0.startDate, inSameDayAs: today)
        }

        var prompt = """
        I need strategic planning advice for the next \(timeframe.days) days.

        **CONTEXT**: It's currently \(dayFormatter.string(from: Date())). \
        I have \(events.count) scheduled events ahead. I need help \
        prioritizing what to focus on TODAY while preparing for \
        important upcoming deadlines.

        """

        // Today's schedule
        prompt += "\n## 📅 TODAY'S SCHEDULE\n"
        if todayEvents.isEmpty {
            prompt += "No scheduled events today\n"
        } else {
            for event in todayEvents {
                let time = dateFormatter.string(from: event.startDate)
                prompt += "- \(event.title) at \(time) (\(String(format: "%.1f", event.durationHours))h)"
                if let notes = event.notes, !notes.isEmpty {
                    prompt += " | Notes: \(notes)"
                }
                prompt += "\n"
            }
        }

        // Today's free time
        let todayFreeBlocks = freeBlocks.filter { $0.isToday }
        if !todayFreeBlocks.isEmpty {
            prompt += "\n**Available time TODAY**:\n"
            for block in todayFreeBlocks {
                prompt += "- \(block.formattedTime) (\(block.formattedDuration))\n"
            }
        }

        // Upcoming important events (group by day)
        prompt += "\n## 🔜 UPCOMING EVENTS (Next \(timeframe.days) days)\n"
        let calendar = Calendar.current
        var dayGroups: [Date: [CalendarEvent]] = [:]

        for event in events where !calendar.isDate(
            event.startDate,
            inSameDayAs: today
        ) {
            let day = calendar.startOfDay(for: event.startDate)
            dayGroups[day, default: []].append(event)
        }

        let sortedDays = dayGroups.keys.sorted()

        // Build workload summary for context
        var workloadSummary = "\n**WORKLOAD ANALYSIS**:\n"
        for (index, day) in sortedDays.prefix(7).enumerated() {
            let dayEvents = dayGroups[day]!
            let totalHours = dayEvents.reduce(0.0) { $0 + $1.durationHours }
            let dayName = dayFormatter.string(from: day)
            let daysAway = index + 1

            let density = totalHours >= 6 ? "🔴 PACKED" : totalHours >= 4 ? "🟡 BUSY" : "🟢 Light"
            workloadSummary += "- \(dayName) (Day +\(daysAway)): \(density) - \(dayEvents.count) events, \(String(format: "%.1f", totalHours))h scheduled\n"
        }
        prompt += workloadSummary

        // Detailed events by day
        prompt += "\n**DETAILED SCHEDULE**:\n"
        for day in sortedDays.prefix(10) {
            let dayEvents = dayGroups[day]!.sorted {
                $0.startDate < $1.startDate
            }
            let dayName = dayFormatter.string(from: day)
            prompt += "\n**\(dayName)**:\n"
            for event in dayEvents.prefix(5) {
                let time = dateFormatter.string(from: event.startDate)
                let duration = String(format: "%.1f", event.durationHours)
                prompt += "- \(event.title) | \(time) | \(duration)h"
                if let notes = event.notes, !notes.isEmpty {
                    // Truncate notes if too long to save tokens
                    let truncatedNotes = notes.count > 100 ? String(notes.prefix(100)) + "..." : notes
                    prompt += " | Notes: \(truncatedNotes)"
                }
                prompt += "\n"
            }
            if dayEvents.count > 5 {
                prompt += "  ... and \(dayEvents.count - 5) more\n"
            }
        }

        // Don't show future free blocks - focus on TODAY only

        // Add user context if provided
        if let userContext = userContext, !userContext.isEmpty {
            prompt += """

            ## 💬 USER CONTEXT (Priority information!)

            \(userContext)

            **IMPORTANT**: Factor this context into your recommendations. \
            The user has specifically told you what matters to them.

            """
        }

        // Load user instructions from file
        prompt += loadUserInstructions()

        return prompt
    }
}

// MARK: - Error Types

enum OpenAIError: LocalizedError {
    case noAPIKey
    case invalidAPIKey
    case invalidResponse
    case noContent
    case requestFailed(statusCode: Int)
    case networkError(String)

    var errorDescription: String? {
        switch self {
        case .noAPIKey:
            return """
            No API key configured. Please add your OpenAI API key \
            in Settings.
            """
        case .invalidAPIKey:
            return "Invalid API key. Please check your OpenAI API key."
        case .invalidResponse:
            return "Invalid response from OpenAI API."
        case .noContent:
            return "No content in response from OpenAI API."
        case .requestFailed(let statusCode):
            return "Request failed with status code: \(statusCode)"
        case .networkError(let message):
            return "Network error: \(message). Check your internet connection."
        }
    }
}
