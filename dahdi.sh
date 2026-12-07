#!/bin/bash

set -e

echo "Configuring DAHDI modules to load at boot..."

# Backup kernel configuration
cp -a /etc/sysconfig/kernel \
    /etc/sysconfig/kernel.bak.$(date +%Y%m%d-%H%M%S)

# Add DAHDI modules if not already configured
if grep -q '^MODULES_LOADED_ON_BOOT=' /etc/sysconfig/kernel; then
    sed -i 's/^MODULES_LOADED_ON_BOOT=.*/MODULES_LOADED_ON_BOOT="dahdi dahdi_dummy"/' \
        /etc/sysconfig/kernel
else
    echo 'MODULES_LOADED_ON_BOOT="dahdi dahdi_dummy"' >> /etc/sysconfig/kernel
fi

echo "Rebuilding initramfs..."
dracut --force

echo "Enabling DAHDI service..."
chkconfig dahdi on

echo "Creating DAHDI boot module script..."

cat > /usr/local/sbin/load-dahdi-modules.sh <<'EOF'
#!/bin/bash

/sbin/modprobe dahdi
/sbin/modprobe dahdi_dummy
EOF

chmod +x /usr/local/sbin/load-dahdi-modules.sh

echo "Creating systemd service for DAHDI modules..."

cat > /etc/systemd/system/dahdi-modules.service <<'EOF'
[Unit]
Description=Load DAHDI Kernel Modules
After=local-fs.target
Before=asterisk.service

[Service]
Type=oneshot
ExecStart=/usr/local/sbin/load-dahdi-modules.sh
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable dahdi-modules.service

echo "Loading modules now..."
modprobe dahdi
modprobe dahdi_dummy

echo
echo "DAHDI modules loaded:"
lsmod | grep -E '^dahdi|dahdi_dummy' || true

echo
echo "DAHDI boot configuration completed."
echo "A reboot is recommended to verify everything loads automatically."