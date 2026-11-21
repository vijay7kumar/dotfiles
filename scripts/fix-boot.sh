#!/usr/bin/env bash
# Fix slow / failed boots caused by nouveau crashing on the MX250 (GP108).
# - blacklists nouveau (modprobe.d + kernel cmdline, so it can't load from the initramfs)
# - removes the plymouth (jojo) boot splash and slims the initramfs to i915 only
# - removes stale nvidia modprobe files left over from the old proprietary driver
# - shortens the GRUB menu timeout to 2s
set -euo pipefail
[[ $EUID -eq 0 ]] || { echo "run with sudo"; exit 1; }

bk=/root/boot-fix-backup-$(date +%Y%m%d-%H%M%S)
mkdir -p "$bk"
cp -a /etc/default/grub /etc/mkinitcpio.conf /etc/modprobe.d "$bk/"
echo "backup -> $bk"

# 1. blacklist nouveau
rm -f "/etc/modprobe.d/nvidia." /etc/modprobe.d/nvidia.conf
cat > /etc/modprobe.d/blacklist-nouveau.conf <<'EOF'
blacklist nouveau
options nouveau modeset=0
EOF

# 2. kernel cmdline: drop splash, add nouveau blacklist
sed -i -E 's/^GRUB_CMDLINE_LINUX_DEFAULT=.*/GRUB_CMDLINE_LINUX_DEFAULT="loglevel=3 quiet modprobe.blacklist=nouveau"/' /etc/default/grub
sed -i -E 's/^GRUB_TIMEOUT=.*/GRUB_TIMEOUT=2/' /etc/default/grub

# 3. initramfs: drop plymouth, and replace the kms hook (which bundles nouveau +
#    ~104MB of nvidia firmware) with early i915 only. 133MB -> 21MB image.
sed -i -E -e '/^HOOKS=/ s/ plymouth//' -e '/^HOOKS=/ s/ kms//' \
    -e 's/^MODULES=\(\)/MODULES=(i915)/' /etc/mkinitcpio.conf
grep '^MODULES=' /etc/mkinitcpio.conf
grep '^HOOKS=' /etc/mkinitcpio.conf

# 4. rebuild
mkinitcpio -P
grub-mkconfig -o /boot/grub/grub.cfg

echo
echo "Done. Reboot. To undo: copy files back from $bk and rerun mkinitcpio -P + grub-mkconfig."
