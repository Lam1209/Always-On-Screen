include $(THEOS)/makefiles/common.mk

BUNDLE_NAME = LockRecorderPrefs
LockRecorderPrefs_FILES = LRRootListController.m
LockRecorderPrefs_CFLAGS = -fobjc-arc -I..
LockRecorderPrefs_FRAMEWORKS = UIKit Foundation
LockRecorderPrefs_PRIVATE_FRAMEWORKS = Preferences
LockRecorderPrefs_INSTALL_PATH = /Library/PreferenceBundles
LockRecorderPrefs_RESOURCE_FILES = Info.plist Root.plist $(wildcard icon*.png)

include $(THEOS_MAKE_PATH)/bundle.mk

internal-stage::
	$(ECHO_NOTHING)mkdir -p "$(THEOS_STAGING_DIR)/Library/PreferenceLoader/Preferences"$(ECHO_END)
	$(ECHO_NOTHING)cp entry.plist "$(THEOS_STAGING_DIR)/Library/PreferenceLoader/Preferences/LockRecorderPrefs.plist"$(ECHO_END)
