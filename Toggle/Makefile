# Nút bật/tắt trong Trung tâm điều khiển. iOS không tự nạp nút của bên thứ ba, nên cần CCSupport để nút hiện ra; máy không
# có CCSupport thì thư mục này nằm im, phần còn lại của tweak vẫn chạy như thường.
include $(THEOS)/makefiles/common.mk

BUNDLE_NAME = AODToggle
AODToggle_FILES = AODToggle.m
AODToggle_CFLAGS = -fobjc-arc
AODToggle_FRAMEWORKS = UIKit Foundation CoreGraphics
AODToggle_PRIVATE_FRAMEWORKS = ControlCenterUIKit
AODToggle_INSTALL_PATH = /Library/ControlCenter/Bundles
AODToggle_RESOURCE_FILES = Info.plist

include $(THEOS_MAKE_PATH)/bundle.mk

# Biểu tượng trong danh sách nút của Cài đặt > Trung tâm điều khiển: dùng chung với trang Cài đặt của tweak.
internal-stage::
	$(ECHO_NOTHING)for size in "" @2x @3x; do cp "../Prefs/icon$$size.png" "$(THEOS_STAGING_DIR)/Library/ControlCenter/Bundles/AODToggle.bundle/SettingsIcon$$size.png"; done$(ECHO_END)
