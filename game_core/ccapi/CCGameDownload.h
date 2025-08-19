/**----------------------------------------------------+
 *  * 下载相关管理进程
 *  * @author whjing2011@gmail.com
 *  +-----------------------------------------------------*/ 
#ifndef CCGAMEDOWNLOAD_h__
#define CCGAMEDOWNLOAD_h__

#include "game_core.h"
#include "scripting/lua-bindings/manual/CCLuaEngine.h"
#include "ccapi/CCGameEnv.h"

#include <vector>
#include <map>
#include <string>

extern "C"
{
#include "lua.h"
#include "lauxlib.h"
}

NS_CC_BEGIN
class CCGameDownload: public Ref 
{
    public:
        CCGameDownload();
        virtual ~CCGameDownload();
        static CCGameDownload* getInstance();
        void startThread(int num); // 启动进程.
        void stopThread();         // 关闭进程.
        void download(std::string url, std::string savepath, std::string callback);

    private:
        void _download(std::string url, std::string savepath, std::string callback);
        void _executeTask(int n);
        bool m_finished = false;

        struct gameTask{
            std::string url;
            std::string savepath;
            std::string callback;
        };
        std::queue<gameTask*> m_taskQueue;
        std::mutex m_mutex; // 任务锁.
        std::mutex m_sleepMutex; 
        std::condition_variable		m_sleepCondition;
};
NS_CC_END

#endif
