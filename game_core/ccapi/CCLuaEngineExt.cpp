/**
 * 提供c++调用lua接口 自定义参数
 * @author whjing2012@gmail.com
 */

#include "ccapi/CCLuaEngineExt.h"
#include "game_core.h"

NS_CC_BEGIN

//lua macro define
#define VA_PUSH_NUMBER(T, L) \
	++nargs; \
	lua_pushnumber(L, (double)va_arg(args_list, T)); \
	break;

#define VA_POP_NUMBER(T, L) \
	if (!lua_isnumber(L, nresult))\
	{\
		GAME_ERR("CallFunction[%s] result fmt error: %s.", name, result_fmt);\
		break;\
	}\
	*va_arg(args_list, T*) = (T)lua_tonumber(L, nresult);\
	break;

#define VA_PUSH_BOOLEAN(T, L) \
	++nargs; \
	lua_pushboolean(L, (bool)va_arg(args_list, int)); \
	break;

//--------------------------------------------
//lua error handle func
static int ErrorTraceBack(lua_State *L)
{
	std::string trace_back_error = "";
	const char* error = lua_tostring(L, 1);
	GAME_ERR("%s", error);
	lua_pop(L, 1);
	trace_back_error += error;

	// 打印当前的堆栈信息.
	lua_Debug ar;
	int level = 1;

	while (true)
	{
		if (!lua_getstack (L, level, &ar))
		{
			break;
		}

		lua_getinfo (L, "Snl", &ar);
		level += 1;
		GAME_ERR("    File: %s, Currentline: %d", ar.short_src, ar.currentline);
		CCString *error_str = CCString::createWithFormat("    File: %s, Currentline: %d\n", ar.short_src, ar.currentline);
		trace_back_error += error_str->getCString();
	}
	//CCLuaErrorScene::sharedScene()->showLuaError(trace_back_error);
	GAME_ERR("%s", "");
	GAME_ERR("%s", "--------------------------------");
	return 0;
}

static CCLuaEngineExt* instance = nullptr;

CCLuaEngineExt* CCLuaEngineExt::getInstance(void)
{
    if (!instance)
    {
        instance = new (std::nothrow) CCLuaEngineExt();
        instance->init();
    }
    return instance;
}

bool CCLuaEngineExt::init(void)
{
    _engine = LuaEngine::getInstance();
    _stack = _engine->getLuaStack();
	m_state = _stack->getLuaState();
    return true;
}

int CCLuaEngineExt::pushLuaGlobal(const char* global_varibale)
{
	lua_getglobal(m_state, global_varibale);
	return lua_gettop(m_state);
}

int CCLuaEngineExt::pushErrorHandleFunc()
{
	lua_pushcfunction(m_state, ErrorTraceBack);
	return lua_gettop(m_state);
}

int CCLuaEngineExt::CallGlobalFunctionAdv(const char *name, const char *arg_fmt, ...)
{
    // GAME_DEBUG("====funname=%s arg_fmt=%s", name, arg_fmt);
	va_list args_list;
	int n_top = pushLuaGlobal(name);
	
	va_start(args_list, arg_fmt);

	int ret = VCallFunctionInStackTop(name, arg_fmt, args_list);

	va_end(args_list);

	lua_settop(m_state, n_top -1);
	return ret;
}

int CCLuaEngineExt::VCallFunctionInStackTop( const char *dis_name, const char *arg_fmt, va_list args_list )
{
	const char* name = dis_name;
	if (!lua_isfunction(m_state, -1)) 
	{
		GAME_ERR("VCallFunctionInStackTop Failed! Stack top is not function! name is %s", name);
		CCString *s = CCString::createWithFormat("VCallFunctionInStackTop Failed! Stack top is not function! name is %s", name);
		//CCLuaErrorScene::sharedScene()->showLuaError(s->getCString());
		return 1;
	}

	int n_top = lua_gettop(m_state);

	int err_handle_idx = pushErrorHandleFunc();
	lua_pushvalue(m_state, -2);

	int nargs = 0;
	int nresult = 0;

	const char *result_fmt = 0;

	if (arg_fmt != 0)
	{
		const char * p = (const char *)arg_fmt;
		while (*p != 0 && *p != '>')
		{
			switch (*p++)
			{
			case 'i':
				VA_PUSH_NUMBER(int, m_state)
			case 'I':
				VA_PUSH_NUMBER(unsigned int, m_state)
			case 'l':
				VA_PUSH_NUMBER(long long, m_state)
			case 'L':
				VA_PUSH_NUMBER(unsigned long long, m_state)
			case 'd':
				VA_PUSH_NUMBER(double, m_state)
			case 'b':
				VA_PUSH_BOOLEAN(bool, m_state)
			case 's':
				if (*p == '#')
				{
					++p;
					++ nargs;
					const char *str = va_arg(args_list, char *);
					lua_pushlstring(m_state, str, va_arg(args_list, int));
				}
				else
				{
					++ nargs;
					lua_pushstring(m_state, va_arg(args_list, char *));
				}
				break;
			default:
				GAME_ERR("CallFunction[%s] args_fmt error: %s", name, arg_fmt);
				break;
			}
		}
		if (*p == '>') ++p;
		if (*p != 0)
		{
			result_fmt = p;
		}

		while (*p != 0)
		{
			if (*p++ != '#') ++ nresult;
		}
	}

	//errorfun_index = 0;
	if (lua_pcall(m_state, nargs, nresult, err_handle_idx) != 0)
	{
		GAME_ERR("Call Function[%s] Error.", "stack top");
		lua_settop(m_state, n_top);			//restore stack top
		// LuaErrorPrint();
		return -1;
	}

	if (result_fmt != 0)
	{
		int n = nresult;
		nresult = -nresult;
		const char *p = result_fmt;
		while (*p != 0)
		{
			switch (*p++)
			{
			case 'i':
				VA_POP_NUMBER(int, m_state)
			case 'I':
				VA_POP_NUMBER(unsigned int, m_state)
			case 'l':
				VA_POP_NUMBER(long long, m_state)
			case 'L':
				VA_POP_NUMBER(unsigned long long, m_state)
			case 'd':
				VA_POP_NUMBER(double, m_state)
			case 's':
				if (!lua_isstring(m_state, nresult))
				{
					GAME_ERR("CallFunction[%s] result fmt error: %s.", name, result_fmt);
					break;
				}
				if (*p == '#')
				{
					++p;
					char *out_str = va_arg(args_list, char*);
					int *out_len = va_arg(args_list, int*);
					size_t size_out = 0;
					const char *str = lua_tolstring(m_state, nresult, &size_out);
					(size_out >= (size_t)*out_len) ? (size_out = (size_t)(*out_len - 1)) : 0;
					memcpy(out_str, str, size_out);
					out_str[size_out] = 0;
					*out_len = (int)size_out;
				}
				else
				{
					const char *str = lua_tostring(m_state, nresult);
					strcpy(va_arg(args_list, char*), str);
				}
				break;
			default:
				GAME_ERR("CallFunction[%s] result_fmt error: %s", name, result_fmt);
				break;
			}
			++nresult;
		}
		lua_pop(m_state, n);
	}

	lua_settop(m_state, n_top);
	return 0;
}

int CCLuaEngineExt::PCallFunction( int narg, int nres )
{
	int status;
	int base = lua_gettop(m_state) - narg;				// function index
	if (!lua_isfunction(m_state, base)) 
	{
		GAME_ERR("CCLuaEngine::PCallFunction Failed! Stack top is not function!");
		return 1;
	}

	pushErrorHandleFunc();							// push traceback function
	lua_insert(m_state, base);						// put it under chunk and args
	status = lua_pcall(m_state, narg, nres, base);	// pcall it
	lua_remove(m_state, base);						// remove traceback function

	return status;
}

NS_CC_END
