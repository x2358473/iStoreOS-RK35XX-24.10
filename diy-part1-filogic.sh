#!/bin/bash

# 修复系统 kernel 内核 md5 校验码不正确的问题（mediatek/filogic）
hash_value=""
Releases_version=$(cat include/version.mk | sed -n 's|.*releases/\([^)]*\)).*|\1|p')

if [ -z "$Releases_version" ]; then
    Releases_version=$(cat package/base-files/image-config.in | sed -n 's|.*releases/\([^"]*\)".*|\1|p')
fi

for base in \
    "https://downloads.openwrt.org/releases/${Releases_version}/targets/mediatek/filogic/kmods/" \
    "https://archive.openwrt.org/releases/${Releases_version}/targets/mediatek/filogic/kmods/" \
    "https://mirrors.tuna.tsinghua.edu.cn/openwrt/releases/${Releases_version}/targets/mediatek/filogic/kmods/" \
    "https://mirrors.cqupt.edu.cn/openwrt/releases/${Releases_version}/targets/mediatek/filogic/kmods/" \
    "https://mirrors.ustc.edu.cn/openwrt/releases/${Releases_version}/targets/mediatek/filogic/kmods/"; do
    http_value=$(wget -qO- "$base")
    hash_value=$(echo "$http_value" | sed -n 's/^.*-\([0-9a-f]\{32\}\)\/.*/\1/p' | head -1)
    [ -z "$hash_value" ] && hash_value=$(echo "$http_value" | sed -n 's/.*\([0-9a-f]\{32\}\)\/.*/\1/p' | head -1)
    [ -n "$hash_value" ] && [[ "$hash_value" =~ ^[0-9a-f]{32}$ ]] && break
done

if [ -n "$hash_value" ] && [[ "$hash_value" =~ ^[0-9a-f]{32}$ ]]; then
    echo "$hash_value" > .vermagic
    echo "kernel内核md5校验码：$hash_value"
else
    echo "警告：请求所有链接均未获取到有效校验码，请修复！"
    exit 1
fi

# 修改版本为编译日期，数字类型。
date_version=$(date +"%Y%m%d%H")
echo "$date_version" > version

# 为 iStoreOS 固件版本加上编译标识
author="xiaomeng9597"
sed -i "s/DISTRIB_DESCRIPTION.*/DISTRIB_DESCRIPTION='%D %V ${date_version} by ${author}'/g" package/base-files/files/etc/openwrt_release
sed -i "s/OPENWRT_RELEASE.*/OPENWRT_RELEASE=\"%D %V ${date_version} by ${author}\"/g" package/base-files/files/usr/lib/os-release
