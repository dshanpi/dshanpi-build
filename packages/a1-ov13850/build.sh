#!/usr/bin/env bash
# Build the two A1-specific packages using the signed baseline BSP and a pinned board checkout.
set -euo pipefail
umask 022
[[ $# == 3 ]] || { echo 'usage: build.sh BASE_BSP ARMBIAN_CHECKOUT OUTPUT' >&2; exit 2; }
base=$(realpath "$1"); sdk=$(realpath "$2"); out=$(realpath -m "$3")
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d); trap 'rm -rf -- "$tmp"' EXIT
export LC_ALL=C SOURCE_DATE_EPOCH=1795996800
cd "$here"
sha256sum -c inputs.sha256
echo "16cf6071c422bfa4aa865bd12b72dfc60ef2a7725a7bc3f5d5a087cc4de1a44d  $base" | sha256sum -c -
p=packages/bsp/dshanpi-a1
bspver=25.11.0-trunk.20261010.1+ov13850.1
camver=1.0+dshanpi.20261130.3
dpkg-deb -R "$base" "$tmp/bsp"
bp="$tmp/bsp/usr/share/dspi-config/boards/dshanpi-a1/overlays.tsv"
install -m 644 "$sdk/$p/overlays.tsv" "$bp"
sed -i "s/^Version:.*/Version: $bspver/" "$tmp/bsp/DEBIAN/control"
(cd "$tmp/bsp"; tailpath=usr/share/dspi-config/boards/dshanpi-a1/overlays.tsv
 sed -i "\|  $tailpath\$|d" DEBIAN/md5sums
 md5sum "$tailpath" >> DEBIAN/md5sums)
mkdir -p "$out" "$tmp/camera/DEBIAN"
root="$tmp/camera"; lib="$root/usr/lib/dshanpi-a1-ov13850"
mkdir -p "$lib" "$root/usr/bin"
tar --no-same-owner -xzf vendor/portrait-v1.tar.gz -C "$tmp"
src="$tmp/A1-OV13850-portrait-v1"
(cd "$src" && sha256sum -c SHA256SUMS)
runtime="$src/files/usr/local/lib/dshanpi-a1/rkaiq-isp39"
for f in rkaiq_3A_server librkaiq.so; do
 install -m 755 "$runtime/$f" "$lib/$f"
 if [[ -n $(patchelf --print-rpath "$lib/$f") ]]; then patchelf --remove-rpath "$lib/$f"; fi
 cmp <(readelf -x .text "$runtime/$f") <(readelf -x .text "$lib/$f")
 cmp <(patchelf --print-needed "$runtime/$f") <(patchelf --print-needed "$lib/$f")
done
gzip -dc vendor/RKAIQ-NOTICE.gz > "$tmp/RKAIQ-NOTICE"
install -D -m644 "$tmp/RKAIQ-NOTICE" "$root/usr/share/doc/dshanpi-a1-ov13850/copyright"
install -m644 "$src/files/etc/iqfiles/ov13850_a1_csi3_portrait_v1.json" "$lib/portrait.json"
sed 's|/usr/local/lib/dshanpi-a1/rkaiq-isp39|/usr/lib/dshanpi-a1-ov13850|g' "$src/files/etc/systemd/system/rkaiq_3A.service.d/50-dshanpi-a1-isp39.conf" > "$lib/isp39.conf"
install -m755 configure-camera "$lib/configure-camera"
install -m755 a1cam "$root/usr/bin/a1cam"
ln -s a1cam "$root/usr/bin/a1-detail-shot"
dtbs="$root/boot/dtb-6.1.115-vendor-rk35xx/rockchip/overlay"
mkdir -p "$dtbs"
# The reviewed archive locks both source and DTBO. Rebuild and compare on
# compilation hosts, and install those exact validated bytes on release hosts.
reference="$src/files/boot/overlay-user/dshanpi-a1-csi3-ov13850"
cmp "$sdk/$p/ov13850/dshanpi-a1-csi3-ov13850.dts" "$reference.dts"
if command -v dtc >/dev/null; then
 dtc -q -@ -I dts -O dtb -o "$tmp/rebuilt.dtbo" "$sdk/$p/ov13850/dshanpi-a1-csi3-ov13850.dts"
 cmp "$tmp/rebuilt.dtbo" "$reference.dtbo"
fi
install -m644 "$reference.dtbo" "$dtbs/rk35xx-a1-csi3-ov13850.dtbo"
install -m755 postinst prerm "$root/DEBIAN/"
cat > "$root/DEBIAN/control" <<EOF
Package: dshanpi-a1-ov13850
Version: $camver
Architecture: arm64
Maintainer: DShanPI <support@100ask.net>
Section: video
Priority: optional
Depends: armbian-bsp-cli-dshanpi-a1-vendor (= $bspver), dshanpi-a1-release-desktop (>= 2026.11.30-1), linux-image-vendor-rk35xx (= 25.11.0-trunk.20261010.1), linux-dtb-vendor-rk35xx (= 25.11.0-trunk.20261010.1), camera-engine-rkaiq (= 6.6.3+dshanpi.2026.10.10.1), dspi-config (>= 1.0.3-1), v4l-utils, device-tree-compiler, python3, python3-gi, gir1.2-gstreamer-1.0, gstreamer1.0-plugins-good, gstreamer1.0-plugins-base, psmisc, sudo, systemd
Conflicts: dshanpi-a1-ov13850-detail-shot, dshanpi-a1-camera-ov13850-portrait
Description: CSI3 OV13850 camera support and full-resolution capture on DShanPI A1
 Installs calibrated ISP39 and the a1cam tool. Reboot after installing or
 removing the package to switch the CSI3 route.
EOF
(cd "$root"; find boot usr -type f -print0 | sort -z | xargs -0 md5sum > DEBIAN/md5sums)
for pkg in "$tmp/bsp" "$root"; do
 find "$pkg" -exec touch -h -d "@$SOURCE_DATE_EPOCH" {} +
 dpkg-deb --root-owner-group -Zxz -z6 --build "$pkg" "$out/"
done
