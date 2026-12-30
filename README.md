# 兆能 ZN-M2 定制 FanchmWrt 固件（GitHub Actions 云编译）

给 **兆能 ZN-M2（IPQ6000 / qualcommax ipq60xx，512MB RAM，已拆 WiFi 天线）** 用的 **FanchmWrt 25.12.7** 云编译工程。
Fork 或上传到自己的 GitHub 仓库后，在 Actions 里点一下就能编译并发布固件。

- 上游：<https://github.com/fanchmwrt/fanchmwrt>，分支 `fanchmwrt-25.12.7`（内核 6.12.122，OpenWrt 25.12.7 基线，含 uhttpd、dnsmasq、odhcpd、procd 等安全修复）
- 板级移植：zn_m2 设备定义、DTS、LED、网络、升级检测取自同硬件无 WiFi 移植（`osGex0o0II/FanchmWrt` 的 `codex/zn-m2-25.12.6`），并修正了网口标签物理顺序
- 编译框架：本项目自带 `.github/workflows/build.yml`，固定上游提交、第三方包提交，结果可复现

## 固件内容

| 项目 | 说明 |
| --- | --- |
| 设备 | 仅 `zn_m2`（兆能 M2），qualcommax / ipq60xx |
| 无线 | **无**：不编 ath11k 驱动、ath11k 固件、wpad，DTS 内 `&wifi` 与 `&q6v5_wcss` 均 disabled |
| USB | **无**：关闭 USB3/dwc3 等默认 USB 包 |
| FanchmWrt 特性 | `fwxd`、`kmod-fwx`、FWX 应用过滤/行为管理/QoS/网络拓扑/URL 过滤/主题 `luci-theme-fanchmwrt` 全套保留 |
| HomeProxy | `luci-app-homeproxy 20260914-r1` + `sing-box 1.14.9`（VIKINGYFY/packages 提交 `1acb468`，最后一个兼容 1.14 TUN 栈的 HomeProxy；不用 1.15 beta），Go 使用 feed 自带的 `golang1.27`（1.27.5）编译 |
| Lucky | `luci-app-lucky` + `lucky 3.5.0`（gdy666/luci-app-lucky，arm64 预编译二进制） |
| ZeroTier | `zerotier 1.16.2` + `luci-app-zerotier`（ImmortalWrt 25.12 分支的纯 JS LuCI 页面）；同时合入 ImmortalWrt 的 `zerotier-fw4` / hotplug / 防火墙 include 脚本，LuCI 的 Allow input/forward/Masq 开关真正生效；首次启动的 uci-defaults 还会把 `zt*` 默认加入 `lan` 防火墙区域，零配置即可从外部访问路由器与 `192.168.1.0/24` |
| 中文 | `CONFIG_LUCI_LANG_zh_Hans=y`，HomeProxy / Lucky / ZeroTier 中文包 |
| 安全更新 | 基线升级到 OpenWrt 25.12.7：修复 uhttpd `/ubus` 未登录 root 命令执行（GHSA-788h-w5m4-j5xv，CVSS 9.8，uhttpd 升至 `2026-11-05`）、uhttpd DoS、dnsmasq 多项 CVE、odhcpd、busybox、hostapd、procd 沙箱逃逸等；内核升至 6.12.122（含 CVE-2026-139281 IPv6 防火墙绕过修复）。ucode 为 25.12.7 自带的 2026-07-09，支持 `export function`，HomeProxy rpcd 插件可正常加载 |
| 默认地址 | `http://192.168.1.1`（FanchmWrt 上游默认），默认账号 `root`，默认密码 `password`，首次登录后请立即修改 |

## 三步编译

### 第一步：放到自己的 GitHub 仓库

**方式 A（推荐）**

1. 打开 <https://github.com/new> 新建 **Public** 仓库，不要勾选 README / .gitignore / License。
2. 把本目录**解压后的全部内容**（包含隐藏的 `.github` 文件夹）拖进新仓库页面的 “uploading an existing file”，或命令行推送：

```bash
cd zn-m2-fanchmwrt-ci
git init && git add . && git commit -m "ZN-M2 FanchmWrt build"
git branch -M main
git remote add origin https://github.com/<你的用户名>/<仓库名>.git
git push -u origin main
```

**方式 B**：直接把这个目录当成独立仓库用 GitHub Desktop 上传也可以（必须保留 `.github/workflows/build.yml`）。

### 第二步：先跑 TEST 校验（几分钟）

Actions → **Build ZN-M2 FanchmWrt** → **Run workflow** → 把 `TEST` 勾成 **true** → 运行。
跑完后下载本次的 `config-*` 工件，核对这几行应为 `=y`：

```
CONFIG_TARGET_qualcommax_ipq60xx_DEVICE_zn_m2=y
CONFIG_PACKAGE_fwxd=y
CONFIG_PACKAGE_kmod-fwx=y
CONFIG_PACKAGE_luci-app-homeproxy=y
CONFIG_PACKAGE_sing-box=y
CONFIG_PACKAGE_lucky=y
CONFIG_PACKAGE_luci-app-lucky=y
CONFIG_PACKAGE_zerotier=y
CONFIG_PACKAGE_luci-app-zerotier=y
```

工作流里的 `check-config.sh` 会自动校验这些项，并把结果打在日志里；任何一项缺失会直接报错停下。

### 第三步：正式编译

再点一次 **Run workflow**，`TEST` 保持 **false**。
首次全量编译约 2–3 小时（之后 `dl` 与 ccache 缓存会快）。完成后固件同时出现在：

- 本次运行页面的 **Artifacts**：`zn-m2-fanchmwrt-25.12.7-<序号>`
- 仓库的 **Releases**（自动创建的 tag）

下载文件名里含 **`zn_m2`** 的固件：

| 文件名包含 | 用途 |
| --- | --- |
| `zn_m2-...-squashfs-factory.ubi` | U-Boot 网页刷机（`http://192.168.1.1`，电脑设为 `192.168.1.2/24`） |
| `zn_m2-...-squashfs-sysupgrade.bin` | 已在 OpenWrt/FanchmWrt 中，LuCI「系统 → 备份与升级」升级 |

## 刷机前必读（512MB / 无 WiFi 机型）

1. **CDT 必须匹配 512MB**：改机后若 CDT 仍是 256MB，内核只认 256MB，跑插件容易卡死。请先向改机方确认已刷 512M CDT（如 `cdt-AX18_AX18_512M.bin`）。
2. **建议合并分区（扩容）版 U-Boot**：固件含 Lucky、sing-box 后体积明显变大，原版 U-Boot 的 rootfs 约 50MB 可能装不下。请使用与分区表匹配的扩容版（如 `uboot-cmiot-ax18-mod.bin`，rootfs ≈96MB），并确认 U-Boot / CDT / 分区表是同一套方案。
3. **刷写过程中不要断电**。刷机有风险，请确认固件与机型、U-Boot 方案匹配后再动手。
4. 刷完访问 `http://192.168.1.1`，默认账号 `root`、默认密码 `password`（FanchmWrt 上游默认），首次登录请立刻在「系统 → 管理权」修改密码。
5. **HomeProxy 配置需要重置**：本版 HomeProxy 从 `20261216` 回退到最后一个兼容 sing-box 1.14 的 `20260914-r1`，配置结构差异较大，旧配置（`/etc/config/homeproxy`）可能与旧版页面/生成脚本不兼容。sysupgrade 时若勾选了保留配置，刷完后如 HomeProxy 页面打不开或服务启动失败，SSH 执行 `rm -f /etc/config/homeproxy && rm -rf /etc/homeproxy && reboot`，然后在页面重新添加节点即可（Lucky / ZeroTier 配置不受影响）。

## 常见问题

- **为什么不用上游 FanchmWrt 的官方固件？** FanchmWrt 官方 25.12 尚未包含 zn_m2，本工程把 zn_m2 移植进去了；官方固件也不含 HomeProxy / Lucky。
- **编译失败先看哪里？** 看 Actions 日志里 `Configure` 一步的 `check-config.sh` 输出；`make defconfig` 后如果某包名未被选中，说明依赖未满足或被重名覆盖。
- **sing-box 为什么用 golang1.27？** sing-box 1.14.9 的 `go.mod` 要求 `go >= 1.26`，而 FanchmWrt 锁定的 packages feed 默认 golang 仍然偏旧，因此把 sing-box 的构建依赖改为 feed 同版本里的 `golang1.27`（25.12.7 feed 中为 1.27.5）。
- **为什么把 sing-box 从 1.15 beta 换成 1.14.9？** 之前使用的 `1.15.0-beta.4` 属于开发测试分支，停用 HomeProxy 时出现过 sing-box 被强制结束、TUN `auto_redirect` 的 `inet sing-box` nft 表和 `ip rule` 残留的问题：流量继续被重定向到已不存在的代理端口，表现为必须重新启用 HomeProxy 或重启路由器才能联网。现在改用 `1.14.9` 稳定版，并配套最后一个兼容 1.14 TUN 栈的 `luci-app-homeproxy 20260914-r1`（VIKINGYFY/packages 提交 `1acb468`）；同时在 HomeProxy 的 `service_stopped`（procd 真正停止 sing-box 之后）加入 `/usr/libexec/homeproxy-cleanup`，即使 sing-box 异常退出也会清掉残留的 nft 表、fw4 include 和 priority 1 规则。
- **ZeroTier 显示运行但外面访问不到？** 2026-12-24 之前的构建缺少 ImmortalWrt 的 `zerotier-fw4` 联动脚本，LuCI 开关无效且 `zt*` 不在任何防火墙区域，已在本次构建修复：后续构建首次启动会自动把 `zt*` 加入 `lan` 区域，并启用 LuCI 的防火墙选项。旧固件可手动执行 `uci add_list firewall.@zone[0].device='zt*'; uci commit firewall; /etc/init.d/firewall restart` 临时放行。
- **打开 HomeProxy 报 `RPC call to luci.homeproxy/domainlist_read failed ... Object not found`？** 旧版 FanchmWrt 25.12.6 自带的 ucode（2026-01-16）不支持 `export function` 写法，rpcd 加载 `luci.homeproxy` 脚本失败。工程现已整体切到 FanchmWrt 25.12.7，自带 ucode 2026-07-09（支持该语法），不再需要单独覆盖 ucode 包。
- **为什么要升级到 FanchmWrt 25.12.7？** OpenWrt 25.12.7 修复了 uhttpd `/ubus` 未授权 root 命令执行（CVSS 9.8）等一批默认启用组件的安全漏洞，而上游 `fanchmwrt-25.12.6` 分支未回迁这些补丁。本工程已切换 `SOURCE_BRANCH=fanchmwrt-25.12.7`、固定提交 `68ef4f9621ce990502ff82c487c97cfb18fdd239`，并校验 uhttpd 为 `2026-11-05`、内核为 6.12.122；同时把 `feeds.conf.default` 中未锁定的 `fanchmwrt-packages` feed 固定到 `0b0d9a1d`，保证可复现。
- **想把设备拉黑，页面显示“未联网”但设备还能上网？** 上游的拉黑逻辑在 `fwxd` 里只把 MAC 写进 UCI `mac_blacklist.base.mac_list`（页面“联网权限”直接读 UCI，所以立刻显示“未联网”），真正的拦截要等 `rule_manager` 每 10 秒轮询后把列表写入 `/dev/fwx`，且依赖 `fwx.macfilter.enable=1`、网关模式和 `fwx` 内核过滤链路正常；任一环节延迟或失效就会出现“页面已拉黑、设备仍能上网”。本工程做了两层加固：`scripts/patch-fwxd.sh` 给 `fwxd` 打补丁，在拉黑/解除拉黑成功后立即执行 `/usr/libexec/fwx-blacklist-sync`；该脚本把 UCI 黑名单同步成独立的 nftables 表 `inet fwx_blacklist`（`ether saddr @mac_list drop`，forward 钩子 priority -5），不依赖 `rule_manager` 与 `fwx` 内核模块，并且每次增删都整表重建，解除拉黑同样立即生效。另由 `/etc/init.d/fwx-blacklist`（`S97`，在 firewall 之后）在开机时自动重建。排查可执行：
  ```sh
  uci show mac_blacklist            # 黑名单 MAC 列表
  nft list table inet fwx_blacklist # 兜底表是否已生成、MAC 是否在集合里
  cat /proc/sys/fwx/macfilter_enable; uci get fwx.macfilter.enable  # fwx 原生开关
  cat /tmp/log/rule_manager.log; ps w | grep rule_manager           # rule_manager 是否在跑/报错
  ```
  注意：设备若开启了“随机 MAC / 私有 MAC”，每次连接 MAC 都会变，需要按当前终端列表里的 MAC 重新拉黑；若仅 IPv6 流量异常，优先检查 `nft list table inet fwx_blacklist` 中 MAC 是否与设备实际源 MAC 一致。
- **想改配置**：改 `configs/zn-m2-fanchmwrt.config`，或者直接在 Actions 运行后看 `openwrt/.config` 工件。改源码固定提交请改 `build.yml` 顶部 `env`。

## 目录结构

```
.github/workflows/build.yml       云编译工作流（固定提交、TEST 开关、缓存、Release）
configs/zn-m2-fanchmwrt.config   .config（设备、无 WiFi/无 USB、插件）
files/zn-m2/                     板级移植：DTS、ipq60xx.mk、base-files（LED/网络/升级，已按 25.12.7 基线重套）
files/homeproxy/                 HomeProxy 停止后的残留规则清理脚本（装到 /usr/libexec/homeproxy-cleanup）
files/common/usr/libexec/fwx-blacklist-sync  把 UCI 黑名单同步为 nftables 表（inet fwx_blacklist）
files/common/etc/init.d/fwx-blacklist        开机 S97 重建黑名单 nftables 表
scripts/patch-fwxd.sh            给 fwxd 打补丁：拉黑/解黑后立即调用 fwx-blacklist-sync
scripts/prepare.sh               把板级文件拷入源码树、校验 25.12.7 安全基线并锁定 feed 提交
scripts/add-packages.sh          拉取并放置 HomeProxy/sing-box、Lucky、luci-app-zerotier
scripts/check-config.sh          校验 defconfig 结果
```
