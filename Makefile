include AxsGlassKeys27Build.mk
include $(THEOS)/makefiles/common.mk

TWEAK_NAME = AxsGlassKeys27
AxsGlassKeys27_FILES = Hooks/AxsGlassKeys27Main.m
AxsGlassKeys27_CFLAGS = -fobjc-arc -I./Sources
AxsGlassKeys27_FRAMEWORKS = UIKit Foundation CoreFoundation CoreGraphics QuartzCore

include $(THEOS_MAKE_PATH)/tweak.mk
SUBPROJECTS += AxsGlassKeys27Prefs
include $(THEOS_MAKE_PATH)/aggregate.mk
