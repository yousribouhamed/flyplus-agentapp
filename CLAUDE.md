# Fly+ Agent App

SwiftUI iOS app for Fly+ **agents** (driver, mover, check-in/check-out desk). Fly+ is a
luggage-delivery service: customers book bags moved between their door and the airport;
agents execute pickup, transit and delivery.

Sibling surfaces (separate repos, no shared module): Admin Portal, Customer Portal,
Customer App.

## Build

XcodeGen project — **`FlyPlusAgent.xcodeproj` is generated, never hand-edit it.**
Change `project.yml`, then regenerate:

```bash
xcodegen generate
xcodebuild -project FlyPlusAgent.xcodeproj -scheme FlyPlusAgent \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' build
```

- iOS deployment target **26.0**, Swift **6.0**
- Bundle id `com.flyplus.agent` — the Customer App uses `com.flyplus.customer`.
  They collided once and overwrote each other in the simulator; keep them distinct.
- `DEVELOPMENT_TEAM` defaults to `T6PC223MPK`. `./deploy_to_mogi.sh` builds, installs and
  launches on the physical iPhone named "Mogi" and accepts `DEVELOPMENT_TEAM` as an override.
- Portrait + landscape, iPhone and iPad, **light appearance only**.

Cloud/remote sessions have no Xcode — edit and push, but say plainly that nothing was built.

## Design tokens

Everything visual comes from `Sources/Theme.swift`. **Never hard-code a colour, font or
button height.**

| Token | Value | Use |
|---|---|---|
| `Theme.brand` | `#207CE1` | primary brand blue (identical across all four surfaces) |
| `Theme.cyan` | `#29BFFF` | "Checked In" |
| `Theme.rejected` | `#FF5038` | destructive |
| `Theme.success` | `#22C55E` | |
| `Theme.warning` | `#F59E0B` | |
| `Theme.muted` | `#ADADAD` | secondary text |
| `Theme.background` | `#F3F8FF` | flat app background |
| `Theme.canvas` | `#F3F8FF → #E9F1FF` | layered gradient background |
| `Theme.buttonHeight` | `46` | |

Type is **Instrument Sans** via `Theme.font(_:weight:)` (text style) or
`Theme.font(size:weight:)` (fixed). Never `.system(...)` for content text.

iOS 26 Liquid Glass is used throughout:
`.glassEffect(.regular.interactive(), in: .capsule / .circle / .rect(cornerRadius:))`.

**Bag counts always use the SF Symbol `suitcase.rolling.fill`** — every flow, no exceptions.

## Domain rules that override instinct

**Currency is SAR.** Some demo addresses are Dubai-flavoured (JLT, DXB); that is not a
currency signal. There are no `AED` strings left in `Sources/` — keep it that way.

**Bag pricing is tiered, not flat:** first `125` · second `55` · each additional `35`.
So 3 bags = `215`, not `375`. `BagQtyPricing` in `Sources/BagQuantityFlow.swift`:

```swift
incremental(from: current, to: updated) == total(updated) - total(current)
```

A flat `added × 35` is wrong for the same reason a flat `bags × 125` is.
This duplicates `BagPricing` in the Customer App — separate targets, so **keep the tiers in
sync by hand**.

**Baggage quantity is a ledger, not a number.** The originally booked quantity is never
overwritten; current = booked + Σ deltas. History must reconcile to what was collected.

**Authorization (from the product brief):**

| Action | Requires |
|---|---|
| Driver adds extra bags | payment; no OTP |
| Driver records fewer/uncollected bags | **passenger OTP** |
| Driver skips unpaid extra bags | protected confirmation |

Unpaid or skipped extra bags never reach bag-tag generation. Removal is always
**non-refundable and irreversible** — say so before confirming.

## Layout

```
Sources/
  FlyPlusAgentApp.swift   RootView.swift   HomeView.swift   Models.swift   Theme.swift
  DriverFlowView.swift    MoverFlowView.swift
  CheckInFlowView.swift   CheckoutFlowView.swift
  BagQuantityFlow.swift   IncidentsView.swift  ProfileView.swift  HelpCenterView.swift
  Auth/  Components/  Search/  Assets.xcassets/  Fonts/
```

`Components/` holds the shared pieces — `UIComponents.swift` (toasts, badges, glass buttons),
`ActiveTaskCard.swift`, `LiveUpdates.swift`, `DrawerView.swift`, `ServiceCard.swift`.
Check there before writing a new one.

## Known gap — read before touching BagQuantityFlow

`BagQtyResult` carries only `acceptedExtras`, `notHandedOver` and a `message`. The refusal
reason, the fewer-bags reason, the free-text comment and the passenger OTP are all **collected
in the UI and then discarded** — nothing is persisted, so no ledger entry is written and the
history cannot reconcile. Fixing this means extending `BagQtyResult` and adding a
`BaggageAdjustment`-shaped record (`kind`, `delta`, `adjustedBy`, `reason`, `extraPayment`,
`passengerOtp`, `timestamp`), mirroring the Customer App's `BaggageLedger`.

Applying a reconciliation result must also fix the intake: paid extras append `isExtra`
records, un-presented bags remove their unscanned placeholders, and the required count becomes
`booked − notHandedOver + acceptedExtras`. Skip that and the scan counter never reconciles.

## Conventions

- Fixed-height sheet detents clip long content — the 6-reason step needs ~730pt, and reason
  rows need `.fixedSize(horizontal: false, vertical: true)` or labels truncate mid-word.
- Watch for demo seed data that outlives the feature it illustrated; a seeded
  `pendingPayment` silently blocked a CTA once.
- Split large view bodies into computed properties — `BaggageManagementView` hit a Swift
  type-check timeout until it was broken up.
- Commit and push only when asked.
