#!/bin/bash
# brian-skills — install script
# Creates a symlink from ~/.claude/skills/brian-skills to this repo
# Run once per machine: bash install.sh

set -e

SKILLS_DIR="$HOME/.claude/skills"
TARGET="$SKILLS_DIR/brian-skills"
SOURCE="$(cd "$(dirname "$0")" && pwd)"

mkdir -p "$SKILLS_DIR"

if [ -L "$TARGET" ]; then
  echo "⚠️  Symlink already exists at $TARGET — removing and recreating"
  rm "$TARGET"
fi

if [ -d "$TARGET" ]; then
  echo "❌ $TARGET exists as a real directory. Remove it manually first."
  exit 1
fi

ln -s "$SOURCE" "$TARGET"
echo "✅ Installed: $TARGET → $SOURCE"
echo ""
echo "Claude Code will now detect all skills under:"
find "$SOURCE" -name "SKILL.md" | sed "s|$SOURCE|  brian-skills|" | sort