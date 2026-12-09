# Skeleton's spec, verbatim, 12/8 9:29 PM ET (t192u)

Integrate DesignBot. They will be in charge of maintaining and upgrading the dashboard. 

# PROJECT: NEUTRO GAMMA — FLAGSHIP NATIVE iOS 17+ 0DTE TERMINAL

## CONTEXT & OBJECTIVE
We are converting our existing private web application ("Neutro Gamma", currently hosted on Vercel and powered by **Tradier** for options quotes and **ITMatrix** for gamma/flow analytics) into a flagship, institutional-grade native **SwiftUI iOS 17+ app** to run on a personal iPhone first.

You are a multi-agent engineering team. Execute this build in strict sequential phases without skipping any edge cases, data fields, or visual polish details.

---

## GLOBAL DESIGN & ENGINEERING STANDARDS (NON-NEGOTIABLE)
1. **Target Platform:** iOS 17.0+, Swift 5.10+, SwiftUI, Swift Concurrency (`async/await`), Swift Charts. Zero UIKit spaghetti unless wrapping native haptics or high-performance scrolling.
2. **Aesthetic Direction ("OLED Quant Terminal"):**
   - **Canvas:** Pure OLED Black (`#000000`).
   - **Elevated Surfaces:** Deep Charcoal (`#0E1014`) and Card Surface (`#15181E`) with `0.5pt` hairline borders (`#262A34`).
   - **Semantic Color Tokens:**
     - **Positive Gamma / Call Wall / Bullish:** Electric Cyan / Teal (`#2DD4BF` / `#0EA5E9`) with subtle translucent fills (`opacity(0.16)`).
     - **Negative Gamma / King Node / Put Wall / Bearish:** Crimson / Coral (`#F43F5E` / `#FB7185`) with translucent fills (`opacity(0.18)`).
     - **Telemetry & Accents:** Amber Gold (`#F59E0B`) for `OPEN POSITIONS`, `715 KF` badges, and warnings; Emerald (`#10B981`) for `LIVE` / `ON` status pills.
   - **Typography:** SF Pro + SF Mono. **EVERY numerical value** (prices, strikes, GEX figures, % deltas, timestamps, lag counters) MUST use `.monospacedDigit()` so numbers never jitter horizontally during live ticks.
3. **iPhone Ergonomics & Safe Areas:**
   - Strictly respect `safeAreaInset` top and bottom so headers NEVER collide with the iPhone Dynamic Island/status bar or Home Indicator.
   - Keep `UIApplication.shared.isIdleTimerDisabled = true` while the terminal is active so the screen never auto-locks during market hours.
4. **Security:** Store all API keys (Tradier, ITMatrix, or Vercel backend auth tokens) strictly in **iOS Keychain** (`Security` framework). Never hardcode secrets.

---

## PHASE 1: BOT 1 — REPO AUDITOR & DATA CONTRACT ARCHITECT
**Task:** Inspect the existing Neutro Gamma Vercel codebase and map every single data source, formula, and UI state into a strict Swift `Codable` data model before any UI is built.
**Deliverables:**
1. **API & Backend Bridge Spec:** Document how the current app authenticates and fetches data from **Tradier** and **ITMatrix** (including rate limits like `ITM 57/240/min`, feed health counters like `13 critical · 89 idle`, capture timestamps, and lag calculation `6s lag`). Design a clean `NetworkClient` that can either hit our existing Vercel API routes OR query Tradier/ITMatrix directly from iOS.
2. **Complete Domain Models (`Models.swift`):**
   - `TelemetryHeader`: capture age (`11s ago`), engine state (`ON`/`OFF`), market status (`CLOSED`/`OPEN`/`PRE`/`AFTER`), lag seconds, stale feed count, leader status (`leader · idle`), last scan time (`scan 3:54 PM ET`), feed health (`13 critical · 89 idle`), and ITMatrix rate-limit quota (`57/240/min`).
   - `TickerSummary`: symbol (`SPY`, `QQQ`, `IWM`), expiration date (`2026-12-08`), spot price (`722.45`), net change (`+1.31`), percent change (`+0.18%`), regime (`NEGATIVE GAMMA` vs `POSITIVE GAMMA`), regime playbook subtitle (*"Dealers chase moves: momentum, respect continuation."*), session High/Low (`H 725.82 · L 719.36`), intraday sparkline series, plus summary cards (`0DTE NET GEX`, `0DTE NET DAG`, `0DTE ZERO GAMMA`, `KING NODE`).
   - `OpenPositionsSummary`: paper/live mode (`paper`), pricing basis (`$ per contract @ mid`), total P&L (`flat`), next-session rollover tag (`OVERNIGHT · next-session 0DTE 2026-12-09`), and active position rows.
   - `GammaStrikeRow`: strike price (`734` down to `710`), special badges (`C` for Call Wall e.g. `728 C`, `KF` for King Node e.g. `715 KF`), primary GEX value (`-150.54M`), GEX delta % and dollar change (`▲ +65% +59.44M` or `▼ -45% -5.93M`), secondary flow/DEX value (`-35.84M`), secondary delta (`▲ +268% +26.11M`, `⇄ flip -1.68M`, or `NEW +287,176`), and right-side probability/IV metric (`36%`, `96%`).
   - `GammaMarkers`: exact `Flip` level (`Flip 728.37`) and `Spot` price marker (`▶ 722.45`) positioned accurately between strike rows.
3. **All 13 Navigation Tabs:** Inventory the exact data requirements for all 13 modules shown in the bottom bar: `Live Map`, `Gamma Map`, `Signals`, `Trades`, `Shadows`, `UOA`, `P&L`, `Learning`, `Research`, `Belief`, `Review`, and `Bot`.

---

## PHASE 2: BOT 2 — FLAGSHIP VISUALS & NATIVE SWIFTUI ARCHITECTURE
**Task:** Build the complete native iOS 17+ interface with 120fps ProMotion smoothness, zero layout clutter, and tactile haptics.
**Deliverables:**
1. **Clean Native Navigation Shell (Solving Web Layout Overflow):**
   - Replace the cramped 2-line web footer with a sleek **floating glassmorphic bottom dock** featuring the 4 primary live-trading tabs (`Live Map`, `Gamma Map`, `Signals`, `Trades`) + a `More` drawer/grid for the remaining 9 modules (`Shadows`, `UOA`, `P&L`, `Learning`, `Research`, `Belief`, `Review`, `Bot`).
   - Build a compact, non-overlapping **Top Status Bar** safely below the Dynamic Island showing `NEUTRO GAMMA`, live pulse dot, `ON/OFF` toggle pill, `CLOSED/OPEN` badge, lag/stale pill (tappable to open a Feed Diagnostics popover), mute/audio alert toggle, and Settings (Keychain API configuration).
   - Sticky **Ticker Segmented Switcher** (`SPY`, `QQQ`, `IWM`, plus custom ticker support) with instant switching and haptic selection feedback (`UISelectionFeedbackGenerator`).
2. **Hero Spot & Regime Card (`Live Map` View):**
   - Large tabular Spot Price (`722.45`), delta (`+1.31 (+0.18%)`), glowing `▼ NEGATIVE GAMMA` / `▲ POSITIVE GAMMA` pill, actionable dealer-hedging playbook copy, `H / L` range, and an interactive **Swift Charts** intraday area sparkline with touch scrubbing (`chartXSelection`) and light haptic ticks (`UIImpactFeedbackGenerator`).
   - 2x2 Bento Grid beneath the chart for `0DTE NET GEX`, `0DTE NET DAG`, `0DTE ZERO GAMMA`, and `KING NODE`.
   - Collapsible `OPEN POSITIONS · LIVE` card with paper/live badge and rollover banner (`Market closed: levels from close for next session...`).
3. **Institutional Gamma Map Ladder (`Gamma Map` View):**
   - High-performance `LazyVStack` strike ladder centered automatically on the current Spot Price (`▶ 722.45`) on load, with a floating **"Snap to Spot" (`↑ / ↓`)** quick-jump button.
   - Distinct visual row styling:
     - **Call Wall (`728 C`):** Full-width cyan/teal gradient highlight bar (`11.25M`).
     - **King Node (`715 KF`):** Full-width crimson/red highlight bar (`-150.54M`) with gold strike badge.
     - **Spot Row (`722`):** Crisp white rounded border box around the active ATM strike + floating cyan `▶ 722.45` pill divider directly above/below based on spot tick.
     - **Zero-Gamma Flip Divider (`Flip 728.37`):** Full-width dashed horizontal line with floating `Flip 728.37` badge between strikes.
     - **Directional Micro-Indicators:** Color-coded `▲` (emerald), `▼` (coral), `⇄ flip` (amber/gray), and `NEW` (cyan badge) deltas.
   - **Tap-to-Inspect Sheet:** Tapping any strike row triggers a light haptic and opens a sleek bottom sheet showing full contract Greeks (Delta, Gamma, Vanna, Charm, OI, Volume, Bid/Ask spread) for that strike.

---

## PHASE 3: BOT 3 — LIVE ENGINE, 0DTE ROLLOVER & QA HARDENING
**Task:** Wire up live data polling/streaming, offline mock playback, and edge-case protections.
**Deliverables:**
1. **Realistic Recorded Snapshot (`MockDataService`):** Pre-load the exact `SPY 722.45` dataset from our screenshots as an offline demo/replay mode so UI visual testing works 24/7 even when markets are closed.
2. **Smart Market-Hours Scheduler:** Automatically poll Tradier/ITMatrix at high frequency during RTH (9:30 AM – 4:00 PM ET), throttle down during pre/after-market, and display clear settled/rollover banners on weekends or overnight without throwing network errors.
3. **Connection Resilience:** Exponential backoff retry logic on dropped cellular/Wi-Fi connections, visual `stale` / `lag` warning pills if data ages beyond 15 seconds, and unit tests verifying GEX aggregation and Flip-level interpolation.

---

## EXECUTION ORDER
1. **Bot 1** outputs the `Models.swift` schema and API mapping first.
2. **Bot 2** builds the complete SwiftUI views, Theme system, Hero Card, and Gamma Map Strike Ladder using `MockDataService`.
3. **Bot 3** connects live Tradier/ITMatrix networking, Keychain storage, and rate-limit monitors (`ITM 57/240/min`).
Begin with Phase 1 now.
