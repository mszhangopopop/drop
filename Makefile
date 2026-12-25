TARGET := iphone:clang:latest:15.0
ARCHS := arm64 arm64e
THEOS_PACKAGE_SCHEME ?= rootless
ifeq ($(THEOS_PACKAGE_SCHEME),)
override THEOS_PACKAGE_SCHEME := rootless
endif
export THEOS_PACKAGE_SCHEME

ifeq ($(THEOS),)
$(error THEOS is not set; install Theos and export THEOS)
endif
ifeq ($(wildcard $(THEOS)/vendor/mod/$(THEOS_PACKAGE_SCHEME))$(wildcard $(THEOS)/mod/$(THEOS_PACKAGE_SCHEME)),)
$(error package scheme "$(THEOS_PACKAGE_SCHEME)" not supported by this Theos; update Theos (roothide needs roothide/theos))
endif

AD_CLANG := $(shell xcrun -sdk iphoneos -f clang 2>/dev/null)
ifeq ($(AD_CLANG),)
AD_CLANG := clang
endif
# arm64e 签名形态跟原包对齐，编译器认哪个加哪个
AD_PAC_CFLAGS := $(shell $(AD_CLANG) -target arm64e-apple-ios15.0 -fptrauth-objc-isa -Werror=unused-command-line-argument -fsyntax-only -x objective-c /dev/null >/dev/null 2>&1 && echo -fptrauth-objc-isa) $(shell $(AD_CLANG) -target arm64e-apple-ios15.0 -fno-ptrauth-objc-class-ro -Werror=unused-command-line-argument -fsyntax-only -x objective-c /dev/null >/dev/null 2>&1 && echo -fno-ptrauth-objc-class-ro)

INSTALL_TARGET_PROCESSES := SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME := AxsDrop

AxsDrop_FILES := Tweak.m \
	AxsDropInternal.m \
	AxsDropConfig.m \
	AxsDropDropletAnimator.m \
	AxsDropMagneticNeckController.m \
	AxsDropMotionTracker.m \
	AxsDropPreviewManager.m
AxsDrop_CFLAGS := -fobjc-arc $(AD_PAC_CFLAGS)
AxsDrop_CXXFLAGS := -fobjc-arc $(AD_PAC_CFLAGS)
AxsDrop_FRAMEWORKS := UIKit QuartzCore CoreMotion
AxsDrop_EXTRA_FRAMEWORKS := CydiaSubstrate

include $(THEOS_MAKE_PATH)/tweak.mk

SUBPROJECTS += AxsDropPrefs
include $(THEOS_MAKE_PATH)/aggregate.mk

before-package::
	$(TARGET_CODESIGN) -S $(THEOS_STAGING_DIR)/Library/MobileSubstrate/DynamicLibraries/AxsDrop.dylib
	$(TARGET_CODESIGN) -S $(THEOS_STAGING_DIR)/Library/PreferenceBundles/AxsDropPrefs.bundle/AxsDropPrefs
