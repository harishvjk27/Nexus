VERILATOR ?= verilator
ifeq ($(shell uname -s),Darwin)
SDK_CXX := $(shell xcrun --show-sdk-path)/usr/include/c++/v1
ifneq ($(wildcard $(SDK_CXX)/cstddef),)
HOST_FLAGS := -CFLAGS "-isystem $(SDK_CXX)"
endif
endif

.PHONY: smoke
smoke:
	mkdir -p build
	$(VERILATOR) --binary --Mdir build/smoke $(HOST_FLAGS) sim/smoke.sv
	./build/smoke/Vsmoke
