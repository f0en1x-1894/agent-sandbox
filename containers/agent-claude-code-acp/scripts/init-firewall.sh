#!/bin/bash
# init-firewall.sh — restrict container networking
# Run as root during container init.
# Blocks all outbound except what the orchestrator explicitly allows.

set -euo pipefail

POLICY="${1:-allow-acp}"

case "$POLICY" in
    allow-acp)
        # Default: allow outbound to host ACP + LLM API only
        # In Docker, host is reachable via the default gateway
        HOST_IP=$(ip route | awk '/default/ {print $3}')

        iptables -P INPUT DROP
        iptables -P FORWARD DROP
        iptables -P OUTPUT DROP

        # Allow loopback
        iptables -A INPUT  -i lo -j ACCEPT
        iptables -A OUTPUT -o lo -j ACCEPT

        # Allow established inbound
        iptables -A INPUT -m state --state ESTABLISHED,RELATED -j ACCEPT

        # Allow inbound from host to ACP WebSocket port
        iptables -A INPUT -s "$HOST_IP" -p tcp --dport 8080 -j ACCEPT

        # Allow outbound to host (ACP communication)
        iptables -A OUTPUT -d "$HOST_IP" -j ACCEPT

        # Allow outbound HTTPS (LLM API calls)
        iptables -A OUTPUT -p tcp --dport 443 -j ACCEPT

        # Allow DNS (needed for some setups)
        iptables -A OUTPUT -p udp --dport 53 -j ACCEPT
        iptables -A OUTPUT -p tcp --dport 53 -j ACCEPT
        ;;

    allow-all)
        iptables -P INPUT ACCEPT
        iptables -P FORWARD ACCEPT
        iptables -P OUTPUT ACCEPT
        ;;

    deny-all)
        iptables -P INPUT DROP
        iptables -P FORWARD DROP
        iptables -P OUTPUT DROP
        iptables -A INPUT  -i lo -j ACCEPT
        iptables -A OUTPUT -o lo -j ACCEPT
        iptables -A INPUT -m state --state ESTABLISHED,RELATED -j ACCEPT
        ;;
esac

echo "[firewall] policy=$POLICY applied"
