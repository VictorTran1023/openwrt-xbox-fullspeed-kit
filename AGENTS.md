# AI Agent Deployment & Engineering Guide (`AGENTS.md`)

本文件为 **AI Coding / Ops Agents**（如 Claude Code、Codex、Cursor、Antigravity、Gemini CLI、OpenCode 等）提供操作本仓库及为用户部署路由器/客户端的标准化护栏。

---

## 1. Repository Map

- `install.sh` — 通用 OpenWrt 一键安装/卸载脚本（自动识别 `apk` 与 `opkg`，创建 `.254` VIP、`lighttpd :8088` 四通道 `HTTP 302`、`SmartDNS` 规则、`nftables` 转发与可选 `ShellCrash` 旁路）。
- `scripts/xbox-mode` — 一键切换 `cn`（四通道回国服 302）与 `global`（海外直连兜底）。
- `scripts/xbox-bypass-daemon.sh` — 守护进程：自愈 `inet xbox_redir`、`inet quic_guard`、`xbox_direct_bypass` 与网易 UU 插件动态避让。
- `examples/singbox-shellcrash/` — `ShellCrash` / `sing-box 1.12+` Mix 模板（`dns.xbox-example.json`、`route.xbox-example.json`）。
- `examples/clash-mihomo/xbox-rules-example.yaml` — `Clash` / `Mihomo` / `OpenClash` / `Nikki` 分流与 `fake-ip-filter` 模板。
- `examples/domains/` — 客户端无关纯域名清单：
  - `xbox-download-direct.list`（大流量下载、传递优化地理调度、远程串流与联机直连）
  - `xbox-auth-and-services-proxy.list`（商店封面 + 核心登录鉴权与主页服务代理）
  - `xbox-mobile-app-extra-proxy.list`（主机/PC/手机三端统一：云存档、成就战绩、RTA 推送与 PlayFab 游戏后端）

---

## 2. Mandatory 4-Step Deployment Workflow

When a user asks you to deploy or adapt this kit on their OpenWrt router or local proxy client, **ALWAYS follow these 4 steps in order**:

### Step 1: Read-Only Inspection First
Inspect the target environment **without modifying any files**:
- OpenWrt release & package manager (`apk` vs `opkg`);
- LAN subnet & DHCP pool (`/etc/config/network`, `/etc/config/dhcp`) — verify `<LAN>.254` is outside the DHCP pool and unused;
- DNS architecture (`SmartDNS` vs `dnsmasq`) and ports;
- Proxy core (`ShellCrash`/`sing-box`, `OpenClash`/`Nikki`/`Mihomo`, `HomeProxy`, or pure direct OpenWrt);
- Available RAM & `/overlay` flash space (`free`, `df -h`);
- Xbox console static LAN IP (if present) and whether NetEase UU router plugin is running (`ip rule` / `ps`).

### Step 2: Present Tailored Plan & Wait for Confirmation
Before writing or restarting anything, present to the user:
- Detected environment summary;
- Exact files to be created/modified and exact rule insertion order;
- Any potential conflicts (e.g., VIP IP change if LAN is not `.1`, or custom proxy group name);
- Explicit rollback command.
**Wait for the user's confirmation before executing writes.**

### Step 3: Safe Backup, Edit & Syntax Validation
- Back up every modified config file with a `.bak` suffix first (e.g. `route.json.bak`, `dns.json.bak`);
- Preserve all existing proxy providers, nodes, subscriptions, and unrelated rules — **never print or leak secrets/subscription URLs**;
- Validate JSON (`jq empty` or `python3 -m json.tool`) / YAML / shell syntax before restarting services;
- Keep LF (`\n`) line endings in all scripts and configs.

### Step 4: Post-Deploy Automated Verification
Verify after deployment:
1. 4-channel `HTTP 302` (`xvcf1`, `xvcf2`, `dlassets`, `dlassets2`) returns `HTTP/1.1 302 Found` pointing to the matching `.xboxlive.cn` target;
2. OpenWrt LuCI `:80` remains intact (`http://<router-ip>/`);
3. DNS resolution (`dig` / `nslookup` against router): download domains return VIP/domestic CDN (NOT FakeIP), while configured cover/auth domains return FakeIP (`198.18.0.0/15`);
4. Firewall tables (`fw4`, `xbox_redir`, `quic_guard` / `shellcrash` if applicable) and `xbox-mode status` are healthy.

---

## 3. Critical Engineering Guardrails

1. **Low-RAM Routers (256 MB RAM)**: Do **NOT** spawn heavy second core subcommands (e.g. `CrashCore merge` or `rule-set decompile`) on the router while the core daemon is running.
2. **`sing-box` DNS Isolation**: Always keep `"independent_cache": true` in `dns.json` so Xbox console and phones/PCs never poison each other's DNS cache.
3. **Strict Rule Precedence**:
   - Proxy rules for cover/catalog (`images-eds*`, `store-images*`, `catalog.gamepass.com`) and auth/service domains (`sisu.xboxlive.com`, `auth.xboxlive.com`, `accounts.xboxlive.com`, `xboxservices.com`, `login.live.com`, etc.) **MUST** appear **before** `xboxlive.com -> DIRECT` and any `.*\.*\.xboxlive\.com` direct regex.
   - Console (`192.168.x.80/32`) rules **MUST** appear before global rules, and **MUST NOT** include `streaming.xboxlive.com` (Remote Play) or download CDNs.
4. **Never Proxy Bulk Downloads or Store Geo-Dispatch**: `assets1/2.xboxlive.com`, `xvcf1/2.xboxlive.com`, `d1/2.xboxlive.com`, `dlassets1/2.xboxlive.com`, `dlassets-ssl.xboxlive.com`, `*.xboxlive.cn`, SRV CDNs, `delivery.mp.microsoft.com`, and `dsp.mp.microsoft.com` (`geo`/`geover`/`cp*`/`kv*`/`array*.prod.do.dsp.mp.microsoft.com`) must stay `DIRECT` / `HTTP 302`. Putting `dsp.mp.microsoft.com` into proxy causes Windows Delivery Optimization to dispatch overseas raw HTTP IPs instead of domestic ISP CDNs. (`fe3cr.delivery.mp.microsoft.com` / `fe2cr.update.microsoft.com` use Microsoft's internal Windows Update Root CA—normal `403/404` under `curl -k`—and must stay `DIRECT`.)
5. **Three-End Unified Cloud Saves & Remote Play**: Keep `titlestorage.xboxlive.com`, `achievements.xboxlive.com`, `userstats.xboxlive.com`, `playfabapi.com`, and `microsoftcasualgames.com` in proxy together with auth domains across Console/PC/Mobile so cloud-save tokens and storage never split exit IPs; keep `streaming.xboxlive.com`, `xccs.xboxlive.com`, `sessiondirectory.xboxlive.com`, and `ipv6.microsoft.com` on `DIRECT`.
6. **`sing-box` / `ShellCrash` Selector Persistence**: Enable `"cache_file": { "enabled": true, "path": "/tmp/ShellCrash/cache.db", "store_fakeip": false }` in `experimental.json` so periodic provider hot-reloads never reset manual node selection; restart via `/etc/ShellCrash/start.sh` and **never** put dynamic provider node tags into static `selector.default`.
