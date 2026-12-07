#!/bin/sh
# OpenWrt Xbox Full-Speed Download & Split-Tunneling Kit Installer
# Repo: https://github.com/VictorTran1023/openwrt-xbox-fullspeed-kit
# Inspired by: https://github.com/skydevil88/XboxDownload
# License: MIT
#
# Usage:
#   sh install.sh                          # Auto-detect LAN VIP (.254), install 302 redirector
#   XBOX_IP=192.168.1.80 sh install.sh     # Also enable kernel-level non-FakeIP bypass for Xbox
#   VIP_IP=192.168.1.254 REDIR_PORT=8088 sh install.sh
#   sh install.sh --uninstall              # Clean rollback

set -e

REDIR_PORT="${REDIR_PORT:-8088}"
XBOX_IP="${XBOX_IP:-}"
VIP_IP="${VIP_IP:-}"
CN2_IP="${CN2_IP:-}"
FAKEIP_CIDR="${FAKEIP_CIDR:-198.18.0.0/15}"
SMARTDNS_CUSTOM="/etc/smartdns/custom.conf"
LIGHTTPD_CONF="/etc/lighttpd/lighttpd.conf"
NFT_FILE="/etc/xbox_redir.nft"

log() {
    printf '>>> %s\n' "$*"
}

warn() {
    printf '!!! [WARN] %s\n' "$*" >&2
}

die() {
    printf '!!! [ERROR] %s\n' "$*" >&2
    exit 1
}

detect_lan_prefix() {
    lan_cidr="$(uci -q get network.lan.ipaddr | awk '{print $1}')"
    lan_ip="${lan_cidr%%/*}"
    [ -n "$lan_ip" ] || return 1
    printf '%s' "$lan_ip" | awk -F. 'NF==4{printf "%s.%s.%s", $1, $2, $3}'
}

detect_cn2_ip() {
    # dlassets2.xboxlive.cn occasionally resolves to an overseas Akamai edge node.
    # Try resolving dlassets.xboxlive.cn to pick a clean local domestic CDN IPv4.
    if [ -n "$CN2_IP" ]; then
        printf '%s' "$CN2_IP"
        return 0
    fi
    resolved="$(nslookup dlassets.xboxlive.cn 223.5.5.5 2>/dev/null | awk '/^Address( 1)?: /{ip=$NF} END{print ip}' | grep -E '^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$' || true)"
    case "$resolved" in
        ""|127.*|198.18.*|192.168.*|10.*) return 1 ;;
        *) printf '%s' "$resolved" ;;
    esac
}

pkg_install() {
    if command -v apk >/dev/null 2>&1; then
        log "Detected OpenWrt apk package manager (25.12+)."
        apk add "$@" || {
            apk update
            apk add "$@"
        }
    elif command -v opkg >/dev/null 2>&1; then
        log "Detected OpenWrt opkg package manager (22.03-24.10)."
        opkg update
        opkg install "$@"
    else
        die "Neither apk nor opkg found. Are you running this on OpenWrt?"
    fi
}

do_uninstall() {
    log "Uninstalling openwrt-xbox-fullspeed-kit..."

    if [ -x /etc/init.d/xbox-bypass ]; then
        /etc/init.d/xbox-bypass stop 2>/dev/null || true
        /etc/init.d/xbox-bypass disable 2>/dev/null || true
    fi
    rm -f /etc/init.d/xbox-bypass /usr/sbin/xbox-bypass-daemon.sh /usr/sbin/xbox-mode /etc/xbox-bypass.conf

    nft delete table inet xbox_redir 2>/dev/null || true
    rm -f "$NFT_FILE"

    if uci -q get network.xbox_vip >/dev/null 2>&1; then
        ifdown xbox_vip 2>/dev/null || true
        uci delete network.xbox_vip
        uci commit network
        log "Removed UCI alias interface network.xbox_vip."
    fi

    if [ -f "${LIGHTTPD_CONF}.xboxkit.orig" ]; then
        mv -f "${LIGHTTPD_CONF}.xboxkit.orig" "$LIGHTTPD_CONF"
        /etc/init.d/lighttpd restart 2>/dev/null || true
        log "Restored original ${LIGHTTPD_CONF}."
    else
        /etc/init.d/lighttpd stop 2>/dev/null || true
        /etc/init.d/lighttpd disable 2>/dev/null || true
    fi

    if [ -f "$SMARTDNS_CUSTOM" ]; then
        sed -i '/# BEGIN XBOX_CN_REDIRECT/,/# END XBOX_CN_REDIRECT/d' "$SMARTDNS_CUSTOM"
        rm -f /tmp/smartdns.cache
        /etc/init.d/smartdns restart 2>/dev/null || true
        /etc/init.d/dnsmasq restart 2>/dev/null || true
        log "Removed SmartDNS Xbox redirect block."
    fi

    log "Uninstall completed cleanly. (lighttpd package left installed; remove manually if desired.)"
    exit 0
}

[ "${1:-}" = "--uninstall" ] && do_uninstall

command -v uci >/dev/null 2>&1 || die "uci not found. Run this script on an OpenWrt router."
command -v nft >/dev/null 2>&1 || die "nft (nftables/fw4) not found. OpenWrt 22.03+ with fw4 is required."

if [ -z "$VIP_IP" ]; then
    prefix="$(detect_lan_prefix)" || die "Failed to auto-detect LAN subnet. Pass VIP_IP=<ip> explicitly."
    VIP_IP="${prefix}.254"
fi

log "Configuration:"
log "  VIP_IP      = ${VIP_IP} (dedicated alias on @lan; LuCI port 80 untouched)"
log "  REDIR_PORT  = ${REDIR_PORT}"
log "  XBOX_IP     = ${XBOX_IP:-<not set; set XBOX_IP to enable ShellCrash bypass>}"
log "  FAKEIP_CIDR = ${FAKEIP_CIDR}"

log "[1/6] Installing lighttpd + lighttpd-mod-redirect..."
pkg_install lighttpd lighttpd-mod-redirect

log "[2/6] Configuring dedicated LAN alias VIP ${VIP_IP}/32..."
uci set network.xbox_vip=interface
uci set network.xbox_vip.proto='static'
uci set network.xbox_vip.device='@lan'
uci set network.xbox_vip.ipaddr="${VIP_IP}/32"
uci commit network
ifup xbox_vip
sleep 1

log "[3/6] Writing lighttpd 4-channel HTTP 302 redirector on port ${REDIR_PORT}..."
if [ -f "$LIGHTTPD_CONF" ] && [ ! -f "${LIGHTTPD_CONF}.xboxkit.orig" ]; then
    cp "$LIGHTTPD_CONF" "${LIGHTTPD_CONF}.xboxkit.orig"
fi

cat <<EOF > "$LIGHTTPD_CONF"
# Managed by openwrt-xbox-fullspeed-kit
# 4-target mapping aligned with skydevil88/XboxDownload (TcpConnectionListener.cs)
server.modules = (
    "mod_redirect"
)

server.document-root = "/www"
server.port = ${REDIR_PORT}
server.pid-file = "/var/run/lighttpd.pid"

url.redirect-code = 302

# Channel 1 (Foreground primary downloads) -> assets1.xboxlive.cn
\$HTTP["host"] =~ "^(assets1|d1|xvcf1)\.xboxlive\.com\$" {
    url.redirect = ( "(.*)" => "http://assets1.xboxlive.cn\$1" )
}

# Channel 2 (Background/concurrent primary downloads) -> assets2.xboxlive.cn
\$HTTP["host"] =~ "^(assets2|d2|xvcf2)\.xboxlive\.com\$" {
    url.redirect = ( "(.*)" => "http://assets2.xboxlive.cn\$1" )
}

# Legacy Xbox One channel 1 -> dlassets.xboxlive.cn
\$HTTP["host"] =~ "^dlassets\.xboxlive\.com\$" {
    url.redirect = ( "(.*)" => "http://dlassets.xboxlive.cn\$1" )
}

# Legacy Xbox One channel 2 -> dlassets2.xboxlive.cn
\$HTTP["host"] =~ "^dlassets2\.xboxlive\.com\$" {
    url.redirect = ( "(.*)" => "http://dlassets2.xboxlive.cn\$1" )
}

# SRV international CDN targets (XboxDownload 2026-11-11 update + globalcdn.co) -> assets2.xboxlive.cn
\$HTTP["host"] =~ "^(5\.xb\.delivery\.microsoft\.com|fg\.microsoft\.map\.fastly\.net)\$" {
    url.redirect = ( "(.*)" => "http://assets2.xboxlive.cn\$1" )
}

\$HTTP["host"] =~ "^assets1\.xboxlive\.com\.edgesuite\.net\$" {
    url.redirect = ( "(.*)" => "http://assets2.xboxlive.cn\$1" )
}

\$HTTP["host"] =~ "^cl-glcb907925\.(gcdn|globalcdn)\.co\$" {
    url.redirect = ( "(.*)" => "http://assets2.xboxlive.cn\$1" )
}
EOF

lighttpd -tt -f "$LIGHTTPD_CONF"
/etc/init.d/lighttpd enable
/etc/init.d/lighttpd restart

log "[4/6] Writing nftables table inet xbox_redir..."
cat <<EOF > "$NFT_FILE"
table inet xbox_redir
flush table inet xbox_redir

table inet xbox_redir {
    chain prerouting {
        type nat hook prerouting priority dstnat - 5; policy accept;
        ip daddr ${VIP_IP} tcp dport 80 redirect to :${REDIR_PORT} comment "xbox_302_http"
    }
    chain input {
        type filter hook input priority filter - 5; policy accept;
        ip daddr ${VIP_IP} tcp dport ${REDIR_PORT} accept comment "xbox_302_accept"
        ip daddr ${VIP_IP} tcp dport 443 reject with tcp reset comment "xbox_443_rst"
    }
}
EOF
nft -f "$NFT_FILE"

log "[5/6] Configuring DNS redirect rules & xbox-mode helper..."
cn2_line="# (Optional) Pin dlassets2.xboxlive.cn to a local domestic CDN IP if it drifts overseas"
detected_cn2="$(detect_cn2_ip || true)"
if [ -n "$detected_cn2" ]; then
    cn2_line="address /dlassets2.xboxlive.cn/${detected_cn2}"
    log "  Pinned dlassets2.xboxlive.cn -> ${detected_cn2} (domestic CDN)"
fi

if [ -d /etc/smartdns ]; then
    touch "$SMARTDNS_CUSTOM"
    if [ ! -f "${SMARTDNS_CUSTOM}.xboxkit.bak" ]; then
        cp "$SMARTDNS_CUSTOM" "${SMARTDNS_CUSTOM}.xboxkit.bak"
    fi
    sed -i '/# BEGIN XBOX_CN_REDIRECT/,/# END XBOX_CN_REDIRECT/d' "$SMARTDNS_CUSTOM"
    cat <<EOF >> "$SMARTDNS_CUSTOM"
# BEGIN XBOX_CN_REDIRECT
# Managed by openwrt-xbox-fullspeed-kit (toggle with: xbox-mode cn|global|status)
${cn2_line}

# 4 Microsoft SRV scheduling domains -> domestic CDN
srv-record /assets-srvs.xboxlive.com/assets1.xboxlive.cn,80,0,1000
srv-record /assets-srvs-net.trafficmanager.net/assets1.xboxlive.cn,80,0,1000
srv-record /assets-srvs-apac.delivery.microsoft.com/assets1.xboxlive.cn,80,0,1000
srv-record /assets-srvs-na.delivery.microsoft.com/assets1.xboxlive.cn,80,0,1000

# 13 international & SRV download domains -> VIP ${VIP_IP} (HTTP 302 -> .cn)
address /assets1.xboxlive.com/${VIP_IP}
address /assets2.xboxlive.com/${VIP_IP}
address /d1.xboxlive.com/${VIP_IP}
address /d2.xboxlive.com/${VIP_IP}
address /xvcf1.xboxlive.com/${VIP_IP}
address /xvcf2.xboxlive.com/${VIP_IP}
address /dlassets.xboxlive.com/${VIP_IP}
address /dlassets2.xboxlive.com/${VIP_IP}
address /5.xb.delivery.microsoft.com/${VIP_IP}
address /assets1.xboxlive.com.edgesuite.net/${VIP_IP}
address /cl-glcb907925.gcdn.co/${VIP_IP}
address /cl-glcb907925.globalcdn.co/${VIP_IP}
address /fg.microsoft.map.fastly.net/${VIP_IP}
# END XBOX_CN_REDIRECT
EOF
    rm -f /tmp/smartdns.cache
    /etc/init.d/smartdns restart 2>/dev/null || true
    /etc/init.d/dnsmasq restart 2>/dev/null || true
else
    warn "/etc/smartdns not found. Add the 13 domains -> ${VIP_IP} in /etc/dnsmasq.conf or LuCI Network -> Hostnames."
    warn "See examples/smartdns-xbox.conf and README.md for dnsmasq syntax."
fi

cat <<'EOF' > /usr/sbin/xbox-mode
#!/bin/sh
# Switch Xbox download mode: cn (default 302 domestic CDN) | global (cold uncached game fallback) | status
CONF="/etc/smartdns/custom.conf"

[ -f "$CONF" ] || { echo "Error: $CONF not found."; exit 1; }

case "${1:-status}" in
  cn)
    sed -i '/# BEGIN XBOX_CN_REDIRECT/,/# END XBOX_CN_REDIRECT/s/^#\(address \|srv-record \)/\1/' "$CONF"
    rm -f /tmp/smartdns.cache
    /etc/init.d/smartdns restart 2>/dev/null || true
    /etc/init.d/dnsmasq restart 2>/dev/null || true
    echo "Xbox mode -> CN (4-channel HTTP 302 redirect to domestic .xboxlive.cn CDN)"
    ;;
  global)
    sed -i '/# BEGIN XBOX_CN_REDIRECT/,/# END XBOX_CN_REDIRECT/s/^\(address \|srv-record \)/#\1/' "$CONF"
    rm -f /tmp/smartdns.cache
    /etc/init.d/smartdns restart 2>/dev/null || true
    /etc/init.d/dnsmasq restart 2>/dev/null || true
    echo "Xbox mode -> GLOBAL (direct overseas CDN fallback for uncached games)"
    ;;
  status)
    if grep -q '^address /xvcf1\.xboxlive\.com/' "$CONF"; then
      echo "Current mode: cn (domestic 302 redirect active)"
    else
      echo "Current mode: global (overseas direct fallback active)"
    fi
    ;;
  *)
    echo "Usage: xbox-mode {cn|global|status}"
    exit 1
    ;;
esac
EOF
chmod +x /usr/sbin/xbox-mode

log "[6/6] Installing procd daemon (/etc/init.d/xbox-bypass) for VIP self-healing & proxy coexistence..."
cat <<EOF > /etc/xbox-bypass.conf
XBOX_IP="${XBOX_IP}"
FAKEIP_CIDR="${FAKEIP_CIDR}"
ENABLE_QUIC_REJECT="1"
ENABLE_UU_COEXIST="1"
EOF

cat <<'EOF' > /usr/sbin/xbox-bypass-daemon.sh
#!/bin/sh
# Self-healing nftables daemon for OpenWrt (fw4 + optional ShellCrash/UU coexistence)
CONF="/etc/xbox-bypass.conf"
[ -f "$CONF" ] && . "$CONF"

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
        if [ -n "$XBOX_IP" ] && ! nft list chain inet shellcrash prerouting | grep -q 'comment "xbox_direct_bypass"'; then
            nft "insert rule inet shellcrash prerouting ip saddr $XBOX_IP ip daddr != $FAKEIP_CIDR return comment \"xbox_direct_bypass\"" 2>/dev/null || true
        fi
        if [ "$ENABLE_QUIC_REJECT" = "1" ] && ! nft list chain inet shellcrash prerouting | grep -q 'comment "quic_fast_reject"'; then
            nft "insert rule inet shellcrash prerouting ip daddr $FAKEIP_CIDR udp dport { 443, 8443 } reject comment \"quic_fast_reject\"" 2>/dev/null || true
        fi
    fi

    # 3. Optional NetEase UU Router Plugin dynamic full bypass (ip rule lookup 163/179)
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
EOF
chmod +x /usr/sbin/xbox-bypass-daemon.sh

cat <<'EOF' > /etc/init.d/xbox-bypass
#!/bin/sh /etc/rc.common
START=99
STOP=10
USE_PROCD=1

start_service() {
    procd_open_instance
    procd_set_param command /bin/sh /usr/sbin/xbox-bypass-daemon.sh
    procd_set_param respawn
    procd_close_instance
}
EOF
chmod +x /etc/init.d/xbox-bypass
/etc/init.d/xbox-bypass enable
/etc/init.d/xbox-bypass restart

log "=== SELF-TEST (4 .cn REDIRECT CHANNELS) ==="
if command -v curl >/dev/null 2>&1; then
    for h in xvcf1.xboxlive.com xvcf2.xboxlive.com dlassets.xboxlive.com dlassets2.xboxlive.com 5.xb.delivery.microsoft.com; do
        loc="$(curl -sI -H "Host: $h" "http://127.0.0.1:${REDIR_PORT}/test" | grep -i '^Location:' | tr -d '\r')"
        printf '  %-30s -> %s\n' "$h" "$loc"
    done
else
    warn "curl not installed; test from a LAN PC: curl -I http://xvcf1.xboxlive.com/Z/routing/extraextralarge.txt"
fi

log "lighttpd PID : $(pidof lighttpd || echo MISSING)"
log "VIP on br-lan: $(ip -4 addr show dev br-lan | grep "${VIP_IP}" | awk '{print $2}' || echo MISSING)"
log "Done! If you run ShellCrash/sing-box, also apply examples/singbox-shellcrash/{dns,route}.xbox-example.json so cover art loads via proxy while downloads stay 100% direct."
