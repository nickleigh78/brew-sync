# NEXT — brew-sync (T31)
**State:** Nothing open — dormant. T31 DONE: fixes merged to `main` (`4a773dd`) and deployed live on NLMacMiniM1 + NLMacbookProM3 (`/usr/local/bin` scripts byte-identical to the repo 2026-10-05); stale NAS lowercase-b Brewfile and old local fallback logs cleaned 2026-10-11; first full post-T31 weekly cycle (Wed 2026-10-07) verified on both Macs. The weekly pipeline runs on its own (staggered Wednesdays).
**Next 1–3:** none. If a script changes: README "Deploying script updates" + the quarantine gotcha, or `scripts/install-launchd-agents.sh` (strips quarantine, reloads).
**Needs Nick:** nothing.
**Blocked on:** nothing. MZMacMini is isolated (2026-09-22) and out of scope — the installer refuses to deploy to it; re-enable only per `spike-chilli-network/decisions/mac-ssh-mesh.md` when the isolation is lifted.
**Updated:** 2026-10-15 · Helm caretake (overnight sweep) — dropped the pre-merge "exact remaining steps for Nick (deploy)" and "NOT merged to main" tail, resolved by 4a773dd + the live deploy (WEEKLY-SWEEP-2026-10-11 / BACKLOG-SWEEP section B).
