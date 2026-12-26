include $(THEOS)/makefiles/common.mk

BUNDLE_NAME = AODPrefs
AODPrefs_FILES = AODRootListController.m
AODPrefs_CFLAGS = -fobjc-arc
AODPrefs_FRAMEWORKS = UIKit Foundation
AODPrefs_PRIVATE_FRAMEWORKS = Preferences FrontBoardServices SpringBoardServices
AODPrefs_INSTALL_PATH = /Library/PreferenceBundles
AODPrefs_RESOURCE_FILES = Info.plist Root.plist $(wildcard icon*.png)

include $(THEOS_MAKE_PATH)/bundle.mk

internal-stage::
	$(ECHO_NOTHING)mkdir -p "$(THEOS_STAGING_DIR)/Library/PreferenceLoader/Preferences"$(ECHO_END)
	$(ECHO_NOTHING)cp entry.plist "$(THEOS_STAGING_DIR)/Library/PreferenceLoader/Preferences/AODPrefs.plist"$(ECHO_END)
