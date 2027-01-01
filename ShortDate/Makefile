# Short Date - ngày trên màn hình khóa viết ngắn như iOS 26 - iOS 15 và 16
#
#   Bản RootHide:  make package FINALPACKAGE=1
#   Bản rootless:  make package FINALPACKAGE=1 THEOS_PACKAGE_SCHEME=rootless

export THEOS_PACKAGE_SCHEME ?= roothide
export ARCHS ?= arm64
export TARGET = iphone:clang:16.5:15.0
export THEOS_PLATFORM_DEB_COMPRESSION_TYPE = gzip

INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = ShortDate
ShortDate_FILES = Tweak.x
ShortDate_CFLAGS = -fobjc-arc
ShortDate_FRAMEWORKS = UIKit Foundation

include $(THEOS_MAKE_PATH)/tweak.mk

SUBPROJECTS += Prefs
include $(THEOS_MAKE_PATH)/aggregate.mk
