#!/usr/bin/env bash
# 两套 LuCI 版本共用的补丁：
#   1. 关闭内核 DWARF/BTF 调试信息（提速数倍，避免 pahole -J 触发 OOM）
#   2. 给 APK / opkg rootfs 装配加 --force-overwrite（解决 luci-app-* 与本体重复文件冲突）
#   3. 把 LuCI 默认语言设为 zh_cn（保留用户升级后已保存的语言）
#   4. 修复 iStore 翻译安装规则，让镜像生成 iStore.zh-cn.lmo（商店中文界面）
# 需在 scripts/feeds install -a 之后、make defconfig 之前执行。
# 23.05 走 opkg/ipk，25.12 走 APK；第 2 项会按 .config 中的 CONFIG_USE_APK 分别校验。
set -euo pipefail

# 1) 内核调试信息裁剪：DEBUG_INFO/BTF 会让内核编译和 pahole 慢 2~4 倍且吃内存
sed -i \
  -e 's/^CONFIG_KERNEL_DEBUG_INFO=y/# CONFIG_KERNEL_DEBUG_INFO is not set/' \
  -e 's/^CONFIG_KERNEL_DEBUG_INFO_BTF=y/# CONFIG_KERNEL_DEBUG_INFO_BTF is not set/' \
  -e 's/^CONFIG_KERNEL_DEBUG_INFO_BTF_MODULES=y/# CONFIG_KERNEL_DEBUG_INFO_BTF_MODULES is not set/' \
  -e 's/^CONFIG_COLLECT_KERNEL_DEBUG=y/# CONFIG_COLLECT_KERNEL_DEBUG is not set/' \
  .config

# 2) 文件归属冲突兜底：ddns-go、vlmcsd 等 luci-app 与对应主程序重复提供 etc/config/* 等文件
#    - APK（25.12）：package/Makefile 的 apk add 加 --force-overwrite
#    - opkg（23.05）：package/Makefile 的 opkg install 加 --force-overwrite
if grep -q 'add --no-cache --initdb --no-scripts --arch' package/Makefile && \
   ! grep -q 'add --force-overwrite --no-cache --initdb --no-scripts --arch' package/Makefile; then
  sed -i 's|add --no-cache --initdb --no-scripts --arch|add --force-overwrite --no-cache --initdb --no-scripts --arch|' package/Makefile
fi
if grep -q 'opkg-build.conf install ' package/Makefile && \
   ! grep -q 'opkg-build.conf install --force-overwrite' package/Makefile; then
  sed -i 's|opkg-build.conf install |opkg-build.conf install --force-overwrite |' package/Makefile
fi
if grep -q '^CONFIG_USE_APK=y$' .config 2>/dev/null; then
  grep -q 'add --force-overwrite --no-cache --initdb --no-scripts --arch' package/Makefile || {
    echo "ERROR: apk --force-overwrite patch missing in package/Makefile" >&2; exit 1; }
else
  grep -q 'opkg-build.conf install --force-overwrite' package/Makefile || {
    echo "ERROR: opkg --force-overwrite patch missing in package/Makefile" >&2; exit 1; }
fi

# 3) 出厂默认语言 zh_cn
sed -i -E 's/^([[:space:]]*option[[:space:]]+lang[[:space:]]+).*/\1zh_cn/' \
  feeds/luci/modules/luci-base/root/etc/config/luci

# 4) iStore 中文语言包：smpackage 的 luci-app-store/src/Makefile 安装翻译时
#    直接用 $(LUCI_LANGUAGES) 拼 po/$(lang)，而 feeds/luci/luci.mk 会把 zh-cn
#    重命名为 zh_Hans，导致 po/zh_Hans 不存在、只生成 iStore.zh-tw.lmo，
#    简体中文下 store.lua 的 translate("istore_vue_lang") 回退成 en。
#    改用 LuciPoDir 定位 po 目录，并把 zh_Hans 还原为 zh-cn 的 lmo 文件后缀。
store_mk="feeds/smpackage/luci-app-store/src/Makefile"
if [ -f "$store_mk" ]; then
  if ! grep -q 'LuciPoDir' "$store_mk"; then
    sed -i \
      -e 's#po/\$(lang)/\*\.po#po/$(call LuciPoDir,$(lang))/*.po#' \
      -e 's#\.\$(lang)\.lmo#.$(patsubst zh_Hans,zh-cn,$(lang)).lmo#' \
      "$store_mk"
  fi
  grep -q 'po/$(call LuciPoDir,$(lang))/\*\.po' "$store_mk"
  grep -q 'patsubst zh_Hans,zh-cn,$(lang)' "$store_mk"
  echo "luci-app-store i18n: $(grep -n 'LuciPoDir' "$store_mk")"
else
  echo "WARNING: $store_mk not found, skip iStore i18n patch." >&2
fi

echo "Common DIY applied."
