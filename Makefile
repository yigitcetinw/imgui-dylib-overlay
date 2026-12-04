TARGET := iphone:clang:latest:14.0
ARCHS := arm64 arm64e

include $(THEOS)/makefiles/common.mk

TWEAK_NAME := ImGuiOverlay
IMGUI_DIR := imgui

ImGuiOverlay_FILES := Tweak.mm src/Overlay.mm $(IMGUI_DIR)/imgui.cpp $(IMGUI_DIR)/imgui_draw.cpp $(IMGUI_DIR)/imgui_tables.cpp $(IMGUI_DIR)/imgui_widgets.cpp $(IMGUI_DIR)/backends/imgui_impl_metal.mm

ImGuiOverlay_CFLAGS := -fobjc-arc -Isrc -I$(IMGUI_DIR) -I$(IMGUI_DIR)/backends -Wno-deprecated-declarations
ImGuiOverlay_CCFLAGS := -fobjc-arc -std=c++17 -Isrc -I$(IMGUI_DIR) -I$(IMGUI_DIR)/backends -Wno-deprecated-declarations
ImGuiOverlay_FRAMEWORKS := UIKit Foundation Metal MetalKit QuartzCore

include $(THEOS_MAKE_PATH)/tweak.mk
