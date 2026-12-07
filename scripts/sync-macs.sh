#!/bin/bash
# =============================================================================
# sync-macs.sh
# Spike & Chilli Home Network (E2) — Cross-Mac Homebrew Sync
# =============================================================================
# MANUAL USE ONLY — never automated.
#
# Installs packages from the shared NAS Brewfile on this machine AND on its
# target Macs via SSH. Machine-aware: auto-detects which Mac it's running on
# and picks its targets:
#
#   NLMacMiniM1     → installs locally, then SSHes to each laptop: chilli, spikey
#   a laptop        → installs locally, then SSHes to the Mini: mini
#                     (Chilli, Spikey, and NLMacBookProM3 until the old laptop's rename)
# Names (7 Dec 2026, the spikey/Chilli rename): the ComputerName is matched case-blind; targets are the
# short names (ssh aliases where set, else the router's DNS names). A target that doesn't answer on port
# 22 is skipped and logged; with no target answering, nothing is installed. The check uses the address
# ssh itself will connect to (`ssh -G`), so an alias pointing at a .local name is checked at that name.
#
#   (no argument)   install here and on each reachable target
#   --print-target  print this machine and its targets, then exit (no Brewfile check, no log, no probe)
#   anything else   print usage and exit 2 (nothing installed)
#
# SSH uses key-based auth (no password prompt).
# /Volumes/network-ops must be mounted on this Mac and on every target
# (each Mac reads the shared Brewfile from its own mount).
#
# Usage: bash /usr/local/bin/sync-macs.sh [--print-target]
# Log:   /Volumes/network-ops/logs/brew_<MACHINE>_syncmacs_<YYYY-MM-DD-HHMM>.log
# Rotation: newest 10 runs kept
# =============================================================================

NETWORK_OPS="/Volumes/network-ops"
BREWDIR="$NETWORK_OPS/data/brew-sync"
LOGDIR="$NETWORK_OPS/logs"
SHARED_BREWFILE="$BREWDIR/Brewfile"
MAX_LOG_FILES=10

MACHINE="$(scutil --get ComputerName 2>/dev/null || echo "unknown")"

# ---------------------------------------------------------------------------
# Detect local brew binary
# ---------------------------------------------------------------------------
if   [ -x "/opt/homebrew/bin/brew" ]; then
    LOCAL_BREW="/opt/homebrew/bin/brew"
elif [ -x "/usr/local/bin/brew" ]; then
    LOCAL_BREW="/usr/local/bin/brew"
else
    echo "✗ brew not found — is Homebrew installed?"
    exit 1
fi

# ---------------------------------------------------------------------------
# Machine-aware SSH target
# ---------------------------------------------------------------------------
SSH_USER="nickleigh"
case "$(printf '%s' "$MACHINE" | tr '[:upper:]' '[:lower:]')" in
    nlmacminim1)                  TARGETS="chilli spikey" ;;   # Nick 7 Dec 2026: the Mini and both laptops
    nlmacbookprom3|chilli|spikey) TARGETS="mini" ;;
    *)
        echo "✗ Unknown machine: $MACHINE"
        echo "  sync-macs.sh supports NLMacMiniM1, Chilli (NLMacBookProM3) and Spikey only."
        exit 1
        ;;
esac

# Arguments. Only no argument installs; --print-target is a dry run with no side effects (no Brewfile
# check, no NAS log, no network probe), so it works with a laptop asleep; anything else stops here.
case "$#:${1:-}" in
    0:) ;;
    1:--print-target)
        echo "machine: $MACHINE"
        echo "targets: $TARGETS"
        exit 0
        ;;
    *)
        echo "Usage: sync-macs.sh [--print-target]" >&2
        echo "  (no argument)   install the shared Brewfile here and on: $TARGETS" >&2
        echo "  --print-target  print this machine and its targets, then exit" >&2
        exit 2
        ;;
esac

# ---------------------------------------------------------------------------
# Guard: network-ops and shared Brewfile must exist locally
# ---------------------------------------------------------------------------
if [ ! -f "$SHARED_BREWFILE" ]; then
    echo "✗ Shared Brewfile not found: $SHARED_BREWFILE"
    echo "  Check that /Volumes/network-ops is mounted on this Mac."
    exit 1
fi

mkdir -p "$LOGDIR"
LOG_FILE="$LOGDIR/brew_${MACHINE}_syncmacs_$(date '+%Y-%m-%d-%H%M').log"

log() {
    local line
    line="$(printf '%s  %s' "$(date '+%Y-%m-%d %H:%M:%S')" "$*")"
    printf '%s\n' "$line"
    printf '%s\n' "$line" >> "$LOG_FILE"
}

echo ""
echo "══════════════════════════════════════════════════════"
echo "  sync-macs — Spike & Chilli Home Network (E2)"
echo "  This machine : $MACHINE"
echo "  SSH targets  : $TARGETS"
echo "  Brewfile     : $SHARED_BREWFILE"
echo "══════════════════════════════════════════════════════"
echo ""

# ---------------------------------------------------------------------------
# Check each target is reachable, at the address and port ssh will use (its alias's HostName and Port)
# ---------------------------------------------------------------------------
REACHABLE=""
for SSH_HOST in $TARGETS; do
    # One ssh -G call (the alias may run a Match test of its own); -G 5 bounds the connect itself (macOS nc's -w
    # doesn't, so a dead address would take ~75 s).
    read -r SSH_ADDR SSH_PORT <<< "$(ssh -G "$SSH_USER@$SSH_HOST" 2>/dev/null | awk '$1=="hostname"{h=$2} $1=="port"{p=$2} END{print h, p}')"
    SSH_ADDR="${SSH_ADDR:-$SSH_HOST}"; SSH_PORT="${SSH_PORT:-22}"
    log "→ Checking connectivity to $SSH_HOST ($SSH_ADDR port $SSH_PORT)..."
    if nc -z -G 5 -w 5 "$SSH_ADDR" "$SSH_PORT" 2>/dev/null; then
        log "✓ $SSH_HOST is reachable"
        REACHABLE="$REACHABLE $SSH_HOST"
    else
        log "⚠ Cannot reach $SSH_HOST ($SSH_ADDR port $SSH_PORT; asleep or away?): skipping it"
    fi
done
if [ -z "$REACHABLE" ]; then
    log "✗ No target reachable ($TARGETS): nothing installed"
    exit 1
fi
echo ""

# ---------------------------------------------------------------------------
# Local install
# ---------------------------------------------------------------------------
log "→ Installing on $MACHINE (local)..."
if "$LOCAL_BREW" bundle \
    --file="$SHARED_BREWFILE" \
    --no-upgrade \
    --verbose 2>&1 | tee -a "$LOG_FILE"; then
    log "✓ Local install complete"
else
    log "⚠ Local install exited non-zero — review output above"
fi

for SSH_HOST in $REACHABLE; do
echo ""
log "→ Installing on $SSH_HOST (SSH)..."
echo ""

# Remote install — network-ops must also be mounted on the remote Mac
ssh "$SSH_USER@$SSH_HOST" bash << 'REMOTE' 2>&1 | tee -a "$LOG_FILE"
export PATH="/opt/homebrew/bin:/opt/homebrew/sbin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
BREW="/opt/homebrew/bin/brew"
SHARED_BREWFILE="/Volumes/network-ops/data/brew-sync/Brewfile"
if [ ! -f "$SHARED_BREWFILE" ]; then
    echo "✗ Brewfile not found on remote: $SHARED_BREWFILE"
    echo "  /Volumes/network-ops may not be mounted on this Mac."
    exit 1
fi
"$BREW" bundle --file="$SHARED_BREWFILE" --no-upgrade --verbose
REMOTE

REMOTE_EXIT="${PIPESTATUS[0]}"
if [ "$REMOTE_EXIT" -eq 0 ]; then
    log "✓ Remote install on $SSH_HOST complete"
else
    log "⚠ Remote install on $SSH_HOST exited with code $REMOTE_EXIT"
fi
done

# ---------------------------------------------------------------------------
# Log rotation
# ---------------------------------------------------------------------------
ls -1t "$LOGDIR"/brew_${MACHINE}_syncmacs_*.log 2>/dev/null \
    | tail -n "+$((MAX_LOG_FILES + 1))" | xargs rm -f 2>/dev/null || true

log "━━━ sync-macs.sh complete ━━━"
echo ""
echo "  Run brew-sync on each Mac to snapshot its updated state:"
echo "    bash /usr/local/bin/brew-sync.sh"
echo ""
