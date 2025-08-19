/************************************************
 *
 ************************************************/

#if CC_TARGET_PLATFORM == CC_PLATFORM_WIN32

#include "platform/CCGameDevice.h"

NS_CC_BEGIN

int GameDevice::sdkCallFunc(std::string funname, std::string arg1, int arg2, float arg3, std::string arg4)
{
	if(funname == "wifiState"){
        return 0;
    }else if(funname == "batteryLevel"){
        return 100;
    }
    return -1;
}

std::string GameDevice::callFunc(std::string funname, std::string arg, int arg2, float arg3, std::string arg4)
{
    if(funname == "idfa"){
        return "mac";
    }else if(funname == "getDeviceName"){
        return "mac";
    }
    return "";
}

void GameDevice::speechRecognize(std::string key, const char *data, int len)
{
}

NS_CC_END

#endif
