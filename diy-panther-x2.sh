#!/bin/bash
set -e

# 复制黑豹X2 DTS设备树文件到指定目录下
cp -a "$GITHUB_WORKSPACE/configfiles/dts/rk3568/"* target/linux/rockchip/dts/rk3568/


# 集成黑豹X2 WiFi固件包
cp -a "$GITHUB_WORKSPACE/configfiles/packages/panther-x2-firmware" package/firmware/


# 添加黑豹X2专属 RK3566 U-Boot（使用 rk3566_ddr_1056MHz TPL + RK809 PMIC）
if ! grep -q "define U-Boot/panther-x2-rk3566" package/boot/uboot-rockchip/Makefile; then
  awk '
    /^# RK3568 boards[[:space:]]*$/ {
      print "define U-Boot/panther-x2-rk3566"
      print "  $(U-Boot/rk3566/Default)"
      print "  NAME:=Panther X2 RK3566"
      print "  UBOOT_CONFIG:=easepi-rk3568-rk809"
      print "  BUILD_DEVICES:= \\"
      print "    panther_x2"
      print "endef"
      print ""
    }
    /^[[:space:]]*rock-3c-rk3566[[:space:]]*\\[[:space:]]*$/ {
      print
      print "  panther-x2-rk3566 \\"
      next
    }
    { print }
  ' package/boot/uboot-rockchip/Makefile > package/boot/uboot-rockchip/Makefile.tmp \
    && mv package/boot/uboot-rockchip/Makefile.tmp package/boot/uboot-rockchip/Makefile
  grep -q "define U-Boot/panther-x2-rk3566" package/boot/uboot-rockchip/Makefile
  grep -q "^[[:space:]]*panther-x2-rk3566[[:space:]]*\\\\" package/boot/uboot-rockchip/Makefile
fi


# 添加黑豹X2机型定义到 rockchip/image/legacy.mk
if ! grep -q "define Device/panther_x2" target/linux/rockchip/image/legacy.mk; then
  cat << 'EOF' >> target/linux/rockchip/image/legacy.mk

define Device/panther_x2
$(call Device/Legacy/rk3566,$(1))
  DEVICE_VENDOR := Panther
  DEVICE_MODEL := X2
  DEVICE_DTS := rk3568/rk3566-panther-x2
  UBOOT_DEVICE_NAME := panther-x2-rk3566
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


# 清理 OpenWrt 缓存索引，确保 make defconfig 识别新增机型与固件包
rm -rf tmp/.targetinfo tmp/.packageinfo tmp/.config-target.in tmp/.config-package.in
