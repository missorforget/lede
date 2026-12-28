#!/usr/bin/env bash
# LuCI 23.05 专属设置：23.05 保留传统 opkg/ipk 包管理生态
# （opkg + luci-app-opkg + 旧 Lua LuCI），APK 只用于 25.12。
# 公共补丁见 diy-common.sh；需在 scripts/feeds install -a 之后、make defconfig 之前执行。
set -euo pipefail

bash .github/scripts/diy-common.sh

# 23.05 固定走 opkg：关闭 USE_APK，默认包从 apk-openssl 切回 opkg，
# 并启用 luci-app-opkg 前端及其简体中文翻译。
if grep -q '^CONFIG_USE_APK=y$' .config; then
  echo "ERROR: 23.05 must use opkg, but CONFIG_USE_APK=y is set in .config" >&2
  exit 1
fi
if grep -q '^CONFIG_PACKAGE_apk-openssl=y$' .config; then
  echo "ERROR: apk-openssl must be disabled in opkg mode" >&2
  exit 1
fi
for sym in \
  'CONFIG_PACKAGE_opkg=y' \
  'CONFIG_PACKAGE_luci-app-opkg=y' \
  'CONFIG_PACKAGE_luci-i18n-opkg-zh-cn=y'
do
  grep -q "^${sym}$" .config || { echo "ERROR: missing ${sym} in .config" >&2; exit 1; }
done

# 23.05 的 luci-app-socat 必须来自 smpackage（fw4/uci firewall 实现），
# 不能是 feeds/luci 里的旧 iptables 版；workflow 已在 feeds install 前删除 luci 版并重建索引。
socat_link="package/feeds/smpackage/luci-app-socat"
if [ ! -L "$socat_link" ] || [ ! -f "$socat_link/Makefile" ]; then
  echo "ERROR: luci-app-socat is not linked from smpackage (${socat_link})" >&2
  exit 1
fi
if [ -e package/feeds/luci/luci-app-socat ] || [ -L package/feeds/luci/luci-app-socat ]; then
  echo "ERROR: feeds/luci luci-app-socat is still installed; expected smpackage version" >&2
  exit 1
fi
socat_init="feeds/smpackage/luci-app-socat/root/etc/init.d/luci_socat"
if [ ! -f "$socat_init" ] || ! grep -qF 'uci set firewall.socat=rule' "$socat_init"; then
  echo "ERROR: smpackage luci-app-socat is not the expected fw4/uci version" >&2
  exit 1
fi
echo "luci-app-socat source: smpackage (uci firewall)"
grep -q '^CONFIG_PACKAGE_luci-app-socat=y$' .config || {
  echo "ERROR: CONFIG_PACKAGE_luci-app-socat=y missing from .config" >&2; exit 1; }
if grep -q '^CONFIG_PACKAGE_luci-app-accesscontrol=y$' .config; then
  echo "ERROR: CONFIG_PACKAGE_luci-app-accesscontrol must be disabled" >&2
  exit 1
fi

# 检查 feeds/luci 23.05 集合包是否仍自带 +luci-app-opkg 依赖（不修改它，仅做诊断/告警）。
luci_col="feeds/luci/collections/luci/Makefile"
if [ -f "$luci_col" ]; then
  echo "luci collection deps: $(sed -n '/^LUCI_DEPENDS/,/^$/p' "$luci_col" | tr '\n' ' ')"
  if ! grep -q '+luci-app-opkg' "$luci_col"; then
    echo "WARNING: $luci_col no longer depends on +luci-app-opkg; relying on explicit CONFIG_PACKAGE_luci-app-opkg=y" >&2
  fi
else
  echo "WARNING: $luci_col not found; skipping luci collection dependency check" >&2
fi

# 让 prepare-tmpinfo 重新扫描包元数据，否则 defconfig 会沿用旧的依赖关系
rm -f tmp/.packageinfo tmp/.config-package.in tmp/.packagedeps tmp/.packageauxvars tmp/.config-feeds.in

echo "LuCI 23.05 DIY applied (opkg mode)."
