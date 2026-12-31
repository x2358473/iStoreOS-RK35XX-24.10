#!/bin/bash
set -e

# 360T7 (padavanonly/immortalwrt-mt798x-6.6, branch openwrt-24.10-6.6)
# 上游 commit 2dd8cf95 已内置 hanwckf NMBM + 108M 三卷 UBI sysupgrade.bin 适配，无需再打 DTS/mk/platform.sh 补丁。

# 修改默认管理 IP 为 192.168.100.1
sed -i 's/192\.168\.6\.1/192.168.100.1/g' package/base-files/files/bin/config_generate
grep -q '192\.168\.100\.1' package/base-files/files/bin/config_generate


# 精简 OpenClash sysupgrade 备份列表，避免将核心与 Geo 数据库打进备份导致 overlay 溢出
OPENCLASH_DEFAULTS="feeds/luci/applications/luci-app-openclash/root/etc/uci-defaults/luci-openclash"
if [ -f "$OPENCLASH_DEFAULTS" ]; then
  python3 - "$OPENCLASH_DEFAULTS" << 'PYEOF'
from pathlib import Path
import sys

path = Path(sys.argv[1])
text = path.read_text()
old = '''cat > "/lib/upgrade/keep.d/luci-app-openclash" <<-EOF
/etc/openclash/
EOF'''
new = '''cat > "/lib/upgrade/keep.d/luci-app-openclash" <<-EOF
/etc/openclash/config/
/etc/openclash/custom/
/etc/openclash/overwrite/
/etc/openclash/proxy_provider/
/etc/openclash/rule_provider/
/etc/openclash/game_rules/
/etc/openclash/backup/
EOF'''

if new in text:
    print(f"OpenClash keep block already patched in {path}")
elif old in text:
    path.write_text(text.replace(old, new, 1))
    print(f"Patched OpenClash keep block in {path}")
else:
    raise SystemExit(f"OpenClash sysupgrade keep block not found in {path}")
PYEOF
fi


# 内置 OpenClash mihomo (Clash.Meta) ARM64 内核
mkdir -p package/base-files/files/etc/openclash/core
wget -qO /tmp/mihomo.gz https://github.com/MetaCubeX/mihomo/releases/download/v1.19.36/mihomo-linux-arm64-v1.19.36.gz
gzip -dc /tmp/mihomo.gz > package/base-files/files/etc/openclash/core/clash_meta
chmod 755 package/base-files/files/etc/openclash/core/clash_meta
rm -f /tmp/mihomo.gz


# ddns-go（使用预编译 ARM64 二进制替换 feeds/packages 中的 Go 源码包，保留 feeds/luci 的 luci-app-ddns-go）
rm -rf package/ddns-go package/feeds/packages/ddns-go
mkdir -p package/ddns-go
cp -a feeds/packages/net/ddns-go/files package/ddns-go/files
cp -a "$GITHUB_WORKSPACE/configfiles/packages/ddns-go-bin/Makefile" package/ddns-go/Makefile


# GOST v3（使用预编译 ARM64 二进制 + procd 自启服务替换 feeds/packages 中的 Go 源码包）
rm -rf package/gost package/feeds/packages/gost
cp -a "$GITHUB_WORKSPACE/configfiles/packages/gost" package/gost


# 清理 OpenWrt 缓存索引，确保 make defconfig 识别替换后的预编译包
rm -rf tmp/.targetinfo tmp/.packageinfo tmp/.config-target.in tmp/.config-package.in
