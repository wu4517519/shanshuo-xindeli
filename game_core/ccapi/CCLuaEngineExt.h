#ifndef CCLuaEngineExt_h_
#define CCLuaEngineExt_h_

#include "cocos2d.h"
#include "scripting/lua-bindings/manual/CCLuaEngine.h"

NS_CC_BEGIN

class CCLuaEngineExt 
{ 
    public:
        static CCLuaEngineExt* getInstance(void);
        int VCallFunctionInStackTop(const char *dis_name, const char *arg_fmt, va_list args_list);
        virtual int CallGlobalFunctionAdv(const char *name, const char *arg_fmt, ...);
        int PCallFunction(int narg, int nres);
        int pushLuaGlobal(const char* global_varibale);
        int pushErrorHandleFunc();

    private:
        CCLuaEngineExt(void)
            : _stack(nullptr)
            , _engine(nullptr)
        {
        }
        bool init(void);
        lua_State* m_state;
        LuaStack *_stack;
        LuaEngine *_engine;
};

NS_CC_END
#endif
