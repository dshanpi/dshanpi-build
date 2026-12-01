#!/usr/bin/env bash
# A package-only build does not run the CM5 post_install_kernel_debs image hook.
set -euo pipefail
[[ $# == 2 ]] || { echo 'usage: stage-cm5-radio.sh SIGNED_SNAPSHOT OUTPUT' >&2; exit 2; }
pool="$(realpath -e "$1")/pool/dshanpi-a1-cm5/a"
out=$(realpath -e "$2")
version=5.0+git20260123.5f7be68d-8
while read -r checksum name; do
    file="$pool/$name/${name}_${version}_all.deb"
    echo "$checksum  $file" | sha256sum -c
    install -m644 "$file" "$out/"
done <<'PACKAGES'
5f58bc002f4e43c683e36a40cbd1fb9fb26633bfe998ffee5b1fbd42a0400eb7 aic8800-firmware
ffe5ffd3ece88ec15b61afebeeda19f35b1024e4975fb14f59734bdbc0df72e9 aic8800-sdio-dkms
PACKAGES
