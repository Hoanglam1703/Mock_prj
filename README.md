# Báo Cáo Kỹ Thuật - Mock Project: Display Python 3.9 Version via C App trên OpenWRT

## 1. Tổng quan

Dự án xây dựng một ứng dụng C đơn giản có chức năng kiểm tra và ghi log phiên bản Python 3.9 trên hệ thống. Toàn bộ quá trình biên dịch, đóng gói và kiểm thử được thực hiện bên trong môi trường Docker, mô phỏng quy trình phát triển thực tế cho hệ điều hành nhúng OpenWRT chạy trên Raspberry Pi 4B.

---

## 2. Cấu trúc thư mục

```
python-version-checker/
├── Dockerfile                # Multi-stage build gồm 3 tầng: builder, compile, test
├── Makefile                  # Điều phối toàn bộ flow: build/package/run/clean
├── README.md
└── check_python/
    ├── Makefile              # Định nghĩa package OpenWRT (.ipk)
    └── src/
        ├── check_python.c    # Mã nguồn C chính
        └── Makefile          # Makefile biên dịch nội bộ
```

---

## 3. Ứng dụng C - `check_python.c`

### Logic hoạt động

Ứng dụng thực hiện theo flow sau:

```
Chạy app
    │
    ├─ Gọi system("which python3.9") để kiểm tra python3.9 có tồn tại không
    │
    ├─ Nếu KHÔNG có:
    │       In ra terminal : "Error: Python 3.9 not found"
    │       Ghi vào log    : /tmp/python_ver.log
    │       Exit code      : 1
    │
    └─ Nếu CÓ:
            Gọi popen("python3.9 --version") để lấy version string
            In ra terminal : "Detected Python Version: Python 3.9.x"
            Ghi vào log    : /tmp/python_ver.log
            Exit code      : 0
```

### Lý do dùng `system()` và `popen()`

- `system()` được dùng để kiểm tra sự tồn tại của python3.9 thông qua exit code. Nếu lệnh `which python3.9` trả về 0 tức là tìm thấy, khác 0 là không có.
- `popen()` được dùng để đọc output của lệnh `python3.9 --version` vì nó cho phép capture stdout của một process con dưới dạng file stream, phù hợp để lấy version string.

---

## 4. Docker Multi-stage Build

### Tại sao dùng Multi-stage?

Multi-stage build cho phép tách biệt 3 công việc độc lập trong một Dockerfile duy nhất: biên dịch, đóng gói và kiểm thử. Image cuối cùng chỉ chứa những gì cần thiết, không mang theo toàn bộ build tools.

### Chi tiết từng tầng

**Tầng 1 - `builder` (ubuntu:22.04):**

Tầng này có nhiệm vụ biên dịch mã nguồn C và đóng gói thành file `.ipk`.

Điểm kỹ thuật quan trọng: binary được compile với flag `-static`. Lý do là OpenWRT rootfs sử dụng **musl libc** trong khi Ubuntu sử dụng **glibc**. Nếu compile bình thường, binary sẽ link động với glibc và không chạy được trong môi trường OpenWRT. Compile static giúp binary tự chứa toàn bộ dependency, chạy được trên mọi môi trường Linux không phụ thuộc libc.

Sau khi có binary, tầng này đóng gói thành file `.ipk` theo đúng chuẩn format của OpenWRT (gồm `debian-binary`, `control.tar.gz`, `data.tar.gz`).

**Tầng 2 - `compile` (ubuntu:22.04):**

Tầng này đơn giản chỉ copy binary từ tầng builder ra. Mục đích là để lệnh `make build` có thể mount volume và lấy binary về máy host mà không cần build lại toàn bộ.

**Tầng 3 - `test` (openwrt/rootfs:x86_64):**

Tầng này dùng image OpenWRT rootfs chính thức làm môi trường giả lập. Binary được copy vào `/usr/bin/check_python` đúng như khi cài một package thật trên OpenWRT. Một script shell giả lập `python3.9` được tạo ra để app có thể detect và lấy version.

Kết quả chạy trong tầng này xác nhận binary hoạt động đúng trong môi trường OpenWRT thật.

### Vấn đề gặp phải với `openwrt/sdk`

Ban đầu dự án được thiết kế để dùng `openwrt/sdk` làm base image cho tầng builder nhằm dùng cross-compiler chính thức của OpenWRT. Tuy nhiên sau khi kiểm tra thực tế, tất cả các tag của `openwrt/sdk` trên Docker Hub hiện tại đều chỉ là môi trường nền, cần phải chạy script `setup.sh` bên trong để tải SDK thật về từ internet (~500MB). Điều này khiến quá trình build phụ thuộc hoàn toàn vào kết nối mạng và thời gian tải rất lâu.

Do đó tầng builder được chuyển sang dùng `ubuntu:22.04` + `gcc` với flag `-static` để đảm bảo tính ổn định. Tầng test vẫn giữ nguyên `openwrt/rootfs:x86_64` chính thức để đảm bảo kiểm thử trong môi trường OpenWRT thật.

---

## 5. Hệ thống Build - Makefile

Root Makefile điều phối toàn bộ flow của dự án thông qua 4 targets:

`make build`: Build Docker image tầng compile, sau đó mount volume để copy binary ra thư mục `./bin_out/` trên máy host.

`make package`: Build Docker image tầng builder, mount volume để copy file `.ipk` ra thư mục `./bin_out/base/` trên máy host.

`make run`: Build Docker image tầng test và chạy container. Đây là bước kiểm thử toàn bộ, xác nhận app hoạt động đúng trong môi trường OpenWRT.

`make clean`: Xóa toàn bộ thư mục output và các Docker image đã build.

---

## 6. OpenWRT Package - `check_python/Makefile`

File này định nghĩa cấu trúc package theo chuẩn OpenWRT build system. Nó khai báo tên package (`check_python`), version (`1.0.0-1`), quy trình copy source vào build directory, cách compile dùng `TARGET_CC` (cross-compiler của OpenWRT), và cài binary vào `/usr/bin/` của hệ thống đích sau khi install package.

---

## 7. Kết quả kiểm thử

**Trường hợp 1: Có Python 3.9**

```
Detected Python Version: Python 3.9.0
```

File `/tmp/python_ver.log` bên trong container:
```
Detected Python Version: Python 3.9.0
```

**Trường hợp 2: Không có Python 3.9**

```
Error: Python 3.9 not found
```

App thoát với exit code 1.

---

## 8. Git Integration

Toàn bộ code được quản lý trên branch riêng và tag theo đúng yêu cầu:

- Branch: `feature/python-version-check`
- Tag: `v1.0-python-check`
- Repo: `https://github.com/Hoanglam1703/Mock_prjMo`

---

## 9. Tổng kết

| Hạng mục | Thực hiện |
|---|---|
| Docker environment với SDK/Toolchain | Ubuntu 22.04 + gcc, static compile, openwrt/rootfs để test |
| C program hoạt động và ghi log | system() + popen(), ghi /tmp/python_ver.log, xử lý lỗi |
| Đóng gói .ipk | Tạo đúng format OpenWRT ipk gồm control + data |
| Git: branch, tag, documentation | Branch feature/python-version-check, tag v1.0-python-check |
| Makefile đủ targets | make build / make package / make run / make clean |
