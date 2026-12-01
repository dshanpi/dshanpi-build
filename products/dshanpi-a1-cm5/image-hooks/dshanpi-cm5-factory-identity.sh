#!/usr/bin/env bash
# Run during rootfs assembly, before files are copied into the redistributable image.
function post_post_debootstrap_tweaks__990_cm5_factory_ssh_identity() {
    [[ ${BOARD:?} == dshanpi-a1-cm5 ]] || return 0
    local root=${SDCARD:?}
    [[ -f "$root/etc/armbian-release" && -d "$root/etc/ssh" ]] || return 1
    grep -Fxq OPENSSHD_REGENERATE_HOST_KEYS=true "$root/etc/default/armbian-firstrun" || {
        display_alert "CM5 first-boot SSH key generation is disabled" "$BOARD" "err"
        return 1
    }
    find "$root/etc/ssh" -maxdepth 1 -type f \( -name 'ssh_host_*_key' -o -name 'ssh_host_*_key.pub' \) -delete
}
