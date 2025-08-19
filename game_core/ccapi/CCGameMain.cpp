/**
 * 全平台启动入口 
 * @author whjing2012@gmail.com
 */
#include "game_core.h"
#include "ccapi/LuaHelper.h"
#include "ccapi/CCLuaEngineExt.h"
#include "ccapi/CCGameMain.h"
#include "ccapi/ResourcesDecode.h"
#include "lua-bindings/lua_cocos2dx_gamecore.hpp"
#include <vector>
#if (CC_TARGET_PLATFORM == CC_PLATFORM_ANDROID)
#include "CrashReport.h"
#include "lua/BuglyLuaAgent.h"
#elif (CC_TARGET_PLATFORM == CC_PLATFORM_IOS)
#include "CrashReport.h"
#include "BuglyLuaAgent.h"
#endif

NS_CC_BEGIN

static CCGameMain* instance = 0;

int game_lua_print(lua_State * L)
{
    std::string out;
    int n = lua_gettop(L);  /* number of arguments */
    int i;

    lua_getglobal(L, "tostring");
    for (i=1; i<=n; i++) {
        const char *s;
        lua_pushvalue(L, -1);  /* function to be called */
        lua_pushvalue(L, i);   /* value to print */
        lua_call(L, 1, 1);
        size_t sz;
        s = lua_tolstring(L, -1, &sz);  /* get result */
        if (s == NULL) return 0;
        if (i>1) out.append("\t");
        out.append(s, sz);
        lua_pop(L, 1);  /* pop result */
    }
    log("gamecore_lua_print==>%s", out.c_str());
    return 0;
}

// 获取单例接口,
CCGameMain* CCGameMain::getInstance()
{
    if(instance == 0){
        instance = new CCGameMain();
    }
    return instance;
}

int CCGameMain::applicationDidFinishLaunching(lua_State* L)
{
    register_all_cocos2dx_gamecore(L);
	lua_register(L, "game_print", game_lua_print);
    std::function<void(std::string, int, std::string)> func = [=](std::string func, int state, std::string str)
	{
		CCLuaEngineExt::getInstance()->CallGlobalFunctionAdv(func.c_str(), "is",  state, str.c_str());
	};
	LuaHelper::getInstance()->init(func);    
    auto engine = LuaEngine::getInstance();
#if (CC_TARGET_PLATFORM == CC_PLATFORM_ANDROID)
    //CrashReport::initCrashReport("f042fa53ac", false);
    //BuglyLuaAgent::registerLuaExceptionHandler(engine);
#elif (CC_TARGET_PLATFORM == CC_PLATFORM_IOS)
    GAME_DEBUG("=======crashReport_start");
    //CrashReport::initCrashReport("ca583bdc5f", false);
    //BuglyLuaAgent::registerLuaExceptionHandler(engine);
    GAME_DEBUG("=======crashReport_end");
#elif (CC_TARGET_PLATFORM == CC_PLATFORM_WIN32)
    std::vector<std::string> _searchPathArray = FileUtils::getInstance()->getSearchPaths();
     for(int i = 0; i < _searchPathArray.size(); ++i)
     {
         CCLOG("====111===>%d == %s", i, _searchPathArray[i].c_str());
     }
    int size = _searchPathArray.size();
    std::string root = _searchPathArray[size - 1];
    root = root.append("/../../");
    FileUtils::getInstance()->addSearchPath(root, true);
    FileUtils::getInstance()->setDefaultResourceRootPath(root.c_str());
#endif
    GAME_DEBUG("=============================== init ");
	std::string key = "JYDYdpyRecBuHQc8";
	std::string sign = "hyhbgame";
    // LuaStack* stack = engine->getLuaStack();
    // stack->setXXTEAKeyAndSign(key.c_str(), key.length(), sign.c_str(), sign.length());
	ResourcesDecode::sharedDecode()->setXXTeaKey(key.c_str(), key.length(), sign.c_str(), sign.length());
    return 1;
}

NS_CC_END
