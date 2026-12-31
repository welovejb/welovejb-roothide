.PHONY: all clean build_clean

APP_VERSION := $(shell cat ../BaseBin/_external/basebin/.version)-$(shell cat ../BaseBin/_external/basebin/.version-roothide)

all: Dopamine.ipa

Dopamine.ipa: build/Build/Products/Debug-iphoneos/Dopamine.app
	@echo Ad-Hoc signing Dopamine
	xattr -rc build/Build/Products/Debug-iphoneos/Dopamine.app
	ldid -SDopamine/Dopamine.entitlements build/Build/Products/Debug-iphoneos/Dopamine.app/Dopamine
	ldid -s build/Build/Products/Debug-iphoneos/Dopamine.app
	rm -rf Payload Dopamine.ipa
	mkdir Payload
	cp -r build/Build/Products/Debug-iphoneos/Dopamine.app Payload/Dopamine.app
	zip -Ar Dopamine.ipa Payload
	rm -rf Payload
	rm -rf Dopamine.tipa
	cp Dopamine.ipa Dopamine.tipa
	mv Dopamine.ipa Dopamine-roothide-"$(APP_VERSION)".ipa
	mv Dopamine.tipa Dopamine-roothide-"$(APP_VERSION)".tipa

ifeq ($(NIGHTLY), 1)
build/Build/Products/Debug-iphoneos/Dopamine.app: FORCE
	xcodebuild -scheme Dopamine -derivedDataPath build -destination 'generic/platform=iOS' CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO GCC_PREPROCESSOR_DEFINITIONS='NIGHTLY=1 COMMIT_HASH=\"$(COMMIT_HASH)\"'
else
build/Build/Products/Debug-iphoneos/Dopamine.app: FORCE
	xcodebuild -scheme Dopamine -derivedDataPath build -destination 'generic/platform=iOS' CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO
endif
	touch build/Build/Products/Debug-iphoneos/Dopamine.app/Dopamine.roothide
	cp -a ../Packages/libkrw-provider/libkrw-dopamine.deb build/Build/Products/Debug-iphoneos/Dopamine.app/
	cp -a ../Packages/libroot/libroot.deb build/Build/Products/Debug-iphoneos/Dopamine.app/
	cp -a ../Packages/basebin-link/basebin-link.deb build/Build/Products/Debug-iphoneos/Dopamine.app/
	cp -a Dopamine/Resources/*.deb build/Build/Products/Debug-iphoneos/Dopamine.app/
	cp -a ../Packages/welovejbutil/welovejbutil-roothide.deb build/Build/Products/Debug-iphoneos/Dopamine.app/
	cp -a ../Packages/welovejbutil/welovejbutil-rootless.deb build/Build/Products/Debug-iphoneos/Dopamine.app/
	cp -a ../Rootless/BaseBin/basebin.tar build/Build/Products/Debug-iphoneos/Dopamine.app/basebin-rootless.tar
	cp -a ../Rootless/BaseBin/basebin.tc build/Build/Products/Debug-iphoneos/Dopamine.app/basebin-rootless.tc
	cp -a ../Rootless/Resources/sileo.deb build/Build/Products/Debug-iphoneos/Dopamine.app/sileo-rootless.deb
	cp -a ../Rootless/Resources/zebra.deb build/Build/Products/Debug-iphoneos/Dopamine.app/zebra-rootless.deb
	cp -a ../Rootless/Packages/libkrw-provider/libkrw-dopamine.deb build/Build/Products/Debug-iphoneos/Dopamine.app/libkrw-dopamine-rootless.deb
	cp -a ../Rootless/Packages/libroot/libroot.deb build/Build/Products/Debug-iphoneos/Dopamine.app/libroot-rootless.deb
	cp -a ../Rootless/Packages/basebin-link/basebin-link.deb build/Build/Products/Debug-iphoneos/Dopamine.app/basebin-link-rootless.deb
	@for ver in 1800 1900; do \
		if [ -f "../Rootless/Resources/bootstrap_$${ver}.tar.zst" ]; then \
			cp -a "../Rootless/Resources/bootstrap_$${ver}.tar.zst" "build/Build/Products/Debug-iphoneos/Dopamine.app/bootstrap_rootless_$${ver}.tar.zst"; \
		else \
			echo "WARNING: missing Rootless/Resources/bootstrap_$${ver}.tar.zst (run Rootless/Resources/download_bootstraps.sh)"; \
		fi; \
	done
	cp ../BaseBin/.build/libroothider.dylib build/Build/Products/Debug-iphoneos/Dopamine.app/
	plutil -replace CFBundleIdentifier -string "com.opa334.Dopamine-roothide" build/Build/Products/Debug-iphoneos/Dopamine.app/Info.plist
	plutil -replace CFBundleShortVersionString -string "$(APP_VERSION)" build/Build/Products/Debug-iphoneos/Dopamine.app/Info.plist
# ifeq ($(PALEHIDE), 1)
	make -C Dopamine/Exploits/palera1n package
	cp -a Dopamine/Exploits/palera1n/.framework build/Build/Products/Debug-iphoneos/Dopamine.app/Frameworks/palera1n.framework
# endif
	@nested=$$(find build/Build/Products/Debug-iphoneos/Dopamine.app/Frameworks -path '*/*.framework/Frameworks/*.dylib' -print); \
	if [ -n "$$nested" ]; then \
		echo "error: unexpected nested dylib inside framework bundle: $$nested"; \
		exit 1; \
	fi


clean:
	make -C Dopamine/Exploits/palera1n clean
	rm -rf build Payload Dopamine.ipa Dopamine.tipa

build_clean:
	rm -rf Payload build

FORCE: ;