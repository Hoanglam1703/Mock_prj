IMAGE_NAME = python-version-checker
OUTPUT_DIR = ./bin_out

# Điều chỉnh target mặc định: khi chỉ gõ 'make', hệ thống tự động chạy quy trình 'build'
.PHONY: all build package run clean
all: build

build:
	docker build --target compile -t $(IMAGE_NAME):compile .
	mkdir -p $(OUTPUT_DIR)
	@# Khởi tạo container ảo ngắn hạn nhằm trích xuất file thực thi nhúng ra máy host
	docker create --name temp_compile $(IMAGE_NAME):compile
	docker cp temp_compile:/check_python $(OUTPUT_DIR)/
	docker rm temp_compile
	@echo "=> Thành công: Binary file cho ARM64 đã được lưu tại $(OUTPUT_DIR)/check_python"

package:
	docker build --target builder -t $(IMAGE_NAME):builder .
	mkdir -p $(OUTPUT_DIR)/base
	@# Khởi tạo container ảo ngắn hạn nhằm trích xuất file .ipk ra máy host
	docker create --name temp_package $(IMAGE_NAME):builder
	docker cp temp_package:/build/check_python_1.0.0-1_aarch64_cortex-a72.ipk $(OUTPUT_DIR)/base/
	docker rm temp_package
	@echo "=> Thành công: Gói cài đặt OpenWRT đã được lưu tại $(OUTPUT_DIR)/base/"

run:
	docker build --target test -t $(IMAGE_NAME):test .
	@echo "--- Thực thi kiểm thử ứng dụng nhúng trong container OpenWRT ARM64 ---"
	docker run --rm $(IMAGE_NAME):test /usr/bin/check_python

clean:
	rm -rf $(OUTPUT_DIR)
	@# Dọn dẹp triệt để các docker image được sinh ra trong quá trình làm việc
	docker rmi $$(docker images '$(IMAGE_NAME)*' -q) 2>/dev/null || true
	@echo "=> Hệ thống đã được dọn dẹp sạch sẽ."