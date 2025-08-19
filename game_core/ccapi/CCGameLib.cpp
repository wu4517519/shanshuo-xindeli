/**
 * 提供lua调用c++接口（全平台情况 每个平台不同放在platform/）
 * @author whjing2012@gmail.com
 */
#include "ccapi/CCGameLib.h"
#include "game_core.h"
#include "ccapi/LuaHelper.h"
#include "ccapi/CCLuaEngineExt.h"
#include "ccapi/md5.h"

NS_CC_BEGIN

static CCGameLib* instance = 0;

/* 获取单例接口 */
CCGameLib* CCGameLib::getInstance()
{
    if(instance == 0){
        instance = new CCGameLib();
    }
    return instance;
}

/* md5算法处理 */
std::string CCGameLib::md5str(std::string str){
     return md5(str);
}

/* log签名算法 */
std::string CCGameLib::logsign(std::string str){
    str = GAME_NAME + str + GAME_LOG_KEY;
    // GAME_INFO("===========%s", str.c_str());
    return md5(str);
}

/* 编码wav文件为speex格式 */
int CCGameLib::speex_encode(const char* infile, const char* outfile){
#if (CC_TARGET_PLATFORM == CC_PLATFORM_WIN32 || CC_TARGET_PLATFORM == CC_PLATFORM_MAC)
    return 1;
#else
	return 1;
    //return baseapi_speex_encode(infile, outfile);
#endif
}

/* 解码用speex编码的文件，输出为pcm格式的文件 */
int CCGameLib::speex_decode(const char* infile, const char* outfile){
#if (CC_TARGET_PLATFORM == CC_PLATFORM_WIN32 || CC_TARGET_PLATFORM == CC_PLATFORM_MAC)
    return 1;
#else
	return 1;
    //return baseapi_speex_decode(infile, outfile);
#endif
}

NS_CC_END
