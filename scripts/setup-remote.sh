#!/usr/bin/env bash
# Print or apply free remote-access setup for Sunrise (Tailscale, playit.gg, Cloudflare Tunnel).
set -euo pipefail

MODE="${1:-}"
if [[ -z "$MODE" || "$MODE" == "-h" || "$MODE" == "--help" ]]; then
  cat <<'EOF'
Usage: scripts/setup-remote.sh <tailscale|playit|cloudflare> [options]

Options:
  --panel-port PORT   Local sunrise-panel port (default: 8130)
  --mc-port PORT      Local Minecraft port (default: 25565)
  --run               Apply non-interactive config (Tailscale Serve); otherwise print steps
EOF
  exit 0
fi
shift || true

PANEL_PORT=8130
MC_PORT=25565
RUN=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --panel-port)
      [[ $# -ge 2 ]] || { echo "error: --panel-port requires a value" >&2; exit 2; }
      PANEL_PORT="$2"
      shift 2
      ;;
    --mc-port)
      [[ $# -ge 2 ]] || { echo "error: --mc-port requires a value" >&2; exit 2; }
      MC_PORT="$2"
      shift 2
      ;;
    --run)
      RUN=1
      shift
      ;;
    *)
      echo "error: unknown option: $1" >&2
      exit 2
      ;;
  esac
done

case "$MODE" in
  tailscale)
    echo "==> Tailscale (private tailnet access, free plan)"
    echo "1. Install Tailscale: https://tailscale.com/download  (curl -fsSL https://tailscale.com/install.sh | sh)"
    echo "2. Join your tailnet:  sudo tailscale up"
    echo "3. Expose the loopback-only panel to your tailnet:  sudo tailscale serve --bg $PANEL_PORT"
    echo "4. Players join your Tailscale hostname/IP on TCP $MC_PORT (or use tailscale funnel only for public hosting)."
    if [[ "$RUN" -eq 1 ]]; then
      command -v tailscale >/dev/null 2>&1 || { echo "error: tailscale not installed" >&2; exit 127; }
      if [[ "$(id -u)" -eq 0 ]]; then
        tailscale serve --bg "$PANEL_PORT"
      elif command -v sudo >/dev/null 2>&1 && sudo -n true 2>/dev/null; then
        sudo tailscale serve --bg "$PANEL_PORT"
      else
        echo "Tailscale Serve needs root; run: sudo tailscale serve --bg $PANEL_PORT" >&2
        exit 1
      fi
    fi
    ;;
  playit)
    echo "==> playit.gg (free public UDP/TCP tunnel for Minecraft)"
    echo "1. Install playit from https://playit.gg/downloads (or your distro package)."
    echo "2. Run:  playit setup   (complete browser login, then create a Minecraft Java tunnel)"
    echo "3. Point the tunnel at 127.0.0.1:$MC_PORT . playit prints the public address to share."
    echo "4. Keep playit running:  playit"
    ;;
  cloudflare)
    echo "==> Cloudflare Tunnel (free cloudflared, bring your own domain)"
    echo "1. Install cloudflared: https://developers.cloudflare.com/cloudflare-one/connections/connect-networks/downloads/"
    echo "2. Authenticate:  cloudflared tunnel login"
    echo "3. Create a named tunnel:  cloudflared tunnel create sunrise"
    echo "4. Add ingress routes to config.yml:"
    cat <<EOF
   tunnel: sunrise
   ingress:
     - hostname: mc.example.com
       service: tcp://127.0.0.1:$MC_PORT
     - hostname: panel.example.com
       service: http://127.0.0.1:$PANEL_PORT
     - service: http_status:404
EOF
    echo "5. Route DNS and run:  cloudflared tunnel route dns sunrise mc.example.com"
    echo "   cloudflared tunnel run sunrise"
    echo "   Note: Minecraft clients need Cloudflare WARP/Zero Trust TCP access; panel stays behind Cloudflare Access."
    ;;
  *)
    echo "error: mode must be tailscale, playit or cloudflare" >&2
    exit 2
    ;;
esac
