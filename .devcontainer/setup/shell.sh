#!/bin/sh
# fish as the login shell of the vscode user (runs inside the container).
#
# Run last by `make setup`: tools that run `su vscode -c "..."` with a POSIX
# script break once the login shell is fish. Safe to re-run:  make setup-shell
set -e

log()  { echo "> $*"; }
info() { echo "  $*"; }

if [ "$(getent passwd vscode | cut -d: -f7)" = /usr/bin/fish ]; then
  info "fish is already the default shell for vscode"
else
  log "Setting fish as default shell for vscode user"
  sudo chsh -s /usr/bin/fish vscode || true
fi
