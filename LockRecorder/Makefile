# Lock Recorder - quay màn hình không dừng khi khóa máy - iOS 15 và 16
#
#   Bản RootHide:  make package FINALPACKAGE=1
#   Bản rootless:  make package FINALPACKAGE=1 THEOS_PACKAGE_SCHEME=rootless

export THEOS_PACKAGE_SCHEME ?= roothide
export ARCHS ?= arm64
export TARGET = iphone:clang:16.5:15.0
export THEOS_PLATFORM_DEB_COMPRESSION_TYPE = gzip

INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = LockRecorder
LockRecorder_FILES = Tweak.x LRCapture.m
LockRecorder_CFLAGS = -fobjc-arc
LockRecorder_FRAMEWORKS = UIKit Foundation AVFoundation CoreMedia CoreVideo IOSurface IOKit Photos QuartzCore

include $(THEOS_MAKE_PATH)/tweak.mk

SUBPROJECTS += Prefs Toggle
include $(THEOS_MAKE_PATH)/aggregate.mk
