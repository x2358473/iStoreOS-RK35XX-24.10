#!/bin/bash
#===============================================
# Description: DIY script
# File name: diy-script.sh
# Lisence: MIT
# Author: P3TERX
# Blog: https://p3terx.com
#===============================================

# 修改uhttpd配置文件，启用nginx
# sed -i "/.*uhttpd.*/d" .config
# sed -i '/.*\/etc\/init.d.*/d' package/network/services/uhttpd/Makefile
# sed -i '/.*.\/files\/uhttpd.init.*/d' package/network/services/uhttpd/Makefile
sed -i "s/:80/:81/g" package/network/services/uhttpd/files/uhttpd.config
sed -i "s/:443/:4443/g" package/network/services/uhttpd/files/uhttpd.config
cp -a $GITHUB_WORKSPACE/configfiles/etc/* package/base-files/files/etc/
# ls package/base-files/files/etc/


# 追加自定义内核配置项
echo "CONFIG_PSI=y
CONFIG_KPROBES=y" >> target/linux/rockchip/armv8/config-6.6


# 集成CPU性能跑分脚本
cp -f $GITHUB_WORKSPACE/configfiles/coremark/coremark-arm64 package/base-files/files/bin/coremark-arm64
cp -f $GITHUB_WORKSPACE/configfiles/coremark/coremark-arm64.sh package/base-files/files/bin/coremark.sh
chmod 755 package/base-files/files/bin/coremark-arm64
chmod 755 package/base-files/files/bin/coremark.sh


# 复制dts设备树文件到指定目录下
cp -a $GITHUB_WORKSPACE/configfiles/dts/rk3568/* target/linux/rockchip/dts/rk3568/
cp -a $GITHUB_WORKSPACE/configfiles/dts/rk3588/* target/linux/rockchip/dts/rk3588/


# 集成黑豹X2 WiFi固件包
cp -a $GITHUB_WORKSPACE/configfiles/packages/panther-x2-firmware package/firmware/


# 添加黑豹X2机型定义到 rockchip/image/legacy.mk
if ! grep -q "define Device/panther_x2" target/linux/rockchip/image/legacy.mk; then
  cat << 'EOF' >> target/linux/rockchip/image/legacy.mk

define Device/panther_x2
$(call Device/Legacy/rk3566,$(1))
  DEVICE_VENDOR := Panther
  DEVICE_MODEL := X2
  DEVICE_DTS := rk3568/rk3566-panther-x2
  SUPPORTED_DEVICES += panther,x2
  DEVICE_PACKAGES += kmod-brcmfmac brcmfmac-firmware-panther-x2
endef
TARGET_DEVICES += panther_x2
EOF
fi


# 添加黑豹X2网口指示灯配置
if ! grep -q "panther,x2)" target/linux/rockchip/armv8/base-files/etc/board.d/01_leds; then
  awk '/^esac$/ && !done { print "panther,x2)"; print "\tucidef_set_led_netdev \"lan\" \"LAN\" \"led-eth\" \"eth0\""; print "\t;;"; done=1 } { print }' target/linux/rockchip/armv8/base-files/etc/board.d/01_leds > target/linux/rockchip/armv8/base-files/etc/board.d/01_leds.tmp && mv target/linux/rockchip/armv8/base-files/etc/board.d/01_leds.tmp target/linux/rockchip/armv8/base-files/etc/board.d/01_leds
fi


# iStoreOS-settings
git clone --depth=1 -b main https://github.com/xiaomeng9597/istoreos-settings package/default-settings


# 定时限速插件
git clone --depth=1 https://github.com/sirpdboy/luci-app-eqosplus package/luci-app-eqosplus


# 清理 OpenWrt 缓存索引，确保 make defconfig 识别新增机型与固件包
rm -rf tmp/.targetinfo tmp/.packageinfo tmp/.config-target.in tmp/.config-package.in
