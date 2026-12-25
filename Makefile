TARGET := iphone:clang:12.4:9.0
ARCHS = armv7
include $(THEOS)/makefiles/common.mk
APPLICATION_NAME = MusicIOS
MusicIOS_FILES = Music-iOS/main.m Music-iOS/AppDelegate.m Music-iOS/MusicViewController.m Music-iOS/OnlineViewController.m
MusicIOS_FRAMEWORKS = UIKit Foundation AVFoundation CoreGraphics CoreMedia MediaPlayer
MusicIOS_CFLAGS = -fobjc-arc -Wno-error -Wno-deprecated-declarations
include $(THEOS_MAKE_PATH)/application.mk
