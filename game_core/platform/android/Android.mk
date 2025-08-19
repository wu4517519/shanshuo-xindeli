LOCAL_PATH := $(call my-dir)

include $(CLEAR_VARS)

 #£½£½£½£½£½£½Youme Ìí¼Ó£½£½£½£½£½£½£½£½£½
 #LOCAL_MODULE := youme_voice_engine
 #LOCAL_SRC_FILES := $(LOCAL_PATH)/../../thirdparty/youme_voice_engine/lib/android/$(TARGET_ARCH_ABI)/libyoume_voice_engine.so
 #include $(PREBUILT_SHARED_LIBRARY)
 #£½£½£½£½£½£½½áÊø Youme Ìí¼Ó£½£½£½£½£½£½£½

LOCAL_MODULE := game_core_cocos_static

LOCAL_MODULE_FILENAME := libgamecore

ifeq ($(USE_ARM_MODE),1)
LOCAL_ARM_MODE := arm
endif

LOCAL_SRC_FILES := prebuilt/$(TARGET_ARCH_ABI)/libgamecore.a

$(warning $(LOCAL_PATH))
$(warning $(LOCAL_SRC_FILES))

LOCAL_GAME_C_INCLUDES = $(LOCAL_PATH)/../.. \
					$(LOCAL_PATH)/../../ccapi \
					$(LOCAL_PATH)/../../net \
					$(LOCAL_PATH)/../../thirdparty \
					$(LOCAL_PATH)/../../platform \
					$(LOCAL_PATH)/../../speech/include \
					#$(LOCAL_PATH)/../../thirdparty/fmodex/include \
					#$(LOCAL_PATH)/../../thirdparty/lamemp3/include \
                    $(LOCAL_PATH)/../../thirdparty/libevent/include/android \
					$(LOCAL_PATH)/../../thirdparty/curl/include/android \
					#$(LOCAL_PATH)/../../thirdparty/speech/include \
					#$(LOCAL_PATH)/../../thirdparty/bugly/android \
					#$(LOCAL_PATH)/../../thirdparty/youme_voice_engine/include \
					#$(LOCAL_PATH)/../../thirdparty/youme_voice_engine \

LOCAL_EXPORT_C_INCLUDES += $(LOCAL_GAME_C_INCLUDES)

LOCAL_C_INCLUDES += $(LOCAL_PATH)\
$(LOCAL_PATH)/../ \
$(LOCAL_PATH)/../../../cocos2d-x/ \
$(LOCAL_PATH)/../../../cocos2d-x/cocos/base \
$(LOCAL_PATH)/../../../cocos2d-x/cocos \
$(LOCAL_PATH)/../../../cocos2d-x/cocos/editor-support \
$(LOCAL_PATH)/../../../cocos2d-x/cocos/2d \
$(LOCAL_PATH)/../../../cocos2d-x/cocos/2d/platform/android \
$(LOCAL_PATH)/../../../cocos2d-x/cocos/platform/android \
$(LOCAL_PATH)/../../../cocos2d-x/cocos/math/kazmath \
$(LOCAL_PATH)/../../../cocos2d-x/cocos/physics \
$(LOCAL_PATH)/../../../cocos2d-x/cocos2dx \
$(LOCAL_PATH)/../../../cocos2d-x/cocos2dx/include \
$(LOCAL_PATH)/../../../cocos2d-x/cocos2dx/platform/android \
$(LOCAL_PATH)/../../../cocos2d-x/cocos2dx/kazmath/include \
$(LOCAL_PATH)/../../../cocos2d-x/external \
$(LOCAL_PATH)/../../../cocos2d-x/external/lua/lua \
$(LOCAL_PATH)/../../../cocos2d-x/external/lua/tolua \
$(LOCAL_PATH)/../../../cocos2d-x/cocos/scripting/lua-bindings/manual \

LOCAL_C_INCLUDES += $(LOCAL_GAME_C_INCLUDES)

# LOCAL_STATIC_LIBRARIES := libmp3lame
LOCAL_STATIC_LIBRARIES := libevent_static
LOCAL_STATIC_LIBRARIES += cocos_curl_static
LOCAL_STATIC_LIBRARIES += baseapi
LOCAL_STATIC_LIBRARIES += bugly_crashreport_cocos_static
LOCAL_STATIC_LIBRARIES += bugly_agent_cocos_static_lua
# LOCAL_SHARED_LIBRARIES := youme_voice_engine

LOCAL_EXPORT_LDLIBS := -lGLESv1_CM \
                       -lGLESv2 \
                       -lEGL \
                       -llog \
                       -landroid

LOCAL_CFLAGS   :=  -DUSE_FILE32API
LOCAL_CFLAGS   +=  -fexceptions

LOCAL_CPPFLAGS := -Wno-deprecated-declarations # -Wno-extern-c-compat
LOCAL_EXPORT_CFLAGS   := -DUSE_FILE32API
LOCAL_EXPORT_CPPFLAGS := -Wno-deprecated-declarations # -Wno-extern-c-compat

# include $(BUILD_STATIC_LIBRARY)
include $(PREBUILT_STATIC_LIBRARY)

ifeq ($(BUILD_GAME_CODE),1)
# $(info "build_game_code===========")
else
$(call import-module,../../game_core/thirdparty/curl/prebuilt/android)
# $(call import-module,../../game_core/thirdparty/fmodex/prebuilt/android)
# $(call import-module,../../game_core/thirdparty/lamemp3/prebuilt/android)
$(call import-module,../../game_core/thirdparty/libevent/prebuilt/android)
#$(call import-module,../../game_core/thirdparty/speech/android)
#$(call import-module,../../game_core/thirdparty/bugly/android)
#$(call import-module,../../game_core/thirdparty/bugly/android/lua)
endif
