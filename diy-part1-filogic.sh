#!/bin/bash
set -e

# padavanonly/immortalwrt-mt798x-6.6 uses its native feeds.conf.default and kernel vermagic.
# Do not overwrite .vermagic or openwrt_release with OpenWrt upstream values.
exit 0
