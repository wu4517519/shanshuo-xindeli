/**
 * java调用c++接口
 * @author whjing2012@gmail.com
 */
#include "platform/android/jni/JniHelper.h"
#include <stdlib.h>
#include <jni.h>
#include <string>
#include "deprecated/CCString.h"
#include "base/CCDirector.h"
#include "base/CCEventDispatcher.h"
#include "base/CCEventAcceleration.h"
#include "ccapi/LuaHelper.h"
#include "base/ccUTF8.h"

using namespace cocos2d;

extern "C" {
	JNIEXPORT void JNICALL Java_com_game_core_GameHelper_nativeCallLuaFunc(JNIEnv*  env, jobject thiz, jstring func, int state, jstring msg) {
       std::string  f = cocos2d::StringUtils::getStringUTFCharsJNI(env, func);
	   int s = state;
       std::string  m = cocos2d::StringUtils::getStringUTFCharsJNI(env, msg);
	   LuaHelper::getInstance()->addLuaFunc(f, s, m);
    }
}
