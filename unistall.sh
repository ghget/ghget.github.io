#!/usr/bin/env bash
set -euo pipefail

BINARY_NAME="ghget"

err() {
    echo "Error: $*" >&2
}

if [ -n "${PREFIX:-}" ] && [[ "$PREFIX" == *"com.termux/files/usr"* ]]; then
    INSTALL_DIR="${PREFIX}/bin"
    IS_TERMUX=1
else
    INSTALL_DIR="/usr/local/bin"
    IS_TERMUX=0
fi

TARGET="${INSTALL_DIR}/${BINARY_NAME}"
if [ ! -e "$TARGET" ] && [ ! -L "$TARGET" ]; then
    PATH_TARGET="$(command -v "$BINARY_NAME" 2>/dev/null || true)"
    if [ -n "$PATH_TARGET" ]; then
        TARGET="$PATH_TARGET"
        INSTALL_DIR="$(dirname "$TARGET")"
    fi
fi

SUDO=""
if [ "$IS_TERMUX" -eq 0 ] && [ "$EUID" -ne 0 ] && [ ! -w "$INSTALL_DIR" ]; then
    if command -v sudo >/dev/null 2>&1; then
        SUDO="sudo"
    else
        err "Root privileges or sudo are required to remove files from ${INSTALL_DIR}."
        exit 1
    fi
fi

if [ -e "$TARGET" ] || [ -L "$TARGET" ]; then
    echo "==> Removing ${TARGET}..."
    if [ -n "$SUDO" ]; then
        $SUDO rm -f "$TARGET"
    else
        rm -f "$TARGET"
    fi
    echo "==> ghget uninstalled successfully."
else
    echo "ghget is not found at ${TARGET}."
fi
