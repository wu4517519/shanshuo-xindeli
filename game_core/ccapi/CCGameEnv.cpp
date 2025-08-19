/**
 * 游戏环境变量缓存 方便交叉编译
 * @author whjing2012@gmail.com
 */
#include "CCGameEnv.h"

static GameEnv* instance = 0;

GameEnv* GameEnv::getInstance()
{
    if(instance == 0){
        instance = new GameEnv();
    }
    return instance;
}

