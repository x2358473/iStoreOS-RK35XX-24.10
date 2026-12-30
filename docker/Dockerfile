ARG BASE_IMAGE=ubuntu:22.04
FROM ${BASE_IMAGE}

ENV DEBIAN_FRONTEND=noninteractive \
    TZ=Asia/Shanghai \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8

RUN apt-get update && apt-get install -y --no-install-recommends \
    ack \
    antlr3 \
    asciidoc \
    autoconf \
    automake \
    autopoint \
    bc \
    binutils \
    bison \
    build-essential \
    bzip2 \
    ca-certificates \
    ccache \
    cmake \
    cpio \
    curl \
    device-tree-compiler \
    fastjar \
    file \
    flex \
    gawk \
    gettext \
    gcc-multilib \
    g++-multilib \
    genisoimage \
    git \
    gperf \
    haveged \
    help2man \
    intltool \
    libc6-dev-i386 \
    libelf-dev \
    libglib2.0-dev \
    libgmp3-dev \
    libltdl-dev \
    libmpc-dev \
    libmpfr-dev \
    libncurses5-dev \
    libncursesw5-dev \
    libpython3-dev \
    libreadline-dev \
    libssl-dev \
    libtool \
    locales \
    lrzsz \
    msmtp \
    nano \
    ninja-build \
    p7zip \
    p7zip-full \
    patch \
    pkgconf \
    python3 \
    python3-dev \
    python3-pip \
    python3-pyelftools \
    python3-setuptools \
    qemu-utils \
    rsync \
    scons \
    squashfs-tools \
    subversion \
    sudo \
    swig \
    texinfo \
    time \
    tzdata \
    uglifyjs \
    upx-ucl \
    unzip \
    vim \
    wget \
    xmlto \
    xxd \
    zlib1g-dev \
    zstd \
 && ln -snf /usr/share/zoneinfo/${TZ} /etc/localtime \
 && echo "${TZ}" > /etc/timezone \
 && locale-gen en_US.UTF-8 \
 && rm -rf /var/lib/apt/lists/*

RUN groupadd -g 1000 builder \
 && useradd -m -u 1000 -g 1000 -s /bin/bash builder \
 && echo "builder ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/builder \
 && chmod 0440 /etc/sudoers.d/builder

USER builder
WORKDIR /workspace
