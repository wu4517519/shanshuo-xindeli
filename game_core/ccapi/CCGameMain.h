#ifndef CCGameMain_h_
#define CCGameMain_h_

#include "cocos2d.h"
#include "scripting/lua-bindings/manual/CCLuaEngine.h"
#include <string>
NS_CC_BEGIN

class CCGameMain
{
    public:
        static CCGameMain* getInstance();
        CC_LUA_DLL  int  applicationDidFinishLaunching(lua_State* L);
};

NS_CC_END
#endif
