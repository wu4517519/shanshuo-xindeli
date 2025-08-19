#ifndef CCGameLib_h_
#define CCGameLib_h_

#include "cocos2d.h"
#include "scripting/lua-bindings/manual/CCLuaEngine.h"
#include <string>
extern "C"
{
//#if (CC_TARGET_PLATFORM != CC_PLATFORM_WIN32) && (CC_TARGET_PLATFORM != CC_PLATFORM_WP8) && (CC_TARGET_PLATFORM != CC_PLATFORM_WINRT) && (CC_TARGET_PLATFORM != CC_PLATFORM_MAC)
//   #include "speech/include/baseapi.h"
//#endif
}
NS_CC_BEGIN

class CCGameLib: public Ref 
{
    public:
        static CCGameLib* getInstance();
        int speex_encode(const char* infile, const char* outfile);
        int speex_decode(const char* infile, const char* outfile);
        std::string md5str(std::string str);
        std::string logsign(std::string str);
        void eraseFileCache(std::string str);
};

NS_CC_END
#endif
