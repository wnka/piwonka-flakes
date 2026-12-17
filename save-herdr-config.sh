#!/usr/bin/env bash
# Copy the live herdr config (edited via its UI) back into this repo so it can
# be committed. Counterpart to the home.activation.herdrConfig seed step.
set -euo pipefail

repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [[ ${1:-} == --desktop ]]; then
  src="${HERDR_APP_HOME:-$HOME/.config/herdr-app}"
  dst="$repo_dir/modules/home-manager/files/herdr-app"
  files=(settings.json keys.json layouts/main-copy.json themes/tokyonight-moon.json themes/catppuccin-latte.json)
  for file in "${files[@]}"; do
    jq -e 'type == "object"' "$src/$file" >/dev/null
  done
  for file in "${files[@]}"; do
    cp "$src/$file" "$dst/$file"
  done
  echo "Saved Herdr Desktop preferences. Review with git diff -- $dst"
  exit 0
fi

src="$HOME/.config/herdr/config.toml"
dst="$repo_dir/modules/home-manager/files/herdr/config.toml"

if [ ! -f "$src" ]; then
  echo "error: $src not found" >&2
  exit 1
fi

cp -f "$src" "$dst"
echo "Saved $src -> $dst"
echo "Review with 'git diff' and commit when ready."
