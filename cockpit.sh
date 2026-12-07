#!/bin/bash

set -e

echo "=========================================="
echo " Cockpit Installation & Fix"
echo "=========================================="

# Check root
if [ "$EUID" -ne 0 ]; then
    echo "ERROR: Please run this script as root."
    exit 1
fi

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

# Update passwd
if grep -qE '^passwd:[[:space:]]*compat([[:space:]]|$)' /etc/nsswitch.conf; then
    sed -i 's/^passwd:[[:space:]]*compat/passwd:         compat systemd/' /etc/nsswitch.conf
    echo "passwd configuration updated."
else
    echo "passwd configuration already modified or not found."
fi

# Update group
if grep -qE '^group:[[:space:]]*compat([[:space:]]|$)' /etc/nsswitch.conf; then
    sed -i 's/^group:[[:space:]]*compat/group:          compat systemd/' /etc/nsswitch.conf
    echo "group configuration updated."
else
    echo "group configuration already modified or not found."
fi

echo
echo "Current passwd/group configuration:"
grep -E '^(passwd|group):' /etc/nsswitch.conf

echo
echo "[4/7] Checking Cockpit group..."

if getent group cockpit-ws >/dev/null 2>&1; then
    echo "cockpit-ws group exists:"
    getent group cockpit-ws
else
    echo "WARNING: cockpit-ws group was not found."
fi

echo
echo "[5/7] Resetting failed Cockpit units..."

systemctl reset-failed \
    cockpit-wsinstance-http.socket \
    cockpit-wsinstance-https-factory.socket \
    cockpit.socket \
    cockpit.service 2>/dev/null || true

echo
echo "[6/7] Enabling Cockpit at boot..."

# Enable Cockpit socket at boot AND start it now
systemctl enable cockpit.socket
systemctl start cockpit.socket

# Verify boot enablement
if systemctl is-enabled --quiet cockpit.socket; then
    echo "Cockpit socket is ENABLED at boot."
else
    echo "ERROR: Failed to enable Cockpit socket."
    exit 1
fi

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
    systemctl is-enabled cockpit.socket
    systemctl is-active cockpit.socket

else

    echo
    echo "=========================================="
    echo " ERROR: Cockpit failed to start"
    echo "=========================================="

    systemctl status cockpit.socket --no-pager -l

    exit 1
fi

echo
echo "=========================================="
echo " Installation completed successfully."
echo "=========================================="