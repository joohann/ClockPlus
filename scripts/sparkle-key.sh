#!/usr/bin/env bash
# Creates (once) the EdDSA key pair Sparkle signs updates with, stored in the login Keychain
# under update.keyAccount from config.json, and prints the public key for update.publicKey.
# Running it again only prints the existing public key.
# Back up the private key (generate_keys -x <file>): without it, installed apps cannot be updated.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/lib.sh
ACCOUNT=$(cfg update.keyAccount)
[[ -n "$ACCOUNT" ]] || { echo "Set update.keyAccount in config.json first, e.g. the bundle id." >&2; exit 1; }
SPARKLE=$(sparkle_dir)
"$SPARKLE/bin/generate_keys" --account "$ACCOUNT"
echo
echo "Put the public key above in config.json as update.publicKey."
