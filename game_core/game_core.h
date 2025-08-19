/**----------------------------------------------------+
* game_core对外头文件集合
* @author whjing2011@gmail.com
+-----------------------------------------------------*/
#ifndef __GAME_CORE_H_
#define __GAME_CORE_H_

#include "cocos2d.h"
#include <string>
#include "ccapi/CCGameEnv.h"
#include "ccapi/LuaHelper.h"
#include "ccapi/CCLuaEngineExt.h"
#include "time.h" 

#if !defined(COCOS2D_DEBUG) || COCOS2D_DEBUG == 0
#define GAME_DEBUG(format, ...)     do {} while (0) 
#else
#define GAME_DEBUG(format, ...)      cocos2d::log(format, ##__VA_ARGS__)
#endif // COCOS2D_DEBUG
#define GAME_INFO(format, ...)      cocos2d::log(format, ##__VA_ARGS__)
#define GAME_ERR(format, ...)      cocos2d::log(format, ##__VA_ARGS__)

#define GAME_T_INFO(format, ...)    cocos2d::log("%d == " format, time(NULL), ##__VA_ARGS__) 

#define GAME_NAME "yyxjl"
#define GAME_LOG_KEY "cmTc8^vv1k(,i2<}nc52-<#.lxz5>9m#2MMCYSD"

#endif
