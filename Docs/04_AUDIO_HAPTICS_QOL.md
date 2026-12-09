# Skeleton's spec, verbatim, 12/8 9:33 PM ET (t194u)
## MODULE 4: AUDIO, HAPTICS & 0DTE TRADER QOL UPGRADES
Implement a dedicated `FeedbackEngine` (combining `CoreHaptics` / `UIImpactFeedbackGenerator` and low-latency `AVAudioEngine` / `SystemSoundID` chimes) plus high-value 0DTE workflow tools. Respect the top-bar audio mute toggle (`speaker.wave.2.fill` / `speaker.slash.fill`) globally.

### 1. Event-Driven Audio & Haptic Signatures (`FeedbackEngine.swift`)
- Zero-Gamma Flip Cross (`Spot` crosses `Flip 728.37`):
  - Haptic: Double heavy thud (`UINotificationFeedbackGenerator().notificationOccurred(.warning)` followed 120ms later by `UIImpactFeedbackGenerator(style: .heavy)`).
  - Audio: Crisp two-tone Sonar ping (ascending chime when flipping into Positive Gamma; descending low chime when flipping into Negative Gamma).
- King Node (`KF`) / Call Wall (`C`) Proximity Alert (Spot within `0.15%` or `1.00 pt` of `715 KF` or `728 C`):
  - Haptic: Subtle triple-tap magnetic pulse (`CoreHaptics` transient pattern).
  - Audio: Soft metallic tick/lock-on sound (throttled to max once every 3 minutes per level).
- New Major Flow / Regime Flip on Strike (`NEW` or `⇄ flip` > threshold):
  - Haptic: Single crisp medium tap (`UIImpactFeedbackGenerator(style: .medium)`).
- Interactive UI Touch:
  - Scrolling/scrubbing across strikes: ultra-light `UIImpactFeedbackGenerator(style: .rigid, intensity: 0.45)`.
  - Tapping `SPY` / `QQQ` / `IWM` switcher: `UISelectionFeedbackGenerator().selectionChanged()`.

### 2. High-Impact 0DTE Trader QoL Features
1. Distance-to-Level Ruler (`Pts` & `%` Mode): header toggle (`RAW` | `Δ FROM SPOT`) showing point and % distance from Spot (`722.45`) next to every strike (e.g. `728 C` shows `+5.55 pts (+0.77%)`, `715 KF` shows `-7.45 pts (-1.03%)`).
2. Expected Move (EM) Bracket Overlay: 0DTE straddle implied move from Tradier ATM quotes (`722C + 722P` mid) rendered as left-margin brackets (`1σ EM High` / `1σ EM Low`) on the ladder, so you see whether `728 C` or `715 KF` sits inside or outside the priced range.
3. Time-of-Day Gamma Decay & Power Hour Badge: Session Phase Pill in the header (`OPEN DRIVE` 9:30–10:30, `MIDDAY CHOP` 10:30–14:00, `GAMMA ACCEL` 14:00–15:00, `POWER HOUR / PINNING` 15:00–16:00 ET).
4. Intraday Strike History Replay Slider (Time-Machine Scrubber): cache each capture snapshot (`capture 9:25:16 PM ET`) locally in SwiftData/memory during the session; a compact Session Replay Timeline button scrubs back through the day to watch King Node migrate or Flip shift into the close.
5. One-Tap Level Copy & Trade Ticket Prep: long-press `728 C` or `715 KF` copies a summary (`SPY 0DTE | Spot 722.45 | Flip 728.37 | Call Wall 728 | King 715 (-150.5M)`) or opens a Risk/Reward Calculator Sheet pre-filled with that strike's live Tradier bid/ask.
6. iOS Home Screen & Lock Screen Widget (`WidgetKit`): dark-mode widget showing `SPY Spot`, `Gamma Regime (POS/NEG)`, `Flip Level`, `King Node`, updated every 15 minutes.
7. Live Feed Watchdog & Auto-Recovery: if ITMatrix (`ITM 57/240/min`) or Tradier lags beyond `15s` during market hours, pulse the lag pill amber/red with one gentle warning haptic, and provide a manual "Force Refresh" pull-to-refresh on the strike ladder.
