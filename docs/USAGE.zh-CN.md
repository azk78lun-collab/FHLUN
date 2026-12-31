# Lun 使用指南

[返回中文首页](../README.md) · [English overview](../README.en.md) · [更新日志](../CHANGELOG.md)

适用于 `V26.11.26.2`。本文集中说明菜单、参数和常见配置；多用户、集群及 CDN 优选另有模块文档。

文中的地址和映射仅用于说明，请替换成自己的配置。

## 快速开始

```bash
bash <(curl -Ls https://raw.githubusercontent.com/azk78lun-collab/FHLUN/main/lun.sh)
```
如果系统没有 `curl`：

```bash
bash <(wget -qO- https://raw.githubusercontent.com/azk78lun-collab/FHLUN/main/lun.sh)
```

安装完成后，root 环境会创建 `/usr/bin/lun`，非 root 环境会创建 `$HOME/bin/lun`。重新登录 SSH 后可直接运行：

```bash
lun
```

## 链式代理与证书维护

可选的手动链式代理：`分布式服务器集群 → 7. 链式代理`，选择入口 A、出口 B 与 A 的独立端口，即可在个人、多用户及集群订阅中获得 A→B 节点。只支持 VLESS TCP Reality 两跳与 TCP 业务；保留普通节点，B 故障不回落 A 直出。新版会先检查两端端口池，缺少 Reality 时通过 mTLS 自动远程添加，无需逐台手动启用。两端需同步 Lun `V26.10.20.3`、集群 `0.3.3`，多用户程序至少 `0.4.2`（不要求启用多用户功能）。[配置步骤与限制](../modules/cluster/README.md#手动链式代理)。

公开证书每日自动检查续期：有匹配且兼容的站点时优先借助现有 Nginx 完成验证，不停服务；已有验证段可能与自动插入冲突，或必须独占 TCP 80 时，只临时暂停可识别、可恢复的服务，验证成功、失败或超时后恢复。未知进程不会被强制结束。续期后的证书同时部署到 Lun 和已登记的 Nginx 证书路径，重载正在运行的服务；匹配域名的订阅自动恢复 HTTPS，保留原端口和 Token。部署或服务验证失败会回滚。续期结果保存在 `~/lun/acme_renew.log` 和 `~/lun/acme_renew.status`，不再静默忽略。

从本机 `~/.acme.sh` 导入的证书也会跟踪原签发目录。更新脚本、导入证书或首次打开旧版菜单时，Lun 会补齐每日检查，并尝试部署已签发的新证书。检查本身不强制续签；部署失败会在下次检查重试。其他目录手动导入的证书、自签证书和 Origin CA 不会因域名相同被替换。

## 终端菜单

无参数运行 `lun` 会进入风火轮多协议交互面板，顶部显示系统、IP、内核、协议、证书、节点订阅分享和 Argo 状态，下方提供：

```text
1. 安装 / 协议管理
2. 节点订阅分享
3. 入口网络管理
4. 服务与更新
5. 高级设置
6. 多用户管理
7. 网站访问监控
8. 分布式服务器集群
9. 使用说明 / 协议特点
0. 退出
```

主菜单按功能分组配色：1～3 日常操作为青色，4～5 维护设置为黄色，6～8 扩展模块为白色，说明与退出使用默认色；绿色用于成功和运行状态，红色用于危险操作和错误。

“网站访问监控”精简为活动查询、统计汇总、开启/停用、监控设置、维护与清理五项。智能活动、原始明细与条件筛选放在活动查询中；过滤、合并和存储期限放在监控设置中。“维护与清理 → 清空全部连接记录”直接回车确认，输入 `0` 取消；输入中断不会执行清空。

“分布式服务器集群”精简为：1. 服务器管理、2. 添加服务器、3. 刷新并查看聚合订阅、4. 同步成员状态、5. 更新与维护、6. 集群设置、7. 链式代理（手动配置）。单台配置、批量操作、地区和移除归入服务器管理；“同步 CDN 优选池”位于“5. 更新与维护 → 2”，与一键更新、状态修复及备份恢复放在同一模块。

引导式安装会按轻量流程询问 VPS 类型、端口池、协议/端口、服务域名、证书模式、节点订阅分享并最终确认。协议选择和增删改界面共用带边框的对齐表格，分别显示选择状态、监听/公网端口以及直连、CDN 优选、端口回源、CF 隧道能力，支持项使用绿色 `✓`；表格由脚本按终端显示宽度排版，不依赖系统 `column` 命令。中间步骤只显示单行进度，完整配置只在最终确认时显示一次；NAT 映射显示组数，不反复展开整张映射表。普通 VPS 只显示“端口/端口池”；只有选择 NAT VPS 后才显示“内网端口/公网端口/映射”。详细的 NAT、Cloudflare、证书和 16 项协议特点统一放在“使用说明 / 协议特点”。“入口网络管理”提供 VPS 类型/端口池、单协议快速改端口、CDN/CF 优选、一键优选 CDN 节点、Cloudflare Origin Rules（手动登记或 API 自动部署）、CF 隧道/Argo 和 CDN 诊断；普通 VPS 与 NAT VPS 均可使用 Origin Rules，只有操作系统/NAT 公网端口映射仍为 NAT 专用。每一步输入 `0` 返回上一级，非法域名或端口会停留在当前输入层。

“安装 / 协议管理 → 3. 按需配置”先选择需要的功能，不再默认执行整套 Cloudflare 配置：

- **仅域名与公开证书**：设置自己的服务域名，复用匹配的有效公开证书；否则优先使用已保存 DNS API 凭据，未配置时使用 HTTP-01。不会启用 CDN、创建隧道或改动协议端口。申请失败或取消时恢复原服务域名及现有证书。
- **仅 CDN Host / 优选入口**：复用已有兼容协议，设置 Host、优选地址及边缘端口，不申请公开证书、不创建隧道；需要端口改写时明确提示再配置回源。
- **仅 CF 隧道 / Argo**：复用独立隧道设置流程；没有可绑定的 WS 或 XHTTP 协议时可直接添加，不强制设置普通 CDN。
- **仅端口回源**：使用手动登记或 API 自动部署流程；API 部署会按原有规则设置 DNS 代理及必要区域选项，不额外创建隧道或申请公开证书。
- **全部自动配置**：保留原套餐流程，会重新选择协议组合。需要 2～4 个端口、Cloudflare 用户 API Token 和优选入口，自动配置 DNS-01 证书、橙云、精确 Origin Rules 与独立 Tunnel；任一验证失败自动回滚。4 个端口包含 XHTTP TLS、WS 隧道、Reality 和订阅，3 个端口省略 Reality，2 个端口让 WS 共享 CDN 与隧道入口。

公开域名证书只以明确设置的服务域名申请，不会使用自签默认主体 `www.bing.com`、历史证书主体或 Reality 伪装域名作为申请目标。重建时复用匹配且有效的公开证书，到期检查继续由每日续期任务完成；证书准备失败时停止重建，不静默改成自签或继续使用不匹配证书。仅 Shadowsocks、Socks5 或 Reality 等不使用本地 TLS 证书的入站不触发公开证书申请。

完整套餐可用一个自定义用户 API Token 覆盖全部流程；建议授予 `区域/区域/读取`、`区域/DNS/编辑`、`区域/Origin Rules/编辑`、`区域/区域设置/编辑`、`账户/Cloudflare Tunnel/编辑`、`账户/账户设置/读取`，脚本只接收令牌正文，不需要 Token ID、用户 ID 或账户 ID。只办域名证书不要求 Tunnel 或 Origin Rules 权限；HTTP-01 不需要 Cloudflare Token，但要求域名解析到本机且公网 TCP 80 可达，必要时会临时借用并恢复已识别的占用服务。

“一键优选 CDN 节点”是独立按需模块：只有用户进入该菜单时才下载轻量 Python 程序，平时没有常驻进程。模块默认实时读取每 12 小时聚合一次的 [DustinWin/BestCF](https://github.com/DustinWin/BestCF) 综合/移动/联通/电信地址池，也可切换 CMLiu 与 Cloudflare ASN 原始库；下载失败时使用最近一次成功缓存并明确标记。VPS 会启动一个带随机 token、默认 15 分钟过期的临时页面，分别生成“客户端线路 → Cloudflare”和“本机 VPS → Cloudflare”两个独立榜单，不进行隐藏加权。客户端按用户设置的并发数测速；测速辅助域名被浏览器、广告拦截器或网络策略阻断时，会自动降级为候选 IP 的直连延迟测试并明确显示“带宽未测”，不会借用 VPS 速度冒充客户端速度。页面支持 IPv4/IPv6、CIDR、IP 区间、附带端口备注、实时进度、筛选排序、复制、CSV 及跨榜选择；切换 IP 库和重新测试会保留已经勾选的地址。应用前必须查看新增/保留/删除差异，确认后网页会显示明确的提交成功回执，随后才替换现有 `cfip`/`~/lun/cdnip` 并重建订阅；测试端口不会写入优选 IP 列表。

启动测速页时会实时探测公网 IP，不再优先使用旧的 `server_ip.log`；两个探测源不一致时停止并提示，只有一个源可用时提示核实。网页入口优先使用解析结果全部匹配当前 IP 的服务或订阅域名，否则回退当前 IP；VPS 榜仍显示实际 IP。已启用集群的服务器会在后台检查和广播地址变化，离线成员待后续同步；集群每日巡检也会检查地址。测速页不等待集群广播完成。

VPS 只用来托管临时页面、下载候选数据和校验回传结果。`VPS → Cloudflare` 的 ping/带宽不能代表家庭宽带、手机网络或特定运营商的真实线路，因此本模块不会用 VPS 测速替代客户端结果。在线探测方案参考 [cmliu/edgetunnel](https://github.com/cmliu/edgetunnel) 与 BestCF，并在页面中保留 HiDNS、@ktff、@Lfreea 贡献致谢。

“安装 / 协议管理”中的增删改操作会停止旧协议进程并重写 Xray/Sing-box 配置，这是让新增、删除和端口修改生效的必要步骤；已有内核、证书、UUID 与订阅设置会保留，只有所选协议需要的内核文件确实缺失时才下载。重建前会创建事务快照，SSH 断线、命令中断或新配置校验失败时自动恢复旧配置和服务，成功后保留 `~/lun/.last_good_rebuild`。状态区会区分“运行中”“已安装但未运行”“内核已安装但当前协议未使用”和“未安装”。

安装、重建、单协议改端口和订阅改端口时，脚本会按实际监听协议自动同步系统防火墙，只放行当前需要的 TCP/UDP 端口。支持启用中的 UFW、Firewalld，以及具有 DROP/REJECT 入站策略的 iptables/iptables-nft；端口改变时会删除由风火轮创建的旧规则，完整卸载时一并清理。脚本不会关闭防火墙，也不会修改用户已有规则。原生自定义 nftables 无法可靠定位规则链时会提示手动处理。云服务商安全组、NAT 服务商公网端口映射仍属于外部控制面，必须由用户放行或建立映射。

Argo 隧道可在“入口网络管理” → “CF 隧道 / Argo”里单独设置。可绑定 VMess WS、VLESS WS 或 VLESS XHTTP（协议 3，不是 Reality 或 XHTTP TLS）；没有可绑定协议时可直接添加，默认本机端口为 `8080`。固定隧道的 Public Hostname Service 设为 `http://localhost:端口`；XHTTP 不支持绑定已启用源站 TLS 的监听。隧道回源不需要 NAT 公网端口映射。

Argo 优选入口使用独立变量 `argoip`，不复用普通 CDN 的 `cfip`。WS 保留原有 TLS 443 和 HTTP 80 变体；XHTTP 默认使用隧道域名，优选地址可选，仅输出 HTTPS 443 的 `packet-up` 节点。“诊断隧道回源”按所选协议检查本机监听和 Cloudflare 边缘响应；它不代替客户端代理端到端测试。

“高级设置” → “VLESS WS Vision”可将协议 4 从原 WS ENC 模式切换为 ENC + Vision。默认关闭；开启需 Xray 26.3.27 或更新版本，并需刷新客户端订阅，原 WS 链接不再适用。关闭后恢复原模式，不改 UUID、ENC 密钥、端口或路径。XHTTP 隧道和 WS Vision 节点通过通用订阅导出，推荐使用新版 Xray 客户端（例如 v2rayN 选 Xray 内核）；不向未经验证的 Clash、Sing-box 配置写入这些组合。

### Tsubasa（协议 16）

- 在「安装 / 协议管理 → 增删改协议」输入 `16`，选一个空闲 UDP 端口。也可以用 `tspt=15300 bash /usr/bin/lun` 单独安装。NAT 先登记 UDP 映射，例如 `55123-15300`。不走 CDN、Origin Rules 或 CF 隧道。
- 初装从[上游 v314.03](https://github.com/AFK-in-RL/tsubasa/releases/tag/v314.03) 按需下载并核对 Linux amd64 / arm64 发布包，只运行 `tsubasa-tun`。要求 root、systemd 或 OpenRC、TUN、NET_ADMIN、IPv4 出口、ip、sysctl 及 iptables 或 nft。运行时建立独立网卡 `luntsu0`，由内核配置隧道网段转发和 NAT；关闭上游空闲 UDP 端口接管。纠错会增加流量。商业使用需另获[上游授权](https://github.com/AFK-in-RL/tsubasa/blob/v314.03/LICENSE)。
- 启用后，在「节点订阅分享 → 1」复制以 `jhsub.txt` 结尾的聚合订阅，添加到 LunBox 的订阅分组并刷新。自用联邦聚合订阅同样包含协议 16。LunBox 支持混合导入；其他客户端可能忽略未知协议。Clash/Mihomo 和 Sing-box 配置不加入 Tsubasa。
- 也可用「节点订阅分享 → 6」或 `lun tsubasa-export` 单独导出到 [Yamabiko](https://github.com/AFK-in-RL/yamabiko)。Tsubasa 使用共享密钥，不受多用户配额管理，不发给受管设备。请先确认个人及联邦聚合链接仅自己使用，优先用 HTTPS；已分享给他人时不要开启。
- 「服务与更新 → 5」单独检查更新、回退、重启或停用。对应命令为 `lun tsubasa-update` 和 `lun tsubasa-rollback`。官方更新器在临时副本上验证同代签名更新；配置检查通过才切换，保留上一个内核。更新不修改密钥或端口，原本停止则不启动。停用会删除配置并使旧链接失效。普通脚本和集群更新不自动升级该内核。
- 联邦批量更新：先在「8 → 5 → 1」同步 Lun 脚本和联邦组件，再在「8 → 5 → 5」输入服务器编号，回车或 `all` 选择全部（含本机）。每台只下载该脚本指定版本，按架构校验 SHA-256；未配置跳过，已是同版或更高版本不替换。单台失败不影响其他成员，可按编号重试。

### Snell v6（协议 15）

- 在「安装 / 协议管理 → 增删改协议」选 `15`；不默认启用。完成统一内核迁移后，只改 Snell 不会重启已有 Xray/Sing-box。引导式安装只选 Snell 时会跳过证书和普通订阅设置。
- 面向 Linux amd64/arm64（systemd 或 OpenRC）。`lun-snell` 保持独立服务和配置，与原 Sing-box 服务共用一份 Lun 增强内核；以 [SagerNet Sing-box 1.14.4](https://github.com/SagerNet/sing-box/releases/tag/v1.14.4) 为基础加入 `with_v2ray_api`，配套使用本项目的 `lun-sb-stats`。
- 只占一个 TCP 入口。UDP 由 Snell 在 TCP 中承载，不开放 UDP 监听；不走 CDN、Origin Rules、普通 CF 隧道或 WARP。NAT VPS 需要提前分配并登记公网 TCP 映射。
- 在「节点订阅分享 → 私下导出 Snell v6」选择客户端，也可执行 `lun snell-export mihomo`、`lun snell-export sing-box` 或 `lun snell-export surge`。输出为配置片段，默认用当前公网 IP，可自行换成 DNS-only 域名。使用支持 v6 的客户端，例如 Mihomo 1.19.34+ 或 Sing-box 1.14+；不承诺普通 v2rayN 订阅直接识别该格式。
- 本机自动生成独立 PSK，修改端口不换密钥。配置仅供本机管理，不进入 HTTP 分享、聚合订阅、网站记录或多用户额度；不要公开复制导出内容。

## 快捷操作

安装后运行 `lun` 即可进入交互面板。面板内提供安装/协议管理、节点订阅分享、入口网络管理、服务与更新、高级设置、可选多用户管理、独立网站访问监控以及集中说明模块。

“服务与更新 → 更新 Lun 脚本”会显示检查进度、当前/远端版本和明确结果；内置更新优先通过 GitHub Contents API 获取主分支原始脚本，`raw.githubusercontent.com` 作为回退，并附加防缓存参数。下载文件与实际 `lun` 入口分别管理，按内容比较；即使版本号相同但内容有改动，也会更新，不把临时文件与自身比较。下载后先校验脚本语法再原子替换并核对 SHA-256，保留上次入口备份；远端版本低于本机时拒绝降级。菜单内更新完成后按回车，会重新载入已安装的脚本及菜单，无需断开 SSH，也不会因继承协议环境变量而误触发安装。即使某个内核检查失败，已经成功安装的新脚本仍可重新载入。

“服务与更新 → 更新本机 Lun 脚本”和 `lun self-update` 会同步已安装的内核；集群推送也会在目标 VPS 检查已装的 Xray 和 Sing-box；脚本或联邦组件版本比目标旧时拒绝覆盖。订阅验收读取实际内容，空响应不会视为成功。Xray 沿用原资产，Sing-box 从固定版本 `lun-singbox-1.14.4` 取得内核和统计助手并校验 SHA-256。缺少发布资产、校验不通过、核心配置不兼容或启动失败时，保留旧运行时，不清理用户资料。原先停用的代理服务不自动启用。由更旧脚本更新到本版时，重要数据操作只在运行时同步成功后执行，可用 `lun sync-runtime` 重试。

**历史多用户迁移**：新装直接使用当前代际。0.4.4、0.4.5 的空标记只补登记，保留已有账号、设备、Token 和备份。只有明确识别的 0.4.3 及更早版本旧库才进行一次性重置：保留联邦身份、普通节点凭据、端口、证书及服务设置。本机旧多用户账号、设备、订阅 Token、用量、配额和模块历史备份将清理，原多用户开启时只生成新的本机管理身份和 Token；不会复用旧设备订阅。同一迁移版本之后的再次更新不重置新账号。联邦只采用同一新版迁移代际的用户，防止未升级成员补回旧账号。联邦签名历史和独立导出的加密联邦备份不改写；旧令牌不再作为有效订阅使用。只承载普通订阅的本机身份不轮换。

在线更新以当前 `lun` 命令实际指向的文件为准；普通用户调用系统 `/usr/bin/lun` 时，会在免密 `sudo` 可用的情况下原子更新该入口，并同步已有的 `~/bin/lun` 副本，避免“更新了另一份文件、再次运行仍是旧版”。本机更新固定使用 FHLUN 官方 `main`，不会被遗留的 `lunurl` 环境变量带回旧地址；也可运行 `lun self-update` 做非交互更新。

运行 `lun` 时会先完整显示一次 ASCII 轮胎开屏，保留原有青白橙风格并补齐上下轮廓；按终端空间自动选择小型 `72×14`、中型 `96×20` 或大型 `120×26` 版本，空间不足时降档或跳过，不截断图案。轮胎保持显示期间，脚本会把系统状态、协议、订阅信息和主菜单完整生成到受限临时缓冲区；全部准备好后自动清除开屏并一次性显示主菜单，不需要用户点击确认，也不依赖固定倒计时。主面板顶部永久保留紧凑主题“Lun · 风火轮多协议交互面板”和简介“多协议统一接入 · 多 VPS 集群联动 · 多用户精细管理”，不重复显示轮胎。开屏不设菜单选项，也不依赖终端图片协议；非交互输出或 `TERM=dumb` 时自动跳过。交互终端缺少 `tput` / terminfo 时使用标准 ANSI 配色；重定向输出及 `NO_COLOR` 设置仍保持无色，不安装额外 UI 软件。

## 可选多用户管理

主菜单第 6 项是独立的可选模块。只有首次进入并确认安装后才会增加 Python 3、SQLite 用户数据库和 `lun-agent` 服务；不安装或停用模块时，普通、未加入分布式集群的单用户协议、UUID 和 BusyBox 订阅行为保持不变。加入分布式集群的单用户例外：聚合订阅必须由 `lun-agent` 的订阅专用模式承载，但不会启用用户、额度、协议权限或流量管理。模块要求 systemd 或 OpenRC，无 init 环境会拒绝安装。

模块提供用户与设备、按指定日期重置的月额度、到期停用、协议权限、设备订阅、备份和诊断。用户列表与实时流量入口已合并为“用户与流量总览”，按“已用/月额度”显示并统一使用 G；内部仍兼容旧数据库中的永久总额度字段，但新界面不再配置或展示它。新增用户会自动创建第一台设备，每台设备使用独立 UUID、通用密码、Shadowsocks-2022 用户密钥和随机订阅 token。删除用户必须输入用户名称确认。轮换凭据、删除设备或用户采用事务快照：核心配置验证和服务启动成功后才撤销旧订阅并清理自动备份；失败恢复数据库、核心及订阅。用户自行另存的外部备份不在自动删除范围内。

安装时会把现有 UUID 导入为 `legacy-admin / legacy-device`，服务器级 WS/XHTTP 路径和旧订阅 token 保持不变。Shadowsocks-2022 会优先从 NAT 映射或端口池自动选择一个空闲端口建立多用户入站，原端口继续服务旧客户端；没有空闲映射时不再阻塞整个模块，而是跳过多用户 Shadowsocks 节点并继续启用其他协议。

有匹配订阅地址的公开可信证书时，模块自动使用 HTTPS；否则会醒目提示风险并自动使用 HTTP 继续安装，不再要求输入文字口令。订阅服务只公开随机 token 路径，不提供目录列表或公网管理接口，并返回 `Subscription-Userinfo` 流量头。HTTPS 握手在工作线程完成，握手超时 8 秒、请求读取超时 15 秒、并发上限 64；单个慢连接不会堵住其它订阅或服务停止。

多用户订阅启动前会停止占用同一端口的旧风火轮 BusyBox 订阅并清理其遗留自启动；因此升级后不会再由两个风火轮服务争抢 443。若端口仍被非风火轮程序占用，普通 VPS 会自动选择空闲端口，NAT VPS 只会从已有映射/端口池选择并同步公网端口、防火墙和订阅地址；没有可用映射时仅停止多用户订阅，不影响代理核心和独立网站监控。

启用多用户后，“节点订阅分享”的刷新入口会直接读取数据库中的本机设备 token 和多用户订阅端口，不再用旧 BusyBox 进程命令行判断状态，也不会继续读取可能过期的 `subtoken.log`。主界面只提示“token 按设备独立管理”；本机设备链接可直接刷新查看，其他设备的查看与轮换统一在“多用户管理”中完成。单用户 token/端口设置入口在多用户模式下会显示说明并拒绝覆盖设备级订阅。

Xray 使用本机 API 统计用户流量，配额或到期触发时优先动态移除 VLESS/VMess 用户；Xray Socks 和 Sing-box 结构变化会执行校验后的短暂重载。Sing-box 通过 Lun 增强内核的 V2Ray API 和配套 `lun-sb-stats` 统计每位用户流量；通过「服务与更新」统一同步两者。默认安全规则阻断私网、链路本地、云元数据和 TCP 25，TCP 465/587 保持允许；第一版只观察 BT，不自动处罚。

“动态公平带宽”对服务器到客户端的全部下载出口统一整形。用户填写全机总下载上限（Mbit/s），系统优先使用 CAKE 公平队列，不支持 CAKE 时回退 HTB 总量整形和 FQ-CoDel 公平排队。连接少时可借用剩余带宽，繁忙时自动公平共享。仅修改或删除带 Lun 所有权记录和专属句柄的队列；发现其它程序的自定义队列时拒绝覆盖。应用失败恢复旧队列及配置，换网卡成功后清理旧网卡上的 Lun 队列。旧版未标记的队列无法证明归属时保留，需人工核对后处理。

“网站访问监控”是主菜单第 7 项，与多用户订阅服务独立。普通单用户也可直接选择“一键开启 / 修复监控”，无需输入 `ENABLE` 或在启用时填写保留天数。它复用 Xray、Sing-box 的原生访问日志、现有 Python 代码和 SQLite 数据库，但由不监听任何网络端口的 `lun-visit-monitor` 服务独立采集；多用户订阅端口或证书失败不会中断采集。单用户界面显示“本机用户 / 本机设备”，以后启用多用户时会复用同一内部身份。

SQLite 记录仅包含时间、用户、设备、目标域名/端口、内核和网络类型，不保存完整 URL、路径、查询参数、正文或订阅 token；仅有 IP 的目标会被丢弃。核心原始访问日志可能短暂包含连接源/目标 IP，达到大小上限并完成采集后会自动截断。默认逐条明细保留 7 天、每日汇总保留 30 天，即第 8～30 天只保留每天连接某域名的次数，不再保留逐条时间记录。默认“智能活动”会隐藏明确的广告/分析/遥测域名，并将同一设备对同一域名端口的 TCP、UDP 和重连按连续 10 分钟合并；过滤只影响界面，原始连接仍可查看，也不会阻断代理流量。保留期限、合并窗口和自定义隐藏/始终显示域名都可在独立设置中调整。

部分新版 Xray 在 `loglevel: none` 时不会创建 access 日志；监控启用期间会把错误日志级别最低提升为 `warning`，只为确保访问日志可写，停用监控时恢复启用前设置。

该监控统计的是域名连接次数，不是每个网站的精确流量；用户总流量仍以现有 Xray/Sing-box 统计为准。受加密 DNS、ECH、客户端复用连接和应用直连 IP 等因素影响，域名记录可能不完整。数据库、日志和备份均属于敏感数据，仅供 root 本机管理。

## 可选分布式服务器集群（API v3）

主菜单第 8 项默认关闭。启用后每台 VPS 都是对等成员：任意可信成员可在结构化白名单内管理其它成员，但不开放任意 Shell、不依赖 SSH。现有联邦服务每天进行一次轻量健康巡检（不增加服务或长连接）；配置、用户、额度、授权与订阅快照仍按需通过每节点签名事件链同步。协议端口、NAT、证书、Cloudflare 配置始终只保留在各自 VPS。

首次在任意 VPS 选择“一键开启本机联邦身份”，会生成独立身份密钥和本机 mTLS 证书。任意成员均可生成有效期 15 分钟、只可使用一次的 `lunjoin://` 加入地址；在另一台已启用的 VPS 粘贴后，Lun 会自动完成动态信任加载、成员广播、地区识别和订阅快照补发，无需再到其它服务器操作或逐台重启。收尾采用固定宽度 10 的 `1→10→100` 两层有界扩散：每批有唯一批次号和 180 秒截止时间，事件按签名哈希去重，最后只执行一轮收敛检查，避免重复全网广播与无响应等待。大型历史联邦的首次导入可使用最多 120 秒，不再因旧版 15 秒读取限制停在半配对状态。通信只需 TCP：普通 VPS 自动选择未占用高位端口，NAT VPS 只从已有“公网端口-内网端口”映射中分配；Lun 自动放行本机防火墙，默认不使用 443。

旧式 API v2 集群首次进入会显示安全迁移。迁移只转换本机状态，保留服务器编号、用户、Token 与订阅快照；不会复制旧共享 CA 私钥，也不会自动同步、刷新或更新旧成员。旧 API v2 记录显示为“待重新配对/未信任”，需要显式 `add-peer` 后才会激活。Shell 只接受后端 `nodes` JSON 中明确返回 `trusted=true` 的目标；未信任记录不可远控、不可同步 CDN 优选池，也不会进入一键更新。

服务器总览使用从 `01` 开始的永久编号，状态与地区均显示中文。双栈 VPS 会同时显示已交叉确认的 IPv4 和 IPv6，IPv4 排在前面并作为首选联邦通信地址；只有一种地址时只显示该地址。编号删除后不重排、不复用；并发编号冲突按签名事件顺序收敛。个人、多用户和聚合订阅共用节点名称：`[地区]协议[-线路信息][-地址变体]-服务器编号`，例如 `[德国-法兰克福]vless-xhttp-tls-tcp-01`。同一地区多台 VPS 自动按编号增加地区序号。

协议配置仅在目标 VPS 生效；协议重建、CDN 优选应用、核心更新、服务重启或手动刷新只要成功生成本机订阅，都会异步发布签名订阅快照。成员启动和客户端按需刷新还会主动拉取可达成员的最新签名快照，自动补齐一次推送失败造成的旧节点；相同正文不会重复制造事件。每台 VPS 使用相同聚合 Token，但输出自己的可达域名/IP 和公网订阅端口。启用联邦或完成旧版迁移时，若完整多用户模块未启用，Lun 会以现有 UUID、订阅 Token、NAT 内网/公网端口、Host 和可用 HTTPS 证书初始化 `lun-agent` 的订阅专用模式，停止旧 BusyBox 并清理其 cron/OpenRC 自启动。接管过程会保存原配置、服务、端口文件和 BusyBox 状态；任一步失败都会恢复原订阅，联邦不会半启用。以后启用完整多用户时会清除“仅订阅”标记并复用原 UUID/Token；停用联邦则恢复原 BusyBox，已经启用的完整多用户服务不受影响。

客户端 GET 由 `lun-agent` 立即返回最近可信聚合缓存，响应完成后才异步调用后端 `subscription-access` 补齐事件；同一 Token 在进程内 30 秒防抖，因此成员网络变慢或临时分区不会拖住订阅下载。服务启动和手动同步也会补齐。

远程请求在发送操作正文前核对目标成员的身份证书；不能因为另一台 VPS 同样受信任就误向它发出操作。更新、同步、订阅广播与健康检查均支持 IPv4 通信失败后尝试已登记的 IPv6；身份或 API 权限拒绝不尝试绕过。远程操作保存完整结果，同一请求成功重试返回原结果；失败、执行中或旧记录缺少结果时明确报错，不自动重执行。

开发验证可运行 `bash tests/run_offline_checks.sh`。检查只使用本地模拟接口和回环 TLS 服务，测试环境禁止 Python 访问非回环网络；GitHub Actions 在 Linux 执行同一套检查，不使用生产 VPS 或凭据。

健康巡检先尝试 IPv4，再尝试已登记 IPv6；任一路径通过身份校验即保持在线。三次日检均失败后，才向其它成员请求签名复核：候选以外成员多数确认不可达后自动撤销，两节点集群使用本机三次失败。票数不足仅显示“疑似离线”，不永久删除；任一有效可达投票取消本轮撤销。确认撤销后立即重建本机聚合订阅、广播签名撤销事件；暂时收不到通知的成员每 60 秒重试补齐，不重复创建撤销事件。超过两天未验证的旧“在线”状态显示“待检测”。恢复的已撤销 VPS 需以新身份重新加入，原编号不复用。这里检测的是联邦通信服务：服务停用、端口长期被阻断也会视为不可达，不以 ping 或旧订阅快照判断存活。

身份被撤销并完成本机清理后，重新进入“分布式服务器集群”仍会显示“一键开启本机联邦身份”，而不是停在“配置无效”。重新开启保留现有代理协议和本机数据，生成全新身份与新编号；原撤销记录继续阻止旧身份重新使用。

联邦服务启动、“立即按需同步”和“状态 / 修复”会分别交叉检查本机公网 IPv4 与 IPv6。任一地址族只有至少两个固定 HTTPS 探测源得到相同结果才会公布；IPv4 优先，双栈地址一起写入由节点本人签名的 `node.metadata` 事件。地址广播沿用 `1→10→100` 两层有界扩散；地址未变时不创建事件、不联系成员。该流程不改变节点 ID、证书、服务器编号、联邦端口、NAT 映射、协议或 Cloudflare 配置。联邦监听使用 IPv4/IPv6 双栈，TLS 握手在独立工作线程中限时完成，外部慢连接不会再堵塞其它成员更新。

远程动作仅限协议重建、服务管理、内核更新、防火墙、快照/恢复和脚本下发等固定白名单。“批量操作”先在一台服务器试运行，成功后最多 3 台并行；失败会回滚本轮已成功成员。移除成员会签发永久撤销墓碑，阻止旧证书和旧事件重放；恢复的已撤销成员必须生成新身份和新加入地址后重新加入。

“更新与维护 → 一键更新所有 VPS 代理脚本”默认下发本机当前版本，不访问 GitHub，适合先在一台 VPS 审查预览版再分发；也可选择先从 GitHub 更新本机再下发。脚本和集群程序使用现有 mTLS 通道传输，并分别验证语法、SHA-256 后原子替换。仅处理已信任成员，可输入编号排除目标；不可达成员单独报错，不回退已成功成员。本操作不自动同步协议、端口、NAT、证书或 CDN 优选池。

CDN 优选池同步仅处理本机 `cfip/cdnip` 地址。合并模式为来源优先、追加目标独有地址并去重；覆盖模式完全替换目标列表。它绝不传递 CDN Host、证书、Cloudflare Token、Origin Rules、Tunnel、协议模式或端口。菜单只允许选择 `trusted=true` 的成员，并对每个目标分别调用 `cdn-pool-preview` 显示新增/保留/删除差异；用户逐台确认后才调用 `cdn-pool-sync`。每台目标独立备份、应用、重建和失败回滚，一台失败不会造成其它目标的全局写入。

备份分两类：`federation-data` 联邦数据备份不含私钥，可载入其它成员并合并，绝不替换接收方身份；本机完整 `identity` 身份备份包含密码加密私钥，仅用于本机灾难恢复，`identity-restore` 会拒绝恢复仍在线的重复身份。

## 协议与域名变量

变量值为空表示随机端口，填写数字表示指定端口。

| 协议 | 变量 | CDN 优选 | Origin Rules 端口回源 | CF 隧道 / Argo |
| --- | --- | --- | --- | --- |
| VLESS TCP Reality Vision | `vlpt` | 否 | 否 | 否 |
| VLESS XHTTP Reality ENC | `xhpt` | 否 | 否 | 否 |
| VLESS XHTTP ENC | `vxpt` | 是 | 是 | 是（本机 HTTP） |
| VLESS WS ENC | `vwpt` | 是 | 是 | 是 |
| Shadowsocks-2022 | `sspt` | 否 | 否 | 否 |
| AnyTLS | `anpt` | 否 | 否 | 否 |
| Any-Reality | `arpt` | 否 | 否 | 否 |
| VMess WS | `vmpt` | 是 | 是 | 是 |
| Socks5 | `sopt` | 否 | 否 | 否 |
| Hysteria2 | `hypt` | 否 | 否 | 否 |
| TUIC | `tupt` | 否 | 否 | 否 |
| VLESS XHTTP TLS UDP（H3-only） | `xupt` | 否 | 否 | 否 |
| VLESS XHTTP TLS TCP/UDP | `xcpt` | 是（TCP；实验 UDP 443） | 是 | 否 |
| NaiveProxy H2/H3 | `nvpt` | 否 | 否 | 否 |
| Snell v6 | `snpt` | 否 | 否 | 否 |
| Tsubasa | `tspt` | 否 | 否 | 否 |

这里的“CF 隧道 / Argo”指通过普通 Public Hostname 发布 VLESS XHTTP、VLESS WS 或 VMess WS，不包括 Cloudflare 的专用 TCP 客户端模式。Origin Rules 只作用于 Cloudflare HTTP(S) 请求，因此 Reality、任意 TCP/UDP、QUIC/H3-only 和 Naive CONNECT 不能因为改写了端口就自动变成可用 CDN 协议。

示例：

```bash
vlpt="" vmpt="" hypt="" bash <(curl -Ls https://raw.githubusercontent.com/azk78lun-collab/FHLUN/main/lun.sh)
```

服务域名与证书：

| 变量 | 用途 |
| --- | --- |
| `domain` | 服务域名，用于 ACME 域名证书、TLS 节点 SNI，并默认作为普通节点客户端地址 |
| `certmode` | `self`、`origin`、`ca`、`domain`、`dns`、`ip`，默认 `self` |
| `acme_email` | Let’s Encrypt 账户邮箱 |
| `acme_dns` | acme.sh DNS provider，例如 `dns_cf`、`dns_ali` |

`certmode=self` 会生成本地 ECDSA 自签证书。`origin` 表示 Cloudflare Origin CA 等仅供服务商回源验证的证书，`ca` 表示公开 CA 签发证书。`domain` 自动优先使用已保存的 DNS API 凭据申请公开域名证书，没有凭据时才使用 HTTP-01；`dns` 强制使用 acme.sh 原生 DNS API。普通域名证书通常约 90 天。`ip` 使用 Let’s Encrypt short-lived IP 证书，有效期约 6 天并由 acme.sh 每日检查续期，不是 90 天证书。申请和安装采用临时目录校验、原子替换；失败时保留现有证书，绝不静默覆盖成自签。可使用 `lun cert-issue domain example.com` 或 `lun cert-issue ip 203.0.113.1` 单独执行。

### XHTTP TLS 与 NaiveProxy

三个新变量默认都不启用，只有显式设置变量或在菜单中勾选后才会安装：

| 协议 | 监听与放行要求 | 证书与订阅 |
| --- | --- | --- |
| `xupt` | Xray XHTTP + TLS + ALPN `h3`；放行对应 UDP 端口 | 路径 `UUID-xu`；支持自签、Origin CA 和公开 CA；输出分享链接与 Clash/Mihomo 节点 |
| `xcpt` | Xray XHTTP + TLS + ALPN `h2,http/1.1`；源站监听并放行 TCP 端口 | 路径 `UUID-xc`；支持风火轮全部证书模式；实验 CDN-UDP 仅要求客户端到 Cloudflare 边缘的 UDP 443，回源仍为 TCP |
| `nvpt` | Sing-box Naive，同一端口提供 H2/TCP 与 H3/UDP；必须同时放行 TCP/UDP | 用户名、密码均沿用 UUID；只接受与服务域名匹配、未过期且可由系统公开 CA 信任库验证的完整证书链 |

NaiveProxy 会在配置生成前拒绝自签证书、Cloudflare Origin CA、IP-only 证书、域名不匹配或不可信的证书链，并提示先从证书管理导入。运行状态分别保存在 `~/lun/port_xu`、`~/lun/port_xc`、`~/lun/port_nv`。

Sing-box 1.13 原生 VLESS 出站不支持 XHTTP transport，因此 `xupt/xcpt` 不写入 `sbox.json` 伪兼容项；它们仍会写入通用分享链接和 `clmi.yaml`。NaiveProxy 会写入 H2/H3 两种 Sing-box 节点，但不会写入当前不支持 Naive 的 Clash/Mihomo 订阅。Linux 客户端使用 Sing-box Naive 出站时，还要同时部署官方发行包中的 `libcronet.so`；服务端 Naive 入站不依赖该动态库。

IPv6-only VPS 可以使用 HTTP-01。脚本检测到域名只有 AAAA 时会让 acme.sh 使用 IPv6 监听；AAAA 必须指向本机公网 IPv6，并且公网 TCP 80 必须可达且未被其他进程占用。域名同时存在 A 和 AAAA 时，Let’s Encrypt 会优先验证 IPv6，因此错误的 AAAA 也会导致申请失败。失败时菜单会显示 A/AAAA、本机地址、80 端口占用，并把 acme.sh 完整输出保存到 `~/lun/acme_issue.log`。无法开放 80 或域名使用橙云时建议使用 DNS API 模式。

引导式安装的证书步骤和“证书管理”菜单都支持搜索并导入本机证书。建议将证书与私钥放入 `~/lun/import/`；脚本也会自动搜索 `~/lun`、`/root/key`、`/root/cert`、`/root/ygkkkca`、acme.sh 与 Let’s Encrypt 常用目录，通过公钥匹配证书和私钥。发现多个证书时会优先推荐“域名匹配、未过期、私钥匹配、服务商/CA 签发”的证书；输入编号可自行选择，输入 `0` 返回，直接回车导入推荐项。

DNS API 凭据按 acme.sh 原生环境变量保存到 `/root/lun/cert.env`，权限为 `600`。

### IPv6 内核下载

纯 IPv6 VPS 无法访问 GitHub Release 时，脚本会使用内置的双栈静态镜像下载配套内核。可通过 `coremirror="https://mirror.example.com:8443/fhlun"` 指定自己的镜像，或设置 `coremirror=off` 仅使用 GitHub Release。

镜像主机使用 Nginx 提供文件：HTTP 80 继续保留给 ACME，HTTPS 使用 8443 并同时监听 `[::]:8443`，由 `fhlun-core-mirror.timer` 每日执行同步；可在镜像主机运行 `systemctl status fhlun-core-mirror.timer` 查看状态，或运行 `systemctl start fhlun-core-mirror.service` 立即同步最新 Release。可复用仓库中的 [`deploy/nginx/fhlun-core-mirror-8443.conf`](../deploy/nginx/fhlun-core-mirror-8443.conf)。

Reality、Argo 和 CDN 仍然独立：

| 变量 | 用途 |
| --- | --- |
| `reym` | Reality / Any-Reality 的 SNI 伪装域名 |
| `cdnym` | CDN 回源 Host 域名（已解析到 VPS 的域名，CF 通过它回源到你的服务器） |
| `argo` | 填写 `vmpt`、`vwpt` 或 `vxpt` 启用 Argo |
| `agn` | Argo 固定隧道域名 |
| `agk` | Argo 固定隧道 token |
| `cfip` | CDN 优选 IP 或域名（客户端连接的 CF 入口地址），可填多个；留空时尝试从已橙云的 `cdnym` 自动解析 CF 边缘 IP |
| `argoip` | Argo 优选 IP 或域名（与 cfip 独立），可填多个值 |
| `cdnmode` | `standard` 同端口模式；`rewrite` 为普通/NAT VPS 通用的 Origin Rules 回源端口改写模式 |
| `cdnpt` | 改写模式的 Cloudflare 边缘端口；支持下列全部官方 HTTP/HTTPS 代理端口 |
| `cdnproto` | CDN 节点协议：默认 `xhttp`；`all` 兼容输出 XHTTP、VLESS WS、VMess WS |
| `addrmode` | 普通节点地址输出：`domain`、`ipv4`、`ipv6`、`dual`、`all` |

`agk` 可直接粘贴完整的 `cloudflared.exe service install ey...` 命令，脚本会自动提取 `ey...` token。

### CDN 优选 IP 加速说明

CDN 优选 IP 的工作原理：客户端连接 Cloudflare 优选地址（节点里的 `add/cfip`），Cloudflare 通过回源域名（`host/cdnym`）回源到你的 VPS。服务器访问外网默认仍直连 VPS；只有启用 WARP 出站时，目标网站才可能显示 WARP/Cloudflare IP。

启用 Origin Rules 端口回源后，如果普通节点地址与 `cdnym` 使用同一个域名，Lun 会自动让直连节点改用源站 IP；CDN/回源节点仍使用 `cdnym` 和 `cfip`。这样可避免橙云域名把 Reality、直连 TLS 等连接送到 Cloudflare 边缘。该保护同时适用于 NAT VPS 和普通 VPS，不改变 UUID、端口、证书、TLS SNI 或 HTTP Host。若确实需要域名直连，请单独准备一个 DNS-only（灰云）域名作为 `addym`。

**使用条件：**
1. 设置 `cdnym`：Cloudflare 接收请求时使用的 Host 域名。
2. 设置 `cfip`：可混合填写多个 IPv4、IPv6 或域名，也可直接粘贴 `108.162.198.211:2083#JP 电信优选[64ms 160Mbps]` 一类单行或多行测速结果。脚本会自动删除端口、`#` 备注、延迟/带宽说明并去重，只保存干净地址；原有 `1.1.1.1 2.2.2.2` 格式保持兼容。留空时只采用从已橙云 `cdnym` 解析到且不等于本机公网地址的 IP；无法确认橙云时不会再自动塞入第三方优选域名。
3. 客户端直接连接 `cfip` 时，不依赖客户端把 `cdnym` 解析到哪个地址，但 Host 对应的 DNS 记录仍必须开启橙云，Cloudflare 才会承载该 Host 并执行 Origin Rules。脚本以实际 CF 边缘诊断为准。
4. 一键 CDN 在只安装 XHTTP 类协议时使用 `cdnproto=xhttp`；检测到 VLESS WS 或 VMess WS 时自动切换为 `cdnproto=all`，同时生成对应 WS CDN 节点。`xcpt` 只在 Cloudflare HTTPS 边缘端口生成 CDN-TCP。

**`cdnproto=xhttp`：** VLESS XHTTP（非 Reality）与已启用的 VLESS XHTTP TLS
**`cdnproto=all`：** 在上项基础上额外生成 VMess WS、VLESS WS；菜单检测到已安装 WS 类协议时自动采用
**不支持普通 CDN 的协议：** Reality、XHTTP TLS UDP（`xupt`）、NaiveProxy、AnyTLS、Hysteria2、TUIC、Shadowsocks、Socks5（保留直连节点）

Cloudflare 橙云支持端口：

```text
HTTP（明文）：80、8080、8880、2052、2082、2086、2095
HTTPS（加密）：443、8443、2053、2083、2087、2096
支持但缓存已禁用：2052、2053、2082、2083、2086、2087、2095、2096、8880、8443
```

首次设置或新增支持 CDN 的协议时，端口回车随机会优先从未占用的 CF 官方端口中匹配：VLESS XHTTP、VLESS WS、VMess WS 使用 HTTP 端口组，XHTTP TLS TCP/UDP 使用 HTTPS 端口组；自动随机默认排除热门的 `443`。若端口池中没有可用 CF 端口，脚本会回退普通随机端口并用黄色提示后续必须配置 Origin Rules。`xupt`、Reality 和 NaiveProxy 仍按普通端口处理，不套普通 CDN。

**激进 443 测试模式：** 如果要测试 XHTTP TLS CDN-UDP 的 443 直回源，必须在协议端口提示处手动输入 `443`，不能依赖回车随机。443 可能已被 Nginx、Web 面板或其他服务占用；首次设置前请使用 `ss -ltnp` 或 `lsof -i:443` 查明 PID，确认业务影响后手动停止服务或 `kill` 对应 PID。Lun 不会自动杀掉未知占用进程。`xcpt=443` 时为 443→443，不需要 Origin Rule；若 443 不能献祭，则使用其他 HTTPS 源站端口，并为 Cloudflare 边缘 443 配置 Origin Rule。

普通 VPS 在协议端口本身属于 Cloudflare 官方端口时可以继续使用同端口 CDN；协议端口不适合 CF 时，脚本自动启用 Origin Rules。XHTTP TLS 的实验 CDN-UDP 固定需要 Cloudflare 边缘 `443`，但源站不必监听 `443`，可用 Origin Rule 将 `443` 回源到随机 HTTPS 源站端口。普通 VPS 的规则目标是本机协议监听端口，NAT VPS 的规则目标是该协议的 NAT 公网映射端口。例如 `xcpt` 为内网 `8080`、映射 `50080 → 8080` 时，XHTTP TLS 节点使用 Cloudflare 边缘 `443`，而 Origin Rule 的目标端口填写公网 `50080`。不要把内网 `8080` 当成 TLS 节点边缘端口，也不要只按 HTTP/HTTPS 分流；必须使用菜单输出的 `http.host + ssl + UUID-xc Path` 精确表达式。普通明文 `vxpt` 才使用 `UUID-vx` 及其对应的 HTTP 边缘端口。

是否需要 Origin Rules 的判断依据是“Cloudflare 边缘端口是否等于源站公网端口”，不是简单按普通/NAT VPS 区分。普通 VPS 的 `2083 → 2083`、以及服务商已做 `2083 → 内网端口` 的 NAT VPS，都属于同端口 CDN，不需要 Cloudflare 端口改写；但 Host DNS 记录仍必须开启橙云。只有例如边缘 `443 → 源站公网 50080` 这种端口不同时才需要 Origin Rules。

NAT VPS 需要先在服务商/端口转发处建立“公网端口 → 内网监听端口”。随后进入 `lun → 入口网络管理 → Cloudflare Origin Rules`：已经在 Cloudflare 控制台建好规则时选“手动登记已设置的规则”，输入客户端使用的 CF 边缘端口和规则里的 Destination port；尚未配置时可选“一键自动部署 / 修复”。Lun 会核对 NAT 公网端口确实映射到所选协议，风火轮则自动放行系统防火墙中的内网监听端口；服务商安全组与公网 NAT 映射仍属于外部控制面。若公网映射本身不是 CF 官方边缘端口，也可以作为 Origin Rules 的回源目标，不能把内网端口直接写成 CDN 节点端口。

手动登记不需要 Cloudflare API Token。自动配置打开 [Cloudflare API Tokens](https://dash.cloudflare.com/profile/api-tokens)，选择“创建令牌 → 创建自定义令牌”，不要使用账户 API 令牌。一个 Token 可同时服务 DNS-01、橙云、Origin Rules、区域 SSL 设置与 Tunnel；添加六行：`区域 → 区域 → 读取`、`区域 → DNS → 编辑`、`区域 → Origin Rules → 编辑`、`区域 → 区域设置 → 编辑`、`账户 → Cloudflare Tunnel → 编辑`、`账户 → 账户设置 → 读取`。资源可只选当前账户和域名。脚本只需要创建结果中的令牌正文，不需要 Token ID、用户 ID、账户 ID或邮箱；输入时会直接显示。令牌之后保存在 `~/lun/cdn_cloudflare_token`（权限 `600`）。

一键部署会自动开启该 Host 的橙云，按 `Host + 边缘端口 + TLS + UUID Path` 写入精确回源规则，将规则排在现有规则之后，按证书设置 Full/Full (Strict)，在 XHTTP TLS 443 模式开启 HTTP/3，等待生效后验证并刷新订阅。脚本只替换同一 Host 的旧 `tls/nottls` 宽泛规则及自身创建的规则，其它用户规则会保留；更新规则前会在 `~/lun/cdn_cloudflare_backup.json` 保存快照，API 中途失败会自动回滚。

“手动登记已设置的规则”会保存 Host、协议、CF 边缘端口、回源目标端口和 UUID Path，不修改 Cloudflare。以 NAT 映射 `50080→8080` 为例：VLESS XHTTP 的控制台规则若已设置为边缘 `8080`、Destination port `50080`，就在菜单输入 `8080` 和 `50080`。重建后 Lun 信任这项登记并直接输出对应 CDN-TCP 节点；XHTTP TLS 的实验 CDN-UDP 仍必须经过 HTTP/3 实测，不会仅凭手动登记伪造。

“输入单协议回源端口”支持直接粘贴 NAT 公网端口。例如输入 `50080` 且现有映射为 `50080→8080` 时，Lun 会自动把所选协议的真实监听端口迁移到内网 `8080`，重建配置并将 Cloudflare 回源目标设为公网 `50080`；普通 VPS 则直接迁移到输入端口。若多个协议错误共用同一内网端口，“一键自动部署 / 修复”会优先从未占用的 NAT 映射和对应 CF HTTP/HTTPS 端口中自动拆分，避免 Xray `SO_REUSEPORT` 随机命中错误入站。

HTTPS 端口组会让 Lun 为 CDN 兼容入站启用源站 TLS。自签证书在 Cloudflare 使用 Full；匹配 Host 的公开 CA 或 Cloudflare Origin CA 证书可使用 Full (Strict)。切换边缘端口只重建配置并重启服务，不重新下载内核。

`xcpt` 的 CDN-TCP 只会在 Cloudflare 官方 HTTPS 边缘端口生成。实验性 CDN-UDP 只会在边缘端口严格为 `443` 且实测入口公布 HTTP/3 时生成，因为 HTTP/3 使用 QUIC/UDP 443。手动填写 CF 优选 IP 只会改变客户端连接的边缘地址，不能替灰云 Host 创建 Cloudflare 路由；灰云偶尔命中仍留存的边缘配置不属于官方保证。稳定用法是让 Host 开启橙云，并以 Lun 的实际连通诊断为准。若条件不满足，脚本只显示警告，不会把 UDP 节点伪装成可用配置。参考 [Cloudflare HTTP/3](https://developers.cloudflare.com/speed/optimization/protocol/http3/) 与 [Cloudflare 代理端口](https://developers.cloudflare.com/fundamentals/reference/network-ports/)。

刷新订阅时，未手动登记的 XHTTP TLS 会用首个 Cloudflare HTTPS 入口作为快速样本，对比本机 Xray 与边缘响应。首项失败会立即停止，不再逐个等待全部优选 IP；首项成功后其余 IP 复用同一 Host 和规则直接生成。只有实测入口公布 HTTP/3 时才输出实验 CDN-UDP。手动登记的规则直接生成 CDN-TCP，但不会据此伪造 CDN-UDP。

**示例：**

普通 VPS：

```bash
vxpt="" cdnym="proxy.example.com" cfip="108.162.198.31 2606:4700::6810:1234" cdnproto="xhttp" bash <(curl -Ls https://raw.githubusercontent.com/azk78lun-collab/FHLUN/main/lun.sh)
```

普通 VPS 的 XHTTP TLS 随机源站端口会优先分配未占用的 Cloudflare HTTPS 端口（默认排除 443）；可直接测试 HTTPS CDN-TCP：

```bash
xcpt="" cdnym="proxy.example.com" cfip="108.162.198.31" bash <(curl -Ls https://raw.githubusercontent.com/azk78lun-collab/FHLUN/main/lun.sh)
```

需要实验 CDN-UDP 时，进入 Origin Rules 选择一键部署即可：若 `xcpt` 不是 443，Lun 自动把边缘 `443` 按 `UUID-xc` Path 回源到该 XHTTP TLS 源站端口；若 `xcpt=443` 则使用 443→443，并自动开启 HTTP/3。手动 CF 优选 IP 不能替灰云 Host 建立边缘路由，一键部署会自动开启橙云并执行连通诊断。

NAT VPS Origin Rules：

```bash
vpsmode="nat" vxpt="8080" ptmap="50080-8080" cdnym="proxy.example.com" cfip="108.162.198.31" cdnmode="rewrite" cdnpt="8080" cdnproto="xhttp" bash <(curl -Ls https://raw.githubusercontent.com/azk78lun-collab/FHLUN/main/lun.sh)
```

XHTTP TLS + NaiveProxy（`24443/UDP`、`25443/TCP`、`26443/TCP+UDP`）：

```bash
domain="proxy.example.com" certmode="domain" xupt="24443" xcpt="25443" nvpt="26443" bash <(curl -Ls https://raw.githubusercontent.com/azk78lun-collab/FHLUN/main/lun.sh)
```

HTTP 端口组节点会显式写入 `security=none`，HTTPS 端口组节点写入 TLS。节点名称同时包含边缘模式、端口和 `cf01/cf02` 优选入口序号，避免 v2rayN 在切换模式后沿用旧的 TLS/Reality/PublicKey 字段。新版 CDN 名称不再显示冗长的 `DOMAIN/IPv4/IPv6` 和主机名；显式填写的域名入口仍会正常保留。

如果 v2rayN 仍显示旧的 `vl-xhttp-enc-CDN-HTTP-8080-DOMAIN-*`，但服务器 `~/lun/jhsub.txt` 已无该名称，它属于客户端缓存或以前手动导入的节点，需要在 v2rayN 删除旧节点后重新更新订阅；服务端无法远程删除客户端本地缓存。

## 普通节点地址输出

菜单路径：`lun` → `高级设置` → `节点地址输出`。可选择仅域名、仅 IPv4、仅 IPv6、IPv4+IPv6、域名+IPv4+IPv6。选择结果保存到 `$HOME/lun/address_mode`，刷新订阅后仍然有效。

| `addrmode` | 输出内容 |
| --- | --- |
| `domain` | 仅域名 |
| `ipv4` | 仅 IPv4 |
| `ipv6` | 仅 IPv6 |
| `dual` | IPv4 和 IPv6 |
| `all` | 域名、IPv4 和 IPv6 |

只输出一种地址时，节点名不显示地址类型；同一协议同时输出多个地址时，使用紧凑的 `D4`、`V4`、`V6` 区分域名、IPv4 和 IPv6。CDN 节点继续只使用 `cfip`，Argo 节点继续只使用 `argoip`，并分别使用 `cf01`、`ar01` 这类候选编号区分入口。

当 `cdnmode=rewrite` 且所选直连域名与 Origin Rules 的 `cdnym` 相同时，橙云域名不会写入直连节点：`domain` 自动切换为可用源站 IPv4（无 IPv4 时用 IPv6），`all` 只保留源站 IPv4/IPv6。NAT VPS 使用映射后的公网端口，普通 VPS 使用协议监听端口；两者都使用源站 IP 作为直连地址。CDN 和端口回源节点不受此切换影响。

### 兼容 addym/addout

`addym` 用于把普通节点客户端里的 `address/server/add` 从 VPS IP 替换为你自己的域名或 IP。它不会改变 Reality SNI、WS/XHTTP Host、Argo 域名或 Argo 优选地址。

```bash
vlpt="" addym="proxy.example.com" addout="replace" bash <(curl -Ls https://raw.githubusercontent.com/azk78lun-collab/FHLUN/main/lun.sh)
```

`addout` 支持：

| 值 | 行为 |
| --- | --- |
| `off` | 只输出 VPS IP |
| `replace` | 普通节点地址替换为 `addym` |
| `both` | 同时输出 IP 和 DOMAIN 普通节点 |

旧变量继续兼容；设置 `addrmode` 后以新的统一地址模式为准。未设置 `addrmode` 时仍按原有 `addym/addout/ippz` 行为读取。

## NAT VPS 端口映射

`ptmap` 用于 NAT VPS 的外网端口到内网监听端口映射，只影响节点链接、订阅链接、`jhsub.txt`、`sbox.json`、`clmi.yaml` 里的客户端端口，不写本机 iptables。

格式为 `外网端口-内网监听端口`，多个映射用空格分隔：

```bash
ptmap="50001-2096 50002-8443" vlpt="2096" anpt="8443" bash <(curl -Ls https://raw.githubusercontent.com/azk78lun-collab/FHLUN/main/lun.sh)
```

安装后也可通过 `lun` → `入口网络管理` → `VPS 类型 / 端口池 / 快速改端口` → `NAT 公网端口映射` 修改或清除。

映射必须保持公网端口唯一。同一个内网端口对应多个公网端口时，脚本会保留首次出现的映射，并用黄色提示跳过后续项；完全重复的映射会自动去重。同一个公网端口若指向不同内网端口，会用红色指出冲突并拒绝整次输入。例如 `50080-80 50081-80` 会保留 `50080-80`、忽略 `50081-80`。

## 端口池

普通 VPS 只需要设置一个端口池，协议端口和节点订阅分享端口随机时会直接从池内取值。NAT VPS 推荐使用 `inpool/outpool` 分别设置内网端口池和外网端口池；设置外网端口池后，会按位置自动映射到内网端口池，只改变客户端看到的端口，不写 iptables。随机取端口时会跳过已被当前协议、订阅服务或 NAT 映射占用的端口；手动映射按上一节的公网唯一、内网保留首项规则处理。

```bash
inpool="1000+1010 8080" outpool="50000+50010 50080" vwpt="" sub="y" bash <(curl -Ls https://raw.githubusercontent.com/azk78lun-collab/FHLUN/main/lun.sh)
```

规则：

| 格式 | 行为 |
| --- | --- |
| `2096` | 普通端口 |
| `1000+1010` | 连续端口范围，表示 1000 到 1010 |
| `1000..1010` | 兼容的连续端口范围 |

旧变量 `portpool` 仍兼容，NAT 模式下支持 `50001-2096` 这种 `公网端口-内网监听端口` 映射项，并会自动补充到 `$HOME/lun/port_map`。安装后可通过 `lun` → `入口网络管理` → `端口池` 修改。

## 本地订阅

安装时启用：

```bash
sub="y" subid="mytoken" subpt="30080" vlpt="" bash <(curl -Ls https://raw.githubusercontent.com/azk78lun-collab/FHLUN/main/lun.sh)
```

订阅地址默认只输出 IPv4。单用户模式可在 `lun` → `节点订阅分享` 中修改订阅 token/端口、切换 `ipv4`、`ipv6`、`both`，或进入“服务器身份 / 节点命名”查看编号、自动识别及手动修正地区；多用户模式的 token 按设备管理，应在“多用户管理”中查看或轮换。无 IPv6 时会自动跳过 IPv6 订阅地址。NAT VPS 下订阅 URL 会显示公网端口，服务仍监听内网端口。刷新时会识别订阅自身的 httpd 或 `lun-agent`，不会把原端口误判为协议占用；若确实撞到协议或外部进程，会从完整映射/端口池中自动选择空闲端口，普通 VPS 的自动随机端口使用 `20000-65535`。修改订阅或服务器身份时只刷新分享文件和相关服务，不会改变 UUID、协议端口、证书或代理参数。

生成内容包括：

```text
$HOME/lun/jhsub.txt
$HOME/lun/clmi.yaml
$HOME/lun/sbox.json
```

## 二进制资产

### 本机凭据与动态域名

- “修改 UUID”会同时校验并更新本机入站凭据、XHTTP/WS 路径及个人/多用户订阅。失败恢复原配置，不更换订阅 Token、端口、证书或集群身份。
- 旧安装发生“订阅与核心凭据不一致”时，可执行 `lun identity-reconcile`，按当前已保存的 UUID 修复；此命令不会加入集群或重新配对。
- 自动地址模式优先采用已配置的服务域名。仅开启回源配置不会强制改成 IP；DNS 实际指向 Cloudflare 代理时，直连节点才使用实时源站 IP。手动选择 IPv4/IPv6 的设置仍有效。
- 动态域名可以避免 IP 变更后订阅仍引用旧 IP，但不能解决客户端到 VPS 的路由故障，或 CDN 的重定向、回源配置错误。

### 内核文件

风火轮 使用本仓库 release tag `lun` 下的资产：

```text
xray-amd64
xray-arm64
sing-box-amd64
sing-box-arm64
```

如需自行发布 Docker/SAP 镜像，默认建议使用：

```text
ghcr.io/azk78lun-collab/lun:latest
```
