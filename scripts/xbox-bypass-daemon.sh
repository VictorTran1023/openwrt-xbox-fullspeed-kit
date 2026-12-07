#!/bin/sh
# Self-healing nftables daemon for OpenWrt (fw4 + optional ShellCrash & NetEase UU coexistence)
# Config file: /etc/xbox-bypass.conf
# Part of: https://github.com/VictorTran1023/openwrt-xbox-fullspeed-kit

CONF="/etc/xbox-bypass.conf"
[ -f "$CONF" ] && . "$CONF"

XBOX_IP="${XBOX_IP:-}"
FAKEIP_CIDR="${FAKEIP_CIDR:-198.18.0.0/15}"
ENABLE_QUIC_REJECT="${ENABLE_QUIC_REJECT:-1}"
ENABLE_UU_COEXIST="${ENABLE_UU_COEXIST:-1}"

sync_rules() {
    # 1. Self-heal standalone inet xbox_redir table (survives boot / nft flush)
    if [ -f /etc/xbox_redir.nft ] && ! nft list table inet xbox_redir >/dev/null 2>&1; then
        nft -f /etc/xbox_redir.nft 2>/dev/null || true
    fi

    # 2. Optional ShellCrash (inet shellcrash) coexistence rules
    nft list table inet shellcrash >/dev/null 2>&1 || return 0

    if nft list chain inet shellcrash prerouting >/dev/null 2>&1; then
        # Bypass all non-FakeIP traffic from Xbox directly at kernel layer (0 proxy CPU/RAM/traffic)
        if [ -n "$XBOX_IP" ] && ! nft list chain inet shellcrash prerouting | grep -q 'comment "xbox_direct_bypass"'; then
            nft "insert rule inet shellcrash prerouting ip saddr $XBOX_IP ip daddr != $FAKEIP_CIDR return comment \"xbox_direct_bypass\"" 2>/dev/null || true
        fi
        # Instant ICMP Port Unreachable for FakeIP QUIC (UDP 443/8443) -> 0ms TCP fallback
        if [ "$ENABLE_QUIC_REJECT" = "1" ] && ! nft list chain inet shellcrash prerouting | grep -q 'comment "quic_fast_reject"'; then
            nft "insert rule inet shellcrash prerouting ip daddr $FAKEIP_CIDR udp dport { 443, 8443 } reject comment \"quic_fast_reject\"" 2>/dev/null || true
        fi
    fi

    # 3. Optional NetEase UU Router Plugin dynamic full bypass (detects ip rule lookup 163/179)
    if [ "$ENABLE_UU_COEXIST" = "1" ]; then
        uu_ips="$(ip rule show 2>/dev/null | awk '/lookup (163|179)/{for(i=1;i<=NF;i++) if($i=="from" && $(i+1)!="all") {sub(/\/32$/,"",$(i+1)); print $(i+1)}}' | sort -u)"
        for chn in prerouting_dns prerouting; do
            nft list chain inet shellcrash "$chn" >/dev/null 2>&1 || continue

            nft -a list chain inet shellcrash "$chn" 2>/dev/null | awk '/comment "uu_bypass"/{
                ip=""; h="";
                for(i=1;i<=NF;i++){
                    if($i=="saddr") ip=$(i+1);
                    if($i=="handle") h=$(i+1);
                }
                if(ip!="" && h!="") print ip, h;
            }' | while read -r cur_ip cur_h; do
                if ! printf '%s\n' "$uu_ips" | grep -qx "$cur_ip"; then
                    nft delete rule inet shellcrash "$chn" handle "$cur_h" 2>/dev/null || true
                fi
            done

            for ip in $uu_ips; do
                if ! nft list chain inet shellcrash "$chn" 2>/dev/null | grep -F "ip saddr $ip " | grep -q 'comment "uu_bypass"'; then
                    nft "insert rule inet shellcrash $chn ip saddr $ip return comment \"uu_bypass\"" 2>/dev/null || true
                fi
            done
        done
    fi
}

while true; do
    sync_rules
    sleep 3
done
