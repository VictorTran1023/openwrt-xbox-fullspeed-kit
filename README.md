# openwrt-xbox-fullspeed-kit

> **OpenWrt 透明代理环境下的 Xbox 满速下载与零冲突分流套件**  
> 零改 LuCI 80 端口 · 对齐 `skydevil88/XboxDownload` 源码的四通道 `HTTP 302` 回国服 CDN · 游戏库封面防裂 · 256MB 小内存路由器满速防崩

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![OpenWrt](https://img.shields.io/badge/OpenWrt-22.03%20~%2025.12%2B%20(fw4)-00B5E2.svg)](https://openwrt.org/)
[![Inspired by XboxDownload](https://img.shields.io/badge/Inspired%20by-skydevil88%2FXboxDownload-107C10.svg)](https://github.com/skydevil88/XboxDownload)

本项目整理并开源了一套在 **OpenWrt（`nftables` / `fw4`）** 路由器上实现 **Xbox（及 PC 微软商店 / XGP）全天候满速下载、游戏库封面秒刷、海外流媒体正常观看、且代理流量零损耗** 的完整工程方案与一键脚本。

核心域名体系与 `HTTP 302` 跳转思路**深度参考并致敬开源项目 [skydevil88/XboxDownload](https://github.com/skydevil88/XboxDownload)（Xbox下载助手）**。欢迎同好提 Issue / PR 分享各地运营商实测反馈与新域名！

---

## 一、解决的四大经典痛点

在家里主路由开启透明代理（如 `ShellCrash` / `sing-box`）后，国内 Xbox 玩家通常会遇到四个互相打架的问题：

1. **外服商店下载龟速（240～310 ms 欧美节点）**  
   切港/美/日/阿/土服商店，或被微软识别为海外 IP 时，Xbox 会请求 `.xboxlive.com` 及微软 SRV 调度域名（如 `xvcf1.xboxlive.com`、`dlassets.xboxlive.com`、`cl-glcb907925.globalcdn.co`）。国内直连往往落到欧美 Akamai / G-Core / Fastly 节点，速度暴跌。
2. **仅改 DNS / Hosts 无效（`Host` 头校验拒绝）**  
   单纯在 DNS 里把 `assets1.xboxlive.com` 指向国内 `.xboxlive.cn` 的 IP 会失败，因为 Xbox 发出的 HTTP 请求头仍是 `Host: assets1.xboxlive.com`，国内 CDN 校验域名不匹配会直接返回 `400 / 403`。
3. **烧爆代理流量 + 撑爆 256MB 路由器内存**  
   如果直接让 Xbox 走透明代理，动辄 50～150 GB 的游戏安装包会瞬间吃光代理订阅流量；在 256MB 内存机型（如 MT7981B / AX3000T）上，满速并发连接灌入 Go 代理内核还极易触发 OOM 看门狗断网重启。
4. **「完整的媒体柜」游戏封面全变蓝框**  
   很多分流方案只把 YouTube / Netflix 放进 Xbox 的代理白名单，其余一律直连。但实测微软封面与目录服务器（如 `images-eds-ssl.xboxlive.com`、`store-images.s-microsoft.com`）在国内直连时 TLS 握手极易超时，导致游戏库封面一片蓝框。

---

## 二、核心架构与数据流图

```mermaid
flowchart TD
    Xbox["Xbox 主机 / PC 微软商店"] --> DNS["路由器 DNS (sing-box Mix + SmartDNS :6053)"]

    DNS -->|"13 个国际/SRV 下载域名"| VIP["返回独立内网 VIP (.254)"]
    DNS -->|"国内 .cn / delivery.mp 域名"| CNIP["返回本地运营商 CDN IP"]
    DNS -->|"6 个封面/目录域名 + YouTube/Netflix"| FakeIP["返回 FakeIP (198.18.0.0/15)"]

    VIP -->|"HTTP :80"| NFT["nftables inet xbox_redir (dstnat :80 -> :8088)"]
    VIP -->|"HTTPS :443"| RST["秒回 TCP RST (不撞 LuCI 证书)"]
    NFT --> Lighttpd["lighttpd :8088 (仅 <1MB 内存)"]
    Lighttpd -->|"HTTP 302 四通道精准跳转"| Xbox

    Xbox -->|"直连 .xboxlive.cn 下载游戏本体"| Bypass["nftables xbox_direct_bypass 内核直通"]
    CNIP -.-> Bypass
    Bypass -->|"0 字节经过代理内核 / 满速"| ISP["本地运营商城域网 CDN"]

    FakeIP -->|"HTTPS 封面 / 流媒体"| Core["sing-box / ShellCrash 代理节点"]
    FakeIP -->|"境外 UDP 443/8443 (QUIC)"| QR["quic_fast_reject 秒回 ICMP 切 TCP"]

    UU["网易 UU 路由器插件 (可选)"] -.->|"检测到 ip rule lookup 163/179"| UUB["3 秒内自动全绕过代理"]
```

---

## 三、相比传统 OpenWrt 教程的 5 点关键改进

| 对比项 | 传统 Lighttpd / Nginx 教程 | 本套件方案 |
|---|---|---|
| **OpenWrt 管理后台端口** | 必须把 LuCI (`uhttpd`) 从 `80` 改到 `8080` 再反代 | **零改动！** 在 `@lan` 新建 `.254/32` 独立 VIP + `nftables` 仅转发 `VIP:80 -> :8088`，`http://<路由器IP>` 保持原 80 端口 |
| **`302` 重定向目标** | 所有 `.com` 全部硬塞给单一 `assets1.xboxlive.cn` | **严格对齐 `XboxDownload` C# 源码 (`TcpConnectionListener.cs`) 拆为 4 个目标**（`assets1` / `assets2` / `dlassets` / `dlassets2` 前后台分离） |
| **域名完整度** | 漏掉新版 SRV 域名与漂移修正 | 覆盖全部 **13 个**国际/SRV 域名（含 2026-11-11 SRV 更新 + 实测新 G-Core CNAME `cl-glcb907925.globalcdn.co`），并自动修正 `dlassets2.xboxlive.cn` 漂移到海外 IP 的问题 |
| **游戏库封面与商店** | 经常出现「完整的媒体柜」蓝框/灰图 | 精准放行 **6 个**小体量 HTTPS 封面/目录/预告片域名走代理（单次加载仅几 MB），下载本体依然 **0 字节走代理** |
| **小内存防崩与运维** | 无内核旁路、冷门 404 游戏需手工改配置 | 内核层 `xbox_direct_bypass` 零内存膨胀；内置 **`xbox-mode cn\|global`** 1 秒切海外兜底；支持 **网易 UU 路由器插件** 3 秒动态避让 |

---

## 四、适用环境要求

- **系统**：官方 OpenWrt **`22.03` / `23.05` / `24.10` / `25.12+`**（基于 `fw4` / `nftables`）
  - `install.sh` 自动识别新版 **`apk`**（OpenWrt 25.12+）与传统 **`opkg`**（22.03–24.10）。
- **资源占用**：`lighttpd` + `lighttpd-mod-redirect` 仅占 **~0.4 MB** 闪存与 **< 1 MB** 运行内存，256MB RAM / 128MB Flash 入门路由器（实测 **小米 AX3000T / MT7981B / OpenWrt 25.12.6**）轻松运行。
- **DNS 组件**：推荐 **`SmartDNS`**（脚本自动写入 `/etc/smartdns/custom.conf`）；纯 `dnsmasq` 环境也可对照 `examples/smartdns-xbox.conf` 手动添加静态解析。
- **透明代理（可选）**：
  - **纯直连路由器**（无代理）：直接运行 `install.sh` 即可享受外服游戏满速 `302` 加速；
  - **带透明代理路由器**（如 `ShellCrash` + `sing-box 1.12+`）：配合 `XBOX_IP` 参数与 `examples/singbox-shellcrash/` 模板实现「游戏本体直连满速 + 封面与流媒体走代理」。
- **IPv6 注意事项**：建议**关闭公网 IPv6**（或仅对 Xbox 的 MAC 屏蔽 IPv6），避免 Xbox 优先通过 IPv6 绕过 IPv4 DNS 与 `302` 劫持。
- **Xbox 主机端**：在路由器 DHCP 中为 Xbox 绑定**固定局域网 IP**（示例 `192.168.1.80`），Xbox 主机端 IP 与 DNS 保持 **「自动」** 即可。

---

## 五、快速开始

### 1. 一键安装（路由器 SSH 下执行）

```sh
# 1) 仅安装 4 通道 HTTP 302 加速（自动推导 LAN 网段 .254 为独立 VIP）
wget -qO /tmp/install.sh https://raw.githubusercontent.com/VictorTran1023/openwrt-xbox-fullspeed-kit/main/install.sh
sh /tmp/install.sh

# 2) 若同时运行 ShellCrash (nftables)，传入 Xbox 静态 IP 开启内核级非 FakeIP 旁路：
XBOX_IP=192.168.1.80 sh /tmp/install.sh
```

可选环境变量：
- `VIP_IP`：自定义独立虚拟 IP（默认自动取 `network.lan.ipaddr` 同网段的 `.254`，请确保在 DHCP 分配池之外）
- `REDIR_PORT`：`lighttpd` 本地监听端口（默认 `8088`）
- `CN2_IP`：手动指定 `dlassets2.xboxlive.cn` 的国内 CDN IP（默认自动查询 `dlassets.xboxlive.cn` 获取）
- `FAKEIP_CIDR`：透明代理 FakeIP 网段（默认 `198.18.0.0/15`）

### 2. 配置透明代理分流（如使用 `ShellCrash` / `sing-box`）

参考 `examples/singbox-shellcrash/` 中的两份脱敏模板：
- [dns.xbox-example.json](examples/singbox-shellcrash/dns.xbox-example.json)
- [route.xbox-example.json](examples/singbox-shellcrash/route.xbox-example.json)

使用前只需替换两处：
1. 将 `192.168.1.80/32` 替换为你 Xbox 的实际静态 IP；
2. 将 `PROXY_GROUP` 替换为你配置里的实际代理策略组名（如 `🚀 节点选择`）。

> **关键细节**：`dns.json` 中必须开启 `"independent_cache": true`，防止 `sing-box` 跨设备 DNS 缓存污染（否则 PC 和 Xbox 查询同一域名时可能互相串走 FakeIP 或直连 IP）。

### 3. 验收测试（在局域网 PC 上执行）

```sh
# 1) 验证 4 通道 HTTP 302 跳转（返回 HTTP/1.1 302 Found 且 Location 指向对应 .cn）
curl -sI http://xvcf1.xboxlive.com/Z/routing/extraextralarge.txt | grep -iE "HTTP/|Location:"
curl -sI http://xvcf2.xboxlive.com/test | grep -iE "HTTP/|Location:"
curl -sI http://dlassets.xboxlive.com/test | grep -iE "HTTP/|Location:"
curl -sI http://dlassets2.xboxlive.com/test | grep -iE "HTTP/|Location:"

# 2) 验证 OpenWrt LuCI 管理后台 80 端口未被破坏
curl -sI http://<你的路由器IP>/ | head -n 1

# 3) 验证封面域名走 FakeIP 代理且握手正常（仅代理环境）
nslookup images-eds-ssl.xboxlive.com <你的路由器IP>
```

在 Xbox 主机上：
- 如果队列里已有正在下载的游戏，先点 **「暂停」等 5 秒再点「继续」**；
- 如果「完整的媒体柜」仍显示旧的蓝框缓存，在 **设置 → 常规 → 网络设置** 中点一次 **「离线 → 上线」**（或重启主机）即可刷新全部封面。

### 4. 日常运维与卸载

```sh
xbox-mode status    # 查看当前模式
xbox-mode global    # 遇到极少数国内 .cn 未缓存(404)的冷门老游戏时，1 秒切海外直连
xbox-mode cn        # 下完后 1 秒切回国内 .cn 四通道满速

# 彻底卸载并还原备份
sh /tmp/install.sh --uninstall
```

---

## 六、全量域名分类速查表

### 1. `HTTP 302` 重定向下载域名（13 个 → 4 个 `.cn` 目标）

| 源码分组 | 源域名 | `HTTP 302` 跳转目标 |
|---|---|---|
| 主下载通道 1（前台） | `assets1.xboxlive.com`、`xvcf1.xboxlive.com`、`d1.xboxlive.com` | `http://assets1.xboxlive.cn` |
| 主下载通道 2（后台/并发） | `assets2.xboxlive.com`、`xvcf2.xboxlive.com`、`d2.xboxlive.com` | `http://assets2.xboxlive.cn` |
| 老游戏通道 1 | `dlassets.xboxlive.com` | `http://dlassets.xboxlive.cn` |
| 老游戏通道 2 | `dlassets2.xboxlive.com` | `http://dlassets2.xboxlive.cn` |
| SRV 调度国际 CDN 组 | `5.xb.delivery.microsoft.com`、`assets1.xboxlive.com.edgesuite.net`、`cl-glcb907925.gcdn.co`、`cl-glcb907925.globalcdn.co`、`fg.microsoft.map.fastly.net` | `http://assets2.xboxlive.cn` |

### 2. 微软 SRV 调度查询域名（4 个）

- `assets-srvs.xboxlive.com`
- `assets-srvs-net.trafficmanager.net`
- `assets-srvs-apac.delivery.microsoft.com`
- `assets-srvs-na.delivery.microsoft.com`

### 3. 不做 `302`、直接走国内运营商 DNS 直连的下载域名（9 个）

- **国服本体目标（6 个）**：`assets1.xboxlive.cn`、`assets2.xboxlive.cn`、`d1.xboxlive.cn`、`d2.xboxlive.cn`、`dlassets.xboxlive.cn`、`dlassets2.xboxlive.cn`
- **微软商店 App / 系统组件 / 部分 PC 游戏（3 个，目录结构与 `xboxlive.cn` 不同，切勿 302）**：
  - `dl.delivery.mp.microsoft.com`
  - `tlu.dl.delivery.mp.microsoft.com`
  - `1d.tlu.dl.delivery.mp.microsoft.com` *(注：在 `sing-box` 中使用 `domain_suffix: "delivery.mp.microsoft.com"` 可一次覆盖所有数字分片前缀)*

### 4. 建议放行走代理的小体积封面 / 目录 / 宣传片域名（6 个）

- `images-eds-ssl.xboxlive.com` / `images-eds.xboxlive.com`（媒体库「已拥有游戏」封面）
- `store-images.s-microsoft.com` / `store-images.microsoft.com`（商店与 XGP 封面）
- `catalog.gamepass.com`（Game Pass 目录接口）
- `s7mbrstream.scene7.com`（商店详情页游戏宣传片）

---

## 七、常见问题排查

- **开启 SQM (CAKE) 后速度略低于宽带峰值？**  
  运营商宽带通常有 15%～25% 下发余量（例如名义 200M 实际可达 240～250M）。按实测物理速率的 90% 左右微调 SQM 下行上限（例如 200M 宽带设为 `220000～225000 kbit/s`），即可兼顾满速显示与满载不跳 ping。
- **使用 `dnsmasq` 而非 `SmartDNS`？**  
  将 `examples/smartdns-xbox.conf` 中的 `address /域名/VIP` 改为 `dnsmasq` 格式 `address=/域名/VIP`（或直接在 LuCI `网络 → 主机名` 逐条添加）即可。
- **冷门老游戏提示「安装已停止」？**  
  极少数冷门/早期游戏在国内 `.cn` CDN 无缓存会返回 `404`。执行 `xbox-mode global` 临时切回海外直连下载，完成后执行 `xbox-mode cn` 恢复满速即可。
- **关于个人版 OneDrive 直连补充**  
  示例模板中已将 `1drv.com`、`storage.live.com`、`sharepoint.com` 等大文件传输域名设为直连，但**特意未把 `onedrive.live.com` 放进直连**（因部分地区运营商对该网页登录入口存在 DNS 污染），从而实现「网页秒开 + 大文件同步直连不耗代理流量」。

---

## 八、仓库目录结构

```text
openwrt-xbox-fullspeed-kit/
├── README.md                                        # 项目说明与原理文档
├── LICENSE                                          # MIT 开源协议
├── install.sh                                       # 通用参数化一键安装/卸载脚本 (apk & opkg)
├── scripts/
│   ├── xbox-mode                                    # cn / global / status 一键模式切换脚本
│   └── xbox-bypass-daemon.sh                        # nftables VIP 自愈 + 代理旁路 + UU 联动守护
└── examples/
    ├── lighttpd-xbox.conf                           # 对齐 XboxDownload 源码的四通道 302 规则模板
    ├── smartdns-xbox.conf                           # SmartDNS custom.conf 规则模板
    └── singbox-shellcrash/
        ├── dns.xbox-example.json                    # sing-box / ShellCrash Mix DNS 模板
        └── route.xbox-example.json                  # sing-box / ShellCrash 路由分流模板
```

---

## 九、致谢与参考（Credits）

- **[skydevil88/XboxDownload](https://github.com/skydevil88/XboxDownload)**：本项目的核心加速原理、域名分组体系及 4 通道 `HTTP 302` 跳转策略均参考自该优秀开源项目（特别是源码 `Services/DnsMappingGenerator.cs`、`Services/TcpConnectionListener.cs`、`Services/DnsConnectionListener.cs`、`Resources/Akamai.txt` 与 `README_OpenWrt.md` 的 2026-11-11 SRV 更新）。向原作者致敬！
- **[Zachery-Liu/luci-app-xboxdownload-openwrt](https://github.com/Zachery-Liu/luci-app-xboxdownload-openwrt)**：需要 LuCI 图形界面插件的同学也可以关注该项目。
- **[OpenWrt](https://openwrt.org/)** / **[pymumu/smartdns](https://github.com/pymumu/smartdns)** / **[juewuy/ShellCrash](https://github.com/juewuy/ShellCrash)** / **[SagerNet/sing-box](https://github.com/SagerNet/sing-box)**。

欢迎提交 **Issue** 交流不同地区/运营商（电信/联通/移动）的实测情况，或提交 **Pull Request** 一起补充新域名、支持更多代理客户端（如 `nikki` / `homeproxy` / `mihomo`）以及 `HEAD` 探测自动回退等功能！
