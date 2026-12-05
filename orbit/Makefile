SDK      ?= $(shell cat $(HOME)/.Garmin/ConnectIQ/current-sdk.cfg)
DEVICE   ?= fenix6xpro
KEY      ?= $(HOME)/.Garmin/keys/developer_key.der
BOX      ?= ciq
BIN      := bin
NAME     := Orbit
APP      := $(BIN)/$(NAME).prg
TEST_APP := $(BIN)/$(NAME)Test.prg
VERSION  := $(shell sed -n 's/.*<iq:application[^>]* version="\([^"]*\)".*/\1/p' manifest.xml)
PRODUCTS := $(shell sed -n 's/.*<iq:product id="\([^"]*\)".*/\1/p' manifest.xml)
SOURCES  := $(shell find source resources -type f) manifest.xml monkey.jungle
MONKEYC  := $(SDK)/bin/monkeyc
MONKEYDO := $(SDK)/bin/monkeydo

.PHONY: build test sim sim-start export dist install resources fonts clean

build: $(APP)

$(APP): $(SOURCES)
	@mkdir -p $(BIN)
	$(MONKEYC) -d $(DEVICE) -f monkey.jungle -o $@ -y $(KEY) -w

$(TEST_APP): $(SOURCES)
	@mkdir -p $(BIN)
	$(MONKEYC) --unit-test -d $(DEVICE) -f monkey.jungle -o $@ -y $(KEY)

# The simulator needs libraries Fedora no longer ships; it runs in an Ubuntu distrobox.
sim-start:
	distrobox enter $(BOX) -- $(SDK)/bin/connectiq &

sim: $(APP)
	$(MONKEYDO) $(APP) $(DEVICE) -a $(BIN)/$(NAME)-settings.json:GARMIN/Settings/ORBIT-settings.json

# monkeydo -t exits non-zero even when every test passes, so the summary line decides.
test: $(TEST_APP)
	$(MONKEYDO) $(TEST_APP) $(DEVICE) -t | tee $(BIN)/test.log
	@grep -q '^PASSED (' $(BIN)/test.log

export:
	@mkdir -p $(BIN)
	$(MONKEYC) -e -f monkey.jungle -o $(BIN)/$(NAME).iq -y $(KEY) -r -w

# Release files: the .iq for the Connect IQ store and one sideloadable .prg per product.
dist:
	@mkdir -p $(BIN)/dist
	$(MONKEYC) -e -f monkey.jungle -o $(BIN)/dist/$(NAME)-$(VERSION).iq -y $(KEY) -r -w
	for product in $(PRODUCTS); do \
		$(MONKEYC) -d $$product -f monkey.jungle -o $(BIN)/dist/$(NAME)-$(VERSION)-$$product.prg -y $(KEY) -r -w || exit 1; \
	done
	rm -rf $(BIN)/dist/*.debug.xml $(BIN)/dist/*-settings.json $(BIN)/dist/gen $(BIN)/dist/*-mir

install: $(APP)
	tools/install-mtp.sh $(APP)

resources:
	python3 -I tools/gen_settings.py

fonts:
	python3 -I tools/gen_fonts.py

clean:
	rm -rf $(BIN)
