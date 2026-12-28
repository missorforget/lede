#!/usr/bin/env bash
# 用法: bash .github/scripts/setup-feeds.sh openwrt-23.05|openwrt-25.12
# 每次编译都重新生成 feeds.conf.default 与 feeds.conf；feeds.conf 优先级更高，用于切换 LuCI 分支。
set -euo pipefail

LUCI_BRANCH="${1:?usage: setup-feeds.sh <openwrt-23.05|openwrt-25.12>}"

case "$LUCI_BRANCH" in
  openwrt-23.05|openwrt-25.12) ;;
  *) echo "Unsupported LuCI branch: $LUCI_BRANCH" >&2; exit 1 ;;
esac

cat > feeds.conf.default <<'EOF'
src-git packages https://github.com/coolsnowwolf/packages.git
#src-git luci https://github.com/coolsnowwolf/luci.git
#src-git luci https://github.com/coolsnowwolf/luci.git;openwrt-23.05
#src-git luci https://github.com/coolsnowwolf/luci.git;openwrt-24.10
#src-git luci https://github.com/coolsnowwolf/luci.git;openwrt-25.12
src-git routing https://github.com/coolsnowwolf/routing.git
src-git telephony https://github.com/coolsnowwolf/telephony.git
src-git helloworld https://github.com/fw876/helloworld.git
src-git qmodem https://github.com/FUjr/modem_feeds.git
#src-git video https://github.com/coolsnowwolf/video
#src-git targets https://github.com/openwrt/targets.git
#src-git oldpackages http://git.openwrt.org/packages.git
#src-link custom /usr/src/openwrt/custom-feed
src-git nezha https://github.com/missorforget/openwrt_nezha.git
src-git easytier https://github.com/EasyTier/luci-app-easytier.git
src-git smpackage https://github.com/kenzok8/small-package
EOF

# feeds.conf takes precedence over feeds.conf.default in OpenWrt.
cat > feeds.conf <<EOF
src-git packages https://github.com/coolsnowwolf/packages.git
src-git luci https://github.com/coolsnowwolf/luci.git;${LUCI_BRANCH}
src-git routing https://github.com/coolsnowwolf/routing.git
src-git telephony https://github.com/coolsnowwolf/telephony.git
src-git helloworld https://github.com/fw876/helloworld.git
src-git qmodem https://github.com/FUjr/modem_feeds.git
# src-git video https://github.com/coolsnowwolf/video
src-git nezha https://github.com/missorforget/openwrt_nezha.git
src-git easytier https://github.com/EasyTier/luci-app-easytier.git
src-git smpackage https://github.com/kenzok8/small-package
EOF

echo "feeds.conf.default installed (video disabled); active LuCI branch in feeds.conf: ${LUCI_BRANCH}"
grep -n 'src-git luci' feeds.conf feeds.conf.default
