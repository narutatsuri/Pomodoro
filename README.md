# Pomodoro

Menu bar Pomodoro timer with a full-screen break overlay.

Rewritten 2026-07-30 from the compiled 2025 binary, whose source no longer existed
anywhere on this Mac.

## Build & install

```sh
./build.sh          # compiles, installs to /Applications, launches
```

Bundle identifier is deliberately still `com.pomodoro.app`, so the existing settings
at `~/Library/Preferences/com.pomodoro.app.plist` carry over untouched. The icons are
the original artwork, copied out of `reference/`.

## Why it was rewritten

The original had no source. Its architecture was recovered from Swift metadata in the
binary (`TimerManager`, `OverlayWindowController`, `Settings`, `SettingRow`, and the
`timerDidTick` / `timerDidStartBreak` / `timerDidEndBreak` delegate methods), which
survives compilation.

The reported bug was "the timer is wrong". The binary showed why: it called
`NSTimer.scheduledTimerWithTimeInterval:repeats:block:` and contained **zero**
references to `Date`, `timeIntervalSince`, `ContinuousClock`, `SuspendingClock`, or
`DispatchTime`. With no wall-clock anchor it could only have been decrementing a
counter per tick, which fails three ways:

1. **Sleep.** `NSTimer` does not fire while the Mac is asleep, so the counter stops.
   A 25-minute session with a 40-minute nap in the middle finishes 40 minutes late.
2. **Menu tracking.** `scheduledTimer` installs into `.default` run loop mode only.
   While any menu is open the loop runs in `.eventTracking` and the timer stops.
3. **Drift.** Timer delivery is best-effort and macOS coalesces timers for power, so
   every tick lands slightly late and the error accumulates.

## The core invariant — do not break this

`TimerManager` derives everything from an absolute `deadline: Date`. A tick that never
arrives cannot lose time; it only delays a redraw, and the next tick self-corrects.

**Never reintroduce a decremented seconds counter.** If you need to change the timer,
keep `remaining` computed as `deadline.timeIntervalSinceNow`. `frozenRemaining` holds
the interval across a pause, and `resume()` re-anchors to `now`.

Supporting details that also matter: the ticker is added with
`RunLoop.main.add(t, forMode: .common)`, not `scheduledTimer`, and
`NSWorkspace.didWakeNotification` re-syncs the display immediately on wake.

Verified with a self-test that blocks the main thread — guaranteeing zero ticks fire,
exactly as sleep does — and confirms ~3.00s still elapses. The old design would have
reported 0.00s.

## Files

| File | Role |
|---|---|
| `TimerManager.swift` | the wall-clock engine and phase transitions |
| `Overlay.swift` | break overlay: one window per screen, draws over fullscreen apps |
| `PanelView.swift` | menu bar panel: controls, cycle dots, sliders |
| `Settings.swift` | UserDefaults, keys unchanged from the original |
| `reference/` | **the original 2025 binary — the only copy that exists** |

## Maintenance notes

**`reference/Pomodoro-original.app` is irreplaceable.** There is no Time Machine
destination configured on this Mac and no other backup. It is committed to git for
that reason. Do not delete it.

The overlay opens one window per `NSScreen` with
`[.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]` and rebuilds
on `didChangeScreenParametersNotification`, so displays can be plugged and unplugged
mid-break. `OverlayWindow` overrides `canBecomeKey` because borderless windows
otherwise ignore the first click on a button.

A finished break deliberately does **not** roll straight into the next focus session —
it parks at a prompt, so a session never starts without you agreeing to it.
