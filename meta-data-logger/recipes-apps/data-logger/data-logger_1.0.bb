SUMMARY = "Data Logging System daemon"
DESCRIPTION = "USB telemetry ingestion daemon for the Raspberry Pi 4: reads \
attitude/speed/position JSON over USB, buffers in RAM, and \
persists to SQLite in batched transactions, with an IPC-driven \
start/stop/restart state machine."
HOMEPAGE = "https://github.com/ibrahimjaime/final-project-assignment-apps-ibrahimjaime"

# CLOSED avoids requiring LIC_FILES_CHKSUM. If the app repo carries its own
# LICENSE file (e.g. MIT), switch this to the matching SPDX identifier and
# add LIC_FILES_CHKSUM pointing at that file's checksum instead.
LICENSE = "CLOSED"

DEPENDS += "libserialport"
DEPENDS += "sqlite3"

# ======================================================================
# SOURCE SELECTION: enable exactly ONE of the two options below.
# After switching, run:  bitbake -c cleansstate data-logger
# ======================================================================

# --- OPTION A: fetch a fixed commit from Git (reproducible, used by CI) ---
# To update the revision, replace SRCREV with a full 40-char commit hash.
SRC_URI = "git://github.com/ibrahimjaime/final-project-assignment-apps-ibrahimjaime.git;protocol=https;branch=master"
SRCREV = "fc2b086d180d2af2833c62ffc24bf9cb21dbd920"
PV = "1.0+git${SRCPV}"
S = "${WORKDIR}/git"

# --- OPTION B: build from your local working copy (no fetch, no commit needed) ---
# Machine-specific path: do NOT commit this option enabled.
#inherit externalsrc
#EXTERNALSRC = "/home/ibrahim/Documents/course/final-project-assignment-apps"
#EXTERNALSRC_BUILD = "/home/ibrahim/Documents/course/final-project-assignment-apps"
#PV = "1.0"

# ======================================================================

inherit update-rc.d

INITSCRIPT_NAME = "data-logger"
INITSCRIPT_PARAMS = "defaults 90"

do_compile() {
    # The app's Makefile respects CC/CFLAGS/LDFLAGS from the environment;
    # oe_runmake passes the cross-toolchain selected for this MACHINE.
    # Works the same for Option A (fetched source) and Option B (local source).
    oe_runmake
}

do_install() {
    install -d ${D}${bindir}
    install -m 0755 ${S}/data-logger ${D}${bindir}/data-logger

    install -d ${D}${sysconfdir}/init.d
    install -m 0755 ${S}/scripts/data-logger-start-stop.sh ${D}${sysconfdir}/init.d/data-logger

    install -d ${D}${datadir}/telemetry
    install -m 0644 ${S}/db/schema.sql ${D}${datadir}/telemetry/schema.sql
    install -m 0755 ${S}/scripts/validate-schema.sh ${D}${datadir}/telemetry/validate-schema.sh

    install -d ${D}${localstatedir}/lib/telemetry
}

FILES:${PN} += "${sysconfdir}/init.d/data-logger"
FILES:${PN} += "${datadir}/telemetry"
FILES:${PN} += "${localstatedir}/lib/telemetry"