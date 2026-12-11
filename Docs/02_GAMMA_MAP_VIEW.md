# Skeleton's spec, verbatim, 12/8 9:33 PM ET (t193u)
Preface: "Build it on your computer, then make it so I can download it to my phone. I don't have a Mac. Use the hardware team already present to make it happen. Adapt if you hit a roadblock. Then, after phase one:"

## DEDICATED FLAGSHIP SPEC: GAMMA MAP VIEW (DEFAULT HOME TAB)
Make `GammaMapView` the primary launch screen of the app. Optimize it for single-handed iPhone operation, instant visual hierarchy, and 120fps scrolling during live 0DTE updates.

### 1. Persistent Pinned Header Strip (Zero Scrolling Away)
Pin a compact 2-row telemetry header directly beneath the ticker selector (`SPY` | `QQQ` | `IWM`) so key regime anchors are always visible regardless of where you scroll in the strike ladder:
- Row 1 (Key Levels): `SPOT 722.45 (+0.18%)` | `FLIP 728.37` | `CALL 728 C` | `KING 715 KF` (tapping any pill smoothly auto-scrolls the ladder directly to that strike/divider with a light haptic).
- Row 2 (Column Headers & Filter): `STRIKE` | `NET GEX / Δ` | `FLOW / DAG Δ` | `PROB` + a quick toggle pill (`ALL` vs `KEY LEVELS` to filter out low-gamma noise strikes).

### 2. High-Craft Strike Ladder Rows (`StrikeRowView`)
Render strikes in descending order (`734` down to `710`) using a `ScrollViewReader` + `LazyVStack(spacing: 2)` so we can programmatically center on Spot (`722`) on launch and via a floating "Snap to Spot" button:
- Proportional Background Gamma Bars: Behind each row's text, draw a smooth horizontal bar scaled proportionally to the max absolute GEX on the visible chain (`abs(strike.netGex) / maxAbsGex`):
  - Positive GEX bars grow from left-to-right in translucent Cyan/Teal (`#0EA5E9` at `15%–28%` opacity).
  - Negative GEX bars grow from left-to-right in translucent Crimson/Rose (`#F43F5E` at `15%–32%` opacity).
- Special Node Callouts:
  - Call Wall (`728 C`): Cyan left-edge accent bar (`3pt` wide), bold cyan `C` badge next to `728`, and crisp cyan numeric highlight (`11.25M`).
  - King Node (`715 KF`): Gold/Amber strike pill (`715 KF` in `#F59E0B`), crimson left-edge accent bar (`3pt` wide), and bold crimson primary readout (`-150.54M`).
  - Active ATM Strike (`722`): Enclosed in a sharp `1.5pt` pure white (`#FFFFFF`) rounded rectangle (`cornerRadius: 6`).
- Micro-Delta Typography (`.monospacedDigit()`):
  - Line 1 (Primary): Bold `15pt` SF Mono (`-150.54M` or `11.25M`).
  - Line 2 (Delta): `11pt` SF Mono with directional icons:
    - Positive surge: Emerald `▲ +65% +59.44M` (`#10B981`)
    - Negative drop: Coral `▼ -45% -5.93M` (`#FB7185`)
    - Regime flip: Amber/Silver `⇄ flip -1.68M` (`#FBBF24`)
    - Fresh positioning: Cyan `NEW` capsule badge (`#0284C7` fill, white bold `9pt` text) + `+287,176`.
- Right-Side Probability / IV Column: Clean `13pt` monospaced column (`20%` up to `96%`) with subtle opacity scaling as probability approaches `100%` near Spot.

### 3. Inline Dynamic Dividers (Between Strike Rows)
- Live Spot Divider (`▶ 722.45`): Placed strictly between `723` and `722` (when spot is `722.45`). Glowing `1.5pt` Cyan horizontal line with a solid Cyan left-aligned pill (`▶ 722.45` in black bold text) that animates smoothly (`withAnimation(.spring(duration: 0.25))`) if spot crosses a strike boundary.
- Zero-Gamma Flip Divider (`Flip 728.37`): Placed strictly between `729` and `728` (when flip is `728.37`). `1pt` dashed horizontal line (`StrokeStyle(lineWidth: 1, dash: [4, 4])`) with a dark slate capsule (`Flip 728.37`) anchored on the left.

### 4. Tactile Touch Scrubbing & Strike Drill-Down
- Vertical Crosshair Scrub: long-press + drag across rows to highlight the hovered strike and show distance from Spot (`-7.45 pts / -1.03% to 715 KF`) with subtle `UIImpactFeedbackGenerator(style: .rigid)` ticks on each strike crossed.
- Tap-to-Inspect Bottom Sheet (`.sheet` with `.presentationDetents([.medium])`): tapping any strike opens a detail drawer showing:
  - Call vs. Put breakdown at that strike (Call GEX, Put GEX, Net GEX, Net DAG).
  - Tradier live Bid / Ask / Mid / IV / Volume / Open Interest for both `715C` and `715P`.
  - Historical intraday GEX change sparkline for that strike (how `-150.54M` built up since 9:30 AM ET).
