#!/usr/bin/env bash
# LuCI 23.05 专属补丁：修复 23.05 的 git- 版本号，使 APK 打包不报错
# 需在 scripts/feeds install -a 之后、make defconfig 之前执行。
set -euo pipefail

bash .github/scripts/diy-common.sh

# coolsnowwolf/luci openwrt-23.05 的 findrev 会产出 "git-26.267.64294~a52470b"，
# 而 APK 规范的版本号必须以数字开头，因此这里剥掉开头的 "git-" 前缀。
# 保留官方 master 脚本其余全部转换规则，只新增第一条 -e 's/^git-//'。
cat > scripts/apk-version.sh <<'EOF'
#!/usr/bin/env sh
# Convert legacy package metadata without changing source archive names.
exec sed -E \
  -e 's/^git-//' \
  -e 's/^v([0-9])/\1/' \
  -e 's/([0-9]{4})-([0-9]{2})-([0-9]{2})/\1.\2.\3/g' \
  -e 's/-([0-9]+)$/-r\1/' \
  -e 's/([0-9])[._+-]?(alpha|beta|pre|rc|git|svn|cvs|hg|p)\.?([0-9]*)([^a-zA-Z0-9]|$)/\1_\2\3\4/g' \
  -e 's/[+-]([0-9a-f]{7,})(-r[0-9]+)?$/~\1\2/' \
  -e 's/([0-9])[+-]([0-9])/\1.\2/g'
EOF
chmod +x scripts/apk-version.sh

# 自检：确保前缀被剥掉且以数字开头
converted="$(printf 'git-26.267.64294-a52470b\n' | sh scripts/apk-version.sh)"
echo "apk-version self-test: ${converted}"
case "$converted" in
  [0-9]*) ;;
  *) echo "ERROR: apk-version.sh still produces an invalid APK version" >&2; exit 1 ;;
esac

# LuCI 23.05 的 luci 集合包硬依赖 +luci-app-opkg（并间接拉入 opkg、opkg 翻译）。
# 本固件用 APK 打包，opkg 前端无效且与 APK 共存会误导使用；
# 去掉这一条依赖，保留 luci-compat + luci-light 以及所有显式选中的 LuCI 应用。
luci_col="feeds/luci/collections/luci/Makefile"
if grep -q '+luci-app-opkg' "$luci_col"; then
  sed -i -e '/+luci-app-opkg/d' \
         -e 's/^\([[:space:]]*+luci-light\)[[:space:]]*\\$/\1/' "$luci_col"
fi
if grep -q '+luci-app-opkg' "$luci_col"; then
  echo "ERROR: failed to drop luci-app-opkg from the luci collection" >&2
  exit 1
fi
echo "luci collection deps: $(sed -n '/^LUCI_DEPENDS/,/^$/p' "$luci_col" | tr '\n' ' ')"

# 让 prepare-tmpinfo 重新扫描包元数据，否则 defconfig 会沿用旧的依赖关系
rm -f tmp/.packageinfo tmp/.config-package.in tmp/.packagedeps tmp/.packageauxvars tmp/.config-feeds.in

echo "LuCI 23.05 DIY applied."
