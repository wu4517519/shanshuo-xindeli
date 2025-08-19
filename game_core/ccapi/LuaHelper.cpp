/**
 * 提供c++调用lua接口
 * @author whjing2012@gmail.com
 */
#include "ccapi/LuaHelper.h"
#include "base/CCDirector.h"
#include "base/CCScheduler.h"

NS_CC_BEGIN

LuaHelper * LuaHelper::getInstance()
{
	static LuaHelper* self;
	if(!self)
	{
		self = new (std::nothrow) LuaHelper;
	}
	return self;
}

void LuaHelper::addLuaFunc(std::string func, int state, std::string msg)
{
	m_luaMutex.lock();
	m_luaFuncQueue.push(new stLuaFuncParam(func, state, msg));
	m_luaMutex.unlock();
}

void LuaHelper::execLuaFunc(std::string func, int state, std::string msg)
{
    Director::getInstance()->getScheduler()->performFunctionInCocosThread([=]{
        m_luaFunc(func, state, msg);
    });
}

void LuaHelper::init(LUA_FUNC func)
{
	m_luaFunc = func;

	Director::getInstance()->getScheduler()->schedule(CC_SCHEDULE_SELECTOR(LuaHelper::update), this, 0, false);
}

void LuaHelper::update(float t)
{
	if (m_luaFunc != NULL)
	{
		m_luaMutex.lock();
		if (!m_luaFuncQueue.empty())
		{
			stLuaFuncParam* param = m_luaFuncQueue.front();
			m_luaFunc(param->func, param->state, param->msg);
			m_luaFuncQueue.pop();
			CC_SAFE_DELETE(param);
		}
		m_luaMutex.unlock();
	}
}

NS_CC_END
