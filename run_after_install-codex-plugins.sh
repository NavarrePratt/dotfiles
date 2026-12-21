#!/usr/bin/env bash
# Idempotently install Codex plugins that are enabled in the managed config.
#
# Marketplace checkouts and plugin packages are runtime caches, so chezmoi
# manages the desired config and uses the Codex CLI to materialize the files.

set -euo pipefail

MARKETPLACE_NAME="coreweave-agent-plugins-internal"
MARKETPLACE_SOURCE="coreweave/agent-plugins-internal"
PLUGIN_ID="kynes-guide@${MARKETPLACE_NAME}"

# On first apply, chezmoi writes the config before Codex has a checkout.
# Codex cannot list marketplaces until the local manifest exists.
if ! codex plugin marketplace list --json 2>/dev/null |
  jq -e --arg name "$MARKETPLACE_NAME" 'any(.marketplaces[]; .name == $name)' >/dev/null; then
  codex plugin marketplace add "${MARKETPLACE_SOURCE}" --ref main
fi

if ! codex plugin list --marketplace "${MARKETPLACE_NAME}" --json |
  jq -e --arg id "$PLUGIN_ID" 'any(.installed[]; .pluginId == $id)' >/dev/null; then
  codex plugin add "${PLUGIN_ID}"
fi
