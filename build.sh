#!/bin/bash
# Automated build script for the Data Logging System Yocto image.
# Safe to run on a brand new machine right after cloning this repo: it
# fetches submodules, sets up the build directory, wires in the required
# layers, configures caches, and builds the final image, all idempotently.
#
# Source selection (Git commit vs local working copy) is done by editing
# the data-logger recipe: see the "SOURCE SELECTION" block in the .bb.
set -e
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$REPO_ROOT"
POKY_DIR="$REPO_ROOT/poky"
BUILD_DIR="$POKY_DIR/build"
META_RASPBERRYPI_DIR="$REPO_ROOT/meta-raspberrypi"
META_OPENEMBEDDED_DIR="$REPO_ROOT/meta-openembedded"
META_OE_DIR="$META_OPENEMBEDDED_DIR/meta-oe"
META_PYTHON_DIR="$META_OPENEMBEDDED_DIR/meta-python"
META_DATA_LOGGER_DIR="$REPO_ROOT/meta-data-logger"
IMAGE_NAME="core-image-data-logger"

echo "Syncing and updating submodules..."
git submodule sync --recursive
git submodule update --init --recursive

if [ ! -f "$POKY_DIR/oe-init-build-env" ]; then
    echo "ERROR: $POKY_DIR/oe-init-build-env not found."
    echo "The poky submodule did not populate correctly - check 'git submodule status' above for errors."
    exit 1
fi

if [ ! -f "$META_OE_DIR/conf/layer.conf" ]; then
    echo "ERROR: $META_OE_DIR/conf/layer.conf not found."
    echo "The meta-openembedded submodule did not populate correctly - check 'git submodule status' above for errors."
    exit 1
fi

# --- Keep the poky submodule from showing "untracked content" because of
# poky/build and poky/cache. Stored in the submodule's own git dir, so
# nothing is committed and the submodule itself is not modified. ---
POKY_GITDIR="$(git -C "$POKY_DIR" rev-parse --absolute-git-dir 2>/dev/null || true)"
if [ -n "$POKY_GITDIR" ]; then
    mkdir -p "$POKY_GITDIR/info"
    for pattern in "build/" "cache/"; do
        if ! grep -Fxq "$pattern" "$POKY_GITDIR/info/exclude" 2>/dev/null; then
            echo "$pattern" >> "$POKY_GITDIR/info/exclude"
            echo "Added '$pattern' to poky's local git exclude"
        fi
    done
fi

# --- Report which source the data-logger recipe is configured to use ---
RECIPE_FILE="$(find "$META_DATA_LOGGER_DIR" -name 'data-logger*.bb' | head -n1)"
if [ -z "$RECIPE_FILE" ]; then
    echo "ERROR: no data-logger*.bb recipe found under $META_DATA_LOGGER_DIR"
    exit 1
fi
if grep -Eq '^[[:space:]]*AUTOREV|SRCREV[[:space:]]*\??=[[:space:]]*"\$\{AUTOREV\}"' "$RECIPE_FILE"; then
    echo "WARNING: $RECIPE_FILE uses AUTOREV - build is not reproducible."
fi
if grep -Eq '^[[:space:]]*inherit[[:space:]]+externalsrc' "$RECIPE_FILE"; then
    LOCAL_SRC="$(sed -n 's/^[[:space:]]*EXTERNALSRC[[:space:]]*=[[:space:]]*"\(.*\)"/\1/p' "$RECIPE_FILE" | head -n1)"
    echo "Source mode: LOCAL working copy ($LOCAL_SRC)  [not reproducible - do not commit]"
    if [ ! -d "$LOCAL_SRC" ]; then
        echo "ERROR: EXTERNALSRC directory does not exist: $LOCAL_SRC"
        exit 1
    fi
else
    PINNED="$(sed -n 's/^[[:space:]]*SRCREV[[:space:]]*=[[:space:]]*"\([0-9a-f]\{40\}\)"/\1/p' "$RECIPE_FILE" | head -n1)"
    if [ -z "$PINNED" ]; then
        echo "ERROR: recipe is in Git mode but has no 40-char 'SRCREV = \"...\"' line."
        exit 1
    fi
    echo "Source mode: GIT, pinned to $PINNED"
fi

echo "Initializing Yocto build environment at $BUILD_DIR..."
# shellcheck disable=SC1091
source "$POKY_DIR/oe-init-build-env" "$BUILD_DIR"
LOCAL_CONF="$BUILD_DIR/conf/local.conf"
BBLAYERS_CONF="$BUILD_DIR/conf/bblayers.conf"

# Append a line to local.conf only if that exact line is not there yet.
add_conf_line() {
    if ! grep -Fxq "$1" "$LOCAL_CONF"; then
        echo "Adding $1 to local.conf"
        echo "$1" >> "$LOCAL_CONF"
    else
        echo "$1 already exists in local.conf"
    fi
}

add_conf_line 'MACHINE = "raspberrypi4-64"'
add_conf_line 'ENABLE_UART = "1"'

# --- Caches kept outside tmp/ so they survive clean rebuilds ---
add_conf_line 'DL_DIR = "${TOPDIR}/../cache/downloads"'
add_conf_line 'SSTATE_DIR = "${TOPDIR}/../cache/sstate-cache"'
add_conf_line 'BB_GENERATE_MIRROR_TARBALLS = "1"'

# --- Layers (absolute paths) ---
if ! bitbake-layers show-layers | grep -q "meta-raspberrypi"; then
    echo "Adding meta-raspberrypi layer"
    bitbake-layers add-layer "$META_RASPBERRYPI_DIR"
else
    echo "meta-raspberrypi layer already exists"
fi
if ! bitbake-layers show-layers | grep -q "meta-python"; then
    echo "Adding meta-python layer"
    bitbake-layers add-layer "$META_PYTHON_DIR"
else
    echo "meta-python layer already exists"
fi
if ! bitbake-layers show-layers | grep -q "meta-oe"; then
    echo "Adding meta-oe layer"
    bitbake-layers add-layer "$META_OE_DIR"
else
    echo "meta-oe layer already exists"
fi
if ! bitbake-layers show-layers | grep -q "meta-data-logger"; then
    echo "Adding meta-data-logger layer"
    bitbake-layers add-layer "$META_DATA_LOGGER_DIR"
else
    echo "meta-data-logger layer already exists"
fi

# --- Build ---
echo "Building $IMAGE_NAME (this can take a long time on a first/from-scratch run)..."
bitbake "$IMAGE_NAME"

DEPLOY_DIR="$BUILD_DIR/tmp/deploy/images/raspberrypi4-64"
echo ""
echo "Build complete. Flashable image(s):"
ls -la "$DEPLOY_DIR"/*.wic.bz2 2>/dev/null || echo "  (no .wic.bz2 found - check the build output above for errors)"