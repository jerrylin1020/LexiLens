# Spaced Repetition (SM-2) Study System Implementation Plan

This plan documents the transition of the LexiLens saved words review deck from a simple two-state flag to a fully fledged spaced repetition system based on the SuperMemo SM-2 algorithm. This will queue cards based on memory strength, schedule review dates, and simplify review choices to Anki-style options (Again, Hard, Good, Easy).

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

---

## User Review Required

> [!NOTE]
> We will upgrade the user-facing review card view to support a 4-button self-grading layout (Again/困難/良好/簡單) after the user reveals the translation. 
> To maintain backward compatibility, all existing saved word tags and history will remain fully intact, and old cards will default to a "new" spaced repetition state.

---

## Proposed Changes

### Core Models & Store

#### [MODIFY] [LexiLensStore.swift](file:///Users/jerrylin/Documents/GitHub/LexiLens/Sources/LexiLens/Stores/LexiLensStore.swift)
* Update `SavedWordMetadata` to include standard SM-2 fields:
  * `repetitions: Int` (number of consecutive successful reviews)
  * `interval: Int` (interval in days before next review)
  * `easeFactor: Double` (easiness factor (EF), starting at 2.5)
  * `nextReviewDate: Date` (date of next scheduled review)
* Implement safe fallback decoding in `init(from decoder:)` to ensure backward compatibility.
* Add helper `isDueForReview(for id: String) -> Bool` using day-level boundary comparisons (`calendar.startOfDay`).
* Add mutation method `recordSM2Review(for id: String, quality: Int)` implementing the SM-2 algorithm, updating `reviewState` to `.familiar` (if quality >= 3) or `.review` (if quality < 3) and calling `persist()`.

### View Layer

#### [MODIFY] [CollectionPageView.swift](file:///Users/jerrylin/Documents/GitHub/LexiLens/Sources/LexiLens/Views/CollectionPageView.swift)
* In `SavedWordsPageView`:
  * Add a `@State private var reviewModeOnlyDue = true` toggle to switch between studying "due cards only" and "studying ahead (all saved words)".
  * Render a segmented picker or toggle: "僅複習到期單字" (Due Cards Only) vs "全部複習" (Study All).
  * Filter and sort `reviewEntries` based on the selected mode:
    * If `reviewModeOnlyDue` is active, filter entries using `store.isDueForReview(for: $0.id)` and sort by `nextReviewDate` ascending (most overdue first).
  * Update `nextReviewCard()` to show a success toast message when all cards in the current session are completed, and automatically close the panel.
* In `SavedWordsReviewPanel`:
  * Update the layout to hide grading buttons by default when the answer is hidden.
  * Once `isAnswerVisible` is true, show 4 color-coded grading buttons:
    * **重來 (Again)** (quality = 1) - Red theme
    * **困難 (Hard)** (quality = 3) - Amber theme
    * **良好 (Good)** (quality = 4) - Teal theme
    * **簡單 (Easy)** (quality = 5) - Green theme
  * Hook up buttons to `store.recordSM2Review(for: entry.id, quality: quality)` followed by `onNext()`.

---

## Verification Plan

### Automated Tests

#### [MODIFY] [SavedWordsTests.swift](file:///Users/jerrylin/Documents/GitHub/LexiLens/Tests/LexiLensTests/SavedWordsTests.swift)
* Add a test `testSM2SpacedRepetitionAlgorithm` to verify:
  * Fresh items are marked due.
  * Grading an item with `quality = 1` resets repetitions to 0, sets interval to 1 day, and schedules review for tomorrow.
  * Grading an item with `quality = 5` increases repetitions, calculates interval multipliers correctly, and shifts `nextReviewDate` out.
  * Safe fallback decoding is working correctly.

Run tests using:
```bash
swift test --filter SavedWordsTests
```

### Manual Verification
1. Open the LexiLens app and navigate to **Saved Words (已存單字)**.
2. Verify the new toggle "僅複習到期單字" (Due Cards Only) is present.
3. Click "開始複習" (Review).
4. Verify that when the card is shown, only "顯示答案" (Reveal Answer) and navigation buttons are available.
5. Click "顯示答案". Confirm that the 4 color-coded grading buttons (重來, 困難, 良好, 簡單) appear.
6. Grade the card. Verify that the panel automatically advances to the next card.
7. Upon grading the last card, verify the panel closes and displays a completion toast.
