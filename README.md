# brew-sync
**Spike & Chilli Home Network · E2 Mac Utilities**

Automated Homebrew maintenance across three Macs. Keeps formulae and
casks current, snapshots each machine's Brewfile weekly to the NAS,
syncs a curated shared Brewfile across the two Apple Silicon Macs,
and sends a weekly HTML diff email summarising any divergence.

---

## Machines

| Machine | Owner | Arch | macOS | Brew path |
|---|---|---|---|---|
| NLMacMiniM1 | Nick | Apple Silicon | current | `/opt/homebrew/bin/brew` |
| Chilli (the old MacBook Pro M3 1TB; NLMacBookProM3 until its rename) | Nick | Apple Silicon | current | `/opt/homebrew/bin/brew` (plus a 2018 Intel Homebrew in `/usr/local`) |
| Spikey (the new MacBook Pro M3 512GB, from Dec 2026) | Nick | Apple Silicon | current | `/opt/homebrew/bin/brew` |
| MZMacMini | Marty | Intel | older (permanent) | `/usr/local/bin/brew` |

Scripts auto-detect the brew path at runtime. **MZMacMini will always
be on an older macOS** (Intel CPU; cannot upgrade to match Apple Silicon
versions). Individual upgrade failures are expected and non-fatal.
Curate the shared Brewfile to exclude packages requiring newer macOS.

---

## Scripts

| Script | Trigger | Machine(s) | What it does |
|---|---|---|---|
| `brew-update.sh` | launchd weekly Wed 01:00 | all 3 | update + upgrade + cleanup (whole cache) |
| `brew-sync.sh` | launchd weekly Wed 02:00 | all 3 | dump `Brewfile.<MachineName>` to NAS |
| `brew-bundle-install.sh` | **manual only** | all 3 | install from shared Brewfile on this Mac |
| `sync-macs.sh` | **manual only** | any of the three | install the shared Brewfile here and on the others via SSH (the Mini → chilli + spikey; a laptop → mini) |
| `brew-diff-email.sh` | launchd weekly Wed 03:00 | Mini only | diff each laptop's Brewfile (Chilli, Spikey) against the Mini's, send one HTML email |

The three scheduled jobs form one weekly pipeline on **Wednesday**, staggered
one hour apart so each stage feeds the next: **01:00** update/upgrade →
**02:00** Brewfile snapshot → **03:00** diff email. It runs mid-week (not
Sunday) to keep it off the Sunday NAS/opnsense-backup night and so any
upgrade breakage surfaces on a working morning rather than over a weekend.
| `migrate-brewfiles.sh` | one-time (done) | — | moved Brewfiles from old NAS path to network-ops |

---

## Code vs data

This repo contains **code** (scripts, plists). Brewfiles are **data** and
live on the NAS network-ops share:

```
/Volumes/network-ops/data/brew-sync/
├── Brewfile                    ← shared curated baseline — edit manually
├── Brewfile.NLMacMiniM1        ← auto-generated weekly by brew-sync.sh
├── Brewfile.Chilli / Brewfile.Spikey ← auto-generated weekly by brew-sync.sh (Brewfile.<ComputerName>)
└── Brewfile.NLMacBookProM3     ← the old laptop's, until its first brew-sync as Chilli (the diff falls back to it)
```

`/Volumes/network-ops` is a NAS share mounted by `mount-nas-locations`.
It is not backed up — contents are regenerable.

If the MacBook is away from home and `/Volumes/network-ops` is not
mounted, `brew-sync.sh` skips the dump and logs one line to
`~/Library/Logs/brew-sync/away.log`. `brew-update.sh` still runs
(update/upgrade/cleanup) but logs locally to `~/Library/Logs/brew-update/`.

---

## Logs

All logs go to `/Volumes/network-ops/logs/` using the house naming convention:

```
brew_<MACHINE>_<task>_<YYYY-MM-DD-HHMM>.log
```

Rotation: `sync`=15, `update`=20, `diff`=15, `syncmacs`=10 per machine.

`brew-update.sh` falls back to `~/Library/Logs/brew-update/` when
network-ops is not mounted; rotation applies to whichever dir is active.

---

## Remotes

| Remote | URL |
|---|---|
| `origin` | `https://github.com/nickleigh78/brew-sync.git` |
| `nas` | `ssh://nickleigh@spike-chilli.local/volume1/git/brew-sync.git` |

---

## Deployment status

| Machine | Scripts | Plists loaded | Notes |
|---|---|---|---|
| Chilli (NLMacBookProM3) | all 6 in `/usr/local/bin/` | brewsync, brewupdate | Travels; brewdiff retired 2026-11-25 |
| Spikey | `brew-sync.sh` (rename stage 6, Dec 2026) | brewsync only | Travel laptop. brewupdate only with Nick's explicit go (7 Dec 2026) |
| NLMacMiniM1 | 5 in `/usr/local/bin/` | brewsync, brewupdate, brewdiff | Always home; sends the diff email |
| MZMacMini | **none (isolated)** | **none** | **ISOLATED 2026-09-22 (security issue) — OUT OF SCOPE, no deploy until re-enabled.** Confirmed live: no `com.user.*` agents installed. Earlier "scp deploy — brewsync/brewupdate" was aspirational, never actually scheduled (T28/T31). Re-enable per `spike-chilli-network/decisions/mac-ssh-mesh.md`; keep MZ in `install-launchd-agents.sh` machine-detection for that future deploy. |

SSH key auth is configured between each laptop and the Mini (no password prompts).

**The diff email moved to the Mini on 2026-11-25** (Nick: it's the always-on home machine; the MacBook travels). From
14 Oct to 18 Nov every MacBook send had failed silently in Mail (osascript). The installer now retires the MacBook's
`com.user.brewdiff` (unloaded, its installed plist deleted), and the MacBook's old `/usr/local/bin/brew-diff-email.sh`
is removed too (Nick, 25 Nov: no cruft). **Missed-week alert:** the script pings the
Healthchecks check `brew-diff` (cron Wed 03:00, 6 h grace): a sent email pings success, a failure pings `/fail`, and a
missed week turns the check down, which alerts Nick. A laptop whose Brewfile is missing, unread or stale doesn't fail the
run: the email names it, and the success ping's body carries the counts (`problems=N unexpected=N`), visible in the
check's event log. The ping URL lives outside the repo, in the Mini's
`~/.config/brew-sync/heartbeats.env` (`HB_URL_BREW_DIFF`, mode 600).

---

## Deploying script updates

### Chilli / Spikey / NLMacMiniM1

```bash
# After pulling latest changes on MacBook:
sudo cp scripts/brew-update.sh         /usr/local/bin/brew-update.sh
sudo cp scripts/brew-sync.sh           /usr/local/bin/brew-sync.sh
sudo cp scripts/brew-bundle-install.sh /usr/local/bin/brew-bundle-install.sh
sudo cp scripts/sync-macs.sh           /usr/local/bin/sync-macs.sh
sudo cp scripts/brew-diff-email.sh     /usr/local/bin/brew-diff-email.sh
sudo chmod 755 /usr/local/bin/brew-{update,sync,bundle-install,diff-email}.sh \
               /usr/local/bin/sync-macs.sh

# Deploy to Mini via scp (no git repo on Mini):
scp scripts/brew-update.sh scripts/brew-sync.sh \
    scripts/brew-bundle-install.sh scripts/sync-macs.sh \
    nickleigh@NLMacMiniM1.local:/tmp/
ssh -t nickleigh@NLMacMiniM1.local \
    "sudo cp /tmp/brew-update.sh /tmp/brew-sync.sh \
             /tmp/brew-bundle-install.sh /tmp/sync-macs.sh \
             /usr/local/bin/ && \
     sudo chmod 755 /usr/local/bin/brew-{update,sync,bundle-install}.sh \
                    /usr/local/bin/sync-macs.sh"
```

### MZMacMini (Intel — scp only)

```bash
scp scripts/brew-update.sh scripts/brew-sync.sh \
    nickleigh@MZMacMini.local:/tmp/
ssh -t nickleigh@MZMacMini.local \
    "sudo cp /tmp/brew-update.sh /tmp/brew-sync.sh /usr/local/bin/ && \
     sudo chmod 755 /usr/local/bin/brew-{update,sync}.sh"
```

---

## Loading launchd agents (first-time or after plist changes)

**Use the installer** — it copies the right plists per machine, **strips `com.apple.quarantine`**
(see the warning below), and reloads them:

```bash
./scripts/install-launchd-agents.sh   # run as the logged-in user, NOT sudo
launchctl list | grep com.user.brew   # verify
```

> ### ⚠️ The quarantine gotcha (cost a real afternoon, 2026-09-21)
> A plist copied from a NAS share or a download carries the **`com.apple.quarantine`** xattr, and
> **launchd refuses to load a quarantined LaunchAgent.** After the macOS 27 upgrade this silently broke
> `com.user.brewsync` + `com.user.brewupdate` on NLMacMiniM1 — they never loaded. The failure is
> maximally misleading: `launchctl bootstrap` returns `Bootstrap failed: 5: Input/output error`,
> **identically under sudo** (looks like permissions), `launchctl enable` doesn't help, and
> `launchctl print gui/$UID/<label>` says the service was never registered (looks like a stale
> registration). The tell is a trailing `@` in `ls -la` / an `xattr` listing. **Fix:**
> `xattr -d com.apple.quarantine ~/Library/LaunchAgents/<label>.plist` — **latent on every deploy and
> every OS upgrade** across all three Macs, so it is baked into `install-launchd-agents.sh`.

Manual equivalent (if you must, e.g. on MZMacMini with no repo — note the **`xattr -d`** line):

```bash
# MacBook / Mini (adjust list per machine — only the Mini runs brewdiff)
cp launchd/com.user.brewupdate.plist ~/Library/LaunchAgents/
cp launchd/com.user.brewsync.plist   ~/Library/LaunchAgents/
cp launchd/com.user.brewdiff.plist   ~/Library/LaunchAgents/  # Mini only

xattr -d com.apple.quarantine ~/Library/LaunchAgents/com.user.brew*.plist 2>/dev/null || true

launchctl load ~/Library/LaunchAgents/com.user.brewupdate.plist
launchctl load ~/Library/LaunchAgents/com.user.brewsync.plist
launchctl load ~/Library/LaunchAgents/com.user.brewdiff.plist  # Mini only

# Verify
launchctl list | grep com.user.brew
```

---

## Ongoing operations

### Check logs

```bash
ls -1t /Volumes/network-ops/logs/brew_$(scutil --get ComputerName)_*.log | head -5
tail -50 $(ls -1t /Volumes/network-ops/logs/brew_$(scutil --get ComputerName)_sync_*.log | head -1)
```

### Edit shared Brewfile

```bash
open /Volumes/network-ops/data/brew-sync/Brewfile
# or: nano /Volumes/network-ops/data/brew-sync/Brewfile
```

### Sync shared Brewfile to both Macs

```bash
bash /usr/local/bin/sync-macs.sh
```

### Install from shared Brewfile (this Mac only)

```bash
bash /usr/local/bin/brew-bundle-install.sh
```

### VS Code extensions

VS Code extensions are included in the shared Brewfile as `vscode "..."` lines.
For these to work on a Mac, VS Code must be installed via Homebrew:

```bash
brew list --cask | grep visual-studio-code  # confirm it's brew-managed
# If not: brew reinstall --cask visual-studio-code
```

### Reloading agents after plist changes

Prefer `./scripts/install-launchd-agents.sh` (re-copies, strips quarantine, reloads). Manual:

```bash
cp launchd/com.user.brewupdate.plist ~/Library/LaunchAgents/
xattr -d com.apple.quarantine ~/Library/LaunchAgents/com.user.brewupdate.plist 2>/dev/null || true
launchctl unload ~/Library/LaunchAgents/com.user.brewupdate.plist
launchctl load   ~/Library/LaunchAgents/com.user.brewupdate.plist
```

---

## MZMacMini notes

> **ISOLATED 2026-09-22 (security issue) — OUT OF SCOPE for deployment until re-enabled.** Do not scp/
> deploy to MZ for now. SoT: `spike-chilli-network/decisions/mac-ssh-mesh.md`. The points below are the
> *future* deployment profile for when it is re-enabled — kept so re-onboarding is clean, not a to-do now.

- Intel, permanently on an older macOS (12.7.6 Monterey, age-capped) — individual upgrade failures non-fatal
- No git repo — deploy scripts via scp (see Deploying section above)
- Does not mount `/Volumes/network-ops` (Nick-only share)
- `brew-sync.sh` and `brew-update.sh` only; no sync-macs or diff email
- Brewfiles for MZMacMini not yet migrated to network-ops (separate future task)
