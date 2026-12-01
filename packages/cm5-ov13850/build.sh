#!/usr/bin/env bash
# Assemble the CM5 capture package from the pinned board tree and the reviewed ISP39 runtime.
set -euo pipefail
[[ $# == 3 ]] || { echo 'usage: build.sh ARMBIAN_CHECKOUT OUTPUT RELEASE_VERSION' >&2; exit 2; }
src="$(realpath -e "$1")/packages/bsp/dshanpi-a1-cm5/ov13850"
out=$(realpath -m "$2")
release=$3
[[ $release =~ ^[0-9]{4}\.[0-9]{2}\.[0-9]{2}-[1-9][0-9]*$ ]]
version="1.0+dshanpi.${release//-/.}"
here=$(cd "$(dirname "$0")" && pwd)
cd "$here"
sha256sum -c vendor/SHA256SUMS
umask 022
export LC_ALL=C SOURCE_DATE_EPOCH=1796083200
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
p="$work/root"
lib="$p/usr/lib/dshanpi-cm5-ov13850"
mkdir -p "$p/DEBIAN" "$lib" "$out"
gzip -dc vendor/rkaiq_3A_server.gz >"$lib/rkaiq_3A_server"
gzip -dc vendor/librkaiq.so.gz >"$lib/librkaiq.so"
echo "ba2ba4ce64d953fad1c396ca0f716771b35d5a144c4ca6bc227179abfdde6fcc  $lib/rkaiq_3A_server" | sha256sum -c
echo "05b43868f34cf61f8daf468b754c9685613ba10b449ea9dbefc04419677cbe43  $lib/librkaiq.so" | sha256sum -c
chmod 755 "$lib/rkaiq_3A_server"
cc=aarch64-linux-gnu-gcc
if [[ $(dpkg --print-architecture) == arm64 ]]; then cc=gcc; fi
"$cc" -std=c11 -O3 -fPIC -shared -Wall -Wextra -Werror "$src/portrait-denoise.c" -o "$lib/portrait-denoise.so"
install -m644 "$src"/{portrait_capture.py,indoor.json,portrait.json} "$lib/"
install -m755 "$src"/{prepare-isp,native-still} "$lib/"
install -Dm755 "$src/dshanpi-capture" "$p/usr/bin/dshanpi-capture"
install -Dm644 "$src/85-cm5-ov13850.conf" "$p/usr/lib/systemd/system/rkaiq_3A.service.d/85-cm5-ov13850.conf"
install -Dm644 "$src/dshanpi-portrait-aiq.service" "$p/usr/lib/systemd/system/dshanpi-portrait-aiq.service"
install -Dm644 "$src/99-dshanpi-cm5-idle.gschema.override" "$p/usr/share/glib-2.0/schemas/99-dshanpi-cm5-idle.gschema.override"
install -Dm644 "$src/README.md" "$p/usr/share/doc/dshanpi-cm5-ov13850/README.md"
mkdir -p "$p/usr/share/doc/dshanpi-cm5-ov13850"
gzip -dc vendor/RKAIQ-NOTICE.gz > "$p/usr/share/doc/dshanpi-cm5-ov13850/copyright"
cat >"$p/DEBIAN/control" <<EOF
Package: dshanpi-cm5-ov13850
Version: $version
Architecture: arm64
Maintainer: DShanPI <support@100ask.net>
Section: video
Priority: optional
Depends: armbian-bsp-cli-dshanpi-a1-cm5-vendor, linux-image-vendor-rk3576-dshanpi-a1-cm5, linux-dtb-vendor-rk3576-dshanpi-a1-cm5, camera-engine-rkaiq, libc6 (>= 2.38), libstdc++6, libgcc-s1, python3, python3-gi, gir1.2-gstreamer-1.0, gir1.2-gst-plugins-base-1.0, gstreamer1.0-tools, gstreamer1.0-plugins-good, gstreamer1.0-plugins-base, v4l-utils, psmisc, util-linux, sudo, systemd
Description: Three-port OV13850 ISP39 capture for DShanPI A1 CM5
 Provides indoor and portrait profiles, RKAIQ stream control and native JPEG
 capture. Reboot after installing or removing the package to switch profiles.
EOF
cat >"$p/DEBIAN/postinst" <<'EOF'
#!/bin/sh
set -eu
if [ -d /run/systemd/system ]; then systemctl daemon-reload; fi
EOF
cp "$p/DEBIAN/postinst" "$p/DEBIAN/postrm"
chmod 755 "$p/DEBIAN/"{postinst,postrm}
(cd "$p"; find usr -type f -print0 | sort -z | xargs -0 md5sum > DEBIAN/md5sums)
find "$p" -exec touch -h -d "@$SOURCE_DATE_EPOCH" {} +
dpkg-deb --root-owner-group -Zxz -z6 --build "$p" "$out/"
