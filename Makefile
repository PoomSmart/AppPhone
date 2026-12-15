ifeq ($(THEOS_PACKAGE_SCHEME),rootless)
	TARGET = iphone:clang:latest:14.0
else
	TARGET = iphone:clang:14.5:9.0
	export PREFIX = $(THEOS)/toolchain/Xcode11.xctoolchain/usr/bin/
endif

INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = AppPhone

$(TWEAK_NAME)_FILES = Tweak.x
$(TWEAK_NAME)_CFLAGS = -fobjc-arc

include $(THEOS_MAKE_PATH)/tweak.mk

internal-stage::
	$(ECHO_NOTHING)mkdir -p $(THEOS_STAGING_DIR)/Library/PreferenceLoader/Preferences/$(TWEAK_NAME)$(ECHO_END)
	$(ECHO_NOTHING)sed 's|<string>$(TWEAK_NAME).png</string>|<string>$(THEOS_PACKAGE_INSTALL_PREFIX)/Library/PreferenceLoader/Preferences/$(TWEAK_NAME)/$(TWEAK_NAME).png</string>|' entry.plist > $(THEOS_STAGING_DIR)/Library/PreferenceLoader/Preferences/$(TWEAK_NAME)/entry.plist$(ECHO_END)
	$(ECHO_NOTHING)cp Resources/$(TWEAK_NAME).png Resources/$(TWEAK_NAME)@2x.png Resources/$(TWEAK_NAME)@3x.png $(THEOS_STAGING_DIR)/Library/PreferenceLoader/Preferences/$(TWEAK_NAME)/$(ECHO_END)
