# NEXT — brew-sync
**State (2026-11-25):** ✅ The weekly diff email runs on NLMacMiniM1 (Wed 03:00; Nick: the always-on home machine).
The test run at 08:54 fetched both Brewfiles, sent the email and pinged the Healthchecks check `brew-diff` (up; cron
Wed 03:00, 6 h grace, so a missed week alerts). The MacBook's brewdiff agent is retired (`install-launchd-agents.sh`
RETIRE; its plist is kept in `~/.local/state/brew-sync/retired-agents/`). Before this, every MacBook send from 14 Oct
to 18 Nov failed silently in Mail (osascript); the 25 Nov 03:00 send worked with nothing changed (cause unknown).
✅ Later on 25 Nov (Nick's approvals): `brew-update.sh`'s header says weekly; the installer deletes a retired
agent's plist (no archive); Nick's sudo step redeployed `brew-update.sh` on both Macs and removed the MacBook's old
`brew-diff-email.sh`; every deployed script now matches the repo (checked on both Macs).
✅ 28 Nov (Nick): the weekly `brew-update.sh` now runs `brew cleanup --prune=all`, so it clears the whole download
cache, not just files older than 120 days (the Mini's held 2.2 GB). Deploy: Nick's `sudo cp` on the Mini; the
MacBook when it's next home and unlocked.
**Next 1–3:** (1) Wed 2 Dec 03:00: the first scheduled run on the Mini; the email arrives and `brew-diff` stays up.
**Needs Nick:** the `sudo cp` of `brew-update.sh` on each Mac (28 Nov change).
**Blocked on:** nothing. MZMacMini is isolated (2026-09-22) and out of scope.
**Updated:** 2026-11-28 · the Helm (Opus/M1), at Nick's go
