#!/bin/bash
# brian-skills — install script
# Copies each skill directory into ~/.claude/skills/
# Re-run after any skill update to sync changes.
# Run with: bash install.sh

SKILLS_DIR="${HOME}/.claude/skills"
REPO_ROOT="$(cd "$(dirname "$0")" && pwd)"

mkdir -p "$SKILLS_DIR"

echo "Installing brian-skills into $SKILLS_DIR"
echo ""

installed=0

for skill_dir in "$REPO_ROOT"/*/; do
  [ -f "$skill_dir/SKILL.md" ] || continue

  skill_name="$(basename "$skill_dir")"
  target="$SKILLS_DIR/$skill_name"

  rm -rf "$target"
  cp -r "$skill_dir" "$target"
  echo "  COPIED: $skill_name"
  ((installed++)) || true
done

echo ""
echo "Done: $installed skills installed"