LOCAL_PATH := $(call my-dir)

include $(CLEAR_VARS)
LOCAL_MODULE := baseapi
LOCAL_MODULE_FILENAME := libbaseapi
LOCAL_SRC_FILES := $(TARGET_ARCH_ABI)/libbaseapi.so
include $(PREBUILT_SHARED_LIBRARY)

