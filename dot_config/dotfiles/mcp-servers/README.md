# Centralized MCP Servers

Slack uses local Docker Compose services for Claude and OpenCode.

## Quick Start

```bash
cd ~/.config/dotfiles/mcp-servers
cp .env.example .env   # Fill in Slack tokens
docker compose up -d
```

## Management

```bash
docker compose up -d                          # Start
docker compose down                           # Stop
docker compose ps                             # Check status
docker compose logs -f slack-mcp              # Tail logs
docker compose logs -f slack-mcp-http         # Tail OpenCode HTTP logs
docker compose pull && docker compose up -d   # Update images
```

## Token Rotation

1. Update the token values in `.env`.
2. Run `docker compose up -d --force-recreate slack-mcp slack-mcp-http` to load the new values.
3. If `SLACK_MCP_API_KEY` changed, remove the Claude MCP entry with `claude mcp remove --scope user slack`.
   Re-add the entry with the new bearer token. Update `SLACK_MCP_API_KEY` in the shell that launches OpenCode.

## Troubleshooting

| Symptom | Check |
|---------|-------|
| Connection refused | `docker compose ps` - verify the relevant container is running and port is bound |
| Auth errors (401) | Verify that `SLACK_MCP_API_KEY` in `.env` matches the Claude MCP `Authorization` header and the OpenCode shell environment. |
| Blank responses | `docker compose logs -f slack-mcp` - look for upstream API errors |
| Cache stale | Remove contents of `data/slack/`, then `docker compose restart slack-mcp slack-mcp-http` |

## Rollback

To stop the shared local Slack MCP services:

```bash
claude mcp remove --scope user slack
docker compose down
```

## Architecture

- **Slack for Claude**: local SSE on `127.0.0.1:3001/sse`, bearer token auth via `SLACK_MCP_API_KEY`, bound to loopback only
- **Slack for OpenCode**: local streamable HTTP on `127.0.0.1:3003/mcp`, bearer token auth via `SLACK_MCP_API_KEY`, bound to loopback only
- **Grafana/Observability**: remote MCP server (no local container, requires VPN)
