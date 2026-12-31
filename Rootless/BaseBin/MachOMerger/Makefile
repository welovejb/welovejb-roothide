MACOS ?= 0

ifeq ($(MACOS), 1)
ENTITLEMENTS_ARG=
SDK=macosx
TARGET=arm64-apple-macos11.0
else
ENTITLEMENTS_ARG=--entitlements MachOMerger.entitlements
SDK=iphoneos
TARGET=arm64-apple-ios15.0
endif

SDK_PATH=$(shell xcrun --sdk $(SDK) --show-sdk-path)

CONFIG=debug

SWIFTC_ARGS=-sdk "$(SDK_PATH)" -target $(TARGET) -O -framework IOKit -framework CoreServices -D__DARWIN_OPAQUE_ARM_THREAD_STATE64
SWIFT_BUILD_ARGS=--triple $(TARGET) --sdk "$(SDK_PATH)" -c $(CONFIG) -Xcc "-DIOS_BUILD" -Xcc -Wno-incompatible-sysroot $(addprefix -Xswiftc ,$(SWIFTC_ARGS))

# PatchfinderUtils (a SwiftPM dependency pinned in Package.resolved) declares
# .iOS(.v14) in its own Package.swift. SwiftPM builds each package with the
# deployment target from its own manifest, and Xcode 27 SwiftPM rejects any
# iOS deployment target below 15.0. Raise only that declaration in the
# resolved checkout. SwiftUtils and SwiftMachO declare no iOS version, so
# SwiftPM gives them the SDK default (iOS 15.0 on Xcode 27).
PATCHFINDER_MANIFEST=.build/checkouts/PatchfinderUtils/Package.swift

all: MachOMerger

.PHONY: all build_clean clean

MachOMerger: .build/$(CONFIG)/MachOMerger FORCE
	@cp .build/$(CONFIG)/MachOMerger MachOMerger
	@minos=$$(xcrun vtool -show-build MachOMerger | awk '/minos/ {print $$2; exit}'); \
	echo "MachOMerger minos=$$minos"; \
	if [ -z "$$minos" ] || [ "$$(echo "$$minos" | awk -F. '{ print ($$1 >= 15) ? "ok" : "old" }')" != "ok" ]; then \
		echo "error: MachOMerger minimum iOS version is '$$minos', expected 15.0 or newer"; \
		exit 1; \
	fi
	codesign -s - -f $(ENTITLEMENTS_ARG) MachOMerger

.build/$(CONFIG)/%: Sources/% FORCE
	@echo Building MachOMerger
	swift package resolve
	perl -pi -e 's/\.iOS\(\.v1[0-4]\)/.iOS(.v15)/g; s/^(\/\/\s*swift-tools-version:)5\.[0-4]\b/$${1}5.5/' $(PATCHFINDER_MANIFEST)
	touch $(PATCHFINDER_MANIFEST)
	@if grep -REq '\.iOS\(\.v1[0-4]\)' .build/checkouts/*/Package.swift; then \
		echo "error: a SwiftPM dependency still declares an iOS deployment target below 15.0"; \
		grep -REn '\.iOS\(\.v1[0-4]\)' .build/checkouts/*/Package.swift; \
		exit 1; \
	fi
	swift build $(SWIFT_BUILD_ARGS)
	
build_clean:
	rm -rf .build
	
clean: build_clean
	rm -f MachOMerger

FORCE: ;
