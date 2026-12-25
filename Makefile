TARGET := iphone:clang:12.4:9.0
ARCHS = armv7
include $(THEOS)/makefiles/common.mk
APPLICATION_NAME = MusicIOS
MusicIOS_FILES = Music-iOS/main.m Music-iOS/AppDelegate.m Music-iOS/MusicViewController.m
MusicIOS_FRAMEWORKS = UIKit Foundation AVFoundation CoreGraphics CoreMedia MediaPlayer WebKit
MusicIOS_CFLAGS = -fobjc-arc -Wno-error -Wno-deprecated-declarations
MusicIOS_CFLAGS += -DYT_KEY='"$(YT_KEY)"'
include $(THEOS_MAKE_PATH)/application.mk
