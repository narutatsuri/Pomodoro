# Changelog

All releases of Pomodoro. Versions follow semver; each is a git tag and a GitHub release.

## 2.1.4 — 2026-12-01

- A session that finishes while your Mac is asleep is logged as ending on time, not when the Mac wakes (no more 23-hour overnight "focus").
- After a break ends, staying in your editor no longer starts the next focus session within seconds or hides the "Break over" prompt; you are never asked underneath the break overlay.
- "Not now" now really snoozes for 15 minutes: afterwards you are asked again if you are still working, without having to switch apps. The same applies after the 10-minute pause that follows Stop.
- The day report labels hours correctly on daylight-saving change days and no longer drops the last hour when the clocks go back.
- `--selftest` runs without starting the app and never writes to your session log.
- The README no longer describes the idle and screen-lock auto-pause, which was removed in an earlier version.

## 2.1.3 — 2026-10-08

- Keep the original app only as a zip

## 2.1.2 — 2026-09-23

- Delete the staging bundle after installing

## 2.1.1 — 2026-08-05

- An ignored prompt must never end a session
- Nothing pauses a session but you

## 2.1.0 — 2026-08-03

- Notice when work starts, and ask rather than assume
- Relax the away threshold and add screen-lock detection

## 2.0.0 — 2026-07-30

- Initial commit: Pomodoro
- Add break-on-demand and per-hour productivity tracking
