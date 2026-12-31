CC := $(shell xcrun --sdk iphoneos --find clang)
SDK := $(shell xcrun --sdk iphoneos --show-sdk-path)
ARCH_FLAGS = -arch arm64 -arch arm64e -miphoneos-version-min=15.0 -isysroot $(SDK)
OBJC_FLAGS = $(ARCH_FLAGS) -fobjc-arc -O2 -Wall -Wno-deprecated-declarations
APP_LDFLAGS = -framework UIKit -framework Foundation -framework UniformTypeIdentifiers -framework CoreServices
HELPER_LDFLAGS = -framework Foundation

APP_NAME = WeLoveJBUtil
HELPER_NAME = welovejbutil-helper
APP_BUNDLE = $(APP_NAME).app

APP_SRCS = app/main.m app/WUAppDelegate.m app/WURootViewController.m
HELPER_SRCS = helper/main.m

all: $(APP_BUNDLE)

$(APP_NAME): $(APP_SRCS)
	$(CC) $(OBJC_FLAGS) $(APP_LDFLAGS) -o $@ $^
	ldid -Sentitlements-app.plist $@

$(HELPER_NAME): $(HELPER_SRCS)
	$(CC) $(OBJC_FLAGS) $(HELPER_LDFLAGS) -o $@ $^
	ldid -Sentitlements-helper.plist $@

$(APP_BUNDLE): $(APP_NAME) $(HELPER_NAME)
	rm -rf $(APP_BUNDLE)
	mkdir -p $(APP_BUNDLE)
	cp $(APP_NAME) $(APP_BUNDLE)/$(APP_NAME)
	cp $(HELPER_NAME) $(APP_BUNDLE)/$(HELPER_NAME)
	cp app/Info.plist $(APP_BUNDLE)/Info.plist
	cp -a Resources/. $(APP_BUNDLE)/
	chmod 0755 $(APP_BUNDLE)/$(APP_NAME)
	chmod 4755 $(APP_BUNDLE)/$(HELPER_NAME)

package: all package-roothide package-rootless

package-roothide: $(APP_BUNDLE)
	rm -rf .pkg_rh
	mkdir -p .pkg_rh/DEBIAN .pkg_rh/Applications
	cp control.roothide .pkg_rh/DEBIAN/control
	cp postinst .pkg_rh/DEBIAN/postinst
	cp prerm .pkg_rh/DEBIAN/prerm
	chmod 0755 .pkg_rh/DEBIAN/postinst .pkg_rh/DEBIAN/prerm
	cp -a $(APP_BUNDLE) .pkg_rh/Applications/
	chmod 4755 .pkg_rh/Applications/$(APP_BUNDLE)/$(HELPER_NAME)
	dpkg-deb --root-owner-group -Zzstd -b .pkg_rh ./welovejbutil-roothide.deb
	rm -rf .pkg_rh

package-rootless: $(APP_BUNDLE)
	rm -rf .pkg_rl
	mkdir -p .pkg_rl/DEBIAN .pkg_rl/var/jb/Applications
	cp control.rootless .pkg_rl/DEBIAN/control
	cp postinst .pkg_rl/DEBIAN/postinst
	cp prerm .pkg_rl/DEBIAN/prerm
	chmod 0755 .pkg_rl/DEBIAN/postinst .pkg_rl/DEBIAN/prerm
	cp -a $(APP_BUNDLE) .pkg_rl/var/jb/Applications/
	chmod 4755 .pkg_rl/var/jb/Applications/$(APP_BUNDLE)/$(HELPER_NAME)
	dpkg-deb --root-owner-group -Zzstd -b .pkg_rl ./welovejbutil-rootless.deb
	rm -rf .pkg_rl

clean:
	rm -rf $(APP_NAME) $(HELPER_NAME) $(APP_BUNDLE) .pkg_rh .pkg_rl welovejbutil-roothide.deb welovejbutil-rootless.deb

.PHONY: all package package-roothide package-rootless clean
