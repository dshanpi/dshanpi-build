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

# The signed release meta-package installs the kernel after the SDK's artifact pass.
function pre_update_initramfs__900_cm5_signed_kernel() {
    [[ ${BOARD:-} == dshanpi-a1-cm5 && ${KERNELSOURCE:-} == none && -n ${DSHANPI_RELEASE_PACKAGES_DIR:-} ]] || return 0
    local root=${MOUNT:?}
    local -a modules=("$root"/lib/modules/*-rk3576-dshanpi-a1-cm5)
    if [[ ${#modules[@]} != 1 || ! -d ${modules[0]} ]]; then
        display_alert "Expected one installed CM5 kernel" "$root/lib/modules" "err"
        return 1
    fi
    # Armbian's helper looks up its target ABI through this dynamically scoped variable.
    local IMAGE_INSTALLED_KERNEL_VERSION=${modules[0]##*/}
    update_initramfs "$root"
    [[ -s "$root/boot/uInitrd" && -s "$root/boot/initrd.img-$IMAGE_INSTALLED_KERNEL_VERSION" &&
       -x "$root/etc/kernel/postinst.d/initramfs-tools" ]] || {
        display_alert "Incomplete CM5 initramfs" "$IMAGE_INSTALLED_KERNEL_VERSION" "err"
        return 1
    }
}
