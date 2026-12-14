#!/usr/bin/env bash

set -euo pipefail

failures=()

require_command() {
    local command_name="$1"

    if ! command -v "$command_name" >/dev/null 2>&1; then
        failures+=("$command_name")
    fi
}

require_path() {
    local path="$1"

    if [[ ! -x "$path" ]]; then
        failures+=("$path")
    fi
}

source "$HOME/.bashrc" 2>/dev/null || true
source "$HOME/.profile" 2>/dev/null || true
export NVM_DIR="$HOME/.nvm"
source "$NVM_DIR/nvm.sh" 2>/dev/null || true

for command_name in \
    git gh curl wget node npm go dotnet docker postman insomnia dbeaver \
    code brave-browser bruno drawio tilix lazygit fzf
do
    require_command "$command_name"
done

require_path "$HOME/.dotnet/dotnet"
require_path "$HOME/.nvm/nvm.sh"

if [[ "$(type -t nvm 2>/dev/null)" != "function" ]]; then
    failures+=("nvm")
fi

if ! docker compose version >/dev/null 2>&1; then
    failures+=("docker compose")
fi

if [[ ${#failures[@]} -gt 0 ]]; then
    printf 'Missing or unusable tools:\n' >&2
    printf '  - %s\n' "${failures[@]}" >&2
    exit 1
fi

printf 'All developer tools installed successfully.\n'
