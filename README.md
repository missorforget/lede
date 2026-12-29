# LEDE x86-64 云编译（LuCI 23.05 / 25.12）

本仓库是 **纯 GitHub Actions 配置仓库**，不包含 LEDE 源码。每次编译时会直接检出上游 `coolsnowwolf/lede` 的 `master` 最新代码，再注入本仓库的 `.config` 和补丁脚本，因此无需手动同步上游。

默认目标：`x86/64 generic`，BIOS + UEFI 镜像，squashfs，LuCI 默认简体中文；23.05 使用 opkg（ipk）包管理，25.12 使用 APK（apk）包管理。

## 两个 Workflow

| Workflow | LuCI 分支 | 适用场景 | 包管理 |
|---|---|---|---|
| `Build LEDE x86-64 (LuCI 23.05)` | `coolsnowwolf/luci.git;openwrt-23.05` | 保留旧 Lua LuCI / LuCI 3.x 插件生态 | opkg（ipk）+ `luci-app-opkg` |
| `Build LEDE x86-64 (LuCI 25.12)` | `coolsnowwolf/luci.git;openwrt-25.12` | 新版 ucode 界面，仍保留 `luci-compat` + `luci-lua-runtime` | APK（apk）+ `luci-app-package-manager` |

两者互不干扰，均为手动触发，可同时运行。编译成功后自动创建 GitHub Release，tag 格式为 `luci-23.05-YYYY.MM.DD-<run>.<attempt>` 或 `luci-25.12-...`。

## 仓库结构

```
.github/
├── workflows/
│   ├── build-luci-23.05.yml     # LuCI 23.05 编译 + 自动发版
│   └── build-luci-25.12.yml     # LuCI 25.12 编译 + 自动发版
├── scripts/
│   ├── setup-feeds.sh           # 按 LuCI 分支生成 feeds.conf.default 与 feeds.conf
│   ├── diy-common.sh            # 两套共用的补丁
│   ├── diy-23.05.sh             # 23.05 专属校验（opkg 模式 / luci-app-opkg）
│   └── diy-25.12.sh             # 25.12 入口
└── configs/
    ├── x86-23.05.config         # LuCI 23.05 使用的固件配置（513 个选中项）
    └── x86-25.12.config         # LuCI 25.12 使用的固件配置（508 个选中项）
```

两个 workflow 各用各的配置：`build-luci-23.05.yml` 读取 `.github/configs/x86-23.05.config`，`build-luci-25.12.yml` 读取 `.github/configs/x86-25.12.config`。

## 使用方法

1. 打开本仓库 **Actions** 页。
2. 选择 `Build LEDE x86-64 (LuCI 23.05)` 或 `Build LEDE x86-64 (LuCI 25.12)`，点击 **Run workflow** → **Run workflow**。
3. 编译完成后到 **Releases** 页下载对应版本；也可以在该 Run 的 Artifacts 里下载 `lede-x86-64-luci-23.05` / `lede-x86-64-luci-25.12`。

镜像选择：

- `*-squashfs-combined-efi.img.gz`：UEFI 启动
- `*-squashfs-combined.img.gz`：传统 BIOS 启动
- `*-squashfs-rootfs.img.gz`：仅根文件系统

Release 附件中还包含 `config.seed`（`make defconfig` 后实际生效的配置）、`config.requested`（原始种子配置）、`.manifest`（已安装包清单）、`source-revision.txt`（上游源码 commit）、`config-revision.txt`（本仓库配置 commit）、`feeds-revisions.txt`（本次拉取的各 feed commit）。

## 编译流程

1. 每次都从上游全新检出 `coolsnowwolf/lede@master`（`fetch-depth: 0`、`cache: false`，不使用任何源码缓存）。
2. 检出本仓库 `.github/scripts` 与 `.github/configs`，注入工作区。
3. 安装编译依赖，重新生成 `feeds.conf.default` 与 `feeds.conf`；先 `rm -rf feeds` 再 `./scripts/feeds update -a` 强制全量重新拉取所有 feed，清理 smpackage 重复基础包目录；23.05 还会删除 `feeds/luci/applications/luci-app-socat` 并重建 luci 索引，让 smpackage 的 fw4/uci 版 socat 生效，最后 `./scripts/feeds install -a`。
4. 复制对应配置（23.05 用 `.github/configs/x86-23.05.config`，25.12 用 `.github/configs/x86-25.12.config`）为 `.config`，执行对应 `diy-*.sh`，运行 `make defconfig`；被 defconfig 丢弃的包会列在 Step Summary 中。
5. `rm -rf dl` 清空下载缓存后重新下载全部包源码，由 `.github/actions/prepare-build` 按源码树哈希精确匹配复用预编译 toolchain 二进制（不复用任何固件源码），执行 `make` 编译，失败自动降级 `-j1 V=s`。
6. 校验镜像 SHA256 后上传 Artifact，并由 `release` job 创建 GitHub Release。

## 镜像包含的包

两版镜像的完整已安装包清单以每次 Release 附件里的 `openwrt-x86-64-generic.manifest` 为准；声明式配置见 `.github/configs/x86-23.05.config` 与 `.github/configs/x86-25.12.config`。两版均输出 x86-64 generic、squashfs 的 BIOS/UEFI 双镜像，LuCI 默认简体中文；23.05 为 opkg/ipk，25.12 为 APK。

| 分类 | LuCI 23.05 | LuCI 25.12 |
|---|---|---|
| 配置文件选中项 | 513 | 508 |
| LuCI 应用（`luci-app-*`） | 22 个 | 22 个 |
| 内核模块（`kmod-*`） | 184 个 | 188 个 |
| Docker 套件 | docker / dockerd / containerd / runc | 另加 docker-compose |

### LuCI 应用

- **23.05（22）**：arpbind、autoreboot、cloudflared、ddns-go、design-config、diskman、dockerman、easytier、filetransfer、firewall、mosdns、nezha-agent_v0、nlbwmon、opkg、passwall、socat、ssr-plus、store、ttyd、vlmcsd、vsftpd、wol
- **25.12（22）**：arpbind、autoreboot、cloudflared、ddns-go、diskman、dockerman、easytier-next、filetransfer、firewall、mosdns、nezha-agent_v0、nlbwmon、oui、package-manager、passwall、socat、ssr-plus、store、ttyd、vlmcsd、vsftpd、wol

两版 LuCI 核心均为 `luci` / `luci-base` / `luci-mod-admin-full` / `luci-compat` / `luci-lua-runtime` / `luci-light`，主题为 `bootstrap` 与 `design`，并带对应的 `zh-cn` 语言包。

### 代理与网络工具

- **passwall**：23.05 含 Xray、SingBox、ShadowsocksR Libev、Shadowsocks Libev、Haproxy、GeoView 与 nftables 透明代理；25.12 含 Xray、SingBox、ShadowsocksR Libev、GeoView 与 nftables 透明代理。
- **ssr-plus**：Xray、MosDNS、GeoData、HTTP Proxy、Shadowsocks NONE Client/Server 与 nftables 透明代理。
- **独立组件**：xray-core、sing-box、shadowsocksr-libev（ssr-local/redir/server）、shadowsocks-libev（仅 23.05）、microsocks、ipt2socks、3proxy、dns2socks、dns2tcp、chinadns-ng、v2ray-geoip、v2ray-geosite、geoview、cloudflared、easytier-next 2.6.4 + LuCI（25.12）、easytier-noweb 2.7.0 预编译核心 + `luci-app-easytier`（23.05；应用也保留首次使用时在线下载/手动上传核心的能力）、nezha-agent_v0、vlmcsd。

### DNS、内网与文件服务

- **DNS/DHCP**：dnsmasq-full（DHCP / DHCPv6 / ipset / nftset / TFTP）、mosdns、ddns-go。
- **旁路由 / 内网**：ipset、iptables 与 nftables 透明代理组件、haproxy（仅 23.05）、nlbwmon、wol、6in4。
- **服务组件**：ttyd、vsftpd（23.05 为 vsftpd-alt）、socat、taskd、shellsync、tini、coremark、smartmontools、lm-sensors。
- **存储 / 文件系统**：btrfs-progs、e2fsprogs、mkf2fs、parted、lsblk、cfdisk、block-mount、automount、usb-storage/UAS 内核模块；25.12 另有 exfat-fsck、exfat-mkfs、dosfstools。

### Docker 与虚拟化

docker、dockerd、containerd、runc 与 dockerman（LuCI），25.12 额外包含 docker-compose。

### 内核模块与固件

- **网卡驱动**：e1000/e1000e、igb/igbvf、igc、i40e/iavf、ixgbe/ixgbevf、r8125-rss / r8126-rss、r8168、tg3、bnx2/bnx2x、atlantic、amd-xgbe、mlx4/mlx5、vmxnet3、virtio/veth，以及 USB 网卡与 AQC111 / AX88179 / RTL8150。
- **文件系统与存储**：ext4、f2fs、exfat、ntfs3、vfat、btrfs、USB storage / UAS、scsi、sdhci。
- **防火墙 / 转发**：iptables（含 tproxy）、nftables（fullcone / nat / offload / tproxy / fib / socket）、nf-conntrack / nat / flow / ipvs、tcp-bbr、sched-bpf。
- **显示 / 固件 / 微码**：i915（含 guc / huc / dmc / gsc）、amdgpu、DRM 辅助模块、amd64-microcode、intel-microcode，以及 i915 / amdgpu / bnx2 / bnx2x firmware。

### 两版主要差异

| | 仅 23.05 | 仅 25.12 |
|---|---|---|
| 包管理 | opkg / ipk（`luci-app-opkg`） | APK / apk（`luci-app-package-manager`） |
| LuCI 应用 | design-config、easytier、opkg | package-manager、oui、easytier-next |
| 代理 / 网络 | shadowsocks-libev、haproxy、passwall 的 Shadowsocks Libev 与 Haproxy 选项 | docker-compose |
| EasyTier 核心 | `easytier-noweb` 2.7.0（预编译，`/usr/bin/easytier-core` + `easytier-cli`） | `easytier-next` 2.6.4 |
| 存储 / 工具 | — | dosfstools、exfat-fsck、exfat-mkfs、flock、geo2txt |
| 内核 / 字符集 | — | kmod-fs-msdos、kmod-nls-cp932 / cp936 / cp950、ucode-mod-log / socket |

## 关键补丁说明

- **23.05 使用 opkg、25.12 使用 APK**：`x86-23.05.config` 关闭 `CONFIG_USE_APK`（`include/target.mk` 的默认包随之从 `apk-openssl` 切回 `opkg`），显式选中 `opkg`、`luci-app-opkg`、`luci-i18n-opkg-zh-cn`，并由 `diy-23.05.sh` 在 `defconfig` 前校验；`x86-25.12.config` 保持 `CONFIG_USE_APK=y` 与 `luci-app-package-manager`。两版产物格式分别为 `.ipk` 与 `.apk`，不能混用；`luci-app-store`（iStore）按 `USE_APK` 自动选择 `root-opkg` 或 `root-apk` 资源。
- **文件归属冲突**：`diy-common.sh` 给 `package/Makefile` 加 `--force-overwrite`：25.12 加在 `apk add` 上，23.05（opkg 模式）加在 `opkg install` 上，解决 `luci-app-ddns-go` 与 `ddns-go`、`luci-app-vlmcsd` 与 `vlmcsd` 等重复提供文件的问题；脚本按 `CONFIG_USE_APK` 自检对应分支。
- **移除 TurboACC**：两版均不再包含 `luci-app-turboacc` 及其翻译包；23.05 同时关闭 `TURBOACC_INCLUDE_FLOW_OFFLOADING` / `TURBOACC_INCLUDE_BBR_CCA` 并取消 `kmod-ipt-offload`。底层的 `kmod-nft-offload`、`kmod-tcp-bbr`、`kmod-nft-fullcone` 仍保留，需要时可直接用 uci（`firewall.@defaults[0].flow_offloading` / `fullcone`）或 sysctl 启用；两版 workflow 在 `defconfig` 后断言 `luci-app-turboacc` 未回填（23.05 同时断言 `kmod-ipt-offload` 未回填）。
- **23.05 socat 改用 smpackage 版**：`feeds/luci`（openwrt-23.05）自带的 `luci-app-socat` 其 `/etc/init.d/socat` 直接调用 `iptables/ip6tables` 维护 `SOCAT` 链；smpackage 的同名包使用 `uci set firewall.socat=rule` + `/etc/init.d/firewall reload`，适配 fw4/nftables。`build-luci-23.05.yml` 在 `feeds install -a` 前删除 luci 版目录并重建 luci 索引，`diy-23.05.sh` 校验 `package/feeds/smpackage/luci-app-socat` 已链接且脚本为 uci firewall 版本。
- **iStore 中文语言包**：`smpackage` 的 `luci-app-store/src/Makefile` 安装翻译时直接用 `$(LUCI_LANGUAGES)` 拼 `po/$(lang)`，而 `luci.mk` 会把 `zh-cn` 重命名为 `zh_Hans`，导致只生成 `iStore.zh-tw.lmo`、缺少 `iStore.zh-cn.lmo`，简体中文下商店回退成英文。`diy-common.sh` 改为用 `LuciPoDir` 定位 `po` 目录并把 `zh_Hans` 还原为 `zh-cn` 后缀，两版镜像都会自带 `/usr/lib/lua/luci/i18n/iStore.zh-cn.lmo`。
- **内核调试信息裁剪**：关闭 `CONFIG_KERNEL_DEBUG_INFO`、`CONFIG_KERNEL_DEBUG_INFO_BTF`、`CONFIG_KERNEL_DEBUG_INFO_BTF_MODULES`、`CONFIG_COLLECT_KERNEL_DEBUG`，避免 `pahole -J` 造成 OOM 并显著缩短编译时间；`diy-common.sh` 改写后会校验这些符号确实未被启用，种子配置本身仍保留原值。
- **feeds 清单与清理**：`setup-feeds.sh` 每次重新生成 `feeds.conf.default`（含 packages / luci 三分支注释 / routing / telephony / helloworld / qmodem / video 屏蔽 / targets、oldpackages、custom 注释 / nezha / easytier / smpackage）和 `feeds.conf`（按当前 workflow 动态启用 `openwrt-23.05` 或 `openwrt-25.12`）；`feeds update -a` 后删除 `feeds/smpackage` 中与官方 packages 重复的基础包目录（`base-files`、`dnsmasq`、`firewall*`、`fullconenat`、`libnftnl`、`nftables`、`ppp`、`opkg`、`ucl`、`upx`、`vsftpd*`、`miniupnpd-iptables`、`wireless-regdb`）；23.05 还会删除 `feeds/luci/applications/luci-app-socat`、`feeds/luci.tmp`、`feeds/luci.index` 并执行 `./scripts/feeds update -i luci` 重建索引，使包名相同的 `luci-app-socat` 由 smpackage 提供。
- **socat 菜单不显示修复**：`smpackage` 的 `luci-app-socat` 没有自带 `/etc/config/socat`，而它的 `luasrc/controller/socat.lua` 在 `/etc/config/socat` 不存在时会直接 `return`，不注册任何菜单，导致 25.12（以及改用 smp 版的 23.05）Web 界面里看不到 Socat。`diy-common.sh` 在编译前补齐 `feeds/smpackage/luci-app-socat/root/etc/config/socat`（默认 `option enable '0'`，与旧 luci 版一致），让控制器正常注册 `admin/network/socat` 菜单。
- **23.05 EasyTier 核心**：`luci-app-easytier` 的 `LUCI_DEPENDS` 只有 `+kmod-tun +luci-compat`，不拉取核心；默认行为是首次启动时从 GitHub 在线下载核心。现在额外选中 `easytier-noweb`（easytier feed 的 2.7.0 预编译包，安装 `/usr/bin/easytier-core` 与 `easytier-cli`），开箱即可离线使用；未选 packages feed 的 `easytier`（2.6.4，需要从 Rust 源码编译 `rust/host` + protobuf，明显拖慢编译且版本更旧）。
- **默认语言**：把 LuCI 的 `option lang` 设为 `zh_cn`，升级时保留用户已保存语言；`diy-common.sh` 会校验替换是否生效。

## 自定义

- 增删软件包：23.05 编辑 `.github/configs/x86-23.05.config`，25.12 编辑 `.github/configs/x86-25.12.config`，提交后下次编译生效。
- 调整 feeds：编辑 `.github/scripts/setup-feeds.sh`。
- 调整补丁：编辑 `.github/scripts/diy-common.sh` 或 `diy-23.05.sh` / `diy-25.12.sh`。
- 开启内核调试信息：移除 `diy-common.sh` 第 1 项里的 `sed` 命令及其后的校验循环（需 ≥8GB 内存或足够 swap）。

## 常见问题

**为什么 fork 里没有源码？** 本仓库只存放 Actions 配置，源码每次从 `coolsnowwolf/lede` 实时检出。若需恢复完整源码，在 GitHub fork 页点 **Sync fork** 即可；git 历史仍保留上游 commit。

**日志出现 `Error: The operation was canceled` / `outcome=cancelled`？** 这是任务被主动取消，不是编译错误；真正的编译失败会显示 `Process completed with exit code N` 及 `##[error]`，并在失败时自动上传 `.config`、`feeds.conf`、`logs/` 诊断包。

**某些包在 25.12 下不见了？** 看该 Run 的 Step Summary 中 `Dropped packages` 列表，通常是对应 LuCI 分支或第三方 feed 不再提供该包。

**23.05 为什么没有 `apk` 命令？** 23.05 使用传统 opkg/ipk 生态（图形包管理为 `luci-app-opkg`），`apk` 只用于 25.12；需要 APK 请使用 25.12 镜像。
