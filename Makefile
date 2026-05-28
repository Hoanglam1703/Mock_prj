IMAGE_NAME = openwrt-check-python-test
BIN_OUT    = ./bin_out

.PHONY: all build package run clean

all: build

build:
	mkdir -p $(BIN_OUT)
	docker build --target compile -t python-checker-compile .
	docker run --rm -v $(PWD)/$(BIN_OUT):/output python-checker-compile \
	    cp /src/check_python /output/check_python
	@echo "Binary saved to $(BIN_OUT)/check_python"

package:
	mkdir -p $(BIN_OUT)/base
	docker build --target builder -t python-checker-builder .
	docker run --rm -v $(PWD)/$(BIN_OUT)/base:/output python-checker-builder \
	    sh -c "cp /builder/bin/packages/x86_64/base/check_python_*.ipk /output/"
	@echo "IPK saved to $(BIN_OUT)/base/"

run:
	docker build --target test -t $(IMAGE_NAME) .
	docker run --rm $(IMAGE_NAME)

clean:
	rm -rf $(BIN_OUT)
	docker rmi -f python-checker-compile python-checker-builder $(IMAGE_NAME) 2>/dev/null || true
	@echo "Cleaned."

