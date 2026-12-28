# HackIOS root Makefile (active project). Legacy build files live in reference/jesvi-ios/.
# XNU_TAG selects the upstream XNU version; see xnu/build/env.sh for overrides.
XNU_TAG ?= xnu-12377.121.6
export XNU_TAG

.PHONY: help setup-host fetch-xnu build-xnu check platform-check test clean-xnu

help:
	@echo "HackIOS targets:"
	@echo "  make fetch-xnu [XNU_TAG=...]   fetch upstream XNU source (default: $(XNU_TAG))"
	@echo "  make setup-host                install the Linux host toolchain under xnu/toolchain/"
	@echo "  make build-xnu                 build unmodified ARM64 DEVELOPMENT kernel"
	@echo "  make check                     syntax, layout and config checks"
	@echo "  make platform-check            validate z3s platform data and config (host only)"
	@echo "  make test                      run HackIOS host tests"
	@echo "  make clean-xnu                 remove fetched XNU source and build output"

setup-host:
	bash xnu/build/setup-host.sh

fetch-xnu:
	bash xnu/build/fetch.sh "$(XNU_TAG)"

build-xnu:
	bash xnu/build/build.sh

check:
	bash tests/test_layout.sh
	bash tests/test_xnu_config.sh
	bash tests/test_z3s_platform.sh

platform-check:
	bash tests/test_z3s_platform.sh

test: check

clean-xnu:
	rm -rf xnu/source xnu/build/out
