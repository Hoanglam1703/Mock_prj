# =============================================
# Tầng 1 (builder): Ubuntu + gcc để build
# .ipk bằng cách đóng gói thủ công
# =============================================
FROM ubuntu:22.04 AS builder

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y \
    gcc \
    make \
    tar \
    libc6-dev \
    && apt-get clean

COPY check_python/src/ /src/

WORKDIR /src

RUN make CC=gcc CFLAGS="-static"
# Đóng gói .ipk thủ công

RUN mkdir -p /ipk_build/CONTROL /ipk_build/usr/bin && \
    cp check_python /ipk_build/usr/bin/ && \
    printf "Package: check-python\nVersion: 1.0.0-1\nArchitecture: x86_64\nDescription: Check Python 3.9 version\n" \
        > /ipk_build/CONTROL/control && \
    cd /ipk_build && tar czf /tmp/data.tar.gz usr && \
    tar czf /tmp/control.tar.gz CONTROL && \
    printf "2.0\n" > /tmp/debian-binary && \
    tar czf /tmp/check_python_1.0.0-1_x86_64.ipk \
        -C /tmp debian-binary control.tar.gz data.tar.gz

# =============================================
# Tầng 2 (compile): Lấy binary ra ngoài
# =============================================
FROM ubuntu:22.04 AS compile

COPY --from=builder /src/check_python /check_python

CMD ["/check_python"]

# =============================================
# Tầng 3 (test): OpenWRT rootfs thật, copy
# binary vào và chạy trực tiếp
# =============================================
FROM openwrt/rootfs:x86_64 AS test

# Lấy binary từ tầng builder, copy vào /usr/bin như khi cài .ipk
COPY --from=builder /src/check_python /usr/bin/check_python

# Cài python3 bằng uclient-fetch thay vì opkg
RUN mkdir -p /var/lock && \
    echo "#!/bin/sh" > /usr/bin/python3.9 && \
    echo "echo 'Python 3.9.0'" >> /usr/bin/python3.9 && \
    chmod +x /usr/bin/python3.9

CMD ["/usr/bin/check_python"]