# brew-sync — Claude Code context
Project: Spike & Chilli Home Network
Epic: E2 Mac Utilities
Role: Automated Homebrew maintenance across NLMacMiniM1 and the two laptops, Chilli (NLMacBookProM3 until its rename) and Spikey
Parent planning: spike-chilli-network/instructions/master-doc.md
Status: PRODUCTION on NLMacMiniM1 + NLMacbookProM3. **MZMacMini ISOLATED 2026-09-22 (security issue) — OUT OF SCOPE, not deployed (confirmed: no agents installed; never actually scheduled — T28/T31). Re-enable per spike-chilli-network/decisions/mac-ssh-mesh.md; keep MZ in machine-detection for future.** (NB pipeline health: `brewupdate` broken + `brewdiff` dead per docs/health-check-2026-09-12.md → T31 fix.)
**2026-11-25:** the weekly diff email moved to NLMacMiniM1 (always home; Nick's call), with the Healthchecks
`brew-diff` missed-week alert; the MacBook's brewdiff agent is retired. Every MacBook send from 14 Oct to 18 Nov had
failed silently in Mail (osascript); the 25 Nov 03:00 send worked with nothing changed. Test run on the Mini: 08:54 OK.

---

## What this repo contains

Scripts and launchd plists for Homebrew automation. No sensitive data —
GitHub mirror is appropriate (unlike opnsense-config, mount-nas-locations).

## What this repo does NOT contain

**Brewfiles are data, not code.** They live on the NAS network-ops share:

```
/Volumes/network-ops/data/brew-sync/
├── Brewfile                    ← shared curated baseline (manually edited)
├── Brewfile.NLMacMiniM1        ← auto-generated weekly by brew-sync.sh
├── Brewfile.Chilli, Brewfile.Spikey ← auto-generated weekly by brew-sync.sh (Brewfile.<ComputerName>)
└── Brewfile.NLMacBookProM3     ← the old laptop's until its first brew-sync as Chilli
```

Brewfile.MZMacMini is not yet migrated to network-ops (MZMacMini deployment
is a separate future session given its older-macOS constraints).

brew-sync.sh (2026-07-28) publishes over **SSH, not the SMB mount** — macOS TCC
blocks the launchd context from /Volumes/network-ops (the old "-d $BREWDIR" guard
silently skipped every scheduled run). It now generates the Brewfile + log locally
and pushes to `nickleigh@spike-chilli.local:/volume1/network-ops` over SSH (verified
under launchd). If the NAS is unreachable over SSH (away / down) it skips with one
line to ~/Library/Logs/brew-sync/away.log and waits. The other network-ops scripts
below still read/write the mount.

## Scripts

| Script | Type | What it does |
|---|---|---|
| `brew-sync.sh` | Automated (weekly, Wed 02:00) | Dumps per-machine Brewfile to network-ops |
| `brew-update.sh` | Automated (weekly, Wed 01:00) | brew update → upgrade → cleanup --prune=all |
| `brew-bundle-install.sh` | Manual | Installs shared Brewfile on this machine only |
| `sync-macs.sh` | Manual | Installs shared Brewfile on both Macs via SSH |
| `brew-diff-email.sh` | Automated (weekly, Wed 03:00) | Diffs both Brewfiles, emails HTML report |
| `migrate-brewfiles.sh` | One-time | Moves Brewfiles from old NAS path to network-ops |

## Logs

All logs go to `/Volumes/network-ops/logs/` using the house convention:

```
brew_<MACHINE>_<task>_<YYYY-MM-DD-HHMM>.log
```

Examples:
```
brew_NLMacMiniM1_sync_2026-07-13-0200.log
brew_NLMacbookProM3_update_2026-07-13-0300.log
brew_NLMacMiniM1_diff_2026-07-13-0400.log
brew_NLMacMiniM1_syncmacs_2026-07-13-1200.log
```

Rotation keeps: sync=15, diff=15, update=20, syncmacs=10 (per machine).

brew-update.sh falls back to `~/Library/Logs/brew-update/` when
network-ops is not mounted (Mac away); brew ops still run, log destination
changes. Rotation applies to whichever dir is active.

Manual test (check most recent log):
```
ls -1t /Volumes/network-ops/logs/brew_NLMacMiniM1_sync_*.log | head -1 | xargs tail
```

## Key constraints

- **MZMacMini is Intel and permanently on an older macOS** (cannot upgrade
  to match Apple Silicon macOS versions). Individual brew upgrade failures
  are expected and non-fatal. Curate the shared Brewfile to exclude packages
  requiring a newer macOS.
- brew path auto-detected at runtime: /opt/homebrew (Apple Silicon) vs
  /usr/local (Intel). Scripts work identically on all three Macs.
- Scripts deployed to /usr/local/bin/ (fixed path, no username in path —
  consistent with the mount-nas-locations pattern).
- Plists deployed to ~/Library/LaunchAgents/ on each Mac.
- /Volumes/network-ops required for brew-bundle-install.sh, sync-macs.sh, and
  brew-diff-email.sh (brew-sync.sh now uses SSH transport — no mount needed).
  mount-nas-locations handles mounting.
- sync-macs.sh requires network-ops mounted on BOTH Macs (each reads the
  shared Brewfile from its own local mount). SSH key auth configured — no
  password prompt. VS Code must be brew-managed on the remote Mac
  (brew reinstall --cask visual-studio-code if extensions fail).

## Remotes

- origin: GitHub (public, no sensitive data) — nickleigh78/brew-sync
- nas:    ssh://nickleigh@spike-chilli.local/volume1/git/brew-sync.git

## Sibling repos

See master-doc.md for full repo/epic structure. Closely related:
- mount-nas-locations (E2, PRODUCTION) — mounts /Volumes/network-ops
- symlink-manager (E2, PRODUCTION) — ~/Links/ symlink routing
