# Daily Planner - Developer Guide

This guide is for developers working on the codebase. For basic customization, see README.md.

## Architecture Overview

### Singleton Pattern for State Persistence

Both services use singletons to prevent data loss when switching tabs:

```swift
class CalendarService: ObservableObject {
    static let shared = CalendarService()
    private init() { }
}

// In views:
@ObservedObject private var calendarService = CalendarService.shared
```

**Why:** ContentView is recreated when switching tabs. Singletons preserve AI suggestions and calendar data.

### Immutable Struct Pattern for SwiftUI Reactivity

FreeBlock uses struct immutability:

```swift
// ❌ DON'T - Won't trigger UI update:
block.aiSuggestion = "New suggestion"

// ✅ DO - Creates new instance:
let newBlock = FreeBlock(
    startDate: block.startDate,
    endDate: block.endDate,
    aiSuggestion: "New suggestion"
)
updatedBlocks.append(newBlock)

// Replace entire array to trigger update:
self.freeBlocks = updatedBlocks
```

## Key Files

### CalendarService.swift

**Free Block Calculation** (lines 307-441):
- Iterates through each day in timeframe
- Finds gaps between events
- Splits blocks around lunch (12-1 PM)
- Filters blocks < 30 minutes

**AI Suggestion Parsing** (lines 217-305):
- Regex matches `HH:MM: Task - Reason` format
- Normalizes time formats (09:00 vs 9:00)
- Creates new FreeBlock instances with suggestions
- Replaces entire array for SwiftUI reactivity

**Workload Analysis** (lines 282-292):
- Calculates total hours scheduled per day
- 🔴 PACKED: 6+ hours
- 🟡 BUSY: 4-6 hours
- 🟢 Light: <4 hours

### OpenAIService.swift

**Prompt Loading** (lines 231-385):
- Loads from `Resources/AIPrompt.md`
- Falls back to embedded prompts if file missing
- Extracts sections by markdown headers

**API Call** (lines 97-216):
- Constructs request with system + user prompt
- Handles errors (no API key, invalid key, network)
- Returns parsed content

## Customization Points

### 1. Working Hours

**CalendarService.swift:28-31**
```swift
private let workDayStart = 9
private let workDayEnd = 17
private let lunchStart = 12
private let lunchEnd = 13
```

**AIPrompt.md** - Update context section

### 2. Workload Density Thresholds

**OpenAIService.swift:289**
```swift
let density = totalHours >= 6 ? "🔴 PACKED" :
              totalHours >= 4 ? "🟡 BUSY" :
              "🟢 Light"
```

### 3. AI Prompt Content

**Resources/AIPrompt.md** - Main customization point
- System prompt: AI personality and decision framework
- User instructions: Output format and rules

### 4. Available AI Models

**OpenAIService.swift:25-44**
```swift
static let availableModels = [
    OpenAIModel(id: "gpt-4o-mini", ...),
    OpenAIModel(id: "o1-mini", ...),
    // Add more here
]
```

## Debugging

### Console Logging

Use emoji prefixes for filtering:
- 📅 - Calendar operations
- 🤖 - AI operations

**Example logs:**
```
📅 Loaded 5 calendars from EventStore
📅 Restored 2 selected calendars from UserDefaults
🤖 AI Full Response: [shows exact AI output]
🤖 ✅ MATCHED block [0] 09:00 -> Task - Reason
```

### Common Issues

**AI suggestions not appearing:**
1. Check console for `🤖` logs
2. Verify AIPrompt.md is in Copy Bundle Resources
3. Check regex matching in parseAndMatchAISuggestions()

**Free blocks incorrect:**
1. Add logging in calculateFreeBlocks()
2. Verify working hours constants
3. Check lunch time logic

**Prompt file not loading:**
1. Verify file is added to Xcode target
2. Check Bundle.main.url() returns valid URL
3. Fallback to embedded prompt should work

## Testing

### Manual Test Scenarios

1. **No calendars selected** → Show empty state
2. **All-day events** → Should not affect free blocks
3. **Events spanning lunch** → Should split around 12-1
4. **Events outside work hours** → Ignored for free blocks
5. **Switching timeframes** → Should preserve AI suggestions

### Adding Test Calendar Events

Create events in Apple Calendar:
```
Today:
- 9:00 AM: Meeting (1h)
- 2:00 PM: Call (30m)

Tomorrow:
- Full day of meetings (6+ hours)

Friday:
- 3:00 PM: Demo (2h)
```

Expected AI behavior:
- Should suggest prepping for Friday demo TODAY
- Reason: Tomorrow is too busy (🔴 PACKED)

## Adding New Features

### Example: Add Weekend Support Toggle

**1. Add setting:**
```swift
// In OpenAIService or CalendarService
@Published var includeWeekends: Bool = false
```

**2. Modify calculateFreeBlocks():**
```swift
while currentDate < endDate {
    if !includeWeekends {
        let weekday = calendar.component(.weekday, from: currentDate)
        if weekday == 1 || weekday == 7 {  // Skip weekends
            currentDate = calendar.date(byAdding: .day, value: 1, to: currentDate)!
            continue
        }
    }
    // ... rest of logic
}
```

**3. Add UI toggle in SettingsView**

## Project Structure

```
DailyPlanner/
├── DailyPlannerApp.swift          # App entry, menu bar setup
├── Models/
│   └── Models.swift                # Data models (FreeBlock, CalendarEvent, etc.)
├── Services/
│   ├── CalendarService.swift      # Calendar integration, free blocks, AI parsing
│   └── OpenAIService.swift        # Prompt loading, API calls
├── Views/
│   ├── ContentView.swift           # Main UI, tabs, stats
│   ├── SettingsView.swift          # API key, model selection
│   ├── CalendarSelectionView.swift # Calendar picker
│   ├── FreeBlockCard.swift         # Time block display
│   ├── AIRecommendationsView.swift # AI suggestions card
│   └── TodayStatsCard.swift        # Today's overview
└── Resources/
    └── AIPrompt.md                 # Customizable AI prompt (must add to Xcode)
```

## Performance Notes

- Calendar queries run on background queue (`.userInitiated`)
- UI updates wrapped in `MainActor.run`
- AI calls only when user explicitly requests
- Results cached in singleton (don't auto-refresh)

## Security Considerations

**Current:** API keys in UserDefaults (not secure)

**Better:** macOS Keychain (for production)

```swift
import Security

func saveToKeychain(key: String, value: String) {
    let data = value.data(using: .utf8)!
    let query: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrAccount as String: key,
        kSecValueData as String: data
    ]
    SecItemDelete(query as CFDictionary)
    SecItemAdd(query as CFDictionary, nil)
}
```

## Contributing

1. Keep services focused and single-purpose
2. Use meaningful variable names
3. Add comments for complex logic
4. Test with various calendar configurations
5. Update README.md for user-facing changes
6. Update CLAUDE.md for developer changes

## Common Gotchas

1. **Struct mutation doesn't trigger SwiftUI updates** - Always create new instances
2. **@StateObject vs @ObservedObject** - Use @ObservedObject for singletons
3. **Main thread updates** - Wrap in `MainActor.run` or `DispatchQueue.main.async`
4. **Time zones** - Calendar automatically handles user's time zone
5. **24-hour format** - Use "HH:mm" not "hh:mm" for DateFormatter

## Resources

- [SwiftUI Documentation](https://developer.apple.com/documentation/swiftui)
- [EventKit Framework](https://developer.apple.com/documentation/eventkit)
- [OpenAI API Reference](https://platform.openai.com/docs/api-reference)

---

**Last Updated:** November 2025
