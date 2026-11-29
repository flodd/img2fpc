FPC     ?= fpc
FPCOPTS ?= -O2 -Xs -XX -CX

all: bin/img2fpc

bin/img2fpc: src/*.pas src/img2fpc.lpr
	@mkdir -p bin build
	$(FPC) $(FPCOPTS) -FUbuild -obin/img2fpc src/img2fpc.lpr

test: bin/img2fpc
	@sh tests/run_tests.sh

install: bin/img2fpc
	install -m 755 bin/img2fpc $(DESTDIR)$(or $(PREFIX),/usr/local)/bin/img2fpc

clean:
	rm -rf bin build tests/cases/*/out

.PHONY: all test install clean
