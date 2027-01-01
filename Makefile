# Always On Screen - Always-On Display cho iPhone - iOS 15 và 16
#
#   Bản RootHide:  make package FINALPACKAGE=1
#   Bản rootless:  make package FINALPACKAGE=1 THEOS_PACKAGE_SCHEME=rootless
#
# iPhone X chỉ cần arm64. Từ iPhone XS trở lên cần thêm ARCHS="arm64 arm64e", và phần arm64e chỉ build
# đúng được trên macOS. GitHub Actions trong repo này lo việc đó.

export THEOS_PACKAGE_SCHEME ?= roothide
export ARCHS ?= arm64
export TARGET = iphone:clang:16.5:15.0
export THEOS_PLATFORM_DEB_COMPRESSION_TYPE = gzip

INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

# Số phiên bản chỉ khai báo ở file control; nhật ký chẩn đoán lấy lại từ đó.
AOD_VERSION := $(shell sed -n 's/^Version: *//p' control)

TWEAK_NAME = AOD
AOD_FILES = Tweak.x
AOD_CFLAGS = -fobjc-arc -DAOD_VERSION='"$(AOD_VERSION)"'
AOD_FRAMEWORKS = UIKit Foundation CoreGraphics QuartzCore Accelerate CoreMotion IOKit
# Chế độ nguồn điện thấp của iOS. Liên kết "weak": máy nào không có thì tweak vẫn nạp được.
AOD_WEAK_FRAMEWORKS = LowPowerMode

include $(THEOS_MAKE_PATH)/tweak.mk

SUBPROJECTS += Prefs Toggle
include $(THEOS_MAKE_PATH)/aggregate.mk
