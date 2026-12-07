#!/bin/bash

# ============================================================
# VICIdial / Asterisk Database Configuration Script
# MySQL root password: EMPTY
# ============================================================

set -e

echo "============================================================"
echo " VICIdial / Asterisk Database Configuration"
echo "============================================================"
echo

# ------------------------------------------------------------
# 1. Test MySQL connection
# ------------------------------------------------------------

echo "[1/5] Testing MySQL connection..."

if ! mysql -u root -e "SELECT 1;" >/dev/null 2>&1; then
    echo "ERROR: Unable to connect to MySQL as root."
    exit 1
fi

echo "MySQL connection successful."
echo

# ------------------------------------------------------------
# 2. Update phone logins
# ------------------------------------------------------------

echo "[2/5] Updating phone logins..."

mysql -u root <<'SQL'

USE asterisk;

UPDATE phones
SET login = LEFT(login, LENGTH(login) - 1)
WHERE RIGHT(login, 1) = 'a';

SQL

echo "Phone login update completed."
echo

# ------------------------------------------------------------
# 3. Update existing inbound DID records
# ------------------------------------------------------------

echo "[3/5] Updating existing inbound DID records..."

mysql -u root <<'SQL'

USE asterisk;

UPDATE vicidial_inbound_dids
SET pre_filter_extension = did_pattern;

UPDATE vicidial_inbound_dids
SET pre_filter_recent_extension = did_pattern;

UPDATE vicidial_inbound_dids
SET filter_action = 'EXTEN',
    filter_extension = '9998811119'
WHERE did_pattern = 'default';

SQL

echo "Existing inbound DID records updated."
echo

# ------------------------------------------------------------
# 4. Create / replace trigger
# ------------------------------------------------------------

echo "[4/5] Creating inbound DID trigger..."

mysql -u root <<'SQL'

USE asterisk;

DROP TRIGGER IF EXISTS auto_fill_did_fields;

DELIMITER //

CREATE TRIGGER auto_fill_did_fields
BEFORE INSERT ON vicidial_inbound_dids
FOR EACH ROW
BEGIN

    -- Auto-fill pre-filter fields
    SET NEW.pre_filter_extension = NEW.did_pattern;
    SET NEW.pre_filter_recent_extension = NEW.did_pattern;

    -- Auto-fill default EXTEN action
    SET NEW.filter_action = 'EXTEN';
    SET NEW.filter_extension = '9998811119';

END//

DELIMITER ;

SQL

echo "Trigger created successfully."
echo

# ------------------------------------------------------------
# 5. Verify trigger
# ------------------------------------------------------------

echo "[5/5] Verifying trigger..."

TRIGGER_EXISTS=$(mysql -u root -N -B -e "
SELECT COUNT(*)
FROM information_schema.TRIGGERS
WHERE TRIGGER_SCHEMA = 'asterisk'
AND TRIGGER_NAME = 'auto_fill_did_fields';
")

if [ "$TRIGGER_EXISTS" -eq 1 ]; then
    echo "Trigger verification successful."
else
    echo "ERROR: Trigger was not found."
    exit 1
fi

echo
echo "============================================================"
echo " ALL DATABASE CHANGES COMPLETED SUCCESSFULLY"
echo "============================================================"
echo
echo "Changes made:"
echo "  1. Removed trailing 'a' from phone logins"
echo "  2. Updated existing DID pre-filter fields"
echo "  3. Updated default DID filter action"
echo "  4. Created auto-fill trigger for new DIDs"
echo