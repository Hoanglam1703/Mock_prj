# Mock Project: Hiển thị Python 3.9 Version qua C App tích hợp trong OpenWRT

## Thông tin dự án

| Trường | Nội dung |
|---|---|
| Tên dự án | Display Python 3.9 Version via C App Integrated in OpenWRT |
| Môi trường | Docker (Multi-stage Build) + OpenWRT rootfs x86_64 |
| Ngôn ngữ | C |
| Công cụ | GCC, Make, Docker, Git |

---

## Mục tiêu

- Luyện tập sử dụng Docker để build và chạy ứng dụng trong môi trường cô lập
- Sử dụng Git để quản lý phiên bản, branch và tag
- Mô phỏng quy trình phát triển userspace utility cho hệ thống nhúng OpenWRT

---

## Cấu trúc thư mục

```
python-version-checker/
├── Dockerfile                # Multi-stage build: builder, compile, test
├── Makefile                  # Quản lý toàn bộ flow: build/package/run/clean
├── README.md
└── check_python/
    ├── Makefile              # OpenWRT package definition (.ipk)
    └── src/
        ├── check_python.c    # Mã nguồn C chính
        └── Makefile          # Makefile biên dịch C
```

---

## Mô tả chi tiết các thành phần

### 1. Ứng dụng C (`check_python.c`)

Ứng dụng thực hiện logic sau:

- Dùng `system()` để kiểm tra `python3.9` có tồn tại trong hệ thống không
- Nếu có: dùng `popen()` để lấy output của lệnh `python3.9 --version`
  - In ra terminal: `Detected Python Version: Python 3.9.x`
  - Ghi log vào file `/tmp/python_ver.log`
- Nếu không có: in ra `Error: Python 3.9 not found` và thoát với exit code 1

### 2. Docker Multi-stage Build (`Dockerfile`)

Dockerfile được chia làm 3 tầng độc lập:

**Tầng 1 - builder (ubuntu:22.04):**
- Cài gcc, make để biên dịch
- Compile `check_python.c` thành static binary (flag `-static`) để tương thích với musl libc của OpenWRT
- Đóng gói binary thành file `.ipk` theo chuẩn OpenWRT

**Tầng 2 - compile (ubuntu:22.04):**
- Copy binary từ tầng builder ra ngoài
- Dùng cho lệnh `make build` để lấy binary về máy host

**Tầng 3 - test (openwrt/rootfs:x86_64):**
- Dùng OpenWRT rootfs x86_64 chính thức làm môi trường giả lập
- Copy binary vào `/usr/bin/check_python`
- Tạo script giả lập `python3.9` để test
- Chạy app và verify output

Lý do dùng `-static`: OpenWRT rootfs dùng musl libc, trong khi Ubuntu dùng glibc. Binary compile bình thường sẽ không chạy được trong OpenWRT container. Compile static giúp binary tự chứa mọi dependency, chạy được trên cả hai môi trường.

### 3. Hệ thống Build (`Makefile`)

| Lệnh | Chức năng |
|---|---|
| `make build` | Compile binary và lưu vào `./bin_out/check_python` |
| `make package` | Tạo file `.ipk` và lưu vào `./bin_out/base/` |
| `make run` | Build toàn bộ và chạy app trong OpenWRT container |
| `make clean` | Xóa toàn bộ output và Docker images |

### 4. OpenWRT Package (`check_python/Makefile`)

Định nghĩa cấu trúc package theo chuẩn OpenWRT:
- Tên package: `check_python`
- Version: `1.0.0-1`
- Binary được cài vào `/usr/bin/` sau khi install

---

## Hướng dẫn chạy

### Yêu cầu

- Linux (Ubuntu 20.04 trở lên)
- Docker đã được cài và đang chạy
- Git

### Các bước thực hiện

Clone repo về:
```bash
git clone https://github.com/username/python-version-checker.git
cd python-version-checker
git checkout feature/python-version-check
```

Compile và lấy binary:
```bash
make build
# Binary tại: ./bin_out/check_python
```

Tạo file .ipk:
```bash
make package
# IPK tại: ./bin_out/base/check_python_1.0.0-1_x86_64.ipk
```

Chạy thử trong môi trường OpenWRT giả lập:
```bash
make run
```

Dọn dẹp:
```bash
make clean
```

---

## Kết quả

Khi chạy `make run`, output hiển thị trong môi trường OpenWRT rootfs:

```
Detected Python Version: Python 3.9.0
```

File log được ghi tại `/tmp/python_ver.log` bên trong container:
```
Detected Python Version: Python 3.9.0
```

Trường hợp không có Python 3.9:
```
Error: Python 3.9 not found
```

---

## Git Integration

Branch và tag theo yêu cầu:

```bash
# Branch chứa toàn bộ code
git checkout feature/python-version-check

# Tag release
git tag v1.0-python-check
```

Repo được lưu tại:
```
https://github.com/username/python-version-checker
```

---

## Ghi chú kỹ thuật

Trong quá trình thực hiện, `openwrt/sdk` image trên Docker Hub hiện tại không có sẵn toolchain mà cần chạy `setup.sh` để tải về từ internet. Do đó tầng builder sử dụng `ubuntu:22.04` + `gcc` để compile, đảm bảo quá trình build hoàn toàn offline và ổn định. Tầng test vẫn dùng `openwrt/rootfs:x86_64` chính thức để giả lập môi trường OpenWRT thật.
