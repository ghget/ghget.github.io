#!/usr/bin/env bash
set -euo pipefail

REPO="ghget/ghget"
BINARY_NAME="ghget"

err() {
    echo "Error: $*" >&2
}

require_cmd() {
    if ! command -v "$1" >/dev/null 2>&1; then
        err "Required command '$1' is not installed."
        exit 1
    fi
}

require_cmd curl
require_cmd install

# Termux sets PREFIX to its private user-space prefix. Do not use sudo there.
if [ -n "${PREFIX:-}" ] && [[ "$PREFIX" == *"com.termux/files/usr"* ]]; then
    INSTALL_DIR="${PREFIX}/bin"
    IS_TERMUX=1
else
    INSTALL_DIR="/usr/local/bin"
    IS_TERMUX=0
fi

OS="$(uname -s | tr '[:upper:]' '[:lower:]')"
ARCH="$(uname -m)"

case "$ARCH" in
    x86_64|amd64)
        GO_ARCH="amd64"
        ;;
    aarch64|arm64)
        GO_ARCH="arm64"
        ;;
    *)
        err "Unsupported architecture ($ARCH). ghget supports amd64 and arm64."
        exit 1
        ;;
esac

if [ "$IS_TERMUX" -eq 1 ]; then
    # Termux runs Linux userland on Android; uses linux-arm64 Go binary
    BIN_FILE="ghget-linux-${GO_ARCH}"
else
    case "$OS" in
        linux|darwin)
            BIN_FILE="ghget-${OS}-${GO_ARCH}"
            ;;
        *)
            err "Unsupported operating system ($OS). ghget supports Linux, macOS, and Termux."
            exit 1
            ;;
    esac
fi

SUDO=""
if [ "$IS_TERMUX" -eq 0 ] && [ "$EUID" -ne 0 ]; then
    if command -v sudo >/dev/null 2>&1; then
        SUDO="sudo"
    else
        err "Root privileges or sudo are required to install into ${INSTALL_DIR}."
        exit 1
        fi
fi

BASE_URL="https://github.com/${REPO}/releases/latest/download"
BIN_URL="${BASE_URL}/${BIN_FILE}"
CHECKSUMS_URL="${BASE_URL}/checksums.txt"

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

TMP_BIN="${TMP_DIR}/${BIN_FILE}"
TMP_CHECKSUMS="${TMP_DIR}/checksums.txt"

echo "==> Downloading ghget (${BIN_FILE})..."
if ! curl --fail --location --progress-bar "$BIN_URL" --output "$TMP_BIN"; then
    err "Failed to download binary from ${BIN_URL}"
    exit 1
fi

if [ ! -s "$TMP_BIN" ]; then
    err "Downloaded file is empty."
    exit 1
fi

# Verify SHA-256 if checksums.txt is published on the release.
if curl --fail --silent --location "$CHECKSUMS_URL" --output "$TMP_CHECKSUMS"; then
    EXPECTED_HASH="$(awk -v file="$BIN_FILE" '$2 == file || $2 == ("./" file) { print $1; exit }' "$TMP_CHECKSUMS")"
    if [ -n "$EXPECTED_HASH" ]; then
        if command -v sha256sum >/dev/null 2>&1; then
            ACTUAL_HASH="$(sha256sum "$TMP_BIN" | awk '{ print $1 }')"
        elif command -v shasum >/dev/null 2>&1; then
            ACTUAL_HASH="$(shasum -a 256 "$TMP_BIN" | awk '{ print $1 }')"
        else
            err "Neither sha256sum nor shasum is available to verify checksum."
            exit 1
        fi

        if [ "$ACTUAL_HASH" != "$EXPECTED_HASH" ]; then
            err "Checksum mismatch for ${BIN_FILE} (expected ${EXPECTED_HASH}, got ${ACTUAL_HASH})."
            exit 1
        fi
        echo "==> Checksum verified."
    fi
fi

echo "==> Installing to ${INSTALL_DIR}/${BINARY_NAME}..."
if [ -n "$SUDO" ]; then
    $SUDO install -d -m 755 "$INSTALL_DIR"
    $SUDO install -m 755 "$TMP_BIN" "${INSTALL_DIR}/${BINARY_NAME}"
else
    install -d -m 755 "$INSTALL_DIR"
    install -m 755 "$TMP_BIN" "${INSTALL_DIR}/${BINARY_NAME}"
fi

echo "==> ghget installed successfully!"
echo "Run 'ghget' or 'ghget <username>' to get started."
