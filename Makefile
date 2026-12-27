# HackIOS root Makefile (active project). Legacy build files live in reference/jesvi-ios/.
# XNU_TAG selects the upstream XNU version; see xnu/build/env.sh for overrides.
XNU_TAG ?= xnu-12377.121.6
export XNU_TAG

.PHONY: help fetch-xnu build-xnu check test clean-xnu

help:
	@echo "HackIOS targets:"
	@echo "  make fetch-xnu [XNU_TAG=...]   fetch upstream XNU source (default: $(XNU_TAG))"
	@echo "  make build-xnu                 build unmodified ARM64 DEVELOPMENT kernel"
	@echo "  make check                     syntax and layout checks"
	@echo "  make test                      run HackIOS host tests"
	@echo "  make clean-xnu                 remove fetched XNU source and build output"

fetch-xnu:
	bash xnu/build/fetch.sh "$(XNU_TAG)"

build-xnu:
	bash xnu/build/build.sh

check:
	bash tests/test_layout.sh
	bash tests/test_xnu_config.sh

test: check

clean-xnu:
	rm -rf xnu/source xnu/build/out
