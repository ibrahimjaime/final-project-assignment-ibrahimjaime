#!/bin/bash
# Cleanup script for the Data Logging System Yocto build.
#
# Default (no flags): bitbake -c cleansstate data-logger, AND 'make clean' in
# your local app checkout if the recipe is currently using externalsrc
# (Option B). That combination prevents the stale-binary problem: a leftover
# x86-64 binary from a native 'make' being packaged into the aarch64 image.
#
# Usage:
#   ./clean.sh               # cleansstate the recipe + make clean in local checkout (if any)
#   ./clean.sh --sstate      # only bitbake -c cleansstate data-logger
#   ./clean.sh --app         # only 'make clean' in the local app checkout
#   ./clean.sh --downloads   # also delete DL_DIR (to test a build with an empty DL_DIR)
#   ./clean.sh --full        # also delete TMPDIR, SSTATE_DIR and the parse cache
#                            # (DL_DIR is kept unless --downloads is also given)
#   ./clean.sh --yes         # skip confirmation prompts for destructive options
#   ./clean.sh --help
#
# Flags can be combined, e.g.: ./clean.sh --sstate --downloads --yes

set -e

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$REPO_ROOT"

POKY_DIR="$REPO_ROOT/poky"
BUILD_DIR="$POKY_DIR/build"
RECIPE_NAME="data-logger"

DO_SSTATE=0
DO_APP=0
DO_DL=0
DO_FULL=0
ASSUME_YES=0

if [ "$#" -eq 0 ]; then
    DO_SSTATE=1
    DO_APP=1
fi

for arg in "$@"; do
    case "$arg" in
        --sstate)    DO_SSTATE=1 ;;
        --app)       DO_APP=1 ;;
        --downloads) DO_DL=1 ;;
        --full)      DO_FULL=1 ;;
        --yes|-y)    ASSUME_YES=1 ;;
        --help|-h)
            grep '^#' "$0" | sed 's/^# \{0,1\}//'
            exit 0
            ;;
        *)
            echo "Unknown option: $arg (use --help for usage)"
            exit 1
            ;;
    esac
done

if [ ! -d "$BUILD_DIR" ]; then
    echo "No build directory at $BUILD_DIR - nothing to clean. Run build.sh first."
    exit 0
fi

# shellcheck disable=SC1091
source "$POKY_DIR/oe-init-build-env" "$BUILD_DIR" > /dev/null

# --- Helpers ---------------------------------------------------------------

# Refuse to delete empty or critical paths.
safe_rm() {
    local p="$1"
    case "$p" in
        ""|"/"|"$HOME"|"$REPO_ROOT"|"$POKY_DIR"|"$BUILD_DIR")
            echo "REFUSING to delete suspicious path: '$p'"
            return 1
            ;;
    esac
    if [ -e "$p" ]; then
        echo "Removing $p"
        rm -rf "$p"
    else
        echo "Already absent: $p"
    fi
}

confirm() {
    [ "$ASSUME_YES" -eq 1 ] && return 0
    local ans
    read -r -p "$1 [y/N] " ans
    [[ "$ans" =~ ^[Yy]$ ]]
}

# --- Resolve all paths BEFORE deleting anything ----------------------------
# (bitbake can't be queried once tmp/ is gone, and a parse failure must not
# turn into an rm -rf on an empty path.)
ENV_DUMP="$(bitbake -e "$RECIPE_NAME" 2>/dev/null || true)"

getvar() {
    printf '%s\n' "$ENV_DUMP" | sed -n "s/^$1=\"\(.*\)\"$/\1/p" | head -n1
}

RESOLVED_DL="$(getvar DL_DIR)"
RESOLVED_SSTATE="$(getvar SSTATE_DIR)"
RESOLVED_TMP="$(getvar TMPDIR)"
RESOLVED_EXT="$(getvar EXTERNALSRC)"

if [ -z "$ENV_DUMP" ]; then
    echo "WARNING: bitbake could not parse the '$RECIPE_NAME' recipe (syntax error or missing layer?)."
    if [ "$DO_DL" -eq 1 ] || [ "$DO_FULL" -eq 1 ] || [ "$DO_APP" -eq 1 ] || [ "$DO_SSTATE" -eq 1 ]; then
        echo "Aborting: refusing to clean without knowing the real paths. Fix the recipe and retry."
        exit 1
    fi
fi

# --- 1. sstate / work output of the recipe ---------------------------------
if [ "$DO_SSTATE" -eq 1 ]; then
    echo "Cleaning sstate/work output for $RECIPE_NAME..."
    bitbake -c cleansstate "$RECIPE_NAME"
fi

# --- 2. make clean in the local app checkout (externalsrc / Option B) ------
if [ "$DO_APP" -eq 1 ]; then
    if [ -n "$RESOLVED_EXT" ]; then
        if [ -f "$RESOLVED_EXT/Makefile" ]; then
            echo "Recipe uses a local checkout (EXTERNALSRC): running 'make clean' in $RESOLVED_EXT"
            make -C "$RESOLVED_EXT" clean
        else
            echo "EXTERNALSRC is $RESOLVED_EXT but it has no Makefile - skipping app clean."
        fi
    else
        echo "Recipe is fetching from Git (Option A): no local checkout to clean."
    fi
fi

# --- 3. DL_DIR (for the empty-DL_DIR clean-build test) ---------------------
if [ "$DO_DL" -eq 1 ]; then
    if confirm "Delete DL_DIR ($RESOLVED_DL)? All sources will be re-downloaded."; then
        safe_rm "$RESOLVED_DL"
    else
        echo "Skipped DL_DIR."
    fi
fi

# --- 4. Full from-scratch wipe ---------------------------------------------
if [ "$DO_FULL" -eq 1 ]; then
    echo "This deletes:"
    echo "  TMPDIR:     $RESOLVED_TMP"
    echo "  SSTATE_DIR: $RESOLVED_SSTATE"
    echo "  parse cache: $BUILD_DIR/cache"
    echo "DL_DIR ($RESOLVED_DL) is kept unless --downloads was also given."
    if confirm "Proceed? The next build will take a very long time."; then
        safe_rm "$RESOLVED_TMP"
        safe_rm "$RESOLVED_SSTATE"
        safe_rm "$BUILD_DIR/cache"
    else
        echo "Skipped full wipe."
    fi
fi

echo "Clean complete."