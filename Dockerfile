# =============================================
# Tầng 1 (builder): Dùng OpenWRT SDK để đóng
# gói check_python thành file .ipk chuẩn
# =============================================
FROM openwrt/sdk:x86_64 AS builder

USER root

# Copy source và package Makefile vào đúng vị trí trong SDK
COPY check_python/ /builder/package/check_python/

WORKDIR /builder

# Cập nhật feeds và build package thành .ipk
RUN scripts/feeds update base && \
    scripts/feeds install -a && \
    make defconfig && \
    make package/check_python/compile V=s 2>&1 | tail -5

# =============================================
# Tầng 2 (compile): Dùng toolchain của SDK để
# cross-compile ra binary độc lập
# =============================================
FROM openwrt/sdk:x86_64 AS compile

USER root

COPY check_python/src/ /src/

WORKDIR /src

# Tìm và dùng cross-compiler có sẵn trong SDK
RUN CC=$(find /builder/staging_dir -name "x86_64-openwrt-linux-musl-gcc" 2>/dev/null | head -1) && \
    if [ -z "$CC" ]; then CC=gcc; fi && \
    echo "Using compiler: $CC" && \
    make CC="$CC"

# =============================================
# Tầng 3 (test): Dùng OpenWRT rootfs để giả
# lập môi trường thật, cài .ipk và chạy app
# =============================================
FROM openwrt/rootfs:x86_64 AS test

# Lấy file .ipk từ tầng builder
COPY --from=builder /builder/bin/packages/x86_64/base/check_python_*.ipk /tmp/

# Setup môi trường OpenWRT
RUN mkdir -p /var/lock && \
    opkg update && \
    opkg install python3-light && \
    opkg install /tmp/check_python_*.ipk

CMD ["/usr/bin/check_python"]
