# =====================================
# AGENT PC SETUP SCRIPT
# =====================================

# Get current logged-in user
$User = $env:USERNAME

# Server folder path
$ServerPath = "\\192.168.15.245\FileSharing\$User"

# Drive letter to use
$DriveLetter = "X:"

# -------- MAP NETWORK DRIVE --------
# Check if drive already exists
if (!(Get-PSDrive -Name ($DriveLetter.TrimEnd(':')) -ErrorAction SilentlyContinue)) {
    # Map the drive
    net use $DriveLetter $ServerPath /persistent:yes
    Write-Host "Mapped $DriveLetter to $ServerPath"
} else {
    Write-Host "$DriveLetter already mapped"
}

# -------- CREATE DESKTOP SYMLINK --------
$DesktopLink = "$env:USERPROFILE\Desktop\Work"

if (!(Test-Path $DesktopLink)) {
    # Use CMD to create symbolic link
    cmd /c "mklink /D `"$DesktopLink`" `"$DriveLetter\`""
    Write-Host "Desktop folder 'Work' created and linked to $DriveLetter"
} else {
    Write-Host "Desktop folder 'Work' already exists"
}

# -------- OPTIONAL: Enable Offline Files --------
# Uncomment the next lines if you want offline sync for faster access
# This requires Offline Files to be enabled on Windows (Control Panel → Sync Center → Manage Offline Files)
# Write-Host "Making folder available offline..."
# cmd /c "attrib +O $DriveLetter\* /S /D"

Write-Host "Agent folder setup completed!"
