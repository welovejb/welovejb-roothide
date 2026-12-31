export NIGHTLY ?= 0

export BUILD_STANDALONE ?= 0

ifeq ($(NIGHTLY), 1)
export COMMIT_HASH = $(shell git rev-parse HEAD)
endif

ifeq ($(BUILD_STANDALONE), 1)
export BUILD_STANDALONE = 1
endif

all:
	@$(MAKE) -C BaseBin
	@$(MAKE) -C Packages
	@ln -sfn ../../BaseBin/ChOma Rootless/BaseBin/ChOma
	@ln -sfn ../../BaseBin/XPF Rootless/BaseBin/XPF
	@ln -sfn ../../BaseBin/opainject Rootless/BaseBin/opainject
	@mkdir -p Rootless/BaseBin/_external/modules
	@ln -sfn ../../../../BaseBin/_external/modules/litehook Rootless/BaseBin/_external/modules/litehook
	@chmod +x Rootless/BaseBin/tar
	@$(MAKE) -C Rootless/BaseBin
	@$(MAKE) -C Rootless/Packages
	@$(MAKE) -C Application
# 	@$(MAKE) -C Standalone

clean:
	@$(MAKE) -C BaseBin clean
	@$(MAKE) -C Packages clean
	@rm -f Rootless/BaseBin/ChOma Rootless/BaseBin/XPF Rootless/BaseBin/opainject Rootless/BaseBin/_external/modules/litehook
	@rm -rf Rootless/BaseBin/.build Rootless/BaseBin/.include Rootless/BaseBin/basebin.tar Rootless/BaseBin/basebin.tc
	@$(MAKE) -C Rootless/Packages clean
	@$(MAKE) -C Application clean
# 	@$(MAKE) -C Standalone clean

update: all
	ssh $(DEVICE) "rm -rf /var/mobile/Documents/Dopamine.tipa"
	scp -C ./Application/Dopamine.tipa "$(DEVICE):/var/mobile/Documents/Dopamine.tipa"
	ssh $(DEVICE) "/basebin/jbctl update tipa \$$(jbroot)/var/mobile/Documents/Dopamine.tipa"

update-basebin: all
	ssh $(DEVICE) "rm -rf /var/mobile/Documents/basebin.tar"
	scp -C ./BaseBin/basebin.tar "$(DEVICE):/var/mobile/Documents/basebin.tar"
	ssh $(DEVICE) "/basebin/jbctl update basebin \$$(jbroot)/var/mobile/Documents/basebin.tar"

.PHONY: update clean