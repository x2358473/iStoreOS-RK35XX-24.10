# AGENTS.md

Instructions for AI coding agents working in this repository.

## 1. Repository Overview & Targets

This repository is a public fork of `xiaomeng9597/Actions-iStoreOS-RK35XX-24.10` targeting **`istoreos-24.10`** (OpenWrt 24.10 / Linux 6.6).

### `360t7` (`mediatek/filogic`, Qihoo 360T7 / MT7981B)
- **Upstream**: `padavanonly/immortalwrt-mt798x-6.6` (`openwrt-24.10-6.6`, MTK closed-source Wi-Fi + HNAT, Linux 6.6). Default LAN IP: `192.168.100.1`, user: `root`, empty password.
- **Key files**: `filogic/feeds.conf`, `filogic/.config`, `diy-part1-filogic.sh`, `diy-360t7.sh`, `configfiles/packages/{gost,ddns-go-bin}`, `.github/workflows/build-istoreos-360t7.yml`.
- **Invariants (do not break)**:
  - Keep hanwckf (2022-11-06) U-Boot compatibility: upstream `padavanonly` commit `2dd8cf95` already enables `mediatek,nmbm;` and **3-volume UBI layout** (`kernel` + `rootfs` + `rootfs_data`) producing **`sysupgrade.bin`** (`IMAGE/sysupgrade.bin := sysupgrade-tar | append-metadata`). Never revert to OpenWrt's default `ubootmod` single-volume `fit` / `sysupgrade.itb` or drop `mediatek,nmbm`.
  - Required packages: `kmod-mt_wifi`, `luci-app-mtwifi-cfg`, `luci-app-turboacc-mtk`, `luci-app-openclash` (with prebuilt `mihomo` ARM64 core), `gost` (prebuilt ARM64), `ddns-go` (prebuilt ARM64) + `luci-app-ddns-go`, `luci-app-ttyd`, `luci-app-eqos-mtk`, `luci-app-argon-config`, `luci-app-wol`, `luci-app-arpbind`, `luci-app-autoreboot`, `luci-app-ramfree`, `luci-app-commands`, `tcpdump`, `htop`, `nano`.
  - Excluded packages: keep `passwall` (+ `sing-box`/`xray-core`/`hysteria`/`geoview`/`haproxy`/`chinadns-ng`/`dns2socks`/`ipt2socks`/`microsocks`/`tcping`), `nikki` (+ `mihomo-meta`/`yq`), `cloudflared`, `zerotier`, `smartdns`, `nlbwmon`, `upnp` (`miniupnpd-nftables`), `openssh-sftp-server`, and `openssh-keygen` excluded.
  - Flash budget: target 128 MiB SPI-NAND (`ubi` partition ~108 MiB). Avoid adding heavy Go/Rust proxy suites back into `filogic/.config`.

### `panther-x2` (`rockchip/armv8`, Panther X2 / RK3566)
- **Key files**: `armv8/feeds.conf`, `armv8/.config`, `diy-part1-6.x.sh`, `diy-part2-6.x.sh`, `diy-panther-x2.sh`, `.github/workflows/build-istoreos-6.x.yml`.
- **Invariants (do not break)**:
  - Keep Panther X2 customizations isolated inside `diy-panther-x2.sh` (only the minimal hook remains in `diy-part2-6.x.sh`) for clean upstream syncs.
  - Keep the dedicated `panther-x2-rk3566` U-Boot configuration (`rk3566_ddr_1056MHz_v1.21.bin` + `easepi-rk3568-rk809`).
  - Never set an `OS_NAME` environment variable in GitHub Actions workflows (it collides with `miniupnpd`; use `RUNNER_OS_NAME`).

## 2. Public Repository Privacy Rules

This GitHub repository is **public**. NEVER commit:
- Passwords, API tokens, or private keys
- Private LAN IP addresses
- Specific private SSH host aliases, hostnames, or `~/.ssh/config` details

## 3. Build Options

No build host is hardcoded in this repository. Choose the build method based on what the user asks for in the current request.

### Option A — Optional Remote Linux Host with Docker Incremental Build

Use `docker/Dockerfile`, `docker/build.sh`, and `docker/inner-build.sh`.

When the user asks to compile on a remote host (for example: *"使用 `ssh <host>` 编译 360t7"*):

#### Step 1: Run a read-only probe on `<host>` first
Never assume `<host>` is already configured, and never modify it before checking.

```bash
ssh <host> 'echo "=== HOST ==="; uname -m; nproc; free -h; df -h / /opt; docker --version 2>/dev/null || echo NO_DOCKER; echo "=== BUILD ENV ==="; [ -x /opt/istoreos-build/build.sh ] && echo BUILD_SH_OK || echo BUILD_SH_MISSING; [ -d /opt/istoreos-build/repo/.git ] && echo REPO_OK || echo REPO_MISSING; docker image inspect istoreos-builder:22.04 >/dev/null 2>&1 && echo IMAGE_OK || echo IMAGE_MISSING; docker ps --format "{{.Names}} ({{.Image}})" 2>/dev/null || true'
```

#### Step 2a: If already initialized (`BUILD_SH_OK`, `REPO_OK`, `IMAGE_OK`)
1. Ensure local changes are committed and pushed to `origin/main` (unless the user explicitly asks to pass `NO_PULL=1`).
2. Check available RAM, CPU cores, free disk space, and active containers from Step 1 to pick safe resource limits (defaults: `CPUS=5`, `MEM_LIMIT=6g`, `JOBS=4`). Lower `CPUS`/`MEM_LIMIT`/`JOBS` if the host runs busy services or has less memory.
3. Sync `/opt/istoreos-build/repo` if needed (`git -C /opt/istoreos-build/repo pull --ff-only`), then run `/opt/istoreos-build/build.sh <360t7|panther-x2>`.
   - Common env vars:
     - `UPDATE=1`: pull latest upstream source and update/install feeds before building.
     - `REPO_URL=<url>` / `REPO_BRANCH=<branch>`: override per-target upstream defaults (`inner-build.sh` automatically recreates `work-<target>/openwrt` if `origin` URL changes while preserving `dl/` and `ccache/`).
     - `CLEAN=1`: run `make clean` before compiling.
     - `NO_PULL=1`: skip `git pull` on `/opt/istoreos-build/repo`.
     - `CPUS=<n> MEM_LIMIT=<size> JOBS=<n>`: tune container resource limits.
   - For long builds, launch detached with `nohup` into `/opt/istoreos-build/logs/` so SSH disconnects do not abort compilation, then monitor via log tail / `docker wait istoreos-build-<target>`:
     ```bash
     ssh <host> 'set -e; mkdir -p /opt/istoreos-build/logs; LOG="/opt/istoreos-build/logs/<target>-$(date +%Y%m%d-%H%M%S).log"; ln -sf "$LOG" /opt/istoreos-build/logs/latest-<target>.log; nohup env CPUS=5 MEM_LIMIT=6g JOBS=4 /opt/istoreos-build/build.sh <target> </dev/null >"$LOG" 2>&1 & echo "PID=$! LOG=$LOG"'
     ```
4. Artifacts are saved to `<host>:/opt/istoreos-build/out/<target>-<YYYYMMDD-HHMM>/`. Copy back via `scp` when requested.

#### Step 2b: If NOT initialized
If any of `BUILD_SH_MISSING`, `REPO_MISSING`, `IMAGE_MISSING`, or `NO_DOCKER` is reported:
1. **Stop and ask the user** before making any changes on `<host>`.
2. Report the probe results: architecture, CPU count, available RAM (recommend **≥ 6 GB** free), free disk space (recommend **≥ 35 GB** for 1 target, **≥ 55 GB** for 2 targets), and whether Docker is installed.
3. Ask whether to bootstrap `/opt/istoreos-build` according to the steps below and proceed with compilation.

After the user approves bootstrapping `<host>`:
```bash
ssh <host> 'mkdir -p /opt/istoreos-build/{dl,ccache,out,logs} \
  && git clone https://github.com/x2358473/iStoreOS-RK35XX-24.10.git /opt/istoreos-build/repo \
  && chmod +x /opt/istoreos-build/repo/docker/build.sh /opt/istoreos-build/repo/docker/inner-build.sh \
  && ln -sf /opt/istoreos-build/repo/docker/build.sh /opt/istoreos-build/build.sh \
  && chown -R 1000:1000 /opt/istoreos-build/{dl,ccache,out}'

# Build image (fallback mirror if docker.io is slow/unreachable)
ssh <host> 'docker build -t istoreos-builder:22.04 /opt/istoreos-build/repo/docker \
  || docker build --build-arg BASE_IMAGE=docker.m.daocloud.io/library/ubuntu:22.04 -t istoreos-builder:22.04 /opt/istoreos-build/repo/docker'

# Smoke test
ssh <host> 'docker run --rm -v /opt/istoreos-build:/workspace istoreos-builder:22.04 bash -c "id && gcc --version | head -n 1 && python3 -c \"import elftools\" && swig -version | head -n 2 && ccache --version | head -n 1 && bash -n /workspace/repo/docker/inner-build.sh && test -w /workspace/dl && test -w /workspace/ccache && test -w /workspace/out && echo SMOKE_TEST_PASSED"'
```

### Option B — GitHub Actions (Cloud Build)

If no remote host is specified or the user wants a cloud build + auto-release:
- `360t7`: `gh workflow run build-istoreos-360t7.yml`
- `panther-x2`: `gh workflow run build-istoreos-6.x.yml`

Cold GitHub Actions builds typically take 1.5–3 hours and publish artifacts automatically to GitHub Releases.

## 4. Upstream Sync Guide

Upstream repository: `xiaomeng9597/Actions-iStoreOS-RK35XX-24.10` (`upstream` remote; prefer SSH `git@github.com:xiaomeng9597/Actions-iStoreOS-RK35XX-24.10.git` if HTTPS fails).

When merging updates from `upstream/main`:
- Keep `diy-panther-x2.sh` and its hook in `diy-part2-6.x.sh`.
- Keep all `360t7` files (`filogic/`, `diy-part1-filogic.sh`, `diy-360t7.sh`, `configfiles/packages/{gost,ddns-go-bin}`, `.github/workflows/build-istoreos-360t7.yml`).
- Keep `docker/` and `AGENTS.md`.
- Keep `RUNNER_OS_NAME` (not `OS_NAME`) and `${{ github.token }}` / `permissions` fixes in workflows.
