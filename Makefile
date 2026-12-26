# AOD X - Always-On Display cho iPhone X (A11, OLED) - iOS 16 - RootHide

export THEOS_PACKAGE_SCHEME = roothide
export ARCHS = arm64
export TARGET = iphone:clang:16.5:15.0
export THEOS_PLATFORM_DEB_COMPRESSION_TYPE = gzip

INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = AOD
AOD_FILES = Tweak.x
AOD_CFLAGS = -fobjc-arc
AOD_FRAMEWORKS = UIKit Foundation CoreGraphics QuartzCore CoreMotion IOKit

include $(THEOS_MAKE_PATH)/tweak.mk

SUBPROJECTS += Prefs
include $(THEOS_MAKE_PATH)/aggregate.mk
