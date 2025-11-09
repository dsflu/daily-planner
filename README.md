# Daily Planner ✨

**AI-Powered macOS Menu Bar App for Strategic Schedule Management**

Get intelligent recommendations on what to focus on TODAY while preparing for upcoming important deadlines.

## Quick Start (5 minutes)

### 1. Build & Run

```bash
cd daily-planner
open DailyPlanner/DailyPlanner.xcodeproj
```

In Xcode:
- Press `⌘R` to build and run
- Look for the calendar icon in your menu bar (top right)

### 2. Grant Calendar Access

- Click the calendar icon
- Click "Grant Calendar Access"
- Click "OK" in macOS system dialog

✅ **Done!** The app now reads from ALL your calendars (Gmail, Outlook, iCloud, etc.)

**No OAuth needed** - Apple's EventKit handles everything automatically.

### 3. Set Up AI (Recommended)

**Get OpenAI API Key:**
1. Go to [platform.openai.com](https://platform.openai.com)
2. Sign up / log in
3. Navigate to "API Keys"
4. Click "Create new secret key"
5. Copy the key (starts with `sk-`)
6. **Add billing** to your account (required)

**Configure in App:**
1. Click ⚙️ gear icon in the app
2. Paste your API key
3. Select **GPT-4o Mini** (recommended - best value)
4. Click "Save Configuration"

**Cost:** ~$0.01-0.05 per week (very cheap!)

## How It Works

### The Problem This Solves

You have a busy week with meetings, deadlines, and a demo on Friday. You need to know:
- **What should I work on RIGHT NOW?**
- **When should I START preparing for Friday's demo?**
- **Should I start Monday or Tuesday?** (considering Monday's workload)

Generic calendar apps just show you free time. This app tells you **exactly what to do and when**.

### What the AI Does

**Analyzes your next 2 weeks (default) and tells you:**

1. **TODAY'S PLAN**
   - Specific tasks for each free time block today
   - What to work on right now

2. **LOOK-AHEAD PREPARATION**
   - Identifies important upcoming events (demos, presentations, deadlines)
   - Recommends when to START preparing
   - Explains WHY that timing makes sense

3. **STRATEGIC TIMELINE**
   - Day-by-day plan for next 2-3 days
   - Balances today's tasks vs. future preparation

**Example AI Response:**
```
🎯 TODAY'S PLAN

10:00 AM - 12:00 PM: Finish Q4 report
4:30 PM - 5:00 PM: START outlining demo talking points

📅 LOOK-AHEAD PREPARATION

Friday Product Demo (CRITICAL - needs 6h total prep):
- TODAY 4:30 PM: Outline key points (30 min)
- TUESDAY 2-5 PM: Build slide deck (3h) ← Best slot
- THURSDAY 10-12 PM: Practice run (2h)

WHY Tuesday for slides?
Monday is packed with 5 meetings, only 1h free.
Tuesday has your longest uninterrupted block.

DEFER: Status report → Can wait until next Wednesday
```

### Refining Recommendations (Optional)

If the AI's recommendations don't match your priorities:

1. Click the **slider icon** (⚙️) in the AI card
2. Tell it what's actually important:
   ```
   "Friday's demo is critical, need 6h prep time total"
   ```
3. Click "Regenerate with Context"
4. AI adjusts the plan based on your feedback

## Testing in Xcode

### Test with Real Calendar Data

**Easiest way:**
1. Build and run (`⌘R`)
2. Grant calendar permission
3. If you have real events, you'll see them immediately

### Test with Sample Data

**If your calendar is empty:**
1. Open Apple Calendar app
2. Create test events:
   ```
   Today:
   - 9:00 AM: Team standup (30 min)
   - 2:00 PM: Client call (1h)

   Friday:
   - 3:00 PM: Product Demo (2h)

   Monday next week:
   - 9:00 AM: Meeting 1 (1h)
   - 11:00 AM: Meeting 2 (1h)
   - 2:00 PM: Meeting 3 (1h)
   ```
3. Refresh the Daily Planner app
4. AI will analyze and suggest when to prep for Friday's demo

### Debugging Tips

**Console Logs:**
- In Xcode, open Console (`⌘⇧Y`)
- Look for calendar event fetching logs
- Check for OpenAI API response logs

**Common Issues:**

**No events showing?**
- Check timeframe (default: 2 Weeks)
- Verify Apple Calendar has events
- Click Refresh button

**AI not working?**
- Check API key starts with `sk-`
- Verify billing is enabled on OpenAI account
- Look for error message in purple AI card

**Permission denied?**
- System Settings → Privacy & Security → Calendars
- Enable "DailyPlanner"

## Customization

### 🎨 Customize AI Behavior (Make It Your Own!)

The AI prompt can be personalized to match YOUR work style and priorities!

**Location:** `DailyPlanner/Resources/AIPrompt.md`

#### Quick Customization Guide

**1. Open the prompt file:**
```bash
open DailyPlanner/Resources/AIPrompt.md
```

**2. Edit the sections:**

**System Prompt** - Controls AI personality and decision-making:
- Change working hours (default: 9 AM - 5 PM)
- Adjust when to prep for future events (default: 3-7 days if week is busy)
- Modify deep work suggestions for your field

**User Instructions** - Controls output format and rules:
- Customize what "deep work" means for you
- Change strategic planning horizon
- Add specific types of work you focus on

#### Example: For Software Developers

Add to the "STEP 3 - Deep Work" section:

```markdown
**STEP 3 - If no urgent prep needed, suggest DEEP WORK:**
- Code architecture and design work
- Code reviews and refactoring
- Technical documentation updates
- Learning new frameworks/tools
- Open source contributions
```

#### Example: For Managers

```markdown
**STEP 3 - If no urgent prep needed, suggest DEEP WORK:**
- Team 1-on-1 preparation
- Strategic planning and OKR review
- Performance review drafting
- Hiring pipeline management
- Cross-functional alignment
```

#### Example: Different Working Hours (7 AM - 3 PM)

**In AIPrompt.md:**
```markdown
IMPORTANT CONTEXT:
- Normal working hours: 7:00 AM - 3:00 PM
- Lunch break: 11:30 AM - 12:30 PM
```

**Then update CalendarService.swift (lines 28-31):**
```swift
private let workDayStart = 7
private let workDayEnd = 15
private let lunchStart = 11
private let lunchEnd = 12
```

#### After Editing

1. **Clean build:** `Cmd+Shift+K` in Xcode
2. **Rebuild:** `Cmd+B`
3. **Test:** Get AI suggestions and verify the changes

**Note:** If the file fails to load, the app uses embedded fallback prompts.

### Change Working Hours

Default: 9 AM - 5 PM, Lunch: 12-1 PM

**Step 1:** Edit `DailyPlanner/Resources/AIPrompt.md` (see above)

**Step 2:** Edit `CalendarService.swift:28-31`:
```swift
private let workDayStart = 9   // Change to your start hour
private let workDayEnd = 17    // Change to your end hour (5 PM = 17)
private let lunchStart = 12    // Lunch start
private let lunchEnd = 13      // Lunch end
```

### Change Default Timeframe

Default: 1 Week

Edit `CalendarService.swift:20`:
```swift
private var currentTimeframe: Timeframe = .week
// Options: .threeDays, .week, .twoWeeks, .month
```

### Change AI Model

**Available in Settings UI (⚙️):**
- **GPT-4o Mini** 🎯 - $0.15/1M tokens (default, recommended)
- **o1-mini** 🧠 - $3/1M tokens (reasoning model for complex planning)
- **GPT-4.1 Nano** - Very low cost (basic planning)

**Tip:** Use GPT-4o Mini for daily planning. Switch to o1-mini for complex weeks with lots of events.

## Sharing with Your Friend

### Export the App

1. In Xcode: **Product → Archive**
2. Click **Distribute App**
3. Choose **Copy App**
4. Save the `.app` file
5. Send via AirDrop or compress and email

### Installation (For Recipients)

1. Drag `DailyPlanner.app` to Applications folder
2. **Right-click** → **Open** (first time only, bypasses Gatekeeper)
3. Grant calendar access
4. Add their own OpenAI API key in Settings

## Project Structure

```
DailyPlanner/
├── DailyPlannerApp.swift       # Menu bar setup
├── Models/
│   └── Models.swift            # Data models
├── Views/
│   ├── ContentView.swift       # Main UI
│   ├── SettingsView.swift      # API configuration
│   ├── FreeBlockCard.swift     # Time blocks
│   └── RecommendationCard.swift
└── Services/
    ├── CalendarService.swift   # Calendar + EventKit
    └── OpenAIService.swift     # AI recommendations
```

## Features

✅ **Multi-Calendar Support** - Gmail, Outlook, iCloud, all in one
✅ **AI-Powered Planning** - Strategic recommendations, not just free time
✅ **Look-Ahead Intelligence** - Knows when to start preparing for Friday's demo
✅ **Context Refinement** - Tell AI what's important, get better recommendations
✅ **Privacy First** - All local, API keys in Keychain
✅ **Modern UI** - Clean, professional, actually useful

## Requirements

- macOS 13.0+
- Xcode 15.0+
- OpenAI API key (optional but recommended)

## Privacy

✅ Calendar data processed locally
✅ API keys stored in macOS Keychain
✅ No data sent anywhere except OpenAI API
✅ Read-only calendar access
✅ Revoke permissions anytime

## License

MIT - Feel free to modify and distribute

---

**Built with Swift, SwiftUI & OpenAI**
