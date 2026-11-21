#!/usr/bin/env bash
# Follow-up to fix-boot.sh:
# - uninstall plymouth completely (jojo theme gone, plain Arch text boot -> SDDM)
# - shutdown safety net: services get 15s to stop, and if the kernel ever hangs
#   at the very end, the hardware watchdog forces power-off/reboot after 30s
#   instead of needing the power button
# - repair the EFI partition (dirty from the forced power-offs)
set -euo pipefail
[[ $EUID -eq 0 ]] || { echo "run with sudo"; exit 1; }

pacman -Rns --noconfirm plymouth || true
rm -rf /usr/share/plymouth/themes/jojo-bizarre

mkdir -p /etc/systemd/system.conf.d
cat > /etc/systemd/system.conf.d/10-fast-shutdown.conf <<'EOF'
[Manager]
DefaultTimeoutStopSec=15s
RebootWatchdogSec=30s
EOF
systemctl daemon-reexec

# dosfstools provides fsck.vfat; without it the ESP is never checked at boot either
pacman -S --needed --noconfirm dosfstools
umount /boot/efi && fsck.vfat -a /dev/nvme0n1p1; mount /boot/efi

# initramfs no longer references plymouth
mkinitcpio -P
echo "Done."
