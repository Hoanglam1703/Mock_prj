# ==============================================================================
# TẦNG 1: BUILDER - Biên dịch chéo sang ARM64 và đóng gói file .ipk đúng chuẩn
# ==============================================================================
FROM ubuntu:22.04 AS builder

# Cài đặt build tools và trình biên dịch chéo cho kiến trúc ARM64 (Raspberry Pi 4)
RUN apt-get update && apt-get install -y \
    build-essential \
    gcc-aarch64-linux-gnu \
    tar \
    gzip \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /build
COPY check_python/src/check_python.c .

# Thực hiện biên dịch chéo tĩnh (Static Cross-Compilation) sang ARM64
RUN aarch64-linux-gnu-gcc -static check_python.c -o check_python

# Khởi tạo cấu trúc đóng gói gói phần mềm .ipk cho OpenWRT
RUN mkdir -p ipk/control ipk/data/usr/bin
RUN cp check_python ipk/data/usr/bin/

# Tạo file cấu hình control định danh chính xác kiến trúc phần cứng Raspberry Pi 4B
RUN echo "Package: check_python\n\
Version: 1.0.0-1\n\
Architecture: aarch64_cortex-a72\n\
Maintainer: developer\n\
Description: Display Python 3.9 Version via C App on Raspberry Pi 4B" > ipk/control/control

# Tiến hành nén các phân vùng cấu trúc của gói cài đặt
WORKDIR /build/ipk/control
RUN tar -czf ../control.tar.gz .
WORKDIR /build/ipk/data
RUN tar -czf ../data.tar.gz .

# Đóng gói hoàn thiện sản phẩm định dạng .ipk
WORKDIR /build/ipk
RUN echo "2.0" > debian-binary
RUN tar -czf /build/check_python_1.0.0-1_aarch64_cortex-a72.ipk debian-binary control.tar.gz data.tar.gz

# ==============================================================================
# TẦNG 2: COMPILE - Lưu trữ sản phẩm để Mount/Copy ra ngoài máy Host
# ==============================================================================
FROM ubuntu:22.04 AS compile
COPY --from=builder /build/check_python /check_python
COPY --from=builder /build/check_python_1.0.0-1_aarch64_cortex-a72.ipk /check_python.ipk

# ==============================================================================
# TẦNG 3: TEST - Sử dụng Image OpenWRT ARM64 chuẩn hóa từ Docker Hub
# ==============================================================================
FROM openwrt/rootfs:armvirt-64 AS test

# Đưa file gói .ipk vừa đóng gói vào vùng nhớ tạm bên trong container
COPY --from=builder /build/check_python_1.0.0-1_aarch64_cortex-a72.ipk /tmp/

# Khai báo cấu hình mở rộng để opkg nhận diện và chấp nhận kiến trúc aarch64_cortex-a72
RUN echo "arch aarch64_cortex-a72 10" >> /etc/opkg.conf

# Bản vá: Khởi tạo thư mục chứa lock file giúp opkg vận hành bình thường
RUN mkdir -p /var/lock

# Thực hiện cài đặt gói chuẩn hóa bằng trình quản lý gói opkg của OpenWRT
RUN opkg install /tmp/check_python_1.0.0-1_aarch64_cortex-a72.ipk

# Sử dụng printf để định dạng chính xác mã script giả lập Python 3.9 (Testcase 1)
RUN mkdir -p /usr/bin && printf '#!/bin/sh\necho "Python 3.9.0"\n' > /usr/bin/python3.9 && chmod +x /usr/bin/python3.9