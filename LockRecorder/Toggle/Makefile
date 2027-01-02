include $(THEOS)/makefiles/common.mk

BUNDLE_NAME = LRToggle
LRToggle_FILES = LRToggle.m
LRToggle_CFLAGS = -fobjc-arc
LRToggle_FRAMEWORKS = UIKit Foundation CoreGraphics
LRToggle_PRIVATE_FRAMEWORKS = ControlCenterUIKit
LRToggle_INSTALL_PATH = /Library/ControlCenter/Bundles
LRToggle_RESOURCE_FILES = Info.plist

include $(THEOS_MAKE_PATH)/bundle.mk

# Biểu tượng trong danh sách nút của Cài đặt > Trung tâm điều khiển: dùng chung với trang Cài đặt của tweak.
internal-stage::
	$(ECHO_NOTHING)for size in "" @2x @3x; do cp "../Prefs/icon$$size.png" "$(THEOS_STAGING_DIR)/Library/ControlCenter/Bundles/LRToggle.bundle/SettingsIcon$$size.png"; done$(ECHO_END)
