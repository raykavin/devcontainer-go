#!/bin/sh
# Runs on every container start, and from make setup-volumes before the AI
# tooling installs into ~/.claude (make setup, make ai-setup).
# Fixes ownership of the Claude volume only when needed.

dir=/home/vscode/.claude

if [ -d "$dir" ] && [ "$(stat -c %U "$dir")" != "vscode" ]; then
  echo "> Fixing ownership of $dir"
  sudo chown -R vscode:vscode "$dir"
fi
