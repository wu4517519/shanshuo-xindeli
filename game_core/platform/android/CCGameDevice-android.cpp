/************************************************
 *
 ************************************************/

#if CC_TARGET_PLATFORM == CC_PLATFORM_ANDROID

#include "platform/CCGameDevice.h"
#include "platform/android/jni/JniHelper.h"

NS_CC_BEGIN

int GameDevice::sdkCallFunc(std::string funname, std::string arg1, int arg2, float arg3, std::string arg4)
{
    JniMethodInfo t;
    jint ret = -1;
    if (JniHelper::getStaticMethodInfo(t, "com/game/core/GameHelper", "sdkCallFunc", "(Ljava/lang/String;Ljava/lang/String;IFLjava/lang/String;)I")) {
        jstring stringArg1 = t.env->NewStringUTF(funname.c_str());
        jstring stringArg2 = t.env->NewStringUTF(arg1.c_str());
        jstring stringArg3 = t.env->NewStringUTF(arg4.c_str());
        ret = t.env->CallStaticIntMethod(t.classID, t.methodID, stringArg1, stringArg2, arg2, arg3, stringArg3);
        t.env->DeleteLocalRef(t.classID);
    }
    GAME_DEBUG("====================>>==>%s, %d", funname.c_str(), ret);
    return ret;
}

std::string GameDevice::callFunc(std::string funname, std::string arg1, int arg2, float arg3, std::string arg4)
{
    JniMethodInfo t;
    std::string ret = "";
    if (JniHelper::getStaticMethodInfo(t, "com/game/core/GameHelper", "callFunc", "(Ljava/lang/String;Ljava/lang/String;IFLjava/lang/String;)Ljava/lang/String;")) {
        jstring stringArg1 = t.env->NewStringUTF(funname.c_str());
        jstring stringArg2 = t.env->NewStringUTF(arg1.c_str());
        jstring stringArg3 = t.env->NewStringUTF(arg4.c_str());
        jstring str = (jstring)t.env->CallStaticObjectMethod(t.classID, t.methodID, stringArg1, stringArg2, arg2, arg3, stringArg3);
        ret = JniHelper::jstring2string(str);
        t.env->DeleteLocalRef(t.classID);
    }
    return ret;
}

void GameDevice::speechRecognize(std::string key, const char *data, int len){
    JniMethodInfo t;
    if (JniHelper::getStaticMethodInfo(t, "com/game/core/GameHelper", "speechRecognize", "(Ljava/lang/String;[BI)V")) {
        jstring keyStr = t.env->NewStringUTF(key.c_str());
        jbyteArray jbyteArr; //定义jbyte数组
        jbyteArr = t.env->NewByteArray(len);
        t.env->SetByteArrayRegion(jbyteArr,0,len,(jbyte*)data);
        t.env -> CallStaticVoidMethod(t.classID,t.methodID, keyStr,jbyteArr,len);
        t.env->DeleteLocalRef(t.classID);
    }else{
        GAME_ERR("%s %d: error to get methodInfo = speechRecognizeJNI key=%s len=%d", __FILE__, __LINE__, key.c_str(), len);
    }
}

NS_CC_END

#endif
