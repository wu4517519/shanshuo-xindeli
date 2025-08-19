#ifndef __LUA_HELPER_H__
#define __LUA_HELPER_H__

#include "base/CCRef.h"
#include "base/ccMacros.h"
#include "platform/CCPlatformMacros.h"
#include <mutex>
#include <thread>
#include <queue>
#include <map>
#include <functional>
#include <condition_variable>
#include <time.h>

NS_CC_BEGIN

typedef std::function<void(std::string, int, std::string)> LUA_FUNC;

class CC_DLL LuaHelper : public Ref
{
	struct stLuaFuncParam 
	{
		stLuaFuncParam(std::string f, int s, std::string m)
		{
			func=f;
			state=s;
			msg=m;
		}
		std::string func;
		int state;
		std::string msg;
	};
	LUA_FUNC							m_luaFunc;
	std::mutex							m_luaMutex;
	std::queue<stLuaFuncParam*>			m_luaFuncQueue;
public:
	static LuaHelper * getInstance();

	void init(LUA_FUNC func);
	void update(float t);
    void addLuaFunc(std::string func, int state, std::string msg);
    void execLuaFunc(std::string func, int state, std::string msg);
};

NS_CC_END

#endif
