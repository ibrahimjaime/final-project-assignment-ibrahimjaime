# Project Overview
https://github.com/ibrahimjaime/final-proyect-assignment-ibrahimjaime-/wiki/Project-Overview

# Project Schedule
https://github.com/users/ibrahimjaime/projects/4/views/1

# Yocto Data Logger Platform

[![lint](https://github.com/ibrahimjaime/final-project-assignment-ibrahimjaime/actions/workflows/lint.yml/badge.svg?branch=main)](https://github.com/ibrahimjaime/final-project-assignment-ibrahimjaime/actions/workflows/lint.yml)
[![app-tests](https://github.com/ibrahimjaime/final-project-assignment-apps-ibrahimjaime/actions/workflows/app-tests.yml/badge.svg?branch=master)](https://github.com/ibrahimjaime/final-project-assignment-apps-ibrahimjaime/actions/workflows/app-tests.yml)

Builds a bootable Raspberry Pi 4 (64-bit) image with the
[`data-logger`](https://github.com/ibrahimjaime/final-project-assignment-apps-ibrahimjaime)
daemon installed and started at boot.

| Repository | Contents |
|---|---|
| This one | layer `meta-data-logger`, image and app recipes, build and clean scripts |
| [App repository](https://github.com/ibrahimjaime/final-project-assignment-apps-ibrahimjaime) | C source, unit tests, init script, database schema |

- [Prerequisites](#prerequisites)
- [Quick start](#quick-start)
- [Manual build](#manual-build)
- [Flash the SD card](#flash-the-sd-card)
- [Verify on the Raspberry Pi](#verify-on-the-raspberry-pi)
- [App development](#app-development)
- [Tests](#tests)
- [Cleaning](#cleaning)
- [Project structure](#project-structure)
- [Troubleshooting](docs/troubleshooting.md) and [contributing](CONTRIBUTING.md)

## Prerequisites

### Build host

- Linux. Yocto `kirkstone` supports Ubuntu 20.04 and 22.04; prefer one of these.
- At least 90 GB of free disk and 8 GB of RAM.
- A normal user account (BitBake refuses to run as root).
- Internet access to Yocto, OpenEmbedded and GitHub.

```sh
sudo apt update
sudo apt install -y gawk wget git diffstat unzip texinfo gcc build-essential \
    chrpath socat cpio python3 python3-pip python3-pexpect xz-utils debianutils \
    iputils-ping python3-git python3-jinja2 python3-subunit zstd liblz4-tool \
    file locales libacl1
sudo locale-gen en_US.UTF-8
```

The full list is in the
[Yocto system requirements](https://docs.yoctoproject.org/4.0.27/ref-manual/system-requirements.html).

### Hardware

Raspberry Pi 4, SD card and reader, network connection, and the USB telemetry
device (appears as `/dev/ttyACM0`, 115200 8N1).

## Quick start

```sh
git clone --recurse-submodules https://github.com/ibrahimjaime/final-project-assignment-ibrahimjaime.git
cd final-project-assignment-ibrahimjaime
./build.sh
```

`build.sh` updates the submodules, creates `poky/build`, adds the settings and
layers, and builds `core-image-data-logger`. It is safe to run again. The first
build takes hours.

The image is written to:

```
poky/build/tmp/deploy/images/raspberrypi4-64/core-image-data-logger-raspberrypi4-64.wic.bz2
```

## Manual build

The same steps without the script, from the repository root:

```sh
git submodule update --init --recursive
source poky/oe-init-build-env poky/build     # leaves you in poky/build
bitbake-layers add-layer ../../meta-openembedded/meta-oe      # before meta-python
bitbake-layers add-layer ../../meta-openembedded/meta-python
bitbake-layers add-layer ../../meta-raspberrypi
bitbake-layers add-layer ../../meta-data-logger
```

Add to `conf/local.conf`:

```bitbake
MACHINE = "raspberrypi4-64"
ENABLE_UART = "1"
DL_DIR = "${TOPDIR}/../cache/downloads"
SSTATE_DIR = "${TOPDIR}/../cache/sstate-cache"
BB_GENERATE_MIRROR_TARBALLS = "1"
```

Then build:

```sh
bitbake data-logger              # only the application package
bitbake core-image-data-logger   # the complete image
```

In every new shell, run the `source` command again before using `bitbake`.

## Flash the SD card

```sh
lsblk                                   # identify the card, e.g. /dev/sdX
sudo umount /dev/sdX1 /dev/sdX2         # skip partitions that are not mounted
cd poky/build/tmp/deploy/images/raspberrypi4-64/
bzcat core-image-data-logger-raspberrypi4-64.wic.bz2 | sudo dd of=/dev/sdX bs=4M status=progress conv=fsync
sync
lsblk -f /dev/sdX
```

> **Warning:** `dd` overwrites the whole device. Check that `/dev/sdX` is the SD
> card, and use the device, not a partition.

## Verify on the Raspberry Pi

```sh
ssh root@<pi-ip>
/etc/init.d/data-logger status
kill -USR1 $(cat /var/run/data-logger.pid)     # START: deletes stored data
sqlite3 /var/lib/telemetry/telemetry.db "SELECT COUNT(*) FROM telemetry;"
kill -USR2 $(cat /var/run/data-logger.pid)     # STOP and save pending samples
grep data-logger /var/log/messages
```

The daemon starts at boot but saves nothing until it receives `SIGUSR1`. Rows
are written every 900 samples and on STOP.

Root has no password because the default `local.conf` enables `debug-tweaks`.
Use this image for development only.

## App development

The recipe builds the commit pinned in `SRCREV`
([recipe](meta-data-logger/recipes-apps/data-logger/data-logger_1.0.bb)).

### Release a new app version

Push the app change, put its full commit hash in `SRCREV`, rebuild and commit
the recipe.

### Build from a local working copy

Copy the lines of
[`local.conf.local-dev-override.sample`](build-templates/local.conf.local-dev-override.sample)
into `poky/build/conf/local.conf` and set your path. Remove them to return to the
pinned commit. `build.sh` still reports "GIT, pinned" in this mode, because it
only reads the recipe.

### Copy only the binary to the Pi

From the repository root:

```sh
./clean.sh                                   # removes stale objects
source poky/oe-init-build-env poky/build
bitbake data-logger
BIN="$(bitbake -e data-logger | sed -n 's/^D="\(.*\)"/\1/p')/usr/bin/data-logger"
ssh root@<pi-ip> /etc/init.d/data-logger stop
scp -O "$BIN" root@<pi-ip>:/usr/bin/data-logger
ssh root@<pi-ip> /etc/init.d/data-logger start
```

`-O` is needed because the image's SSH server (Dropbear) has no SFTP support.

## Tests

The automated unit tests live in the app repository and run on the build host.
BitBake does not run them.

```sh
sudo apt install -y build-essential ruby libsqlite3-dev libserialport-dev
sudo gem install ceedling -v 1.2.2 --no-document
git clone https://github.com/ibrahimjaime/final-project-assignment-apps-ibrahimjaime.git
cd final-project-assignment-apps-ibrahimjaime
make test
```

CI in this repository only checks the syntax of the shell scripts. It does not
build the image.

## Cleaning

| Command | Removes |
|---|---|
| `./clean.sh` | the recipe's sstate, and local app objects if you build from a working copy |
| `./clean.sh --sstate` | only the recipe's sstate |
| `./clean.sh --app` | only the local app objects |
| `./clean.sh --downloads` | downloaded sources |
| `./clean.sh --full` | `tmp/`, sstate cache and parse cache (next build is very slow) |

## Project structure

```
.
├── .github/workflows/lint.yml        CI: shell script syntax
├── .gitmodules                       submodules, branch kirkstone
├── build.sh                          automated image build
├── clean.sh                          cleanup
├── build-templates/                  reference configuration, not applied automatically
├── docs/troubleshooting.md
├── meta-data-logger/
│   ├── conf/layer.conf
│   ├── recipes-apps/data-logger/     data-logger_1.0.bb
│   └── recipes-core/images/          core-image-data-logger.bb
├── meta-openembedded/                submodule
├── meta-raspberrypi/                 submodule
└── poky/                             submodule (build output in poky/build)
```