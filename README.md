# Hermes Agent Backup & Restore System

A one-click backup and restore solution for the Hermes AI Agent. Perfect for deploying your configuration to multiple VPS instances.

## Features

- **One-click backup**: Captures all your Hermes configuration in a single tarball
- **One-click restore**: Extract and configure on any new VPS in seconds
- **Smart exclusion**: Skips large runtime data (logs, sessions, caches) to keep backups small
- **Portable**: Works on any Linux VPS with bash

## What's Included in Backup

| Item | Description |
|------|-------------|
| `config.yaml` | Main Hermes configuration |
| `skills/` | Custom skills you've created |
| `scripts/` | Custom automation scripts |
| `memories/` | Persistent memory database |
| `contexts/` | Conversation contexts |
| `.env` | Environment variables & API keys |
| `auth.json` | Authentication tokens |

## What's Excluded (to keep backup small)

- Session history (`sessions/`)
- Logs (`logs/`)
- Audio/image caches
- Database files (state.db)
- Node modules
- Cron jobs

## Quick Start

### Creating a Backup

```bash
# Run the backup script
./hermes-backup.sh

# Or specify output directory
./hermes-backup.sh /path/to/backups
```

This creates:
- `hermes-backup-YYYYMMDD_HHMMSS.tar.gz` - The backup archive
- `hermes-backup-YYYYMMDD_HHMMSS-restore.sh` - The restore script

### Restoring on a New VPS

```bash
# Copy both files to your new VPS, then:
chmod +x hermes-backup-2024XXXX_XXXXXX-restore.sh
./hermes-backup-2024XXXX_XXXXXX-restore.sh
```

Or use the standalone restore script:

```bash
chmod +x hermes-restore.sh
./hermes-restore.sh hermes-backup-YYYYMMDD_HHMMSS.tar.gz
```

## Manual Restore (if scripts don't work)

```bash
# Extract to Hermes directory
mkdir -p ~/.hermes
tar -xzf hermes-backup-YYYYMMDD_HHMMSS.tar.gz -C ~/.hermes/

# Set permissions
chmod 700 ~/.hermes/skills ~/.hermes/scripts ~/.hermes/memories
chmod 600 ~/.hermes/config.yaml ~/.hermes/.env
```

## Requirements

- Bash shell
- tar
- Standard Unix utilities (cp, chmod, chown)

No special dependencies required!

## Tips

1. **Backup regularly**: Run backup before making major config changes
2. **Store securely**: Your backup contains API keys - keep it safe
3. **Test restore**: Try restoring to a test VPS before using in production
4. **UpdateHermes**: If you update Hermes, create a new backup

## License

MIT License - Use freely for your own deployments.