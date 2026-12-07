#!/bin/bash

set -e

echo "======================================================"
echo "        VICIdial 12 - DAHDI + Cockpit Setup"
echo "======================================================"

# ======================================================
# ROOT CHECK
# ======================================================

if [ "$EUID" -ne 0 ]; then
    echo "ERROR: Please run this script as root."
    exit 1
fi

# ======================================================
# PART 1 - DAHDI CONFIGURATION
# ======================================================

echo
echo "======================================================"
echo " [1/2] Configuring DAHDI"
echo "======================================================"

echo
echo "Configuring /etc/sysconfig/kernel..."

# Backup existing kernel file if it exists
if [ -f /etc/sysconfig/kernel ]; then
    BACKUP="/etc/sysconfig/kernel.bak.$(date +%Y%m%d-%H%M%S)"
    cp -a /etc/sysconfig/kernel "$BACKUP"
    echo "Backup created: $BACKUP"
fi

# Create/update /etc/sysconfig/kernel
if [ -f /etc/sysconfig/kernel ]; then

    if grep -q '^MODULES_LOADED_ON_BOOT=' /etc/sysconfig/kernel; then

        sed -i \
        's/^MODULES_LOADED_ON_BOOT=.*/MODULES_LOADED_ON_BOOT="dahdi dahdi_dummy"/' \
        /etc/sysconfig/kernel

        echo "MODULES_LOADED_ON_BOOT updated."

    else

        echo 'MODULES_LOADED_ON_BOOT="dahdi dahdi_dummy"' \
        >> /etc/sysconfig/kernel

        echo "MODULES_LOADED_ON_BOOT added."

    fi

else

    cat > /etc/sysconfig/kernel <<'EOF'
MODULES_LOADED_ON_BOOT="dahdi dahdi_dummy"
EOF

    echo "/etc/sysconfig/kernel created."

fi

echo
echo "Current DAHDI kernel configuration:"
grep '^MODULES_LOADED_ON_BOOT=' /etc/sysconfig/kernel

echo
echo "Rebuilding initramfs..."

dracut --force

echo
echo "Enabling DAHDI service..."

chkconfig dahdi on

echo
echo "Loading DAHDI modules now..."

modprobe dahdi
modprobe dahdi_dummy

echo
echo "Configuring DAHDI @reboot..."

CRON_JOB='@reboot /sbin/modprobe dahdi && /sbin/modprobe dahdi_dummy'

if crontab -l 2>/dev/null | grep -Fq "$CRON_JOB"; then

    echo "DAHDI @reboot entry already exists."

else

    (crontab -l 2>/dev/null; echo "$CRON_JOB") | crontab -

    echo "DAHDI @reboot entry added."

fi

echo
echo "DAHDI modules currently loaded:"

lsmod | grep -E '^dahdi|dahdi_dummy' || true

echo
echo "DAHDI boot configuration:"

crontab -l 2>/dev/null | grep dahdi || true

echo
echo "DAHDI configuration completed successfully."


# ======================================================
# PART 2 - COCKPIT INSTALLATION
# ======================================================

echo
echo "======================================================"
echo " [2/2] Installing and Configuring Cockpit"
echo "======================================================"

echo
echo "[1/7] Installing Cockpit packages..."

zypper install -y cockpit cockpit-pcp cockpit-selinux

echo
echo "[2/7] Backing up /etc/nsswitch.conf..."

BACKUP="/etc/nsswitch.conf.bak.$(date +%Y%m%d-%H%M%S)"

cp -a /etc/nsswitch.conf "$BACKUP"

echo "Backup created:"
echo "$BACKUP"

echo
echo "[3/7] Updating NSS configuration..."

# ------------------------------------------------------
# Update passwd
# ------------------------------------------------------

if grep -qE '^passwd:[[:space:]]*compat([[:space:]]|$)' /etc/nsswitch.conf; then

    sed -i \
    's/^passwd:[[:space:]]*compat/passwd:         compat systemd/' \
    /etc/nsswitch.conf

    echo "passwd configuration updated."

else

    echo "passwd configuration already modified or not found."

fi


# ------------------------------------------------------
# Update group
# ------------------------------------------------------

if grep -qE '^group:[[:space:]]*compat([[:space:]]|$)' /etc/nsswitch.conf; then

    sed -i \
    's/^group:[[:space:]]*compat/group:          compat systemd/' \
    /etc/nsswitch.conf

    echo "group configuration updated."

else

    echo "group configuration already modified or not found."

fi

echo
echo "Current passwd/group configuration:"

grep -E '^(passwd|group):' /etc/nsswitch.conf


# ======================================================
# COCKPIT GROUP
# ======================================================

echo
echo "[4/7] Checking Cockpit group..."

if getent group cockpit-ws >/dev/null 2>&1; then

    echo "cockpit-ws group exists:"
    getent group cockpit-ws

else

    echo "WARNING: cockpit-ws group was not found."

fi


# ======================================================
# RESET FAILED COCKPIT UNITS
# ======================================================

echo
echo "[5/7] Resetting failed Cockpit units..."

systemctl reset-failed \
    cockpit-wsinstance-http.socket \
    cockpit-wsinstance-https-factory.socket \
    cockpit.socket \
    cockpit.service 2>/dev/null || true


# ======================================================
# ENABLE COCKPIT AT BOOT
# ======================================================

echo
echo "[6/7] Enabling Cockpit at boot..."

systemctl enable cockpit.socket

systemctl start cockpit.socket


if systemctl is-enabled --quiet cockpit.socket; then

    echo "Cockpit socket is ENABLED at boot."

else

    echo "ERROR: Failed to enable Cockpit socket."
    exit 1

fi


# ======================================================
# CHECK COCKPIT STATUS
# ======================================================

echo
echo "[7/7] Checking Cockpit status..."

if systemctl is-active --quiet cockpit.socket; then

    echo
    echo "=========================================="
    echo " Cockpit is RUNNING"
    echo " Cockpit is ENABLED at BOOT"
    echo "=========================================="

    echo
    echo "Cockpit URLs:"

    for IP in $(hostname -I); do
        echo "  https://${IP}:9090"
    done

    echo
    echo "Service status:"

    echo "Enabled: $(systemctl is-enabled cockpit.socket)"
    echo "Active:  $(systemctl is-active cockpit.socket)"

else

    echo
    echo "=========================================="
    echo " ERROR: Cockpit failed to start"
    echo "=========================================="

    systemctl status cockpit.socket --no-pager -l

    exit 1

fi


# ======================================================
# FINAL STATUS
# ======================================================

echo
echo "======================================================"
echo "              SETUP COMPLETED"
echo "======================================================"

echo
echo "DAHDI:"
echo "  Kernel config : /etc/sysconfig/kernel"
echo "  Modules       : dahdi dahdi_dummy"
echo "  Boot loading  : CONFIGURED"
echo "  Cron @reboot  : CONFIGURED"

echo
echo "Cockpit:"
echo "  Socket        : ENABLED"
echo "  Status        : RUNNING"
echo "  Port          : 9090"

echo
echo "Cockpit URLs:"

for IP in $(hostname -I); do
    echo "  https://${IP}:9090"
done

echo
echo "======================================================"
echo "              ALL DONE"
echo "======================================================"