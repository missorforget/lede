#!/usr/bin/env bash
# LuCI 25.12 补丁：
# 25.12 与 LEDE master 的 APK 生态同源，版本号已是合法数字开头，
# 不需要 23.05 的 scripts/apk-version.sh 补丁；只应用公共补丁即可。
# 需在 scripts/feeds install -a 之后、make defconfig 之前执行。
set -euo pipefail

bash .github/scripts/diy-common.sh

echo "LuCI 25.12 DIY applied (no apk-version patch required)."
