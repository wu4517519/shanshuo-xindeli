/**************************************************************
 * 提供lua调用接口 分平台处理
 * @author whjing2012@gmail.com
 * ************************************************************/

#ifndef __CCGAMEDEVICE_H__
#define __CCGAMEDEVICE_H__

#include "game_core.h"
#include "platform/CCPlatformConfig.h"
#include "platform/CCPlatformMacros.h"
#include "base/ccMacros.h"
#include "base/CCData.h"

NS_CC_BEGIN

class GameDevice: public Ref
{
    public:
        static int sdkCallFunc(std::string funname, std::string arg1, int arg2, float arg3, std::string arg4);
        static std::string callFunc(std::string funname, std::string arg1, int arg2, float arg3, std::string arg4);
        static void speechRecognize(std::string key, const char *data, int len);
};

NS_CC_END

#endif
