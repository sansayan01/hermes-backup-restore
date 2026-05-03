#!/bin/bash
#
# Hermes Agent Restore Script
# Run this on a new VPS to restore your Hermes configuration
#
# Usage: ./hermes-restore.sh <backup-file.tar.gz>
#

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

BACKUP_FILE="$1"

echo -e "${GREEN}=== Hermes Agent Restore System ===${NC}"

# Check arguments
if [ -z "$BACKUP_FILE" ]; then
    echo "Usage: $0 <backup-file.tar.gz>"
    echo ""
    echo "Example:"
    echo "  $0 hermes-backup-20240515_143022.tar.gz"
    exit 1
fi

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

echo -e "${BLUE}Backup file: $BACKUP_FILE${NC}"
echo -e "${BLUE}Target directory: $HERMES_DIR${NC}"
echo ""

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