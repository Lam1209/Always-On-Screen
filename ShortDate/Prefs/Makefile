include $(THEOS)/makefiles/common.mk

BUNDLE_NAME = ShortDatePrefs
ShortDatePrefs_FILES = SDRootListController.m
ShortDatePrefs_CFLAGS = -fobjc-arc -I..
ShortDatePrefs_FRAMEWORKS = UIKit Foundation
ShortDatePrefs_PRIVATE_FRAMEWORKS = Preferences
ShortDatePrefs_INSTALL_PATH = /Library/PreferenceBundles
ShortDatePrefs_RESOURCE_FILES = Info.plist Root.plist $(wildcard icon*.png)

include $(THEOS_MAKE_PATH)/bundle.mk

internal-stage::
	$(ECHO_NOTHING)mkdir -p "$(THEOS_STAGING_DIR)/Library/PreferenceLoader/Preferences"$(ECHO_END)
	$(ECHO_NOTHING)cp entry.plist "$(THEOS_STAGING_DIR)/Library/PreferenceLoader/Preferences/ShortDatePrefs.plist"$(ECHO_END)
