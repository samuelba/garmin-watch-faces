SDK      ?= $(shell cat $(HOME)/.Garmin/ConnectIQ/current-sdk.cfg)
DEVICE   ?= fenix6xpro
KEY      ?= $(HOME)/.Garmin/keys/developer_key.der
BOX      ?= ciq
BIN      := bin
APP      := $(BIN)/Orbit.prg
TEST_APP := $(BIN)/OrbitTest.prg
SOURCES  := $(shell find source resources -type f) manifest.xml monkey.jungle
MONKEYC  := $(SDK)/bin/monkeyc
MONKEYDO := $(SDK)/bin/monkeydo

.PHONY: build test sim sim-start export install resources fonts clean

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
	$(MONKEYDO) $(APP) $(DEVICE) -a $(BIN)/Orbit-settings.json:GARMIN/Settings/ORBIT-settings.json

test: $(TEST_APP)
	$(MONKEYDO) $(TEST_APP) $(DEVICE) -t

export:
	@mkdir -p $(BIN)
	$(MONKEYC) -e -f monkey.jungle -o $(BIN)/Orbit.iq -y $(KEY) -r -w

install: $(APP)
	tools/install-mtp.sh $(APP)

resources:
	python3 -I tools/gen_settings.py

fonts:
	python3 -I tools/gen_fonts.py

clean:
	rm -rf $(BIN)
