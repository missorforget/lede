#!/usr/bin/env bash
# 两套 LuCI 版本共用的补丁：
#   1. 关闭内核 DWARF/BTF 调试信息（提速数倍，避免 pahole -J 触发 OOM）
#   2. 给 APK rootfs 装配加 --force-overwrite（解决 luci-app-* 与本体重复文件冲突）
#   3. 把 LuCI 默认语言设为 zh_cn（保留用户升级后已保存的语言）
# 需在 scripts/feeds install -a 之后、make defconfig 之前执行。
set -euo pipefail

# 1) 内核调试信息裁剪：DEBUG_INFO/BTF 会让内核编译和 pahole 慢 2~4 倍且吃内存
sed -i \
  -e 's/^CONFIG_KERNEL_DEBUG_INFO=y/# CONFIG_KERNEL_DEBUG_INFO is not set/' \
  -e 's/^CONFIG_KERNEL_DEBUG_INFO_BTF=y/# CONFIG_KERNEL_DEBUG_INFO_BTF is not set/' \
  -e 's/^CONFIG_KERNEL_DEBUG_INFO_BTF_MODULES=y/# CONFIG_KERNEL_DEBUG_INFO_BTF_MODULES is not set/' \
  -e 's/^CONFIG_COLLECT_KERNEL_DEBUG=y/# CONFIG_COLLECT_KERNEL_DEBUG is not set/' \
  .config

# 2) APK 文件归属冲突兜底：ddns-go、vlmcsd 等 luci-app 与对应主程序重复提供 etc/config/* 等文件
if ! grep -q -- '--force-overwrite' package/Makefile; then
  sed -i 's|add --no-cache --initdb --no-scripts --arch|add --force-overwrite --no-cache --initdb --no-scripts --arch|' package/Makefile
fi
grep -q -- '--force-overwrite' package/Makefile

# 3) 出厂默认语言 zh_cn
sed -i -E 's/^([[:space:]]*option[[:space:]]+lang[[:space:]]+).*/\1zh_cn/' \
  feeds/luci/modules/luci-base/root/etc/config/luci

echo "Common DIY applied."
