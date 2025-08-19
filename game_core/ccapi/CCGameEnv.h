#ifndef CCGAMEENV_H
#define CCGAMEENV_H

#include "cocos2d.h"
#include <string.h>

class GameEnv 
{
    public :
        static GameEnv* getInstance();
        std::string getui_client_id;
};

#endif
