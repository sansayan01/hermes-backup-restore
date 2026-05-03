#!/bin/bash
#
# Hermes Agent Backup Script
# Creates a portable backup of your Hermes configuration
#
# Usage: ./hermes-backup.sh [output-file]
#

set -e

HERMES_DIR="$HOME/.hermes"
BACKUP_DIR="${1:-.}"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${GREEN}=== Hermes Agent Backup System ===${NC}"

# Check if Hermes directory exists
if [ ! -d "$HERMES_DIR" ]; then
    echo -e "${RED}Error: Hermes directory not found at $HERMES_DIR${NC}"
    exit 1
fi

# Generate default backup filename with timestamp
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
BACKUP_FILE="${BACKUP_DIR}/hermes-backup-${TIMESTAMP}.tar.gz"

# Create temporary directory for staging
STAGING_DIR=$(mktemp -d)
trap "rm -rf $STAGING_DIR" EXIT

echo -e "${YELLOW}[1/4] Collecting Hermes configuration...${NC}"

# Files and directories to include in backup
INCLUDE_ITEMS=(
    "config.yaml"
    "SOUL.md"
    "skills"
    "scripts"
    "memories"
    "contexts"
    "hooks"
    "bin"
    "cache"
    "pairing"
    "sandboxes"
)

# Copy items to staging directory
mkdir -p "$STAGING_DIR/hermes"

for item in "${INCLUDE_ITEMS[@]}"; do
    if [ -e "$HERMES_DIR/$item" ]; then
        cp -r "$HERMES_DIR/$item" "$STAGING_DIR/hermes/"
        echo "  ✓ Included: $item"
    fi
done

# Include critical hidden files
HIDDEN_FILES=(
    ".env"
    "auth.json"
)

for item in "${HIDDEN_FILES[@]}"; do
    if [ -e "$HERMES_DIR/$item" ]; then
        cp -p "$HERMES_DIR/$item" "$STAGING_DIR/hermes/"
        echo "  ✓ Included: $item"
    fi
done

echo -e "${YELLOW}[2/4] Collecting system information...${NC}"

# Create system info file
cat > "$STAGING_DIR/system-info.json" << EOF
{
    "backup_date": "$(date -Iseconds)",
    "hermes_version": "unknown",
    "os": "$(uname -s)",
    "os_version": "$(uname -r)",
    "home_dir": "$HOME"
}
EOF
echo "  ✓ System info saved"

# Include dependency list if available
if command -v pip &> /dev/null; then
    pip freeze 2>/dev/null | grep -i hermes > "$STAGING_DIR/requirements.txt" || true
    if [ -s "$STAGING_DIR/requirements.txt" ]; then
        echo "  ✓ Python dependencies saved"
    fi
fi

echo -e "${YELLOW}[3/4] Creating backup archive...${NC}"

# Create the backup tarball (excluding large runtime data)
tar -czf "$BACKUP_FILE" \
    --exclude='*.db' \
    --exclude='*.db-shm' \
    --exclude='*.db-wal' \
    --exclude='sessions' \
    --exclude='logs' \
    --exclude='audio_cache' \
    --exclude='image_cache' \
    --exclude='node' \
    --exclude='cron' \
    --exclude='*.pid' \
    --exclude='*.lock' \
    --exclude='*.json' \
    -C "$STAGING_DIR" .

BACKUP_SIZE=$(du -h "$BACKUP_FILE" | cut -f1)

echo -e "${GREEN}  ✓ Backup created: $BACKUP_FILE${NC}"
echo -e "${GREEN}  ✓ Size: $BACKUP_SIZE${NC}"

echo -e "${YELLOW}[4/4] Generating restore command...${NC}"

# Create a convenient restore script inside the backup
cat > "${BACKUP_FILE%.tar.gz}-restore.sh" << 'RESTORE_SCRIPT'
#!/bin/bash
#
# Hermes Agent Restore Script
# Run this on a new VPS to restore your Hermes configuration
#
# Usage: ./hermes-backup-YYYYMMDD_HHMMSS-restore.sh
#

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKUP_FILE="$SCRIPT_DIR/$(basename "$0" | sed 's/-restore\.sh$/.tar.gz/')"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${GREEN}=== Hermes Agent Restore System ===${NC}"
echo -e "${BLUE}Backup file: $BACKUP_FILE${NC}"

# Check if running as root or regular user
if [ "$EUID" -eq 0 ]; then
    echo -e "${YELLOW}Warning: Running as root. This will install for root user.${NC}"
    TARGET_USER="root"
    TARGET_HOME="/root"
else
    TARGET_USER="$USER"
    TARGET_HOME="$HOME"
fi

HERMES_DIR="$TARGET_HOME/.hermes"

# Check for backup file
if [ ! -f "$BACKUP_FILE" ]; then
    echo -e "${RED}Error: Backup file not found: $BACKUP_FILE${NC}"
    exit 1
fi

echo -e "${YELLOW}[1/5] Preparing Hermes directory...${NC}"

# Create Hermes directory
mkdir -p "$HERMES_DIR"
chmod 700 "$HERMES_DIR"

echo -e "${YELLOW}[2/5] Extracting backup...${NC}"

# Extract backup
tar -xzf "$BACKUP_FILE" -C "$HERMES_DIR"

# Set correct permissions
chmod 600 "$HERMES_DIR/config.yaml" 2>/dev/null || true
chmod 700 "$HERMES_DIR/skills" "$HERMES_DIR/scripts" "$HERMES_DIR/memories" "$HERMES_DIR/bin" 2>/dev/null || true

echo -e "${GREEN}  ✓ Backup extracted to $HERMES_DIR${NC}"

echo -e "${YELLOW}[3/5] Checking dependencies...${NC}"

# Install Python dependencies if requirements.txt exists
if [ -f "$HERMES_DIR/requirements.txt" ]; then
    if command -v pip3 &> /dev/null; then
        pip3 install -r "$HERMES_DIR/requirements.txt" --user 2>/dev/null || true
        echo "  ✓ Python dependencies installed"
    fi
fi

# Check for Hermes installation
if [ ! -f "$HERMES_DIR/bin/hermes" ] && [ ! -f "$HERMES_DIR/hermes-agent/venv/bin/hermes" ]; then
    echo -e "${YELLOW}  ⚠ Hermes not found. You may need to install Hermes first.${NC}"
    echo -e "${YELLOW}  ⚠ See: https://github.com/hermes-agent/hermes-agent${NC}"
fi

echo -e "${YELLOW}[4/5] Configuring permissions...${NC}"

# Ensure proper ownership
if [ "$TARGET_USER" != "root" ]; then
    chown -R "$TARGET_USER:$TARGET_USER" "$HERMES_DIR" 2>/dev/null || true
fi

echo -e "${GREEN}  ✓ Permissions configured${NC}"

echo -e "${YELLOW}[5/5] Verification...${NC}"

# Verify key files exist
KEY_FILES=("config.yaml" "skills")
for file in "${KEY_FILES[@]}"; do
    if [ -e "$HERMES_DIR/$file" ]; then
        echo -e "  ✓ $file present"
    else
        echo -e "  ⚠ $file missing"
    fi
done

echo ""
echo -e "${GREEN}=== Restore Complete! ===${NC}"
echo ""
echo "Your Hermes configuration has been restored."
echo ""
echo "Next steps:"
echo "  1. Verify config.yaml settings"
echo "  2. Restart Hermes if it's running"
echo "  3. Test with: hermes --version"
echo ""
RESTORE_SCRIPT

chmod +x "${BACKUP_FILE%.tar.gz}-restore.sh"
echo -e "${GREEN}  ✓ Restore script created: ${BACKUP_FILE%.tar.gz}-restore.sh${NC}"

echo ""
echo -e "${GREEN}=== Backup Complete! ===${NC}"
echo ""
echo "Files created:"
echo "  • $BACKUP_FILE"
echo "  • ${BACKUP_FILE%.tar.gz}-restore.sh"
echo ""
echo "To restore on a new VPS:"
echo "  1. Copy both files to the new server"
echo "  2. Run: ./hermes-backup-YYYYMMDD_HHMMSS-restore.sh"
echo ""