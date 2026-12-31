#!/bin/bash
set -e

PROFILE="${PROFILE:-full}"
echo "diy-360t7.sh: PROFILE=${PROFILE}"

case "$PROFILE" in
  minimal)
    # 清理增量构建目录中可能残留的自定义文件，保持原生 uhttpd (80/443) + dnsmasq
    rm -rf package/base-files/files/etc/openclash package/base-files/files/etc/config/nginx package/base-files/files/etc/nginx
    ;;
  full)
    # 修改 uhttpd 监听端口，由 nginx 接管 80/443
    sed -i "s/:80/:81/g" package/network/services/uhttpd/files/uhttpd.config
    sed -i "s/:443/:4443/g" package/network/services/uhttpd/files/uhttpd.config
    cp -a "$GITHUB_WORKSPACE/configfiles/etc/"* package/base-files/files/etc/
    ;;
  *)
    echo "Unsupported PROFILE: '${PROFILE}' (expected: full | minimal)" >&2
    exit 1
    ;;
esac


# 适配 hanwckf (2022-11-06) 不死 U-Boot：开启 mediatek,nmbm，将 qihoo_360t7 从 ubootmod FIT (.itb) 改为标准三卷 UBI (sysupgrade.bin)
python3 - << 'PYEOF'
import re
from pathlib import Path

# 1. target/linux/mediatek/dts/mt7981b-qihoo-360t7.dts
dts_path = Path("target/linux/mediatek/dts/mt7981b-qihoo-360t7.dts")
dts = dts_path.read_text()

dts_new, n1 = re.subn(
    r'\n\t\tbootargs-append = " root=/dev/fit0 rootwait";\n\t\trootdisk = <&ubi_rootdisk>;',
    '',
    dts,
    count=1,
)
assert n1 == 1, f"Expected 1 chosen replacement in {dts_path}, got {n1}"

dts_new, n2 = re.subn(
    r'(\t\t\tpartition@580000 \{\n\t\t\t\tlabel = "ubi";\n\t\t\t\treg = <0x0580000 0x6c00000>;)\n\t\t\t\tcompatible = "linux,ubi";\n\n\t\t\t\tvolumes \{\n\t\t\t\t\tubi_rootdisk: ubi-volume-fit \{\n\t\t\t\t\t\tvolname = "fit";\n\t\t\t\t\t\};\n\t\t\t\t\};(\n\t\t\t\};)',
    r'\1\2',
    dts_new,
    count=1,
)
assert n2 == 1, f"Expected 1 ubi partition replacement in {dts_path}, got {n2}"

dts_new, n_nmbm = re.subn(
    r'(\t\tspi-rx-bus-width = <4>;\n)',
    r'\1\n\t\tmediatek,nmbm;\n\t\tmediatek,bmt-max-ratio = <1>;\n\t\tmediatek,bmt-max-reserved-blocks = <64>;\n',
    dts_new,
    count=1,
)
assert n_nmbm == 1, f"Expected 1 spi_nand nmbm insertion in {dts_path}, got {n_nmbm}"

dts_new, n_log = re.subn(
    r'(\t\t\tpartition@7300000 \{\n\t\t\t\tlabel = "log";\n\t\t\t\treg = <0x7300000 )0x0700000(>;)',
    r'\g<1>0x0400000\2',
    dts_new,
    count=1,
)
assert n_log == 1, f"Expected 1 log partition size update in {dts_path}, got {n_log}"

assert "root=/dev/fit0" not in dts_new
assert "ubi-volume-fit" not in dts_new
assert 'label = "ubi";' in dts_new
assert "reg = <0x0580000 0x6c00000>;" in dts_new
assert "mediatek,nmbm;" in dts_new
assert "mediatek,bmt-max-ratio = <1>;" in dts_new
assert "mediatek,bmt-max-reserved-blocks = <64>;" in dts_new
assert "reg = <0x7300000 0x0400000>;" in dts_new
dts_path.write_text(dts_new)

# 2. target/linux/mediatek/image/filogic.mk
mk_path = Path("target/linux/mediatek/image/filogic.mk")
mk = mk_path.read_text()

replacement = """define Device/qihoo_360t7
  DEVICE_VENDOR := Qihoo
  DEVICE_MODEL := 360T7
  DEVICE_DTS := mt7981b-qihoo-360t7
  DEVICE_DTS_DIR := ../dts
  UBINIZE_OPTS := -E 5
  BLOCKSIZE := 128k
  PAGESIZE := 2048
  KERNEL_IN_UBI := 1
  IMAGES := sysupgrade.bin
  IMAGE/sysupgrade.bin := sysupgrade-tar | append-metadata
  DEVICE_PACKAGES := kmod-mt7915e kmod-mt7981-firmware mt7981-wo-firmware
endef"""

mk_new, n3 = re.subn(
    r'define Device/qihoo_360t7\n.*?^endef',
    replacement,
    mk,
    count=1,
    flags=re.MULTILINE | re.DOTALL,
)
assert n3 == 1, f"Expected 1 Device/qihoo_360t7 replacement in {mk_path}, got {n3}"
block = re.search(r'define Device/qihoo_360t7\n.*?^endef', mk_new, re.MULTILINE | re.DOTALL).group(0)
assert "IMAGE/sysupgrade.bin := sysupgrade-tar | append-metadata" in block
assert "sysupgrade.itb" not in block
mk_path.write_text(mk_new)

# 3. target/linux/mediatek/filogic/base-files/lib/upgrade/platform.sh
plat_path = Path("target/linux/mediatek/filogic/base-files/lib/upgrade/platform.sh")
plat = plat_path.read_text()

plat_new, n4 = re.subn(r'^\tqihoo,360t7\|\\\n', '', plat, count=1, flags=re.MULTILINE)
assert n4 == 1, f"Expected 1 qihoo,360t7 removal in {plat_path}, got {n4}"
assert "qihoo,360t7" not in plat_new
plat_path.write_text(plat_new)

print("All 3 hanwckf 360T7 patches applied and verified.")
PYEOF


if [ "$PROFILE" = "full" ]; then
  # iStoreOS-settings
  git clone --depth=1 -b main https://github.com/xiaomeng9597/istoreos-settings package/default-settings


  # 定时限速插件
  git clone --depth=1 https://github.com/sirpdboy/luci-app-eqosplus package/luci-app-eqosplus


  # OpenClash
  git clone --depth=1 -b master https://github.com/vernesong/OpenClash /tmp/OpenClash
  rm -rf package/luci-app-openclash
  cp -a /tmp/OpenClash/luci-app-openclash package/luci-app-openclash
  rm -rf /tmp/OpenClash


  # 内置 OpenClash mihomo (Clash.Meta) ARM64 内核
  mkdir -p package/base-files/files/etc/openclash/core
  wget -qO /tmp/mihomo.gz https://github.com/MetaCubeX/mihomo/releases/download/v1.19.36/mihomo-linux-arm64-v1.19.36.gz
  gzip -dc /tmp/mihomo.gz > package/base-files/files/etc/openclash/core/clash_meta
  chmod 755 package/base-files/files/etc/openclash/core/clash_meta
  rm -f /tmp/mihomo.gz


  # ddns-go（使用预编译 ARM64 二进制 + sirpdboy LuCI 及启动脚本）
  git clone --depth=1 https://github.com/sirpdboy/luci-app-ddns-go /tmp/luci-app-ddns-go
  rm -rf package/luci-app-ddns-go package/ddns-go
  cp -a /tmp/luci-app-ddns-go/luci-app-ddns-go package/luci-app-ddns-go
  mkdir -p package/ddns-go
  cp -a /tmp/luci-app-ddns-go/ddns-go/files package/ddns-go/files
  cp -a "$GITHUB_WORKSPACE/configfiles/packages/ddns-go-bin/Makefile" package/ddns-go/Makefile
  rm -rf /tmp/luci-app-ddns-go


  # GOST v3（预编译 ARM64 二进制 + procd 自启服务）
  rm -rf package/gost
  cp -a "$GITHUB_WORKSPACE/configfiles/packages/gost" package/gost
fi


# 清理 OpenWrt 缓存索引，确保 make defconfig 识别新增包
rm -rf tmp/.targetinfo tmp/.packageinfo tmp/.config-target.in tmp/.config-package.in
