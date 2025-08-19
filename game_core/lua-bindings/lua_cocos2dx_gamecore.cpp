#include "lua-bindings/lua_cocos2dx_gamecore.hpp"
#include "SmartSocket.h"
#include "CCGameLib.h"
#include "CCGameDevice.h"
#include "FmodexManager.h"
#include "SkeletonCache.h"
#include "CCGameDownload.h"
#include "scripting/lua-bindings/manual/tolua_fix.h"
#include "scripting/lua-bindings/manual/LuaBasicConversions.h"

int lua_cocos2dx_gamecore_SmartSocket_GetRecv(lua_State* tolua_S)
{
    int argc = 0;
    cocos2d::SmartSocket* cobj = nullptr;
    bool ok  = true;

#if COCOS2D_DEBUG >= 1
    tolua_Error tolua_err;
#endif


#if COCOS2D_DEBUG >= 1
    if (!tolua_isusertype(tolua_S,1,"cc.SmartSocket",0,&tolua_err)) goto tolua_lerror;
#endif

    cobj = (cocos2d::SmartSocket*)tolua_tousertype(tolua_S,1,0);

#if COCOS2D_DEBUG >= 1
    if (!cobj) 
    {
        tolua_error(tolua_S,"invalid 'cobj' in function 'lua_cocos2dx_gamecore_SmartSocket_GetRecv'", nullptr);
        return 0;
    }
#endif

    argc = lua_gettop(tolua_S)-1;
    if (argc == 1) 
    {
        lua_State* arg0 = tolua_S;

        
        if(!ok)
        {
            tolua_error(tolua_S,"invalid arguments in function 'lua_cocos2dx_gamecore_SmartSocket_GetRecv'", nullptr);
            return 0;
        }
        int ret = cobj->GetRecv(arg0);
		if(ret>=0)return ret;
        tolua_pushnumber(tolua_S,(lua_Number)ret);
        return 1;
    }
    luaL_error(tolua_S, "%s has wrong number of arguments: %d, was expecting %d \n", "cc.SmartSocket:GetRecv",argc, 1);
    return 0;

#if COCOS2D_DEBUG >= 1
    tolua_lerror:
    tolua_error(tolua_S,"#ferror in function 'lua_cocos2dx_gamecore_SmartSocket_GetRecv'.",&tolua_err);
#endif

    return 0;
}
int lua_cocos2dx_gamecore_SmartSocket_Disconnect(lua_State* tolua_S)
{
    int argc = 0;
    cocos2d::SmartSocket* cobj = nullptr;
    bool ok  = true;

#if COCOS2D_DEBUG >= 1
    tolua_Error tolua_err;
#endif


#if COCOS2D_DEBUG >= 1
    if (!tolua_isusertype(tolua_S,1,"cc.SmartSocket",0,&tolua_err)) goto tolua_lerror;
#endif

    cobj = (cocos2d::SmartSocket*)tolua_tousertype(tolua_S,1,0);

#if COCOS2D_DEBUG >= 1
    if (!cobj) 
    {
        tolua_error(tolua_S,"invalid 'cobj' in function 'lua_cocos2dx_gamecore_SmartSocket_Disconnect'", nullptr);
        return 0;
    }
#endif

    argc = lua_gettop(tolua_S)-1;
    if (argc == 1) 
    {
        unsigned int arg0;

        ok &= luaval_to_uint32(tolua_S, 2,&arg0, "cc.SmartSocket:Disconnect");
        if(!ok)
        {
            tolua_error(tolua_S,"invalid arguments in function 'lua_cocos2dx_gamecore_SmartSocket_Disconnect'", nullptr);
            return 0;
        }
        cobj->Disconnect(arg0);
        lua_settop(tolua_S, 1);
        return 1;
    }
    luaL_error(tolua_S, "%s has wrong number of arguments: %d, was expecting %d \n", "cc.SmartSocket:Disconnect",argc, 1);
    return 0;

#if COCOS2D_DEBUG >= 1
    tolua_lerror:
    tolua_error(tolua_S,"#ferror in function 'lua_cocos2dx_gamecore_SmartSocket_Disconnect'.",&tolua_err);
#endif

    return 0;
}
int lua_cocos2dx_gamecore_SmartSocket_loadRecvMateData(lua_State* tolua_S)
{
    int argc = 0;
    cocos2d::SmartSocket* cobj = nullptr;
    bool ok  = true;

#if COCOS2D_DEBUG >= 1
    tolua_Error tolua_err;
#endif


#if COCOS2D_DEBUG >= 1
    if (!tolua_isusertype(tolua_S,1,"cc.SmartSocket",0,&tolua_err)) goto tolua_lerror;
#endif

    cobj = (cocos2d::SmartSocket*)tolua_tousertype(tolua_S,1,0);

#if COCOS2D_DEBUG >= 1
    if (!cobj) 
    {
        tolua_error(tolua_S,"invalid 'cobj' in function 'lua_cocos2dx_gamecore_SmartSocket_loadRecvMateData'", nullptr);
        return 0;
    }
#endif

    argc = lua_gettop(tolua_S)-1;
    if (argc == 1) 
    {
        lua_State* arg0 = tolua_S;

        
        if(!ok)
        {
            tolua_error(tolua_S,"invalid arguments in function 'lua_cocos2dx_gamecore_SmartSocket_loadRecvMateData'", nullptr);
            return 0;
        }
        bool ret = cobj->loadRecvMateData(arg0);
        tolua_pushboolean(tolua_S,(bool)ret);
        return 1;
    }
    luaL_error(tolua_S, "%s has wrong number of arguments: %d, was expecting %d \n", "cc.SmartSocket:loadRecvMateData",argc, 1);
    return 0;

#if COCOS2D_DEBUG >= 1
    tolua_lerror:
    tolua_error(tolua_S,"#ferror in function 'lua_cocos2dx_gamecore_SmartSocket_loadRecvMateData'.",&tolua_err);
#endif

    return 0;
}
int lua_cocos2dx_gamecore_SmartSocket_Stop(lua_State* tolua_S)
{
    int argc = 0;
    cocos2d::SmartSocket* cobj = nullptr;
    bool ok  = true;

#if COCOS2D_DEBUG >= 1
    tolua_Error tolua_err;
#endif


#if COCOS2D_DEBUG >= 1
    if (!tolua_isusertype(tolua_S,1,"cc.SmartSocket",0,&tolua_err)) goto tolua_lerror;
#endif

    cobj = (cocos2d::SmartSocket*)tolua_tousertype(tolua_S,1,0);

#if COCOS2D_DEBUG >= 1
    if (!cobj) 
    {
        tolua_error(tolua_S,"invalid 'cobj' in function 'lua_cocos2dx_gamecore_SmartSocket_Stop'", nullptr);
        return 0;
    }
#endif

    argc = lua_gettop(tolua_S)-1;
    if (argc == 0) 
    {
        if(!ok)
        {
            tolua_error(tolua_S,"invalid arguments in function 'lua_cocos2dx_gamecore_SmartSocket_Stop'", nullptr);
            return 0;
        }
        cobj->Stop();
        lua_settop(tolua_S, 1);
        return 1;
    }
    luaL_error(tolua_S, "%s has wrong number of arguments: %d, was expecting %d \n", "cc.SmartSocket:Stop",argc, 0);
    return 0;

#if COCOS2D_DEBUG >= 1
    tolua_lerror:
    tolua_error(tolua_S,"#ferror in function 'lua_cocos2dx_gamecore_SmartSocket_Stop'.",&tolua_err);
#endif

    return 0;
}
int lua_cocos2dx_gamecore_SmartSocket_Update(lua_State* tolua_S)
{
    int argc = 0;
    cocos2d::SmartSocket* cobj = nullptr;
    bool ok  = true;

#if COCOS2D_DEBUG >= 1
    tolua_Error tolua_err;
#endif


#if COCOS2D_DEBUG >= 1
    if (!tolua_isusertype(tolua_S,1,"cc.SmartSocket",0,&tolua_err)) goto tolua_lerror;
#endif

    cobj = (cocos2d::SmartSocket*)tolua_tousertype(tolua_S,1,0);

#if COCOS2D_DEBUG >= 1
    if (!cobj) 
    {
        tolua_error(tolua_S,"invalid 'cobj' in function 'lua_cocos2dx_gamecore_SmartSocket_Update'", nullptr);
        return 0;
    }
#endif

    argc = lua_gettop(tolua_S)-1;
    if (argc == 0) 
    {
        if(!ok)
        {
            tolua_error(tolua_S,"invalid arguments in function 'lua_cocos2dx_gamecore_SmartSocket_Update'", nullptr);
            return 0;
        }
        cobj->Update();
        lua_settop(tolua_S, 1);
        return 1;
    }
    luaL_error(tolua_S, "%s has wrong number of arguments: %d, was expecting %d \n", "cc.SmartSocket:Update",argc, 0);
    return 0;

#if COCOS2D_DEBUG >= 1
    tolua_lerror:
    tolua_error(tolua_S,"#ferror in function 'lua_cocos2dx_gamecore_SmartSocket_Update'.",&tolua_err);
#endif

    return 0;
}
int lua_cocos2dx_gamecore_SmartSocket_Send(lua_State* tolua_S)
{
    int argc = 0;
    cocos2d::SmartSocket* cobj = nullptr;
    bool ok  = true;

#if COCOS2D_DEBUG >= 1
    tolua_Error tolua_err;
#endif


#if COCOS2D_DEBUG >= 1
    if (!tolua_isusertype(tolua_S,1,"cc.SmartSocket",0,&tolua_err)) goto tolua_lerror;
#endif

    cobj = (cocos2d::SmartSocket*)tolua_tousertype(tolua_S,1,0);

#if COCOS2D_DEBUG >= 1
    if (!cobj) 
    {
        tolua_error(tolua_S,"invalid 'cobj' in function 'lua_cocos2dx_gamecore_SmartSocket_Send'", nullptr);
        return 0;
    }
#endif

    argc = lua_gettop(tolua_S)-1;
    if (argc == 3) 
    {
        unsigned int arg0;
        unsigned int arg1;
        lua_State* arg2 = tolua_S;

        ok &= luaval_to_uint32(tolua_S, 2,&arg0, "cc.SmartSocket:Send");

        ok &= luaval_to_uint32(tolua_S, 3,&arg1, "cc.SmartSocket:Send");

        
        if(!ok)
        {
            tolua_error(tolua_S,"invalid arguments in function 'lua_cocos2dx_gamecore_SmartSocket_Send'", nullptr);
            return 0;
        }
        bool ret = cobj->Send(arg0, arg1, arg2);
        tolua_pushboolean(tolua_S,(bool)ret);
        return 1;
    }
    luaL_error(tolua_S, "%s has wrong number of arguments: %d, was expecting %d \n", "cc.SmartSocket:Send",argc, 3);
    return 0;

#if COCOS2D_DEBUG >= 1
    tolua_lerror:
    tolua_error(tolua_S,"#ferror in function 'lua_cocos2dx_gamecore_SmartSocket_Send'.",&tolua_err);
#endif

    return 0;
}
int lua_cocos2dx_gamecore_SmartSocket_Start(lua_State* tolua_S)
{
    int argc = 0;
    cocos2d::SmartSocket* cobj = nullptr;
    bool ok  = true;

#if COCOS2D_DEBUG >= 1
    tolua_Error tolua_err;
#endif


#if COCOS2D_DEBUG >= 1
    if (!tolua_isusertype(tolua_S,1,"cc.SmartSocket",0,&tolua_err)) goto tolua_lerror;
#endif

    cobj = (cocos2d::SmartSocket*)tolua_tousertype(tolua_S,1,0);

#if COCOS2D_DEBUG >= 1
    if (!cobj) 
    {
        tolua_error(tolua_S,"invalid 'cobj' in function 'lua_cocos2dx_gamecore_SmartSocket_Start'", nullptr);
        return 0;
    }
#endif

    argc = lua_gettop(tolua_S)-1;
    if (argc == 0) 
    {
        if(!ok)
        {
            tolua_error(tolua_S,"invalid arguments in function 'lua_cocos2dx_gamecore_SmartSocket_Start'", nullptr);
            return 0;
        }
        cobj->Start();
        lua_settop(tolua_S, 1);
        return 1;
    }
    luaL_error(tolua_S, "%s has wrong number of arguments: %d, was expecting %d \n", "cc.SmartSocket:Start",argc, 0);
    return 0;

#if COCOS2D_DEBUG >= 1
    tolua_lerror:
    tolua_error(tolua_S,"#ferror in function 'lua_cocos2dx_gamecore_SmartSocket_Start'.",&tolua_err);
#endif

    return 0;
}
int lua_cocos2dx_gamecore_SmartSocket_ConnectAsyn(lua_State* tolua_S)
{
    int argc = 0;
    cocos2d::SmartSocket* cobj = nullptr;
    bool ok  = true;

#if COCOS2D_DEBUG >= 1
    tolua_Error tolua_err;
#endif


#if COCOS2D_DEBUG >= 1
    if (!tolua_isusertype(tolua_S,1,"cc.SmartSocket",0,&tolua_err)) goto tolua_lerror;
#endif

    cobj = (cocos2d::SmartSocket*)tolua_tousertype(tolua_S,1,0);

#if COCOS2D_DEBUG >= 1
    if (!cobj) 
    {
        tolua_error(tolua_S,"invalid 'cobj' in function 'lua_cocos2dx_gamecore_SmartSocket_ConnectAsyn'", nullptr);
        return 0;
    }
#endif

    argc = lua_gettop(tolua_S)-1;
    if (argc == 2) 
    {
        const char* arg0;
        int arg1;

        std::string arg0_tmp; ok &= luaval_to_std_string(tolua_S, 2, &arg0_tmp, "cc.SmartSocket:ConnectAsyn"); arg0 = arg0_tmp.c_str();

        ok &= luaval_to_int32(tolua_S, 3,(int *)&arg1, "cc.SmartSocket:ConnectAsyn");
        if(!ok)
        {
            tolua_error(tolua_S,"invalid arguments in function 'lua_cocos2dx_gamecore_SmartSocket_ConnectAsyn'", nullptr);
            return 0;
        }
        int ret = cobj->ConnectAsyn(arg0, arg1);
        tolua_pushnumber(tolua_S,(lua_Number)ret);
        return 1;
    }
    if (argc == 3) 
    {
        const char* arg0;
        int arg1;
        unsigned long arg2;

        std::string arg0_tmp; ok &= luaval_to_std_string(tolua_S, 2, &arg0_tmp, "cc.SmartSocket:ConnectAsyn"); arg0 = arg0_tmp.c_str();

        ok &= luaval_to_int32(tolua_S, 3,(int *)&arg1, "cc.SmartSocket:ConnectAsyn");

        ok &= luaval_to_ulong(tolua_S, 4, &arg2, "cc.SmartSocket:ConnectAsyn");
        if(!ok)
        {
            tolua_error(tolua_S,"invalid arguments in function 'lua_cocos2dx_gamecore_SmartSocket_ConnectAsyn'", nullptr);
            return 0;
        }
        int ret = cobj->ConnectAsyn(arg0, arg1, arg2);
        tolua_pushnumber(tolua_S,(lua_Number)ret);
        return 1;
    }
    luaL_error(tolua_S, "%s has wrong number of arguments: %d, was expecting %d \n", "cc.SmartSocket:ConnectAsyn",argc, 2);
    return 0;

#if COCOS2D_DEBUG >= 1
    tolua_lerror:
    tolua_error(tolua_S,"#ferror in function 'lua_cocos2dx_gamecore_SmartSocket_ConnectAsyn'.",&tolua_err);
#endif

    return 0;
}
int lua_cocos2dx_gamecore_SmartSocket_Connect(lua_State* tolua_S)
{
    int argc = 0;
    cocos2d::SmartSocket* cobj = nullptr;
    bool ok  = true;

#if COCOS2D_DEBUG >= 1
    tolua_Error tolua_err;
#endif


#if COCOS2D_DEBUG >= 1
    if (!tolua_isusertype(tolua_S,1,"cc.SmartSocket",0,&tolua_err)) goto tolua_lerror;
#endif

    cobj = (cocos2d::SmartSocket*)tolua_tousertype(tolua_S,1,0);

#if COCOS2D_DEBUG >= 1
    if (!cobj) 
    {
        tolua_error(tolua_S,"invalid 'cobj' in function 'lua_cocos2dx_gamecore_SmartSocket_Connect'", nullptr);
        return 0;
    }
#endif

    argc = lua_gettop(tolua_S)-1;
    if (argc == 2) 
    {
        const char* arg0;
        int arg1;

        std::string arg0_tmp; ok &= luaval_to_std_string(tolua_S, 2, &arg0_tmp, "cc.SmartSocket:Connect"); arg0 = arg0_tmp.c_str();

        ok &= luaval_to_int32(tolua_S, 3,(int *)&arg1, "cc.SmartSocket:Connect");
        if(!ok)
        {
            tolua_error(tolua_S,"invalid arguments in function 'lua_cocos2dx_gamecore_SmartSocket_Connect'", nullptr);
            return 0;
        }
        int ret = cobj->Connect(arg0, arg1);
        tolua_pushnumber(tolua_S,(lua_Number)ret);
        return 1;
    }
    if (argc == 3) 
    {
        const char* arg0;
        int arg1;
        unsigned long arg2;

        std::string arg0_tmp; ok &= luaval_to_std_string(tolua_S, 2, &arg0_tmp, "cc.SmartSocket:Connect"); arg0 = arg0_tmp.c_str();

        ok &= luaval_to_int32(tolua_S, 3,(int *)&arg1, "cc.SmartSocket:Connect");

        ok &= luaval_to_ulong(tolua_S, 4, &arg2, "cc.SmartSocket:Connect");
        if(!ok)
        {
            tolua_error(tolua_S,"invalid arguments in function 'lua_cocos2dx_gamecore_SmartSocket_Connect'", nullptr);
            return 0;
        }
        int ret = cobj->Connect(arg0, arg1, arg2);
        tolua_pushnumber(tolua_S,(lua_Number)ret);
        return 1;
    }
    luaL_error(tolua_S, "%s has wrong number of arguments: %d, was expecting %d \n", "cc.SmartSocket:Connect",argc, 2);
    return 0;

#if COCOS2D_DEBUG >= 1
    tolua_lerror:
    tolua_error(tolua_S,"#ferror in function 'lua_cocos2dx_gamecore_SmartSocket_Connect'.",&tolua_err);
#endif

    return 0;
}
int lua_cocos2dx_gamecore_SmartSocket_destroy(lua_State* tolua_S)
{
    int argc = 0;
    cocos2d::SmartSocket* cobj = nullptr;
    bool ok  = true;

#if COCOS2D_DEBUG >= 1
    tolua_Error tolua_err;
#endif


#if COCOS2D_DEBUG >= 1
    if (!tolua_isusertype(tolua_S,1,"cc.SmartSocket",0,&tolua_err)) goto tolua_lerror;
#endif

    cobj = (cocos2d::SmartSocket*)tolua_tousertype(tolua_S,1,0);

#if COCOS2D_DEBUG >= 1
    if (!cobj) 
    {
        tolua_error(tolua_S,"invalid 'cobj' in function 'lua_cocos2dx_gamecore_SmartSocket_destroy'", nullptr);
        return 0;
    }
#endif

    argc = lua_gettop(tolua_S)-1;
    if (argc == 0) 
    {
        if(!ok)
        {
            tolua_error(tolua_S,"invalid arguments in function 'lua_cocos2dx_gamecore_SmartSocket_destroy'", nullptr);
            return 0;
        }
        cobj->destroy();
        lua_settop(tolua_S, 1);
        return 1;
    }
    luaL_error(tolua_S, "%s has wrong number of arguments: %d, was expecting %d \n", "cc.SmartSocket:destroy",argc, 0);
    return 0;

#if COCOS2D_DEBUG >= 1
    tolua_lerror:
    tolua_error(tolua_S,"#ferror in function 'lua_cocos2dx_gamecore_SmartSocket_destroy'.",&tolua_err);
#endif

    return 0;
}
int lua_cocos2dx_gamecore_SmartSocket_loadSendMateData(lua_State* tolua_S)
{
    int argc = 0;
    cocos2d::SmartSocket* cobj = nullptr;
    bool ok  = true;

#if COCOS2D_DEBUG >= 1
    tolua_Error tolua_err;
#endif


#if COCOS2D_DEBUG >= 1
    if (!tolua_isusertype(tolua_S,1,"cc.SmartSocket",0,&tolua_err)) goto tolua_lerror;
#endif

    cobj = (cocos2d::SmartSocket*)tolua_tousertype(tolua_S,1,0);

#if COCOS2D_DEBUG >= 1
    if (!cobj) 
    {
        tolua_error(tolua_S,"invalid 'cobj' in function 'lua_cocos2dx_gamecore_SmartSocket_loadSendMateData'", nullptr);
        return 0;
    }
#endif

    argc = lua_gettop(tolua_S)-1;
    if (argc == 1) 
    {
        lua_State* arg0 = tolua_S;

        
        if(!ok)
        {
            tolua_error(tolua_S,"invalid arguments in function 'lua_cocos2dx_gamecore_SmartSocket_loadSendMateData'", nullptr);
            return 0;
        }
        bool ret = cobj->loadSendMateData(arg0);
        tolua_pushboolean(tolua_S,(bool)ret);
        return 1;
    }
    luaL_error(tolua_S, "%s has wrong number of arguments: %d, was expecting %d \n", "cc.SmartSocket:loadSendMateData",argc, 1);
    return 0;

#if COCOS2D_DEBUG >= 1
    tolua_lerror:
    tolua_error(tolua_S,"#ferror in function 'lua_cocos2dx_gamecore_SmartSocket_loadSendMateData'.",&tolua_err);
#endif

    return 0;
}
int lua_cocos2dx_gamecore_SmartSocket_DeleteMe(lua_State* tolua_S)
{
    int argc = 0;
    cocos2d::SmartSocket* cobj = nullptr;
    bool ok  = true;

#if COCOS2D_DEBUG >= 1
    tolua_Error tolua_err;
#endif


#if COCOS2D_DEBUG >= 1
    if (!tolua_isusertype(tolua_S,1,"cc.SmartSocket",0,&tolua_err)) goto tolua_lerror;
#endif

    cobj = (cocos2d::SmartSocket*)tolua_tousertype(tolua_S,1,0);

#if COCOS2D_DEBUG >= 1
    if (!cobj) 
    {
        tolua_error(tolua_S,"invalid 'cobj' in function 'lua_cocos2dx_gamecore_SmartSocket_DeleteMe'", nullptr);
        return 0;
    }
#endif

    argc = lua_gettop(tolua_S)-1;
    if (argc == 0) 
    {
        if(!ok)
        {
            tolua_error(tolua_S,"invalid arguments in function 'lua_cocos2dx_gamecore_SmartSocket_DeleteMe'", nullptr);
            return 0;
        }
        cobj->DeleteMe();
        lua_settop(tolua_S, 1);
        return 1;
    }
    luaL_error(tolua_S, "%s has wrong number of arguments: %d, was expecting %d \n", "cc.SmartSocket:DeleteMe",argc, 0);
    return 0;

#if COCOS2D_DEBUG >= 1
    tolua_lerror:
    tolua_error(tolua_S,"#ferror in function 'lua_cocos2dx_gamecore_SmartSocket_DeleteMe'.",&tolua_err);
#endif

    return 0;
}
int lua_cocos2dx_gamecore_SmartSocket_getInstance(lua_State* tolua_S)
{
    int argc = 0;
    bool ok  = true;

#if COCOS2D_DEBUG >= 1
    tolua_Error tolua_err;
#endif

#if COCOS2D_DEBUG >= 1
    if (!tolua_isusertable(tolua_S,1,"cc.SmartSocket",0,&tolua_err)) goto tolua_lerror;
#endif

    argc = lua_gettop(tolua_S) - 1;

    if (argc == 0)
    {
        if(!ok)
        {
            tolua_error(tolua_S,"invalid arguments in function 'lua_cocos2dx_gamecore_SmartSocket_getInstance'", nullptr);
            return 0;
        }
        cocos2d::SmartSocket* ret = cocos2d::SmartSocket::getInstance();
        object_to_luaval<cocos2d::SmartSocket>(tolua_S, "cc.SmartSocket",(cocos2d::SmartSocket*)ret);
        return 1;
    }
    luaL_error(tolua_S, "%s has wrong number of arguments: %d, was expecting %d\n ", "cc.SmartSocket:getInstance",argc, 0);
    return 0;
#if COCOS2D_DEBUG >= 1
    tolua_lerror:
    tolua_error(tolua_S,"#ferror in function 'lua_cocos2dx_gamecore_SmartSocket_getInstance'.",&tolua_err);
#endif
    return 0;
}
static int lua_cocos2dx_gamecore_SmartSocket_finalize(lua_State* tolua_S)
{
    printf("luabindings: finalizing LUA object (SmartSocket)");
    return 0;
}

int lua_register_cocos2dx_gamecore_SmartSocket(lua_State* tolua_S)
{
    tolua_usertype(tolua_S,"cc.SmartSocket");
    tolua_cclass(tolua_S,"SmartSocket","cc.SmartSocket","cc.Ref",nullptr);

    tolua_beginmodule(tolua_S,"SmartSocket");
        tolua_function(tolua_S,"GetRecv",lua_cocos2dx_gamecore_SmartSocket_GetRecv);
        tolua_function(tolua_S,"Disconnect",lua_cocos2dx_gamecore_SmartSocket_Disconnect);
        tolua_function(tolua_S,"loadRecvMateData",lua_cocos2dx_gamecore_SmartSocket_loadRecvMateData);
        tolua_function(tolua_S,"Stop",lua_cocos2dx_gamecore_SmartSocket_Stop);
        tolua_function(tolua_S,"Update",lua_cocos2dx_gamecore_SmartSocket_Update);
        tolua_function(tolua_S,"Send",lua_cocos2dx_gamecore_SmartSocket_Send);
        tolua_function(tolua_S,"Start",lua_cocos2dx_gamecore_SmartSocket_Start);
        tolua_function(tolua_S,"ConnectAsyn",lua_cocos2dx_gamecore_SmartSocket_ConnectAsyn);
        tolua_function(tolua_S,"Connect",lua_cocos2dx_gamecore_SmartSocket_Connect);
        tolua_function(tolua_S,"destroy",lua_cocos2dx_gamecore_SmartSocket_destroy);
        tolua_function(tolua_S,"loadSendMateData",lua_cocos2dx_gamecore_SmartSocket_loadSendMateData);
        tolua_function(tolua_S,"DeleteMe",lua_cocos2dx_gamecore_SmartSocket_DeleteMe);
        tolua_function(tolua_S,"getInstance", lua_cocos2dx_gamecore_SmartSocket_getInstance);
    tolua_endmodule(tolua_S);
    std::string typeName = typeid(cocos2d::SmartSocket).name();
    g_luaType[typeName] = "cc.SmartSocket";
    g_typeCast["SmartSocket"] = "cc.SmartSocket";
    return 1;
}

int lua_cocos2dx_gamecore_CCGameLib_logsign(lua_State* tolua_S)
{
    int argc = 0;
    cocos2d::CCGameLib* cobj = nullptr;
    bool ok  = true;

#if COCOS2D_DEBUG >= 1
    tolua_Error tolua_err;
#endif


#if COCOS2D_DEBUG >= 1
    if (!tolua_isusertype(tolua_S,1,"cc.CCGameLib",0,&tolua_err)) goto tolua_lerror;
#endif

    cobj = (cocos2d::CCGameLib*)tolua_tousertype(tolua_S,1,0);

#if COCOS2D_DEBUG >= 1
    if (!cobj) 
    {
        tolua_error(tolua_S,"invalid 'cobj' in function 'lua_cocos2dx_gamecore_CCGameLib_logsign'", nullptr);
        return 0;
    }
#endif

    argc = lua_gettop(tolua_S)-1;
    if (argc == 1) 
    {
        std::string arg0;

        ok &= luaval_to_std_string(tolua_S, 2,&arg0, "cc.CCGameLib:logsign");
        if(!ok)
        {
            tolua_error(tolua_S,"invalid arguments in function 'lua_cocos2dx_gamecore_CCGameLib_logsign'", nullptr);
            return 0;
        }
        std::string ret = cobj->logsign(arg0);
        tolua_pushcppstring(tolua_S,ret);
        return 1;
    }
    luaL_error(tolua_S, "%s has wrong number of arguments: %d, was expecting %d \n", "cc.CCGameLib:logsign",argc, 1);
    return 0;

#if COCOS2D_DEBUG >= 1
    tolua_lerror:
    tolua_error(tolua_S,"#ferror in function 'lua_cocos2dx_gamecore_CCGameLib_logsign'.",&tolua_err);
#endif

    return 0;
}
int lua_cocos2dx_gamecore_CCGameLib_speex_encode(lua_State* tolua_S)
{
    int argc = 0;
    cocos2d::CCGameLib* cobj = nullptr;
    bool ok  = true;

#if COCOS2D_DEBUG >= 1
    tolua_Error tolua_err;
#endif


#if COCOS2D_DEBUG >= 1
    if (!tolua_isusertype(tolua_S,1,"cc.CCGameLib",0,&tolua_err)) goto tolua_lerror;
#endif

    cobj = (cocos2d::CCGameLib*)tolua_tousertype(tolua_S,1,0);

#if COCOS2D_DEBUG >= 1
    if (!cobj) 
    {
        tolua_error(tolua_S,"invalid 'cobj' in function 'lua_cocos2dx_gamecore_CCGameLib_speex_encode'", nullptr);
        return 0;
    }
#endif

    argc = lua_gettop(tolua_S)-1;
    if (argc == 2) 
    {
        const char* arg0;
        const char* arg1;

        std::string arg0_tmp; ok &= luaval_to_std_string(tolua_S, 2, &arg0_tmp, "cc.CCGameLib:speex_encode"); arg0 = arg0_tmp.c_str();

        std::string arg1_tmp; ok &= luaval_to_std_string(tolua_S, 3, &arg1_tmp, "cc.CCGameLib:speex_encode"); arg1 = arg1_tmp.c_str();
        if(!ok)
        {
            tolua_error(tolua_S,"invalid arguments in function 'lua_cocos2dx_gamecore_CCGameLib_speex_encode'", nullptr);
            return 0;
        }
        int ret = cobj->speex_encode(arg0, arg1);
        tolua_pushnumber(tolua_S,(lua_Number)ret);
        return 1;
    }
    luaL_error(tolua_S, "%s has wrong number of arguments: %d, was expecting %d \n", "cc.CCGameLib:speex_encode",argc, 2);
    return 0;

#if COCOS2D_DEBUG >= 1
    tolua_lerror:
    tolua_error(tolua_S,"#ferror in function 'lua_cocos2dx_gamecore_CCGameLib_speex_encode'.",&tolua_err);
#endif

    return 0;
}
int lua_cocos2dx_gamecore_CCGameLib_speex_decode(lua_State* tolua_S)
{
    int argc = 0;
    cocos2d::CCGameLib* cobj = nullptr;
    bool ok  = true;

#if COCOS2D_DEBUG >= 1
    tolua_Error tolua_err;
#endif


#if COCOS2D_DEBUG >= 1
    if (!tolua_isusertype(tolua_S,1,"cc.CCGameLib",0,&tolua_err)) goto tolua_lerror;
#endif

    cobj = (cocos2d::CCGameLib*)tolua_tousertype(tolua_S,1,0);

#if COCOS2D_DEBUG >= 1
    if (!cobj) 
    {
        tolua_error(tolua_S,"invalid 'cobj' in function 'lua_cocos2dx_gamecore_CCGameLib_speex_decode'", nullptr);
        return 0;
    }
#endif

    argc = lua_gettop(tolua_S)-1;
    if (argc == 2) 
    {
        const char* arg0;
        const char* arg1;

        std::string arg0_tmp; ok &= luaval_to_std_string(tolua_S, 2, &arg0_tmp, "cc.CCGameLib:speex_decode"); arg0 = arg0_tmp.c_str();

        std::string arg1_tmp; ok &= luaval_to_std_string(tolua_S, 3, &arg1_tmp, "cc.CCGameLib:speex_decode"); arg1 = arg1_tmp.c_str();
        if(!ok)
        {
            tolua_error(tolua_S,"invalid arguments in function 'lua_cocos2dx_gamecore_CCGameLib_speex_decode'", nullptr);
            return 0;
        }
        int ret = cobj->speex_decode(arg0, arg1);
        tolua_pushnumber(tolua_S,(lua_Number)ret);
        return 1;
    }
    luaL_error(tolua_S, "%s has wrong number of arguments: %d, was expecting %d \n", "cc.CCGameLib:speex_decode",argc, 2);
    return 0;

#if COCOS2D_DEBUG >= 1
    tolua_lerror:
    tolua_error(tolua_S,"#ferror in function 'lua_cocos2dx_gamecore_CCGameLib_speex_decode'.",&tolua_err);
#endif

    return 0;
}
int lua_cocos2dx_gamecore_CCGameLib_md5str(lua_State* tolua_S)
{
    int argc = 0;
    cocos2d::CCGameLib* cobj = nullptr;
    bool ok  = true;

#if COCOS2D_DEBUG >= 1
    tolua_Error tolua_err;
#endif


#if COCOS2D_DEBUG >= 1
    if (!tolua_isusertype(tolua_S,1,"cc.CCGameLib",0,&tolua_err)) goto tolua_lerror;
#endif

    cobj = (cocos2d::CCGameLib*)tolua_tousertype(tolua_S,1,0);

#if COCOS2D_DEBUG >= 1
    if (!cobj) 
    {
        tolua_error(tolua_S,"invalid 'cobj' in function 'lua_cocos2dx_gamecore_CCGameLib_md5str'", nullptr);
        return 0;
    }
#endif

    argc = lua_gettop(tolua_S)-1;
    if (argc == 1) 
    {
        std::string arg0;

        ok &= luaval_to_std_string(tolua_S, 2,&arg0, "cc.CCGameLib:md5str");
        if(!ok)
        {
            tolua_error(tolua_S,"invalid arguments in function 'lua_cocos2dx_gamecore_CCGameLib_md5str'", nullptr);
            return 0;
        }
        std::string ret = cobj->md5str(arg0);
        tolua_pushcppstring(tolua_S,ret);
        return 1;
    }
    luaL_error(tolua_S, "%s has wrong number of arguments: %d, was expecting %d \n", "cc.CCGameLib:md5str",argc, 1);
    return 0;

#if COCOS2D_DEBUG >= 1
    tolua_lerror:
    tolua_error(tolua_S,"#ferror in function 'lua_cocos2dx_gamecore_CCGameLib_md5str'.",&tolua_err);
#endif

    return 0;
}
int lua_cocos2dx_gamecore_CCGameLib_getInstance(lua_State* tolua_S)
{
    int argc = 0;
    bool ok  = true;

#if COCOS2D_DEBUG >= 1
    tolua_Error tolua_err;
#endif

#if COCOS2D_DEBUG >= 1
    if (!tolua_isusertable(tolua_S,1,"cc.CCGameLib",0,&tolua_err)) goto tolua_lerror;
#endif

    argc = lua_gettop(tolua_S) - 1;

    if (argc == 0)
    {
        if(!ok)
        {
            tolua_error(tolua_S,"invalid arguments in function 'lua_cocos2dx_gamecore_CCGameLib_getInstance'", nullptr);
            return 0;
        }
        cocos2d::CCGameLib* ret = cocos2d::CCGameLib::getInstance();
        object_to_luaval<cocos2d::CCGameLib>(tolua_S, "cc.CCGameLib",(cocos2d::CCGameLib*)ret);
        return 1;
    }
    luaL_error(tolua_S, "%s has wrong number of arguments: %d, was expecting %d\n ", "cc.CCGameLib:getInstance",argc, 0);
    return 0;
#if COCOS2D_DEBUG >= 1
    tolua_lerror:
    tolua_error(tolua_S,"#ferror in function 'lua_cocos2dx_gamecore_CCGameLib_getInstance'.",&tolua_err);
#endif
    return 0;
}
static int lua_cocos2dx_gamecore_CCGameLib_finalize(lua_State* tolua_S)
{
    printf("luabindings: finalizing LUA object (CCGameLib)");
    return 0;
}

int lua_register_cocos2dx_gamecore_CCGameLib(lua_State* tolua_S)
{
    tolua_usertype(tolua_S,"cc.CCGameLib");
    tolua_cclass(tolua_S,"CCGameLib","cc.CCGameLib","cc.Ref",nullptr);

    tolua_beginmodule(tolua_S,"CCGameLib");
        tolua_function(tolua_S,"logsign",lua_cocos2dx_gamecore_CCGameLib_logsign);
        tolua_function(tolua_S,"speex_encode",lua_cocos2dx_gamecore_CCGameLib_speex_encode);
        tolua_function(tolua_S,"speex_decode",lua_cocos2dx_gamecore_CCGameLib_speex_decode);
        tolua_function(tolua_S,"md5str",lua_cocos2dx_gamecore_CCGameLib_md5str);
        tolua_function(tolua_S,"getInstance", lua_cocos2dx_gamecore_CCGameLib_getInstance);
    tolua_endmodule(tolua_S);
    std::string typeName = typeid(cocos2d::CCGameLib).name();
    g_luaType[typeName] = "cc.CCGameLib";
    g_typeCast["CCGameLib"] = "cc.CCGameLib";
    return 1;
}

int lua_cocos2dx_gamecore_GameDevice_speechRecognize(lua_State* tolua_S)
{
    int argc = 0;
    bool ok  = true;

#if COCOS2D_DEBUG >= 1
    tolua_Error tolua_err;
#endif

#if COCOS2D_DEBUG >= 1
    if (!tolua_isusertable(tolua_S,1,"cc.GameDevice",0,&tolua_err)) goto tolua_lerror;
#endif

    argc = lua_gettop(tolua_S) - 1;

    if (argc == 3)
    {
        std::string arg0;
        const char* arg1;
        int arg2;
        ok &= luaval_to_std_string(tolua_S, 2,&arg0, "cc.GameDevice:speechRecognize");
        arg1 = lua_tostring(tolua_S, 3);
        ok &= luaval_to_int32(tolua_S, 4,(int *)&arg2, "cc.GameDevice:speechRecognize");
        if(!ok)
        {
            tolua_error(tolua_S,"invalid arguments in function 'lua_cocos2dx_gamecore_GameDevice_speechRecognize'", nullptr);
            return 0;
        }
        cocos2d::GameDevice::speechRecognize(arg0, arg1, arg2);
        lua_settop(tolua_S, 1);
        return 1;
    }
    luaL_error(tolua_S, "%s has wrong number of arguments: %d, was expecting %d\n ", "cc.GameDevice:speechRecognize",argc, 3);
    return 0;
#if COCOS2D_DEBUG >= 1
    tolua_lerror:
    tolua_error(tolua_S,"#ferror in function 'lua_cocos2dx_gamecore_GameDevice_speechRecognize'.",&tolua_err);
#endif
    return 0;
}
int lua_cocos2dx_gamecore_GameDevice_callFunc(lua_State* tolua_S)
{
    int argc = 0;
    bool ok  = true;

#if COCOS2D_DEBUG >= 1
    tolua_Error tolua_err;
#endif

#if COCOS2D_DEBUG >= 1
    if (!tolua_isusertable(tolua_S,1,"cc.GameDevice",0,&tolua_err)) goto tolua_lerror;
#endif

    argc = lua_gettop(tolua_S) - 1;

    if (argc == 5)
    {
        std::string arg0;
        std::string arg1;
        int arg2;
        double arg3;
        std::string arg4;
        ok &= luaval_to_std_string(tolua_S, 2,&arg0, "cc.GameDevice:callFunc");
        ok &= luaval_to_std_string(tolua_S, 3,&arg1, "cc.GameDevice:callFunc");
        ok &= luaval_to_int32(tolua_S, 4,(int *)&arg2, "cc.GameDevice:callFunc");
        ok &= luaval_to_number(tolua_S, 5,&arg3, "cc.GameDevice:callFunc");
        ok &= luaval_to_std_string(tolua_S, 6,&arg4, "cc.GameDevice:callFunc");
        if(!ok)
        {
            tolua_error(tolua_S,"invalid arguments in function 'lua_cocos2dx_gamecore_GameDevice_callFunc'", nullptr);
            return 0;
        }
        std::string ret = cocos2d::GameDevice::callFunc(arg0, arg1, arg2, arg3, arg4);
        tolua_pushcppstring(tolua_S,ret);
        return 1;
    }
    luaL_error(tolua_S, "%s has wrong number of arguments: %d, was expecting %d\n ", "cc.GameDevice:callFunc",argc, 5);
    return 0;
#if COCOS2D_DEBUG >= 1
    tolua_lerror:
    tolua_error(tolua_S,"#ferror in function 'lua_cocos2dx_gamecore_GameDevice_callFunc'.",&tolua_err);
#endif
    return 0;
}
int lua_cocos2dx_gamecore_GameDevice_sdkCallFunc(lua_State* tolua_S)
{
    int argc = 0;
    bool ok  = true;

#if COCOS2D_DEBUG >= 1
    tolua_Error tolua_err;
#endif

#if COCOS2D_DEBUG >= 1
    if (!tolua_isusertable(tolua_S,1,"cc.GameDevice",0,&tolua_err)) goto tolua_lerror;
#endif

    argc = lua_gettop(tolua_S) - 1;

    if (argc == 5)
    {
        std::string arg0;
        std::string arg1;
        int arg2;
        double arg3;
        std::string arg4;
        ok &= luaval_to_std_string(tolua_S, 2,&arg0, "cc.GameDevice:sdkCallFunc");
        ok &= luaval_to_std_string(tolua_S, 3,&arg1, "cc.GameDevice:sdkCallFunc");
        ok &= luaval_to_int32(tolua_S, 4,(int *)&arg2, "cc.GameDevice:sdkCallFunc");
        ok &= luaval_to_number(tolua_S, 5,&arg3, "cc.GameDevice:sdkCallFunc");
        ok &= luaval_to_std_string(tolua_S, 6,&arg4, "cc.GameDevice:sdkCallFunc");
        if(!ok)
        {
            tolua_error(tolua_S,"invalid arguments in function 'lua_cocos2dx_gamecore_GameDevice_sdkCallFunc'", nullptr);
            return 0;
        }
        int ret = cocos2d::GameDevice::sdkCallFunc(arg0, arg1, arg2, arg3, arg4);
        tolua_pushnumber(tolua_S,(lua_Number)ret);
        return 1;
    }
    luaL_error(tolua_S, "%s has wrong number of arguments: %d, was expecting %d\n ", "cc.GameDevice:sdkCallFunc",argc, 5);
    return 0;
#if COCOS2D_DEBUG >= 1
    tolua_lerror:
    tolua_error(tolua_S,"#ferror in function 'lua_cocos2dx_gamecore_GameDevice_sdkCallFunc'.",&tolua_err);
#endif
    return 0;
}
static int lua_cocos2dx_gamecore_GameDevice_finalize(lua_State* tolua_S)
{
    printf("luabindings: finalizing LUA object (GameDevice)");
    return 0;
}

int lua_register_cocos2dx_gamecore_GameDevice(lua_State* tolua_S)
{
    tolua_usertype(tolua_S,"cc.GameDevice");
    tolua_cclass(tolua_S,"GameDevice","cc.GameDevice","cc.Ref",nullptr);

    tolua_beginmodule(tolua_S,"GameDevice");
        tolua_function(tolua_S,"speechRecognize", lua_cocos2dx_gamecore_GameDevice_speechRecognize);
        tolua_function(tolua_S,"callFunc", lua_cocos2dx_gamecore_GameDevice_callFunc);
        tolua_function(tolua_S,"sdkCallFunc", lua_cocos2dx_gamecore_GameDevice_sdkCallFunc);
    tolua_endmodule(tolua_S);
    std::string typeName = typeid(cocos2d::GameDevice).name();
    g_luaType[typeName] = "cc.GameDevice";
    g_typeCast["GameDevice"] = "cc.GameDevice";
    return 1;
}

int lua_cocos2dx_gamecore_FmodexManager_uploadOtherFile(lua_State* tolua_S)
{
    int argc = 0;
    cocos2d::FmodexManager* cobj = nullptr;
    bool ok  = true;

#if COCOS2D_DEBUG >= 1
    tolua_Error tolua_err;
#endif


#if COCOS2D_DEBUG >= 1
    if (!tolua_isusertype(tolua_S,1,"cc.FmodexManager",0,&tolua_err)) goto tolua_lerror;
#endif

    cobj = (cocos2d::FmodexManager*)tolua_tousertype(tolua_S,1,0);

#if COCOS2D_DEBUG >= 1
    if (!cobj) 
    {
        tolua_error(tolua_S,"invalid 'cobj' in function 'lua_cocos2dx_gamecore_FmodexManager_uploadOtherFile'", nullptr);
        return 0;
    }
#endif

    argc = lua_gettop(tolua_S)-1;
    if (argc == 2) 
    {
        std::string arg0;
        std::string arg1;

        ok &= luaval_to_std_string(tolua_S, 2,&arg0, "cc.FmodexManager:uploadOtherFile");

        ok &= luaval_to_std_string(tolua_S, 3,&arg1, "cc.FmodexManager:uploadOtherFile");
        if(!ok)
        {
            tolua_error(tolua_S,"invalid arguments in function 'lua_cocos2dx_gamecore_FmodexManager_uploadOtherFile'", nullptr);
            return 0;
        }
        cobj->uploadOtherFile(arg0, arg1);
        lua_settop(tolua_S, 1);
        return 1;
    }
    luaL_error(tolua_S, "%s has wrong number of arguments: %d, was expecting %d \n", "cc.FmodexManager:uploadOtherFile",argc, 2);
    return 0;

#if COCOS2D_DEBUG >= 1
    tolua_lerror:
    tolua_error(tolua_S,"#ferror in function 'lua_cocos2dx_gamecore_FmodexManager_uploadOtherFile'.",&tolua_err);
#endif

    return 0;
}
int lua_cocos2dx_gamecore_FmodexManager_setUploadAddress(lua_State* tolua_S)
{
    int argc = 0;
    cocos2d::FmodexManager* cobj = nullptr;
    bool ok  = true;

#if COCOS2D_DEBUG >= 1
    tolua_Error tolua_err;
#endif


#if COCOS2D_DEBUG >= 1
    if (!tolua_isusertype(tolua_S,1,"cc.FmodexManager",0,&tolua_err)) goto tolua_lerror;
#endif

    cobj = (cocos2d::FmodexManager*)tolua_tousertype(tolua_S,1,0);

#if COCOS2D_DEBUG >= 1
    if (!cobj) 
    {
        tolua_error(tolua_S,"invalid 'cobj' in function 'lua_cocos2dx_gamecore_FmodexManager_setUploadAddress'", nullptr);
        return 0;
    }
#endif

    argc = lua_gettop(tolua_S)-1;
    if (argc == 1) 
    {
        std::string arg0;

        ok &= luaval_to_std_string(tolua_S, 2,&arg0, "cc.FmodexManager:setUploadAddress");
        if(!ok)
        {
            tolua_error(tolua_S,"invalid arguments in function 'lua_cocos2dx_gamecore_FmodexManager_setUploadAddress'", nullptr);
            return 0;
        }
        cobj->setUploadAddress(arg0);
        lua_settop(tolua_S, 1);
        return 1;
    }
    luaL_error(tolua_S, "%s has wrong number of arguments: %d, was expecting %d \n", "cc.FmodexManager:setUploadAddress",argc, 1);
    return 0;

#if COCOS2D_DEBUG >= 1
    tolua_lerror:
    tolua_error(tolua_S,"#ferror in function 'lua_cocos2dx_gamecore_FmodexManager_setUploadAddress'.",&tolua_err);
#endif

    return 0;
}
int lua_cocos2dx_gamecore_FmodexManager_downloadOtherFile(lua_State* tolua_S)
{
    int argc = 0;
    cocos2d::FmodexManager* cobj = nullptr;
    bool ok  = true;

#if COCOS2D_DEBUG >= 1
    tolua_Error tolua_err;
#endif


#if COCOS2D_DEBUG >= 1
    if (!tolua_isusertype(tolua_S,1,"cc.FmodexManager",0,&tolua_err)) goto tolua_lerror;
#endif

    cobj = (cocos2d::FmodexManager*)tolua_tousertype(tolua_S,1,0);

#if COCOS2D_DEBUG >= 1
    if (!cobj) 
    {
        tolua_error(tolua_S,"invalid 'cobj' in function 'lua_cocos2dx_gamecore_FmodexManager_downloadOtherFile'", nullptr);
        return 0;
    }
#endif

    argc = lua_gettop(tolua_S)-1;
    if (argc == 2) 
    {
        std::string arg0;
        std::string arg1;

        ok &= luaval_to_std_string(tolua_S, 2,&arg0, "cc.FmodexManager:downloadOtherFile");

        ok &= luaval_to_std_string(tolua_S, 3,&arg1, "cc.FmodexManager:downloadOtherFile");
        if(!ok)
        {
            tolua_error(tolua_S,"invalid arguments in function 'lua_cocos2dx_gamecore_FmodexManager_downloadOtherFile'", nullptr);
            return 0;
        }
        cobj->downloadOtherFile(arg0, arg1);
        lua_settop(tolua_S, 1);
        return 1;
    }
    luaL_error(tolua_S, "%s has wrong number of arguments: %d, was expecting %d \n", "cc.FmodexManager:downloadOtherFile",argc, 2);
    return 0;

#if COCOS2D_DEBUG >= 1
    tolua_lerror:
    tolua_error(tolua_S,"#ferror in function 'lua_cocos2dx_gamecore_FmodexManager_downloadOtherFile'.",&tolua_err);
#endif

    return 0;
}
int lua_cocos2dx_gamecore_FmodexManager_downloadFile(lua_State* tolua_S)
{
    int argc = 0;
    cocos2d::FmodexManager* cobj = nullptr;
    bool ok  = true;

#if COCOS2D_DEBUG >= 1
    tolua_Error tolua_err;
#endif


#if COCOS2D_DEBUG >= 1
    if (!tolua_isusertype(tolua_S,1,"cc.FmodexManager",0,&tolua_err)) goto tolua_lerror;
#endif

    cobj = (cocos2d::FmodexManager*)tolua_tousertype(tolua_S,1,0);

#if COCOS2D_DEBUG >= 1
    if (!cobj) 
    {
        tolua_error(tolua_S,"invalid 'cobj' in function 'lua_cocos2dx_gamecore_FmodexManager_downloadFile'", nullptr);
        return 0;
    }
#endif

    argc = lua_gettop(tolua_S)-1;
    if (argc == 1) 
    {
        std::string arg0;

        ok &= luaval_to_std_string(tolua_S, 2,&arg0, "cc.FmodexManager:downloadFile");
        if(!ok)
        {
            tolua_error(tolua_S,"invalid arguments in function 'lua_cocos2dx_gamecore_FmodexManager_downloadFile'", nullptr);
            return 0;
        }
        cobj->downloadFile(arg0);
        lua_settop(tolua_S, 1);
        return 1;
    }
    luaL_error(tolua_S, "%s has wrong number of arguments: %d, was expecting %d \n", "cc.FmodexManager:downloadFile",argc, 1);
    return 0;

#if COCOS2D_DEBUG >= 1
    tolua_lerror:
    tolua_error(tolua_S,"#ferror in function 'lua_cocos2dx_gamecore_FmodexManager_downloadFile'.",&tolua_err);
#endif

    return 0;
}
int lua_cocos2dx_gamecore_FmodexManager_downloadApkFile(lua_State* tolua_S)
{
    int argc = 0;
    cocos2d::FmodexManager* cobj = nullptr;
    bool ok  = true;

#if COCOS2D_DEBUG >= 1
    tolua_Error tolua_err;
#endif


#if COCOS2D_DEBUG >= 1
    if (!tolua_isusertype(tolua_S,1,"cc.FmodexManager",0,&tolua_err)) goto tolua_lerror;
#endif

    cobj = (cocos2d::FmodexManager*)tolua_tousertype(tolua_S,1,0);

#if COCOS2D_DEBUG >= 1
    if (!cobj) 
    {
        tolua_error(tolua_S,"invalid 'cobj' in function 'lua_cocos2dx_gamecore_FmodexManager_downloadApkFile'", nullptr);
        return 0;
    }
#endif

    argc = lua_gettop(tolua_S)-1;
    if (argc == 2) 
    {
        std::string arg0;
        std::string arg1;

        ok &= luaval_to_std_string(tolua_S, 2,&arg0, "cc.FmodexManager:downloadApkFile");

        ok &= luaval_to_std_string(tolua_S, 3,&arg1, "cc.FmodexManager:downloadApkFile");
        if(!ok)
        {
            tolua_error(tolua_S,"invalid arguments in function 'lua_cocos2dx_gamecore_FmodexManager_downloadApkFile'", nullptr);
            return 0;
        }
        cobj->downloadApkFile(arg0, arg1);
        lua_settop(tolua_S, 1);
        return 1;
    }
    luaL_error(tolua_S, "%s has wrong number of arguments: %d, was expecting %d \n", "cc.FmodexManager:downloadApkFile",argc, 2);
    return 0;

#if COCOS2D_DEBUG >= 1
    tolua_lerror:
    tolua_error(tolua_S,"#ferror in function 'lua_cocos2dx_gamecore_FmodexManager_downloadApkFile'.",&tolua_err);
#endif

    return 0;
}
int lua_cocos2dx_gamecore_FmodexManager_downloadRes(lua_State* tolua_S)
{
    int argc = 0;
    cocos2d::FmodexManager* cobj = nullptr;
    bool ok  = true;

#if COCOS2D_DEBUG >= 1
    tolua_Error tolua_err;
#endif


#if COCOS2D_DEBUG >= 1
    if (!tolua_isusertype(tolua_S,1,"cc.FmodexManager",0,&tolua_err)) goto tolua_lerror;
#endif

    cobj = (cocos2d::FmodexManager*)tolua_tousertype(tolua_S,1,0);

#if COCOS2D_DEBUG >= 1
    if (!cobj) 
    {
        tolua_error(tolua_S,"invalid 'cobj' in function 'lua_cocos2dx_gamecore_FmodexManager_downloadRes'", nullptr);
        return 0;
    }
#endif

    argc = lua_gettop(tolua_S)-1;
    if (argc == 2) 
    {
        std::string arg0;
        std::string arg1;

        ok &= luaval_to_std_string(tolua_S, 2,&arg0, "cc.FmodexManager:downloadRes");

        ok &= luaval_to_std_string(tolua_S, 3,&arg1, "cc.FmodexManager:downloadRes");
        if(!ok)
        {
            tolua_error(tolua_S,"invalid arguments in function 'lua_cocos2dx_gamecore_FmodexManager_downloadRes'", nullptr);
            return 0;
        }
        cobj->downloadRes(arg0, arg1);
        lua_settop(tolua_S, 1);
        return 1;
    }
    luaL_error(tolua_S, "%s has wrong number of arguments: %d, was expecting %d \n", "cc.FmodexManager:downloadRes",argc, 2);
    return 0;

#if COCOS2D_DEBUG >= 1
    tolua_lerror:
    tolua_error(tolua_S,"#ferror in function 'lua_cocos2dx_gamecore_FmodexManager_downloadRes'.",&tolua_err);
#endif

    return 0;
}
int lua_cocos2dx_gamecore_FmodexManager_setDownloadAddress(lua_State* tolua_S)
{
    int argc = 0;
    cocos2d::FmodexManager* cobj = nullptr;
    bool ok  = true;

#if COCOS2D_DEBUG >= 1
    tolua_Error tolua_err;
#endif


#if COCOS2D_DEBUG >= 1
    if (!tolua_isusertype(tolua_S,1,"cc.FmodexManager",0,&tolua_err)) goto tolua_lerror;
#endif

    cobj = (cocos2d::FmodexManager*)tolua_tousertype(tolua_S,1,0);

#if COCOS2D_DEBUG >= 1
    if (!cobj) 
    {
        tolua_error(tolua_S,"invalid 'cobj' in function 'lua_cocos2dx_gamecore_FmodexManager_setDownloadAddress'", nullptr);
        return 0;
    }
#endif

    argc = lua_gettop(tolua_S)-1;
    if (argc == 1) 
    {
        std::string arg0;

        ok &= luaval_to_std_string(tolua_S, 2,&arg0, "cc.FmodexManager:setDownloadAddress");
        if(!ok)
        {
            tolua_error(tolua_S,"invalid arguments in function 'lua_cocos2dx_gamecore_FmodexManager_setDownloadAddress'", nullptr);
            return 0;
        }
        cobj->setDownloadAddress(arg0);
        lua_settop(tolua_S, 1);
        return 1;
    }
    luaL_error(tolua_S, "%s has wrong number of arguments: %d, was expecting %d \n", "cc.FmodexManager:setDownloadAddress",argc, 1);
    return 0;

#if COCOS2D_DEBUG >= 1
    tolua_lerror:
    tolua_error(tolua_S,"#ferror in function 'lua_cocos2dx_gamecore_FmodexManager_setDownloadAddress'.",&tolua_err);
#endif

    return 0;
}
int lua_cocos2dx_gamecore_FmodexManager_getInstance(lua_State* tolua_S)
{
    int argc = 0;
    bool ok  = true;

#if COCOS2D_DEBUG >= 1
    tolua_Error tolua_err;
#endif

#if COCOS2D_DEBUG >= 1
    if (!tolua_isusertable(tolua_S,1,"cc.FmodexManager",0,&tolua_err)) goto tolua_lerror;
#endif

    argc = lua_gettop(tolua_S) - 1;

    if (argc == 0)
    {
        if(!ok)
        {
            tolua_error(tolua_S,"invalid arguments in function 'lua_cocos2dx_gamecore_FmodexManager_getInstance'", nullptr);
            return 0;
        }
        cocos2d::FmodexManager* ret = cocos2d::FmodexManager::getInstance();
        object_to_luaval<cocos2d::FmodexManager>(tolua_S, "cc.FmodexManager",(cocos2d::FmodexManager*)ret);
        return 1;
    }
    luaL_error(tolua_S, "%s has wrong number of arguments: %d, was expecting %d\n ", "cc.FmodexManager:getInstance",argc, 0);
    return 0;
#if COCOS2D_DEBUG >= 1
    tolua_lerror:
    tolua_error(tolua_S,"#ferror in function 'lua_cocos2dx_gamecore_FmodexManager_getInstance'.",&tolua_err);
#endif
    return 0;
}
int lua_cocos2dx_gamecore_FmodexManager_constructor(lua_State* tolua_S)
{
    int argc = 0;
    cocos2d::FmodexManager* cobj = nullptr;
    bool ok  = true;

#if COCOS2D_DEBUG >= 1
    tolua_Error tolua_err;
#endif



    argc = lua_gettop(tolua_S)-1;
    if (argc == 0) 
    {
        if(!ok)
        {
            tolua_error(tolua_S,"invalid arguments in function 'lua_cocos2dx_gamecore_FmodexManager_constructor'", nullptr);
            return 0;
        }
        cobj = new cocos2d::FmodexManager();
        cobj->autorelease();
        int ID =  (int)cobj->_ID ;
        int* luaID =  &cobj->_luaID ;
        toluafix_pushusertype_ccobject(tolua_S, ID, luaID, (void*)cobj,"cc.FmodexManager");
        return 1;
    }
    luaL_error(tolua_S, "%s has wrong number of arguments: %d, was expecting %d \n", "cc.FmodexManager:FmodexManager",argc, 0);
    return 0;

#if COCOS2D_DEBUG >= 1
    tolua_error(tolua_S,"#ferror in function 'lua_cocos2dx_gamecore_FmodexManager_constructor'.",&tolua_err);
#endif

    return 0;
}

static int lua_cocos2dx_gamecore_FmodexManager_finalize(lua_State* tolua_S)
{
    printf("luabindings: finalizing LUA object (FmodexManager)");
    return 0;
}

int lua_register_cocos2dx_gamecore_FmodexManager(lua_State* tolua_S)
{
    tolua_usertype(tolua_S,"cc.FmodexManager");
    tolua_cclass(tolua_S,"FmodexManager","cc.FmodexManager","cc.Ref",nullptr);

    tolua_beginmodule(tolua_S,"FmodexManager");
        tolua_function(tolua_S,"new",lua_cocos2dx_gamecore_FmodexManager_constructor);
        tolua_function(tolua_S,"uploadOtherFile",lua_cocos2dx_gamecore_FmodexManager_uploadOtherFile);
        tolua_function(tolua_S,"setUploadAddress",lua_cocos2dx_gamecore_FmodexManager_setUploadAddress);
        tolua_function(tolua_S,"downloadOtherFile",lua_cocos2dx_gamecore_FmodexManager_downloadOtherFile);
        tolua_function(tolua_S,"downloadFile",lua_cocos2dx_gamecore_FmodexManager_downloadFile);
        tolua_function(tolua_S,"downloadApkFile",lua_cocos2dx_gamecore_FmodexManager_downloadApkFile);
        tolua_function(tolua_S,"downloadRes",lua_cocos2dx_gamecore_FmodexManager_downloadRes);
        tolua_function(tolua_S,"setDownloadAddress",lua_cocos2dx_gamecore_FmodexManager_setDownloadAddress);
        tolua_function(tolua_S,"getInstance", lua_cocos2dx_gamecore_FmodexManager_getInstance);
    tolua_endmodule(tolua_S);
    std::string typeName = typeid(cocos2d::FmodexManager).name();
    g_luaType[typeName] = "cc.FmodexManager";
    g_typeCast["FmodexManager"] = "cc.FmodexManager";
    return 1;
}

int lua_cocos2dx_gamecore_SkeletonCache_checkPrefixIsExistence(lua_State* tolua_S)
{
    int argc = 0;
    cocos2d::SkeletonCache* cobj = nullptr;
    bool ok  = true;

#if COCOS2D_DEBUG >= 1
    tolua_Error tolua_err;
#endif


#if COCOS2D_DEBUG >= 1
    if (!tolua_isusertype(tolua_S,1,"cc.SkeletonCache",0,&tolua_err)) goto tolua_lerror;
#endif

    cobj = (cocos2d::SkeletonCache*)tolua_tousertype(tolua_S,1,0);

#if COCOS2D_DEBUG >= 1
    if (!cobj) 
    {
        tolua_error(tolua_S,"invalid 'cobj' in function 'lua_cocos2dx_gamecore_SkeletonCache_checkPrefixIsExistence'", nullptr);
        return 0;
    }
#endif

    argc = lua_gettop(tolua_S)-1;
    if (argc == 1) 
    {
        std::string arg0;

        ok &= luaval_to_std_string(tolua_S, 2,&arg0, "cc.SkeletonCache:checkPrefixIsExistence");
        if(!ok)
        {
            tolua_error(tolua_S,"invalid arguments in function 'lua_cocos2dx_gamecore_SkeletonCache_checkPrefixIsExistence'", nullptr);
            return 0;
        }
        bool ret = cobj->checkPrefixIsExistence(arg0);
        tolua_pushboolean(tolua_S,(bool)ret);
        return 1;
    }
    luaL_error(tolua_S, "%s has wrong number of arguments: %d, was expecting %d \n", "cc.SkeletonCache:checkPrefixIsExistence",argc, 1);
    return 0;

#if COCOS2D_DEBUG >= 1
    tolua_lerror:
    tolua_error(tolua_S,"#ferror in function 'lua_cocos2dx_gamecore_SkeletonCache_checkPrefixIsExistence'.",&tolua_err);
#endif

    return 0;
}
int lua_cocos2dx_gamecore_SkeletonCache_disposeAllCache(lua_State* tolua_S)
{
    int argc = 0;
    cocos2d::SkeletonCache* cobj = nullptr;
    bool ok  = true;

#if COCOS2D_DEBUG >= 1
    tolua_Error tolua_err;
#endif


#if COCOS2D_DEBUG >= 1
    if (!tolua_isusertype(tolua_S,1,"cc.SkeletonCache",0,&tolua_err)) goto tolua_lerror;
#endif

    cobj = (cocos2d::SkeletonCache*)tolua_tousertype(tolua_S,1,0);

#if COCOS2D_DEBUG >= 1
    if (!cobj) 
    {
        tolua_error(tolua_S,"invalid 'cobj' in function 'lua_cocos2dx_gamecore_SkeletonCache_disposeAllCache'", nullptr);
        return 0;
    }
#endif

    argc = lua_gettop(tolua_S)-1;
    if (argc == 0) 
    {
        if(!ok)
        {
            tolua_error(tolua_S,"invalid arguments in function 'lua_cocos2dx_gamecore_SkeletonCache_disposeAllCache'", nullptr);
            return 0;
        }
        cobj->disposeAllCache();
        lua_settop(tolua_S, 1);
        return 1;
    }
    luaL_error(tolua_S, "%s has wrong number of arguments: %d, was expecting %d \n", "cc.SkeletonCache:disposeAllCache",argc, 0);
    return 0;

#if COCOS2D_DEBUG >= 1
    tolua_lerror:
    tolua_error(tolua_S,"#ferror in function 'lua_cocos2dx_gamecore_SkeletonCache_disposeAllCache'.",&tolua_err);
#endif

    return 0;
}
int lua_cocos2dx_gamecore_SkeletonCache_getCacheData(lua_State* tolua_S)
{
    int argc = 0;
    cocos2d::SkeletonCache* cobj = nullptr;
    bool ok  = true;

#if COCOS2D_DEBUG >= 1
    tolua_Error tolua_err;
#endif


#if COCOS2D_DEBUG >= 1
    if (!tolua_isusertype(tolua_S,1,"cc.SkeletonCache",0,&tolua_err)) goto tolua_lerror;
#endif

    cobj = (cocos2d::SkeletonCache*)tolua_tousertype(tolua_S,1,0);

#if COCOS2D_DEBUG >= 1
    if (!cobj) 
    {
        tolua_error(tolua_S,"invalid 'cobj' in function 'lua_cocos2dx_gamecore_SkeletonCache_getCacheData'", nullptr);
        return 0;
    }
#endif

    argc = lua_gettop(tolua_S)-1;
    if (argc == 1) 
    {
        std::string arg0;

        ok &= luaval_to_std_string(tolua_S, 2,&arg0, "cc.SkeletonCache:getCacheData");
        if(!ok)
        {
            tolua_error(tolua_S,"invalid arguments in function 'lua_cocos2dx_gamecore_SkeletonCache_getCacheData'", nullptr);
            return 0;
        }
        cocos2d::CacheData* ret = cobj->getCacheData(arg0);
        #pragma warning NO CONVERSION FROM NATIVE FOR CacheData*;
        return 1;
    }
    luaL_error(tolua_S, "%s has wrong number of arguments: %d, was expecting %d \n", "cc.SkeletonCache:getCacheData",argc, 1);
    return 0;

#if COCOS2D_DEBUG >= 1
    tolua_lerror:
    tolua_error(tolua_S,"#ferror in function 'lua_cocos2dx_gamecore_SkeletonCache_getCacheData'.",&tolua_err);
#endif

    return 0;
}
int lua_cocos2dx_gamecore_SkeletonCache_getInstance(lua_State* tolua_S)
{
    int argc = 0;
    bool ok  = true;

#if COCOS2D_DEBUG >= 1
    tolua_Error tolua_err;
#endif

#if COCOS2D_DEBUG >= 1
    if (!tolua_isusertable(tolua_S,1,"cc.SkeletonCache",0,&tolua_err)) goto tolua_lerror;
#endif

    argc = lua_gettop(tolua_S) - 1;

    if (argc == 0)
    {
        if(!ok)
        {
            tolua_error(tolua_S,"invalid arguments in function 'lua_cocos2dx_gamecore_SkeletonCache_getInstance'", nullptr);
            return 0;
        }
        cocos2d::SkeletonCache* ret = cocos2d::SkeletonCache::getInstance();
        object_to_luaval<cocos2d::SkeletonCache>(tolua_S, "cc.SkeletonCache",(cocos2d::SkeletonCache*)ret);
        return 1;
    }
    luaL_error(tolua_S, "%s has wrong number of arguments: %d, was expecting %d\n ", "cc.SkeletonCache:getInstance",argc, 0);
    return 0;
#if COCOS2D_DEBUG >= 1
    tolua_lerror:
    tolua_error(tolua_S,"#ferror in function 'lua_cocos2dx_gamecore_SkeletonCache_getInstance'.",&tolua_err);
#endif
    return 0;
}
int lua_cocos2dx_gamecore_SkeletonCache_constructor(lua_State* tolua_S)
{
    int argc = 0;
    cocos2d::SkeletonCache* cobj = nullptr;
    bool ok  = true;

#if COCOS2D_DEBUG >= 1
    tolua_Error tolua_err;
#endif



    argc = lua_gettop(tolua_S)-1;
    if (argc == 0) 
    {
        if(!ok)
        {
            tolua_error(tolua_S,"invalid arguments in function 'lua_cocos2dx_gamecore_SkeletonCache_constructor'", nullptr);
            return 0;
        }
        cobj = new cocos2d::SkeletonCache();
        cobj->autorelease();
        int ID =  (int)cobj->_ID ;
        int* luaID =  &cobj->_luaID ;
        toluafix_pushusertype_ccobject(tolua_S, ID, luaID, (void*)cobj,"cc.SkeletonCache");
        return 1;
    }
    luaL_error(tolua_S, "%s has wrong number of arguments: %d, was expecting %d \n", "cc.SkeletonCache:SkeletonCache",argc, 0);
    return 0;

#if COCOS2D_DEBUG >= 1
    tolua_error(tolua_S,"#ferror in function 'lua_cocos2dx_gamecore_SkeletonCache_constructor'.",&tolua_err);
#endif

    return 0;
}

static int lua_cocos2dx_gamecore_SkeletonCache_finalize(lua_State* tolua_S)
{
    printf("luabindings: finalizing LUA object (SkeletonCache)");
    return 0;
}

int lua_register_cocos2dx_gamecore_SkeletonCache(lua_State* tolua_S)
{
    tolua_usertype(tolua_S,"cc.SkeletonCache");
    tolua_cclass(tolua_S,"SkeletonCache","cc.SkeletonCache","cc.Ref",nullptr);

    tolua_beginmodule(tolua_S,"SkeletonCache");
        tolua_function(tolua_S,"new",lua_cocos2dx_gamecore_SkeletonCache_constructor);
        tolua_function(tolua_S,"isPrefixExist",lua_cocos2dx_gamecore_SkeletonCache_checkPrefixIsExistence);
        tolua_function(tolua_S,"disposeAllCache",lua_cocos2dx_gamecore_SkeletonCache_disposeAllCache);
        tolua_function(tolua_S,"getCacheData",lua_cocos2dx_gamecore_SkeletonCache_getCacheData);
        tolua_function(tolua_S,"getInstance", lua_cocos2dx_gamecore_SkeletonCache_getInstance);
    tolua_endmodule(tolua_S);
    std::string typeName = typeid(cocos2d::SkeletonCache).name();
    g_luaType[typeName] = "cc.SkeletonCache";
    g_typeCast["SkeletonCache"] = "cc.SkeletonCache";
    return 1;
}

int lua_cocos2dx_gamecore_CCGameDownload_download(lua_State* tolua_S)
{
    int argc = 0;
    cocos2d::CCGameDownload* cobj = nullptr;
    bool ok  = true;

#if COCOS2D_DEBUG >= 1
    tolua_Error tolua_err;
#endif


#if COCOS2D_DEBUG >= 1
    if (!tolua_isusertype(tolua_S,1,"cc.CCGameDownload",0,&tolua_err)) goto tolua_lerror;
#endif

    cobj = (cocos2d::CCGameDownload*)tolua_tousertype(tolua_S,1,0);

#if COCOS2D_DEBUG >= 1
    if (!cobj) 
    {
        tolua_error(tolua_S,"invalid 'cobj' in function 'lua_cocos2dx_gamecore_CCGameDownload_download'", nullptr);
        return 0;
    }
#endif

    argc = lua_gettop(tolua_S)-1;
    if (argc == 3) 
    {
        std::string arg0;
        std::string arg1;
        std::string arg2;

        ok &= luaval_to_std_string(tolua_S, 2,&arg0, "cc.CCGameDownload:download");

        ok &= luaval_to_std_string(tolua_S, 3,&arg1, "cc.CCGameDownload:download");

        ok &= luaval_to_std_string(tolua_S, 4,&arg2, "cc.CCGameDownload:download");
        if(!ok)
        {
            tolua_error(tolua_S,"invalid arguments in function 'lua_cocos2dx_gamecore_CCGameDownload_download'", nullptr);
            return 0;
        }
        cobj->download(arg0, arg1, arg2);
        lua_settop(tolua_S, 1);
        return 1;
    }
    luaL_error(tolua_S, "%s has wrong number of arguments: %d, was expecting %d \n", "cc.CCGameDownload:download",argc, 3);
    return 0;

#if COCOS2D_DEBUG >= 1
    tolua_lerror:
    tolua_error(tolua_S,"#ferror in function 'lua_cocos2dx_gamecore_CCGameDownload_download'.",&tolua_err);
#endif

    return 0;
}
int lua_cocos2dx_gamecore_CCGameDownload_stopThread(lua_State* tolua_S)
{
    int argc = 0;
    cocos2d::CCGameDownload* cobj = nullptr;
    bool ok  = true;

#if COCOS2D_DEBUG >= 1
    tolua_Error tolua_err;
#endif


#if COCOS2D_DEBUG >= 1
    if (!tolua_isusertype(tolua_S,1,"cc.CCGameDownload",0,&tolua_err)) goto tolua_lerror;
#endif

    cobj = (cocos2d::CCGameDownload*)tolua_tousertype(tolua_S,1,0);

#if COCOS2D_DEBUG >= 1
    if (!cobj) 
    {
        tolua_error(tolua_S,"invalid 'cobj' in function 'lua_cocos2dx_gamecore_CCGameDownload_stopThread'", nullptr);
        return 0;
    }
#endif

    argc = lua_gettop(tolua_S)-1;
    if (argc == 0) 
    {
        if(!ok)
        {
            tolua_error(tolua_S,"invalid arguments in function 'lua_cocos2dx_gamecore_CCGameDownload_stopThread'", nullptr);
            return 0;
        }
        cobj->stopThread();
        lua_settop(tolua_S, 1);
        return 1;
    }
    luaL_error(tolua_S, "%s has wrong number of arguments: %d, was expecting %d \n", "cc.CCGameDownload:stopThread",argc, 0);
    return 0;

#if COCOS2D_DEBUG >= 1
    tolua_lerror:
    tolua_error(tolua_S,"#ferror in function 'lua_cocos2dx_gamecore_CCGameDownload_stopThread'.",&tolua_err);
#endif

    return 0;
}
int lua_cocos2dx_gamecore_CCGameDownload_startThread(lua_State* tolua_S)
{
    int argc = 0;
    cocos2d::CCGameDownload* cobj = nullptr;
    bool ok  = true;

#if COCOS2D_DEBUG >= 1
    tolua_Error tolua_err;
#endif


#if COCOS2D_DEBUG >= 1
    if (!tolua_isusertype(tolua_S,1,"cc.CCGameDownload",0,&tolua_err)) goto tolua_lerror;
#endif

    cobj = (cocos2d::CCGameDownload*)tolua_tousertype(tolua_S,1,0);

#if COCOS2D_DEBUG >= 1
    if (!cobj) 
    {
        tolua_error(tolua_S,"invalid 'cobj' in function 'lua_cocos2dx_gamecore_CCGameDownload_startThread'", nullptr);
        return 0;
    }
#endif

    argc = lua_gettop(tolua_S)-1;
    if (argc == 1) 
    {
        int arg0;

        ok &= luaval_to_int32(tolua_S, 2,(int *)&arg0, "cc.CCGameDownload:startThread");
        if(!ok)
        {
            tolua_error(tolua_S,"invalid arguments in function 'lua_cocos2dx_gamecore_CCGameDownload_startThread'", nullptr);
            return 0;
        }
        cobj->startThread(arg0);
        lua_settop(tolua_S, 1);
        return 1;
    }
    luaL_error(tolua_S, "%s has wrong number of arguments: %d, was expecting %d \n", "cc.CCGameDownload:startThread",argc, 1);
    return 0;

#if COCOS2D_DEBUG >= 1
    tolua_lerror:
    tolua_error(tolua_S,"#ferror in function 'lua_cocos2dx_gamecore_CCGameDownload_startThread'.",&tolua_err);
#endif

    return 0;
}
int lua_cocos2dx_gamecore_CCGameDownload_getInstance(lua_State* tolua_S)
{
    int argc = 0;
    bool ok  = true;

#if COCOS2D_DEBUG >= 1
    tolua_Error tolua_err;
#endif

#if COCOS2D_DEBUG >= 1
    if (!tolua_isusertable(tolua_S,1,"cc.CCGameDownload",0,&tolua_err)) goto tolua_lerror;
#endif

    argc = lua_gettop(tolua_S) - 1;

    if (argc == 0)
    {
        if(!ok)
        {
            tolua_error(tolua_S,"invalid arguments in function 'lua_cocos2dx_gamecore_CCGameDownload_getInstance'", nullptr);
            return 0;
        }
        cocos2d::CCGameDownload* ret = cocos2d::CCGameDownload::getInstance();
        object_to_luaval<cocos2d::CCGameDownload>(tolua_S, "cc.CCGameDownload",(cocos2d::CCGameDownload*)ret);
        return 1;
    }
    luaL_error(tolua_S, "%s has wrong number of arguments: %d, was expecting %d\n ", "cc.CCGameDownload:getInstance",argc, 0);
    return 0;
#if COCOS2D_DEBUG >= 1
    tolua_lerror:
    tolua_error(tolua_S,"#ferror in function 'lua_cocos2dx_gamecore_CCGameDownload_getInstance'.",&tolua_err);
#endif
    return 0;
}
int lua_cocos2dx_gamecore_CCGameDownload_constructor(lua_State* tolua_S)
{
    int argc = 0;
    cocos2d::CCGameDownload* cobj = nullptr;
    bool ok  = true;

#if COCOS2D_DEBUG >= 1
    tolua_Error tolua_err;
#endif



    argc = lua_gettop(tolua_S)-1;
    if (argc == 0) 
    {
        if(!ok)
        {
            tolua_error(tolua_S,"invalid arguments in function 'lua_cocos2dx_gamecore_CCGameDownload_constructor'", nullptr);
            return 0;
        }
        cobj = new cocos2d::CCGameDownload();
        cobj->autorelease();
        int ID =  (int)cobj->_ID ;
        int* luaID =  &cobj->_luaID ;
        toluafix_pushusertype_ccobject(tolua_S, ID, luaID, (void*)cobj,"cc.CCGameDownload");
        return 1;
    }
    luaL_error(tolua_S, "%s has wrong number of arguments: %d, was expecting %d \n", "cc.CCGameDownload:CCGameDownload",argc, 0);
    return 0;

#if COCOS2D_DEBUG >= 1
    tolua_error(tolua_S,"#ferror in function 'lua_cocos2dx_gamecore_CCGameDownload_constructor'.",&tolua_err);
#endif

    return 0;
}

static int lua_cocos2dx_gamecore_CCGameDownload_finalize(lua_State* tolua_S)
{
    printf("luabindings: finalizing LUA object (CCGameDownload)");
    return 0;
}

int lua_register_cocos2dx_gamecore_CCGameDownload(lua_State* tolua_S)
{
    tolua_usertype(tolua_S,"cc.CCGameDownload");
    tolua_cclass(tolua_S,"CCGameDownload","cc.CCGameDownload","cc.Ref",nullptr);

    tolua_beginmodule(tolua_S,"CCGameDownload");
        tolua_function(tolua_S,"new",lua_cocos2dx_gamecore_CCGameDownload_constructor);
        tolua_function(tolua_S,"download",lua_cocos2dx_gamecore_CCGameDownload_download);
        tolua_function(tolua_S,"stopThread",lua_cocos2dx_gamecore_CCGameDownload_stopThread);
        tolua_function(tolua_S,"startThread",lua_cocos2dx_gamecore_CCGameDownload_startThread);
        tolua_function(tolua_S,"getInstance", lua_cocos2dx_gamecore_CCGameDownload_getInstance);
    tolua_endmodule(tolua_S);
    std::string typeName = typeid(cocos2d::CCGameDownload).name();
    g_luaType[typeName] = "cc.CCGameDownload";
    g_typeCast["CCGameDownload"] = "cc.CCGameDownload";
    return 1;
}
TOLUA_API int register_all_cocos2dx_gamecore(lua_State* tolua_S)
{
	tolua_open(tolua_S);
	
	tolua_module(tolua_S,"cc",0);
	tolua_beginmodule(tolua_S,"cc");

	lua_register_cocos2dx_gamecore_SmartSocket(tolua_S);
	lua_register_cocos2dx_gamecore_SkeletonCache(tolua_S);
	lua_register_cocos2dx_gamecore_CCGameLib(tolua_S);
	lua_register_cocos2dx_gamecore_GameDevice(tolua_S);
	lua_register_cocos2dx_gamecore_CCGameDownload(tolua_S);
	lua_register_cocos2dx_gamecore_FmodexManager(tolua_S);

	tolua_endmodule(tolua_S);
	return 1;
}

