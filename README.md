<div align="center">

<img src="assets/banner.svg" alt="OpenWrt Xbox Full-Speed Kit Hero Banner" width="100%" />

<br />
<br />

[![CI](https://img.shields.io/github/actions/workflow/status/VictorTran1023/openwrt-xbox-fullspeed-kit/ci.yml?branch=main&style=flat-square&logo=githubactions&logoColor=white&label=CI%20Check)](https://github.com/VictorTran1023/openwrt-xbox-fullspeed-kit/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/VictorTran1023/openwrt-xbox-fullspeed-kit?style=flat-square&color=22c55e&label=Release)](https://github.com/VictorTran1023/openwrt-xbox-fullspeed-kit/releases)
[![OpenWrt](https://img.shields.io/badge/OpenWrt-22.03%20~%2025.12%2B%20(fw4)-00B5E2?style=flat-square&logo=openwrt&logoColor=white)](https://openwrt.org/)
[![Package](https://img.shields.io/badge/Package-apk%20%26%20opkg-0ea5e9?style=flat-square)](#quickstart)
[![License](https://img.shields.io/badge/License-MIT-3b82f6?style=flat-square)](LICENSE)

[![Inspired by XboxDownload](https://img.shields.io/badge/Inspired%20by-skydevil88%2FXboxDownload-107C10?style=flat-square&logo=xbox&logoColor=white)](https://github.com/skydevil88/XboxDownload)
[![RAM Footprint](https://img.shields.io/badge/RAM%20Footprint-%3C%201%20MB-8b5cf6?style=flat-square)](#compatibility)
[![Proxy Traffic](https://img.shields.io/badge/Proxy%20Traffic-0%20Bytes-16a34a?style=flat-square)](#compare)
[![GitHub Stars](https://img.shields.io/github/stars/VictorTran1023/openwrt-xbox-fullspeed-kit?style=flat-square&color=f59e0b&logo=github&label=Stars)](https://github.com/VictorTran1023/openwrt-xbox-fullspeed-kit/stargazers)

<h3>OpenWrt 与多端代理环境下的 Xbox 满速下载与全链路分流套件</h3>

<p>
  <sub>零改 LuCI 80 端口 · 四通道 <code>HTTP 302</code> 回国服 CDN · 登录鉴权零分裂 · 游戏库封面秒刷 · 256MB 小内存稳跑</sub>
</p>

<p>
  <a href="#compare"><b>实测对比</b></a> &nbsp;·&nbsp;
  <a href="#architecture"><b>核心架构图</b></a> &nbsp;·&nbsp;
  <a href="#compatibility"><b>优势与兼容矩阵</b></a> &nbsp;·&nbsp;
  <a href="#quickstart"><b>30 秒一键安装</b></a> &nbsp;·&nbsp;
  <a href="#domains"><b>全量域名速查</b></a> &nbsp;·&nbsp;
  <a href="#faq"><b>常见问题</b></a> &nbsp;·&nbsp;
  <a href="#credits"><b>共建与致谢</b></a>
</p>

</div>

---

本项目开源了一套通用化、可按需组合的 **Xbox（主机 / 手机 App / PC 微软商店 / XGP）全链路网络优化方案**：在 **OpenWrt（`nftables` / `fw4`）** 路由器上实现 **下载全天候满速且代理流量零损耗**，同时提供覆盖 **`sing-box` / `ShellCrash`、`Mihomo` / `Clash` / `OpenClash` / `Nikki` 及手机/PC 本地客户端** 的即用分流模板与通用域名清单。

核心域名体系与 `HTTP 302` 跳转思路**深度参考并致敬开源项目 [skydevil88/XboxDownload](https://github.com/skydevil88/XboxDownload)（Xbox下载助手）**。欢迎同好通过 [Issues](https://github.com/VictorTran1023/openwrt-xbox-fullspeed-kit/issues) 或 [Discussions](https://github.com/VictorTran1023/openwrt-xbox-fullspeed-kit/discussions) 分享各地运营商实测反馈与新域名！

<a id="compare"></a>

## 🎯 一、痛点与实测效果对比

<img src="assets/benchmark-compare.svg" alt="Before vs After Benchmark and 4-Channel HTTP 302 Terminal Self-Test" width="100%" />

<br />

在家里主路由开启透明代理（如 `ShellCrash` / `sing-box`）后，国内 Xbox 玩家常遇到四个互相打架的经典问题：

| 痛点 | 根本原因 | 本套件解法 |
| --- | --- | --- |
| **1. 外服商店下载龟速** | 切港/美/日/阿/土服或被判海外 IP 时，Xbox 请求 `.xboxlive.com` 与微软 SRV 调度域名，直连落到 `240~310 ms` 欧美节点 | `SmartDNS` + 独立内网 VIP（`.254`）+ `lighttpd` **四通道 `HTTP 302`** 精准重定向回国内 `.xboxlive.cn` 城域网 CDN |
| **2. 仅改 DNS / Hosts 无效** | 仅改 IP 时，Xbox 发出的 HTTP 请求头仍是 `Host: assets1.xboxlive.com`，国内 CDN 校验域名不匹配直接返回 `400 / 403` | 本地极简 `lighttpd` 返回标准 `302 Found` 与新的 `.cn` `Location`，让主机主动改用合规 `Host` 头直连下载 |
| **3. 烧爆代理流量 + 路由 OOM** | 50～150 GB 安装包灌入透明代理会瞬间耗光订阅流量；256MB 内存机型（如 MT7981B / AX3000T）极易触发看门狗重启 | 在 `nftables` 内核层加入 `xbox_direct_bypass`：非 FakeIP 流量**零字节经过代理内核**，内存与 CPU 几乎零负担 |
| **4. 媒体库封面一片蓝框** | 仅放行 YouTube / Netflix 走代理时，微软封面与目录服务器（如 `images-eds-ssl.xboxlive.com`）国内直连 TLS 握手超时 | 精准放行 **6 个小体量 HTTPS 封面/目录/宣传片域名**走 FakeIP 代理（单次仅几 MB），下载本体依然 **0 字节走代理** |
| **5. 登录异常 / 实时接口超时** | 把整个 `xboxlive.com` 一刀切直连后，`login.live.com` / `msauth.net` 走代理而 `sisu` / `*.auth.xboxlive.com` / `accounts` 走直连，导致会话出口 IP 分裂、TLS 握手慢，且 `rta.xboxlive.com` 直连易报 `i/o timeout` | **将“登录鉴权/主页小接口”与“游戏下载 CDN”彻底拆开**：仅把 KB～MB 级的认证与服务域纳入代理，联机与下载继续直连 |
| **6. PC 微软商店慢 / 云存档同步失败** | Windows 传递优化地理定位域（`*.do.dsp.mp.microsoft.com`）误走代理会被派发海外裸 IP 慢速下载；同时 Xbox 云存档（`titlestorage.xboxlive.com`）和 `playfabapi.com` 滞留直连或未加规则会导致出口 IP 分裂、同步失败 | 将 **`dsp.mp.microsoft.com` 与 `ipv6.microsoft.com` 锁定直连**恢复本地满速分发；同时在主机 / PC / 手机三端**统一把 `titlestorage`、`playfabapi` 及成就/社交小接口纳入代理**（保持 `streaming` 远程串流直连） |

> [!TIP]
> **没有装透明代理的「纯直连 OpenWrt 路由器」同样适用！** 直接运行 `install.sh` 即可独立启用四通道 `HTTP 302` 回国服满速加速，无需任何代理组件。

<a id="architecture"></a>

## 🗺️ 二、核心架构与数据流图

<img src="assets/comic-http302.jpg" alt="一图看懂：HTTP 302 如何让 Xbox 下载跑满宽带" width="100%" />

<br />
<br />

<img src="assets/comic-smart-routing.jpg" alt="一图看懂：大货车直连 · 小包裹走代理（精准分流）" width="100%" />

> 以上两张漫画简笔画概括核心原理；如需查看完整端口、DNS 与防火墙链路，可对照下方专业架构图：

```mermaid
flowchart TD
    Xbox["🎮 Xbox 主机 / PC 微软商店"] --> DNS["🧭 路由器 DNS (sing-box Mix + SmartDNS :6053)"]

    DNS -->|"13 个国际/SRV 下载域名"| VIP["📌 独立内网 VIP (.254/32)"]
    DNS -->|"国内 .cn / delivery.mp 域名"| CNIP["🌐 本地运营商 CDN IP"]
    DNS -->|"封面 / 目录 / 登录鉴权 (可选) + 流媒体"| FakeIP["🔀 FakeIP (198.18.0.0/15)"]

    VIP -->|"HTTP :80"| NFT["⚡ nftables inet xbox_redir (:80 -> :8088)"]
    VIP -->|"HTTPS :443"| RST["🛑 秒回 TCP RST (不撞 LuCI 证书)"]
    NFT --> Lighttpd["🪶 lighttpd :8088 (< 1 MB RAM)"]
    Lighttpd -->|"HTTP 302 四通道精准跳转"| Xbox

    Xbox -->|"直连 .xboxlive.cn 下载本体"| Bypass["🚀 nftables xbox_direct_bypass 内核直通"]
    CNIP -.-> Bypass
    Bypass -->|"0 字节进代理 · 跑满宽带"| ISP["🏢 本地运营商城域网 CDN"]

    FakeIP -->|"HTTPS 封面 / 鉴权 / 流媒体"| Core["🛡️ sing-box / ShellCrash 代理节点"]
    FakeIP -->|"境外 UDP 443/8443 (QUIC)"| QR["⏱️ quic_fast_reject 秒回 ICMP 切 TCP"]

    UU["⚡ 网易 UU 路由器插件 (可选)"] -.->|"检测到 ip rule lookup 163/179"| UUB["🔄 3 秒内自动全绕过代理"]

    classDef xbox fill:#107C10,stroke:#4ade80,color:#ffffff,stroke-width:2px
    classDef vip fill:#0c4a6e,stroke:#38bdf8,color:#f0f9ff,stroke-width:1.5px
    classDef direct fill:#064e3b,stroke:#34d399,color:#ecfdf5,stroke-width:1.5px
    classDef proxy fill:#312e81,stroke:#818cf8,color:#eef2ff,stroke-width:1.5px
    classDef uu fill:#334155,stroke:#94a3b8,color:#f8fafc,stroke-width:1.5px

    class Xbox xbox
    class VIP,NFT,Lighttpd,RST vip
    class CNIP,Bypass,ISP direct
    class FakeIP,Core,QR proxy
    class DNS,UU,UUB uu
```

<a id="compatibility"></a>

## ✨ 三、5 大核心改进 & 环境兼容矩阵

### 相比传统 OpenWrt 教程的 5 点关键改进

<img src="assets/comic-vip-port80.jpg" alt="一图看懂：为什么不用改路由器 80 端口？（独立 .254 侧门）" width="100%" />

<br />
<br />

| 对比项 | 传统 Lighttpd / Nginx 教程 | 本套件方案 |
| --- | --- | --- |
| **管理后台端口** | 必须把 LuCI (`uhttpd`) 从 `80` 改到 `8080` 再反代 | **零改动！** 在 `@lan` 新建 `.254/32` 独立 VIP + `nftables` 仅转发 `VIP:80 -> :8088`，`http://<路由器IP>` 保持原 80 端口 |
| **`302` 重定向目标** | 所有 `.com` 全部硬塞给单一 `assets1.xboxlive.cn` | **严格对齐 `XboxDownload` C# 源码 (`TcpConnectionListener.cs`) 拆为 4 个目标**（`assets1` / `assets2` / `dlassets` / `dlassets2` 前后台分离） |
| **域名完整度** | 漏掉新版 SRV 域名与漂移修正 | 覆盖全部 **13 个**国际/SRV 域名（含 2026-11-11 SRV 更新 + 实测新 G-Core CNAME `cl-glcb907925.globalcdn.co`），并自动锁定 `dlassets2.xboxlive.cn` 国内 IP |
| **游戏库封面与商店** | 经常出现「完整的媒体柜」蓝框/灰图 | 精准放行 **6 个**小体量 HTTPS 封面/目录/预告片域名走代理（单次仅几 MB），下载本体依然 **0 字节走代理** |
| **小内存防崩与运维** | 无内核旁路、冷门 404 游戏需手工改配置 | 内核层 `xbox_direct_bypass` 零内存膨胀；内置 **`xbox-mode cn\|global`** 1 秒切海外兜底；支持 **网易 UU 路由器插件** 3 秒动态避让 |

### 场景与客户端兼容矩阵

| 环境 / 设备 | 支持状态 | 说明 |
| --- | :---: | --- |
| **OpenWrt `25.12+` (`fw4` / `apk`)** | ✅ 原生支持 | `install.sh` 自动识别新版 `apk` 包管理器（实测 Xiaomi AX3000T / MT7981B / `25.12.6`） |
| **OpenWrt `22.03` / `23.05` / `24.10` (`fw4` / `opkg`)** | ✅ 原生支持 | `install.sh` 自动回退 `opkg` 安装 `lighttpd` + `lighttpd-mod-redirect` |
| **纯直连 OpenWrt（无透明代理）** | ✅ 开箱即用 | 直接执行 `sh /tmp/install.sh`，无需配置 JSON 分流模板 |
| **`ShellCrash` + `sing-box 1.12+`** | ✅ 完整联动 | 传入 `XBOX_IP` 自动开启内核旁路 + QUIC 快速拒绝 + 提供开箱即用 Mix 模板 |
| **`Clash` / `Mihomo` / `OpenClash` / `Nikki`** | ✅ 提供模板 | 直接导入 [xbox-rules-example.yaml](examples/clash-mihomo/xbox-rules-example.yaml)（含 `fake-ip-filter` 与分层规则），可搭配本套件 `302` 加速 |
| **`HomeProxy` / `MosDNS` / 其他路由器方案** | 🟡 通用适配 | 直接复用 `install.sh` 的 VIP `302` 加速，并导入 [examples/domains/](examples/domains/) 纯域名清单 |
| **手机 / PC 本地代理客户端（`v2rayN` / `Shadowrocket` / `Surge` 等）** | ✅ 通用清单 | 无需 OpenWrt 路由器也可直接引用 [examples/domains/](examples/domains/)，优化手机/PC Xbox App 登录与商店加载 |
| **网易 UU 路由器插件共存** | ✅ 自动避让 | 守护进程每 3 秒检测 `ip rule lookup 163/179`，开启加速自动绕过代理，关闭自动恢复 |
| **Xbox Series X\|S / Xbox One / PC XGP** | ✅ 全部支持 | 路由器端统一生效，主机/PC 端 IP 与 DNS 保持「自动」即可 |
| **256MB RAM / 128MB Flash 小内存机型** | ✅ 轻量稳跑 | `lighttpd` 仅占 **~0.4 MB 闪存** 与 **< 1 MB 内存** |

<a id="quickstart"></a>

## 🚀 四、30 秒快速开始

### 按需组合：4 种常见使用场景对照

| 你的使用场景 | 需要部署的组件 | 核心效果 |
| --- | --- | --- |
| **场景 1：纯直连 OpenWrt 路由器（无代理）** | 仅运行 `install.sh` | 四通道 `HTTP 302` 回国服 CDN，外服商店也能跑满宽带 |
| **场景 2：透明代理 + 极简稳妥（主机登录全直连）** | `install.sh` + 仅放行 **6 个封面/目录域** | 零节点依赖、满速下载 + 媒体库封面秒刷 |
| **场景 3：透明代理 + 全链路优化（推荐）** | `install.sh` + 完整 `sing-box` / `Clash` 模板 | 在场景 2 基础上解决手机 App / 主机登录半直连分裂、`rta` 超时与主页卡片加载异常 |
| **场景 4：无软路由，仅优化手机 / PC Xbox App** | 导入 `examples/domains/` 或 `examples/clash-mihomo/` | 无需手机开全局代理，即可稳定登录、加载商店与实时状态 |

### 1. 🤖 让 AI Agent 帮你自动适配并部署（推荐，新手友好）

<img src="assets/comic-ai-agent.jpg" alt="一图看懂：AI Agent 安全部署 4 步曲" width="100%" />

<br />

如果你正在使用 **Claude Code、Codex、Cursor、Antigravity、Gemini CLI、OpenCode** 等支持终端 / SSH 的 AI Agent，可以不用自己手改网段和 JSON/YAML 规则——仓库已内置面向 Agent 的操作护栏 [`AGENTS.md`](AGENTS.md)，直接把下面的提示词复制发给你的 Agent 即可（把 `<ssh root@192.168.1.1>` 和 `<192.168.1.80>` 换成你自己的地址）：

```text
请帮我按开源项目 https://github.com/VictorTran1023/openwrt-xbox-fullspeed-kit 部署 Xbox 满速下载与分流优化，目标路由器为 <ssh root@192.168.1.1>（我的 Xbox 局域网 IP 为 <192.168.1.80>，如尚未固定请先帮我查 DHCP 列表）。

请先阅读仓库中的 README.md 与 AGENTS.md，并严格按以下 4 步执行：
1. 【只读体检】先只读检查我路由器的实际环境：OpenWrt 版本与包管理器（apk/opkg）、LAN 网段与 DHCP 池（确认 VIP 不冲突）、DNS 架构（SmartDNS/dnsmasq）、代理内核（ShellCrash/sing-box、OpenClash/Nikki/Mihomo、HomeProxy 或纯直连）、可用内存/闪存以及是否装有网易 UU 插件。
2. 【先出方案再动手】根据体检结果，列出针对我这台路由器的具体改动文件、规则插入顺序、注意事项和回滚命令，等我确认后再执行任何写入或重启操作。
3. 【安全部署】修改任何文件前先做 .bak 备份；保留我原有的代理节点、订阅链接和现有分流规则，严禁泄露私密信息；所有 JSON/YAML 配置校验语法无误后再重启对应服务。
4. 【自动验收】部署完成后自动验证：四通道 HTTP 302 跳转、LuCI 80 端口正常、封面/登录域分流符合预期、游戏下载域不走代理（0 流量损耗）以及防火墙/守护进程状态，并输出验收结果与一键回滚命令。
```

<details>
<summary><b>📱 仅使用手机 / PC 本地代理客户端（无 OpenWrt 路由器）？点此展开专用提示词</b></summary>

<br />

```text
请参考 https://github.com/VictorTran1023/openwrt-xbox-fullspeed-kit 仓库中的 examples/domains/ 与 examples/clash-mihomo/，帮我优化本地代理客户端（如 Clash Verge / Mihomo / v2rayN / Shadowrocket / Surge）的 Xbox 分流规则：
1. 先读取我当前的配置文件结构与代理策略组名（不要改动我的订阅和节点信息）；
2. 将游戏下载大流量域名保持直连，将封面/目录/登录鉴权及移动端轻量接口放到 xboxlive.com 直连规则之前走代理；
3. 先给我看修改差异（diff）和回滚方式，我确认后再写入并验证配置语法。
```

</details>

> [!TIP]
> **安全提示**：让 AI Agent 操作主路由前，请务必确认它**先执行只读体检并向你展示方案**，再授权写入；本仓库的所有脚本与模板均已开源，Agent 改前自动备份，随时可一键还原。

### 2. 手动一键安装（路由器 SSH 下执行）

```sh
# 下载一键安装脚本
wget -qO /tmp/install.sh https://raw.githubusercontent.com/VictorTran1023/openwrt-xbox-fullspeed-kit/main/install.sh

# 方式 A：纯直连 / 仅启用四通道 HTTP 302 加速（自动推导 LAN 网段 .254 为独立 VIP）
sh /tmp/install.sh

# 方式 B：若同时运行 ShellCrash (nftables)，传入 Xbox 静态 IP 开启内核级非 FakeIP 旁路
XBOX_IP=192.168.1.80 sh /tmp/install.sh
```

**可选环境变量一览：**

| 变量名 | 默认值 | 说明 |
| --- | --- | --- |
| `VIP_IP` | `<LAN网段>.254` | 自定义独立虚拟 IP（默认自动读取 `network.lan.ipaddr` 同网段 `.254`，请确保在 DHCP 池外） |
| `XBOX_IP` | *(空)* | 你的 Xbox 局域网静态 IP（设置后启用 `nftables` 内核直通旁路） |
| `REDIR_PORT` | `8088` | `lighttpd` 本地监听端口（对外通过 `nftables` 从 `VIP:80` 透明转发） |
| `CN2_IP` | *(自动探测)* | 手动指定 `dlassets2.xboxlive.cn` 的国内 CDN IP（默认自动查 `dlassets.xboxlive.cn` 获取） |
| `FAKEIP_CIDR` | `198.18.0.0/15` | 透明代理 FakeIP 网段，与 `sing-box` 配置保持一致 |

<details>
<summary><b>💡 未使用 SmartDNS？点击展开纯 <code>dnsmasq</code> 配置方式</b></summary>

<br />

如果你使用 OpenWrt 默认的 `dnsmasq`（未安装 `SmartDNS`），可将 [examples/smartdns-xbox.conf](examples/smartdns-xbox.conf) 中的 `address /域名/VIP` 转为 `dnsmasq` 格式写入 `/etc/dnsmasq.conf`（把 `192.168.1.254` 替换为你的实际 `VIP_IP`）：

```conf
address=/assets1.xboxlive.com/192.168.1.254
address=/assets2.xboxlive.com/192.168.1.254
address=/d1.xboxlive.com/192.168.1.254
address=/d2.xboxlive.com/192.168.1.254
address=/xvcf1.xboxlive.com/192.168.1.254
address=/xvcf2.xboxlive.com/192.168.1.254
address=/dlassets.xboxlive.com/192.168.1.254
address=/dlassets2.xboxlive.com/192.168.1.254
address=/5.xb.delivery.microsoft.com/192.168.1.254
address=/assets1.xboxlive.com.edgesuite.net/192.168.1.254
address=/cl-glcb907925.gcdn.co/192.168.1.254
address=/cl-glcb907925.globalcdn.co/192.168.1.254
address=/fg.microsoft.map.fastly.net/192.168.1.254
```

保存后执行 `/etc/init.d/dnsmasq restart` 即可生效。

</details>

### 3. 手动配置透明代理分流（支持 `sing-box` / `Clash` / 全客户端通用清单）

仓库已按不同代理内核提供开箱即用的脱敏模板与纯域名清单：

- **`ShellCrash` / `sing-box 1.12+`**：
  - 📄 [dns.xbox-example.json](examples/singbox-shellcrash/dns.xbox-example.json)（含 `HTTPS/SVCB` 拦截、Xbox 主机与手机/PC 分层 FakeIP 规则）
  - 📄 [route.xbox-example.json](examples/singbox-shellcrash/route.xbox-example.json)（登录/服务走代理，下载本体/Apple/OneDrive/BT 全直连）
  - 使用前只需替换 **2 处占位符**：将 `192.168.1.80/32` 替换为你 Xbox 的 DHCP 静态绑定 IP，将 `PROXY_GROUP` 替换为你的代理策略组名。
- **`Clash` / `Mihomo` / `OpenClash` / `Nikki` / `Stash`**：
  - 📄 [xbox-rules-example.yaml](examples/clash-mihomo/xbox-rules-example.yaml)（自带 `fake-ip-filter` 防误劫持与 4 段清晰分层规则，替换 `PROXY_GROUP` 即可）
- **通用纯域名清单（`HomeProxy` / `v2rayN` / `Shadowrocket` / `Surge` / `MosDNS` 等）**：
  - 📄 [xbox-download-direct.list](examples/domains/xbox-download-direct.list)（下载大流量强制直连列表）
  - 📄 [xbox-auth-and-services-proxy.list](examples/domains/xbox-auth-and-services-proxy.list)（封面 + 登录鉴权 + 主页核心服务，主机与手机/PC 通用）
  - 📄 [xbox-mobile-app-extra-proxy.list](examples/domains/xbox-mobile-app-extra-proxy.list)（手机/PC Xbox App 额外轻量接口，含 `rta.xboxlive.com`）

> [!IMPORTANT]
> 1. `sing-box` 的 `dns.json` 中**必须保留 `"independent_cache": true`**，避免跨设备 DNS 缓存污染（否则手机/PC 与 Xbox 主机查询同一域名时可能互相串走 FakeIP 或直连 IP）。
> 2. 建议**关闭公网 IPv6**（或仅对 Xbox 的 MAC 屏蔽 IPv6），防止设备优先走 IPv6 绕过 IPv4 DNS 与 `302` 劫持。
> 3. **不希望主机登录依赖代理节点？** 在模板中删掉 `192.168.1.80/32` 里的登录鉴权域，只保留 6 个封面/目录域即可。

### 4. 验收测试（在局域网 PC 上执行）

```sh
# 1) 验证 4 通道 HTTP 302 跳转（应返回 HTTP/1.1 302 Found 且 Location 指向对应 .cn）
curl -sI http://xvcf1.xboxlive.com/Z/routing/extraextralarge.txt | grep -iE "HTTP/|Location:"
curl -sI http://xvcf2.xboxlive.com/test | grep -iE "HTTP/|Location:"
curl -sI http://dlassets.xboxlive.com/test | grep -iE "HTTP/|Location:"
curl -sI http://dlassets2.xboxlive.com/test | grep -iE "HTTP/|Location:"

# 2) 验证 OpenWrt LuCI 管理后台 80 端口未被破坏
curl -sI http://192.168.1.1/ | head -n 1

# 3) 验证封面域名走 FakeIP (198.18.x.x) 代理（仅透明代理环境）
nslookup images-eds-ssl.xboxlive.com 192.168.1.1
```

**Xbox 主机端生效小贴士：**
- 若队列里已有正在下载的游戏，先点 **「暂停」等 5 秒再点「继续」**；
- 若「完整的媒体柜」仍显示旧蓝框缓存，在 **设置 → 常规 → 网络设置** 中点一次 **「离线 → 上线」**（或重启主机）即可刷新全部封面。

### 5. 日常运维与一键卸载

```sh
xbox-mode status    # 查看当前下载模式
xbox-mode global    # 遇到极少数国内 .cn 未缓存 (404) 的冷门老游戏时，1 秒切海外直连
xbox-mode cn        # 下完后 1 秒切回国内 .cn 四通道满速

# 彻底卸载并自动还原备份配置
sh /tmp/install.sh --uninstall
```

<a id="domains"></a>

## 📋 五、全量域名分类速查表

### 1. `HTTP 302` 重定向下载域名（13 个 → 4 个 `.cn` 目标）

| 源码分组 | 源域名 | `HTTP 302` 跳转目标 |
| --- | --- | --- |
| **主下载通道 1（前台）** | `assets1.xboxlive.com`、`xvcf1.xboxlive.com`、`d1.xboxlive.com` | `http://assets1.xboxlive.cn` |
| **主下载通道 2（后台/并发）** | `assets2.xboxlive.com`、`xvcf2.xboxlive.com`、`d2.xboxlive.com` | `http://assets2.xboxlive.cn` |
| **老游戏通道 1** | `dlassets.xboxlive.com` | `http://dlassets.xboxlive.cn` |
| **老游戏通道 2** | `dlassets2.xboxlive.com` | `http://dlassets2.xboxlive.cn` |
| **SRV 调度国际 CDN 组** | `5.xb.delivery.microsoft.com`、`assets1.xboxlive.com.edgesuite.net`、`cl-glcb907925.gcdn.co`、`cl-glcb907925.globalcdn.co`、`fg.microsoft.map.fastly.net` | `http://assets2.xboxlive.cn` |

### 2. 微软 SRV 调度查询域名（4 个）

- `assets-srvs.xboxlive.com`
- `assets-srvs-net.trafficmanager.net`
- `assets-srvs-apac.delivery.microsoft.com`
- `assets-srvs-na.delivery.microsoft.com`

### 3. 不做 `302`、直接走国内运营商 DNS 直连的下载与调度域名（11 个）

- **国服本体目标（6 个）**：`assets1.xboxlive.cn`、`assets2.xboxlive.cn`、`d1.xboxlive.cn`、`d2.xboxlive.cn`、`dlassets.xboxlive.cn`、`dlassets2.xboxlive.cn`
- **微软商店 App / 系统组件 / Windows 传递优化调度（5 个，目录结构与 `xboxlive.cn` 不同，切勿 302）**：
  - `dl.delivery.mp.microsoft.com`、`tlu.dl.delivery.mp.microsoft.com`、`1d.tlu.dl.delivery.mp.microsoft.com` *（在 `sing-box` 中写 `domain_suffix: "delivery.mp.microsoft.com"` 可一次覆盖所有数字分片前缀与 `fe3cr.delivery.mp.microsoft.com`）*
  - **`dsp.mp.microsoft.com`**：Windows 传递优化地理归属判定与机房调度（覆盖 `geo` / `geover` / `cp*` / `kv*` / `array*.prod.do.dsp.mp.microsoft.com`），**必须直连**，否则商店误走代理会被派发海外慢速裸 IP
  - **`ipv6.microsoft.com`**：Teredo / NAT IPv6 探测域（覆盖 `xbox.ipv6.microsoft.com`、`win1910.ipv6.microsoft.com`），保持直连

### 4. 商店封面 / 目录 / 宣传片域名（基础必选走代理，6 个）

| 域名 | 用途 | 流量体量 |
| --- | --- | :---: |
| `images-eds-ssl.xboxlive.com` / `images-eds.xboxlive.com` | 媒体库「已拥有游戏」封面 | 极小（仅图片） |
| `store-images.s-microsoft.com` / `store-images.microsoft.com` | 商店与 XGP 封面图 | 极小（仅图片） |
| `catalog.gamepass.com` | Game Pass 目录接口 | 极小（JSON） |
| `s7mbrstream.scene7.com` | 商店详情页游戏宣传片 | 较小（按需） |

### 5. 登录鉴权与主页 / 移动端服务域名（推荐走代理，均不含下载流量）

> 以下域名经实测抓包验证（手机 Xbox App 退出重登 + Xbox 主机清除备用 MAC 冷启动），**必须在分流规则中排在 `xboxlive.com -> DIRECT` 之前**，避免登录会话出口 IP 分裂与直连超时。

#### 5.1 核心登录鉴权与主页服务（16 个，主机 + 手机/PC 通用）

| 分类 | 域名（`domain_suffix`） | 说明 |
| --- | --- | --- |
| **Xbox 登录与鉴权** | `sisu.xboxlive.com`、`auth.xboxlive.com`、`accounts.xboxlive.com`、`xgrant.xboxlive.com`、`title.mgt.xboxlive.com` | 覆盖 `device`/`title`/`user`/`xsts.auth.xboxlive.com`，保证 Xbox 令牌签发与微软登录同出口 |
| **Xbox 主页与后台服务** | `xbox.com`、`xboxservices.com` | 覆盖主机与 App 主页卡片、服务配置及实验特性接口（`plaid`/`aqua`/`silver`/`bronze`/`cms-assets` 等） |
| **微软账号登录与风控 CDN** | `login.live.com`、`account.live.com`、`fpt.live.com`、`df.cfp.microsoft.com`、`msauth.net`、`msftauth.net`、`acctcdnmsftuswe2.azureedge.net`、`lgincdnmsftuswe2.azureedge.net`、`arkoselabs.com` | 显式锁定微软统一登录页、设备风控、人机验证与前端静态资源，免除二次 IP 判定延迟 |

#### 5.2 云存档、成就战绩、实时状态与 PlayFab 游戏后端（25 个，v1.3 起主机 + PC + 手机三端统一通用）

> 已移除 `streaming.xboxlive.com`（保留直连以保护局域网远程游玩），以下轻量接口可安全统一开启在 **Xbox 主机、PC 与手机端**：

- **官方云存档 / 成就 / 战绩 / 实验特性（8 个）**：`titlestorage.xboxlive.com`、`achievements.xboxlive.com`、`userstats.xboxlive.com`、`xflight.xboxlive.com`、`presence-heartbeat.xboxlive.com`、`clubhub.xboxlive.com`、`comments.xboxlive.com`、`eplists.xboxlive.com`
- **实时活动推送与好友 / 消息 / 通知轻量接口（14 个）**：`rta.xboxlive.com`（解决直连 `i/o timeout`）、`profile.xboxlive.com`、`privacy.xboxlive.com`、`peoplehub.xboxlive.com`、`titlehub.xboxlive.com`、`userpresence.xboxlive.com`、`usertitles.xboxlive.com`、`xblmessaging.xboxlive.com`、`chat.xboxlive.com`、`notificationinbox.xboxlive.com`、`notify.xboxlive.com`、`avty.xboxlive.com`、`mediahub.xboxlive.com`、`contentbuilder.xboxlive.com`
- **游戏云后端与微软休闲游戏（3 个）**：`microsoftcasualgames.com`、`microsoftcasualgames.bing.com`、`playfabapi.com`

<details>
<summary><b>🔍 附：Xbox 主机冷启动（清备用 MAC → 登录 → 主菜单）64 域实测分层参考</b></summary>

<br />

在应用核心规则且未开启第三方主机加速器的状态下，实测 Xbox 主机从清除备用 MAC 重启到登录进入主菜单共请求 **64 个唯一域名（0 报错）**；在 `v1.3` 三端统一模式中，其中的云存档/成就/社交/RTA 小接口亦同步并入代理，而 NAT、联机匹配、远程游玩与下载本体始终保持直连：

- **登录鉴权 + 主页卡片 + 封面（16 个，开机实测必走代理）**：
  - 设备与账号鉴权：`device.auth.xboxlive.com`、`title.mgt.xboxlive.com`、`title.auth.xboxlive.com`、`login.live.com`、`user.auth.xboxlive.com`、`xsts.auth.xboxlive.com`、`xgrant.xboxlive.com`、`accounts.xboxlive.com`
  - 主页服务与商店：`plaid.xboxservices.com`、`aqua.xboxservices.com`、`silver.xboxservices.com`、`contentaccess.exp.xboxservices.com`、`cms-assets.xboxservices.com`、`catalog.gamepass.com`、`images-eds-ssl.xboxlive.com`、`store-images.s-microsoft.com`
- **云存档 / 成就 / 好友 / 实时状态（`v1.3` 三端统一并入代理，轻量 JSON）**：
  - `titlestorage.xboxlive.com`、`achievements.xboxlive.com`、`userstats.xboxlive.com`、`xflight.xboxlive.com`、`clubhub.xboxlive.com`、`comments.xboxlive.com`、`eplists.xboxlive.com`、`peoplehub.xboxlive.com`、`titlehub.xboxlive.com`、`profile.xboxlive.com`、`privacy.xboxlive.com`、`userpresence.xboxlive.com`、`usertitles.xboxlive.com`、`xblmessaging.xboxlive.com`、`avty.xboxlive.com`、`mediahub.xboxlive.com`、`rta.xboxlive.com`、`notify.xboxlive.com`、`notificationinbox.xboxlive.com`
- **始终保持直连（NAT / 联机匹配 / 远程游玩 / 证书 / 更新 / 遥测）**：
  - **NAT 与连通检测**：`xbox.ipv6.microsoft.com`、`www.msftconnecttest.com`
  - **联机匹配房间**：`sessiondirectory.xboxlive.com`
  - **主机远程游玩（Remote Play）**：`streaming.xboxlive.com`、`xccs.xboxlive.com`
  - **证书校验**：`xkms.xboxlive.com`、`cert.mgt.xboxlive.com`、`ocsp.digicert.com`、`oneocsp.microsoft.com`、`status.geotrust.com`、`ctldl.windowsupdate.com`
  - **系统更新、数字授权与配件**：`update.xboxlive.com`、`tas02.sls.update.microsoft.com`、`tas02.cwsapp.update.microsoft.com`、`licensing.mp.microsoft.com`、`displaycatalog.mp.microsoft.com`、`collections.mp.microsoft.com`、`xbaccessories-bhf7bsbfgxdpbrg4.b02.azurefd.net`
  - **其余通知与遥测杂项**：`notifier.xboxlive.com`、`xnotify.xboxlive.com`、`client.wns.windows.com`、`settings-win.data.microsoft.com`、`v10/v20.events.data.microsoft.com`、`arc.msn.com`、`res.public.onecdn.static.microsoft`、`continuum.dds.microsoft.com`、`activity.windows.com`
  - *(注：主机开机还会查询一次 `discord.com`；如平时不在主机上使用 Discord 语音保持直连即可，有语音需求再将其加入主机白名单。)*

</details>

<a id="faq"></a>

## ❓ 六、常见问题排查 (FAQ)

<details>
<summary><b>Q1：开启 SQM (CAKE) 后下载速度略低于宽带峰值？</b></summary>

<br />

国内运营商宽带通常有 **15%～25%** 的签约下发余量（例如名义 200M 宽带实测物理峰值可达 240～250 Mbps）。建议按**实测物理速率的 90% 左右**微调 SQM 下行上限（例如 200M 宽带设为 `220000～225000 kbit/s`），即可兼顾主机满速显示与全屋满载不跳 ping。

</details>

<details>
<summary><b>Q2：极少数冷门老游戏提示「安装已停止」怎么办？</b></summary>

<br />

极少数冷门/早期游戏在国内 `.xboxlive.cn` CDN 上没有缓存，会返回 `404`。只需在路由器 SSH 执行：

```sh
xbox-mode global   # 临时切海外直连下载
xbox-mode cn       # 下完后 1 秒切回国内满速
```

</details>

<details>
<summary><b>Q3：为什么 <code>install.sh</code> 会自动锁定 <code>dlassets2.xboxlive.cn</code> 的 IP？</b></summary>

<br />

实测部分省市运营商 DNS 会把 `dlassets2.xboxlive.cn` 解析漂移到海外 Akamai 边缘 IP（而 `dlassets.xboxlive.cn` 正常返回本地城域网 CDN）。`install.sh` 会在安装时自动向 `223.5.5.5` 查询 `dlassets.xboxlive.cn` 的国内 IPv4 并锁定，也支持通过 `CN2_IP=<你的本地CDN_IP>` 手动指定。

</details>

<details>
<summary><b>Q4：示例模板里的个人版 OneDrive 为什么没有把 <code>onedrive.live.com</code> 放进直连？</b></summary>

<br />

模板已将 `1drv.com`、`storage.live.com`、`sharepoint.com` 等真实大文件传输域名设为直连；但部分地区运营商对 `onedrive.live.com` 网页登录入口存在 DNS 污染，**特意保留它走代理**，从而实现「网页秒开 + 大文件同步满速直连不耗代理流量」。

</details>

<details>
<summary><b>Q5：开启登录鉴权走代理后，节点怎么选？为什么过一段时间会自己变回自动测速？</b></summary>

<br />

1. **建议固定单地区稳定节点**：把 `PROXY_GROUP` 手动选定在单一低延迟稳定节点（而非频繁跨国自动测速切换），避免微软认证与云存档体系因短时间内出口 IP 跳变而异常。
2. **防止订阅自动刷新重置手动节点（重要）**：`sing-box` / `ShellCrash` 在机场订阅定时热更新后可能丢失当前手动选中的节点并退回默认组。建议在 `experimental.json` 中启用内存级记忆：`"cache_file": { "enabled": true, "path": "/tmp/ShellCrash/cache.db", "store_fakeip": false }`（切勿将订阅注入的节点名硬编码到 `selector.default`，否则启动校验会报错）。
3. **节点故障应急**：若仅希望“满速下载 + 封面秒刷”且不让主机开机登录依赖代理，可将模板中 `192.168.1.80/32` 下的登录域删掉（只留 6 个封面域）；若保留全套规则但节点临时故障，在路由面板切至可用节点或临时开启网易 UU 路由器插件即可绕过。

</details>

<details>
<summary><b>Q6：为什么 Xbox 主机、PC 和手机可以共用一套统一代理规则，又有哪些必须保留直连？</b></summary>

<br />

从 `v1.3` 起，模板已将 **云存档（`titlestorage.xboxlive.com`）、成就战绩、RTA 实时状态与 `playfabapi.com` / `microsoftcasualgames.com`** 在主机、PC 与手机三端统一走代理，彻底消除跨平台云存档与登录出口分裂；同时严守 4 条直连底线：**游戏下载大流量 CDN**、**商店传递优化地理调度（`dsp.mp.microsoft.com`）**、**NAT / Teredo 与联机匹配（`ipv6.microsoft.com`、`sessiondirectory.xboxlive.com`）**，以及 **远程游玩串流（`streaming.xboxlive.com`、`xccs.xboxlive.com`）**。

</details>

> [!NOTE]
> 如果你发现了新的下载域名或当地运营商 `.cn` CDN 漂移现象，欢迎直接使用 [**📡 新域名 / CDN 漂移反馈模板**](https://github.com/VictorTran1023/openwrt-xbox-fullspeed-kit/issues/new?template=cdn_domain_report.yml) 提交给我们！

---

## 📁 七、仓库目录结构

```text
openwrt-xbox-fullspeed-kit/
├── README.md                                        # 视觉化项目说明与原理文档
├── AGENTS.md                                        # AI Agent 安全部署与工程护栏指南
├── LICENSE                                          # MIT 开源协议
├── install.sh                                       # 通用参数化一键安装/卸载脚本 (apk & opkg)
├── assets/
│   ├── banner.svg                                   # 定制暗色矢量 Hero 头图
│   ├── benchmark-compare.svg                        # 开启前/后实测对比与四通道 302 终端自检图
│   ├── comic-http302.jpg                            # 漫画简笔画：HTTP 302 满速下载原理
│   ├── comic-smart-routing.jpg                      # 漫画简笔画：大货车直连 · 小包裹走代理
│   ├── comic-vip-port80.jpg                         # 漫画简笔画：独立 .254 侧门零改 80 端口
│   └── comic-ai-agent.jpg                           # 漫画简笔画：AI Agent 安全部署 4 步曲
├── scripts/
│   ├── xbox-mode                                    # cn / global / status 一键模式切换脚本
│   └── xbox-bypass-daemon.sh                        # nftables VIP 自愈 + 代理旁路 + UU 联动守护
├── examples/
│   ├── lighttpd-xbox.conf                           # 对齐 XboxDownload 源码的四通道 302 规则模板
│   ├── smartdns-xbox.conf                           # SmartDNS custom.conf 规则模板
│   ├── clash-mihomo/
│   │   └── xbox-rules-example.yaml                  # Clash / Mihomo / OpenClash / Nikki 分流模板
│   ├── domains/
│   │   ├── xbox-download-direct.list                # 下载、地理调度与远程串流直连清单 (通用)
│   │   ├── xbox-auth-and-services-proxy.list        # 封面 + 核心登录鉴权 + 主页服务代理清单
│   │   └── xbox-mobile-app-extra-proxy.list         # 三端统一：云存档、成就、RTA 与 PlayFab 代理清单
│   └── singbox-shellcrash/
│       ├── dns.xbox-example.json                    # sing-box / ShellCrash Mix DNS 模板
│       └── route.xbox-example.json                  # sing-box / ShellCrash 路由分流模板
└── .github/
    ├── workflows/
    │   └── ci.yml                                   # 自动校验 CI (sh -n / shellcheck / jq / SVG / LF)
    └── ISSUE_TEMPLATE/
        ├── cdn_domain_report.yml                    # 新下载域名 / 运营商 CDN 漂移反馈表单
        └── bug_report.yml                           # 安装或分流异常反馈表单
```

<a id="credits"></a>

## 🤝 八、致谢与参考 (Credits)

- **[skydevil88/XboxDownload](https://github.com/skydevil88/XboxDownload)**：本项目的核心加速原理、域名分组体系及 4 通道 `HTTP 302` 跳转策略均深度参考自该优秀开源项目（特别是源码 `Services/DnsMappingGenerator.cs`、`Services/TcpConnectionListener.cs`、`Services/DnsConnectionListener.cs`、`Resources/Akamai.txt` 与 `README_OpenWrt.md` 的 2026-11-11 SRV 更新）。向原作者致敬！
- **[Zachery-Liu/luci-app-xboxdownload-openwrt](https://github.com/Zachery-Liu/luci-app-xboxdownload-openwrt)**：偏好 LuCI 图形界面插件的同学也可以关注该项目。
- 感谢开源社区基石：**[OpenWrt](https://openwrt.org/)** · **[pymumu/smartdns](https://github.com/pymumu/smartdns)** · **[juewuy/ShellCrash](https://github.com/juewuy/ShellCrash)** · **[SagerNet/sing-box](https://github.com/SagerNet/sing-box)**。

---

<div align="center">

### 💬 欢迎参与共建 & 交流

欢迎提交 **Issue / PR** 补充各省运营商（电信 / 联通 / 移动）实测反馈、新下载域名、更多代理客户端模板（`HomeProxy` / `Nikki` / `OpenClash`）以及 `HEAD` 探测自动回退等特性！

如果这个项目帮你的 Xbox 跑满了家里宽带，欢迎点一颗 **⭐ Star** 支持并分享给更多主机玩家！

[![Open Discussion](https://img.shields.io/badge/Discussions-Join%20Community-107C10?style=for-the-badge&logo=github&logoColor=white)](https://github.com/VictorTran1023/openwrt-xbox-fullspeed-kit/discussions)
[![Report Domain](https://img.shields.io/badge/Issues-Report%20Domain%20%2F%20CDN-00B5E2?style=for-the-badge&logo=github&logoColor=white)](https://github.com/VictorTran1023/openwrt-xbox-fullspeed-kit/issues/new/choose)

</div>
