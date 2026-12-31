#!/bin/bash
set -euo pipefail

TARGET="${TARGET:-}"
REPO_URL="${REPO_URL:-https://github.com/istoreos/istoreos}"
REPO_BRANCH="${REPO_BRANCH:-istoreos-24.10}"
PROFILE="${PROFILE:-}"
JOBS="${JOBS:-4}"
UPDATE="${UPDATE:-0}"
CLEAN="${CLEAN:-0}"

case "$TARGET" in
  360t7)
    ARCH="filogic"
    DIY_P1="diy-part1-filogic.sh"
    DIY_P2="diy-360t7.sh"
    TARGET_SUBDIR="mediatek/filogic"
    PROFILE="${PROFILE:-minimal}"
    if [ "$PROFILE" != "minimal" ] && [ "$PROFILE" != "full" ]; then
      echo "Unsupported PROFILE for 360t7: '${PROFILE}' (expected: minimal | full)" >&2
      exit 1
    fi
    ;;
  panther-x2)
    ARCH="armv8"
    DIY_P1="diy-part1-6.x.sh"
    DIY_P2="diy-part2-6.x.sh"
    TARGET_SUBDIR="rockchip/armv8"
    ;;
  *)
    echo "Unsupported TARGET: '${TARGET}' (expected: 360t7 | panther-x2)" >&2
    exit 1
    ;;
esac

export GITHUB_WORKSPACE="/workspace/repo"
export CCACHE_DIR="/workspace/ccache"
WORKDIR="/workspace/work-${TARGET}"
OPENWRT_DIR="${WORKDIR}/openwrt"
SHARED_DL="/workspace/dl"
OUT_ROOT="/workspace/out"

START_TS=$(date +%s)
mkdir -p "$WORKDIR" "$SHARED_DL" "$CCACHE_DIR" "$OUT_ROOT"

echo "========================================"
echo " Target   : ${TARGET} (${TARGET_SUBDIR})"
if [ -n "$PROFILE" ]; then
  echo " Profile  : ${PROFILE}"
fi
echo " Branch   : ${REPO_BRANCH}"
echo " Jobs     : ${JOBS}"
echo " Update   : ${UPDATE}"
echo " Clean    : ${CLEAN}"
echo " Workdir  : ${OPENWRT_DIR}"
echo "========================================"

git config --global http.version HTTP/1.1
git config --global http.lowSpeedLimit 1000
git config --global http.lowSpeedTime 30

if [ ! -d "${OPENWRT_DIR}/.git" ]; then
  echo "[1/6] Cloning iStoreOS (${REPO_BRANCH}, shallow)..."
  rm -rf "$OPENWRT_DIR"
  git clone --depth=1 --single-branch "$REPO_URL" -b "$REPO_BRANCH" "$OPENWRT_DIR"
  cd "$OPENWRT_DIR"
  rm -rf dl
  ln -s "$SHARED_DL" dl
  cp -f "${GITHUB_WORKSPACE}/${ARCH}/feeds.conf" feeds.conf
  bash "${GITHUB_WORKSPACE}/${DIY_P1}"
  ./scripts/feeds update -a
  ./scripts/feeds install -a
  touch .feeds_ready
else
  echo "[1/6] Reusing existing OpenWrt source tree..."
  cd "$OPENWRT_DIR"
  git checkout -- .
  if [ ! -L dl ]; then
    rm -rf dl
    ln -s "$SHARED_DL" dl
  fi
  if [ "$UPDATE" = "1" ] || [ ! -f .feeds_ready ]; then
    if [ "$UPDATE" = "1" ]; then
      echo "Updating OpenWrt source..."
      git fetch --depth=1 origin "$REPO_BRANCH"
      git reset --hard "origin/${REPO_BRANCH}"
    fi
    echo "Setting up feeds..."
    cp -f "${GITHUB_WORKSPACE}/${ARCH}/feeds.conf" feeds.conf
    bash "${GITHUB_WORKSPACE}/${DIY_P1}"
    ./scripts/feeds update -a
    ./scripts/feeds install -a
    touch .feeds_ready
  fi
fi

echo "[2/6] Applying config and DIY script (${DIY_P2})..."
rm -rf \
  package/default-settings \
  package/luci-app-eqosplus \
  package/luci-app-openclash \
  package/luci-app-ddns-go \
  package/ddns-go \
  package/gost \
  package/firmware/panther-x2-firmware \
  package/base-files/files/etc/openclash \
  package/base-files/files/etc/config/nginx \
  package/base-files/files/etc/nginx

if [ "$TARGET" = "360t7" ] && [ "$PROFILE" = "minimal" ]; then
  cp -f "${GITHUB_WORKSPACE}/${ARCH}/.config.minimal" .config
else
  cp -f "${GITHUB_WORKSPACE}/${ARCH}/.config" .config
fi
PROFILE="${PROFILE}" bash "${GITHUB_WORKSPACE}/${DIY_P2}"

echo "[3/6] Running make defconfig..."
make defconfig

if [ "$TARGET" = "360t7" ]; then
  if [ "$PROFILE" = "minimal" ]; then
    for pkg in \
      CONFIG_TARGET_mediatek_filogic_DEVICE_qihoo_360t7 \
      CONFIG_PACKAGE_luci \
      CONFIG_PACKAGE_uhttpd \
      CONFIG_PACKAGE_dnsmasq \
      CONFIG_PACKAGE_luci-app-store; do
      grep -q "^${pkg}=y$" .config || { echo "MISSING: ${pkg}=y" >&2; exit 1; }
    done
    for excluded in \
      CONFIG_PACKAGE_linkease \
      CONFIG_PACKAGE_luci-app-linkease \
      CONFIG_PACKAGE_ddnsto \
      CONFIG_PACKAGE_luci-app-ddnsto \
      CONFIG_PACKAGE_nginx-ssl \
      CONFIG_PACKAGE_luci-nginx \
      CONFIG_PACKAGE_luci-app-openclash \
      CONFIG_PACKAGE_gost \
      CONFIG_PACKAGE_ddns-go; do
      if grep -q "^${excluded}=y$" .config; then
        echo "EXCLUDED PACKAGE ENABLED: ${excluded}=y" >&2
        exit 1
      fi
    done
    echo "360T7 minimal .config verification passed."
  else
    for pkg in \
      CONFIG_TARGET_mediatek_filogic_DEVICE_qihoo_360t7 \
      CONFIG_PACKAGE_luci-app-openclash \
      CONFIG_PACKAGE_gost \
      CONFIG_PACKAGE_ddns-go \
      CONFIG_PACKAGE_luci-app-ddns-go \
      CONFIG_PACKAGE_ttyd \
      CONFIG_PACKAGE_luci-app-ttyd \
      CONFIG_PACKAGE_luci-app-eqosplus \
      CONFIG_PACKAGE_luci-app-store \
      CONFIG_PACKAGE_nginx-ssl \
      CONFIG_PACKAGE_luci-nginx; do
      grep -q "^${pkg}=y$" .config || { echo "MISSING: ${pkg}=y" >&2; exit 1; }
    done
    for excluded in \
      CONFIG_PACKAGE_linkease \
      CONFIG_PACKAGE_luci-app-linkease \
      CONFIG_PACKAGE_ddnsto \
      CONFIG_PACKAGE_luci-app-ddnsto; do
      if grep -q "^${excluded}=y$" .config; then
        echo "EXCLUDED PACKAGE ENABLED: ${excluded}=y" >&2
        exit 1
      fi
    done
    echo "360T7 full .config verification passed."
  fi
fi

if [ "$CLEAN" = "1" ]; then
  echo "Running make clean..."
  make clean
fi

echo "[4/6] Downloading packages..."
make download -j8
find dl -size -1024c -type f -exec ls -l {} \;
find dl -size -1024c -type f -delete

echo "[5/6] Compiling (${JOBS} threads)..."
make -j"${JOBS}" || make -j1 V=s

echo "[6/6] Collecting firmware artifacts..."
SRC_DIR="${OPENWRT_DIR}/bin/targets/${TARGET_SUBDIR}"
if [ "$TARGET" = "360t7" ]; then
  OUT_DIR="${OUT_ROOT}/${TARGET}-${PROFILE}-$(date +%Y%m%d-%H%M)"
else
  OUT_DIR="${OUT_ROOT}/${TARGET}-$(date +%Y%m%d-%H%M)"
fi
mkdir -p "$OUT_DIR"
find "$SRC_DIR" -maxdepth 1 -type f -exec cp -f {} "$OUT_DIR/" \;

END_TS=$(date +%s)
ELAPSED=$((END_TS - START_TS))
echo "========================================"
echo " Build finished in $((ELAPSED / 60))m $((ELAPSED % 60))s"
echo " Output directory: ${OUT_DIR}"
echo "========================================"
ls -lh "$OUT_DIR"
