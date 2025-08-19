/**----------------------------------------------------+
 *  * 下载相关管理进程
 *  * @author whjing2011@gmail.com
 *  +-----------------------------------------------------*/ 
#include "ccapi/CCGameDownload.h"
#include "curl/curl.h"
#include "platform/CCFileUtils.h"

NS_CC_BEGIN

static CCGameDownload* instance = 0;

CCGameDownload::CCGameDownload()
{
}

CCGameDownload::~CCGameDownload()
{
    delete instance;
    instance = 0;
}

CCGameDownload* CCGameDownload::getInstance()
{
    if(instance == 0){
        instance = new CCGameDownload();
    }
    return instance;
}

void CCGameDownload::startThread(int num){
    m_finished = false;
    for(int i=0; i<num; i++){
        new std::thread(&CCGameDownload::_executeTask, this, i);
    }
}

void CCGameDownload::stopThread(){
    m_finished = true;
    m_sleepCondition.notify_all();
}

std::string getFullPath(std::string path){
    if (path.size() && path[0] != '/'){
        path = FileUtils::getInstance()->getWritablePath() + path;
    }
    FileUtils::getInstance()->createDirectory(path.substr(0, path.find_last_of("/")).c_str());
    return path;
}

size_t downloadWriteFun(void *ptr, size_t size, size_t nmemb, void *userdata)
{
    FILE *fp = (FILE*)userdata;
    size_t written = fwrite(ptr, size, nmemb, fp);
    return written;
	//return size * nmemb;
}

int downloadProgressFunc(void *ptr, double totalToDownload, double nowDownloaded, double totalToUpLoad, double nowUpLoaded)
{
    if (nowDownloaded > 0)
    {
        const char* savepath = (const char *)ptr;
        std::string path(savepath);
        // int percent = (int)(nowDownloaded / totalToDownload * 100);
        LuaHelper::getInstance()->execLuaFunc("downloadProcess", nowDownloaded, path);
        // GAME_INFO("downloading...%s %lf %lf %d%%", savepath, nowDownloaded, totalToDownload, percent);
    }
    
    return 0;
}

void CCGameDownload::download(std::string url, std::string savepath, std::string callback){
    gameTask *data = new gameTask;
    data->url = url;
    data->savepath = savepath;
    data->callback = callback;
    m_mutex.lock();
    m_taskQueue.push(data);
    //GAME_INFO("add_download==>%d", m_taskQueue.size());
    m_mutex.unlock();
    m_sleepCondition.notify_one();
}

void CCGameDownload::_download(std::string url, std::string savepath, std::string callback)
{
    // GAME_INFO("download==%s savepath=%s", url.c_str(), savepath.c_str());

	CURL *_curl;
	CURLcode cURLcode;
	_curl = curl_easy_init();
	if (!_curl)
	{
        GAME_ERR("curl_init_fail===========%s", url.c_str());
        LuaHelper::getInstance()->execLuaFunc(callback, 998, savepath);
		return;
	}

	std::string pathToSave = getFullPath(savepath);
	FILE *fp = fopen(pathToSave.c_str(), "wb");
	if (!fp)
	{
        GAME_ERR("save_path_fail===========%s", pathToSave.c_str());
        LuaHelper::getInstance()->execLuaFunc(callback, 999, savepath);
		return;
	}
	CURLcode ret;
	curl_easy_setopt(_curl, CURLOPT_URL, url.c_str());
	curl_easy_setopt(_curl, CURLOPT_SSL_VERIFYPEER, 0L);
	curl_easy_setopt(_curl, CURLOPT_WRITEFUNCTION, downloadWriteFun);
	curl_easy_setopt(_curl, CURLOPT_WRITEDATA, fp);
	// curl_easy_setopt(_curl, CURLOPT_TIMEOUT, 60);//下载超时时间10秒.
	curl_easy_setopt(_curl, CURLOPT_NOPROGRESS, false);
    curl_easy_setopt(_curl, CURLOPT_PROGRESSFUNCTION, downloadProgressFunc);
    curl_easy_setopt(_curl, CURLOPT_PROGRESSDATA, savepath.c_str());
	curl_easy_setopt(_curl, CURLOPT_NOSIGNAL, 1L);
	curl_easy_setopt(_curl, CURLOPT_CONNECTTIMEOUT, 6L);
	curl_easy_setopt(_curl, CURLOPT_LOW_SPEED_LIMIT, 1L);
	curl_easy_setopt(_curl, CURLOPT_LOW_SPEED_TIME, 5L);
	curl_easy_setopt(_curl, CURLOPT_FOLLOWLOCATION, 1);
	// curl_easy_setopt(_curl, CURLOPT_FORBID_REUSE, 1);
	ret = curl_easy_perform(_curl);
	fclose(fp);
	curl_easy_cleanup(_curl);
    LuaHelper::getInstance()->execLuaFunc(callback, ret, savepath);
}

void CCGameDownload::_executeTask(int n)
{
    GAME_INFO("start_thread==>%d", n);
    gameTask* data = NULL;
    while(true){
        if(m_finished){ // 进程需要退出处理.
            break;
        }
        m_mutex.lock();
		std::queue<gameTask*> *pQueue = &m_taskQueue;
        if(pQueue->empty()){ // 没有东西 选休眠处理 等待唤醒处理.
            // GAME_DEBUG("sleep_download==>%d", n);
            m_mutex.unlock();
            std::unique_lock<std::mutex> lk(m_sleepMutex);
            m_sleepCondition.wait(lk);
            continue;
        } else {
            data = pQueue->front();
            pQueue->pop();
            m_mutex.unlock();
            //GAME_INFO("start_download==>%d", n);
            _download(data->url, data->savepath, data->callback);
            //GAME_INFO("end_download==>%d", n);
        }
    }
    GAME_INFO("stop_thread==>%d", n);
}

NS_CC_END
