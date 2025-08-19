#include "mac/FmodexManager.h"
#include "base/CCDirector.h"
#include "base/CCScheduler.h"
#include "platform/CCFileUtils.h"
#include "LuaHelper.h"


//upload file
#include "curl/curl.h"

//#include <stdio.h>
//#include <io.h>
//#include <fcntl.h>
//#include <sys/stat.h>
//#include "BladeMP3EncDLL.h"

#if (CC_TARGET_PLATFORM != CC_PLATFORM_WIN32) && (CC_TARGET_PLATFORM != CC_PLATFORM_WP8) && (CC_TARGET_PLATFORM != CC_PLATFORM_WINRT)
#include <sys/types.h>
#include <sys/stat.h>
#include <errno.h>
#include <dirent.h>
#endif


using namespace std;

NS_CC_BEGIN

// #define ERRCHECK(result) if (result != FMOD_OK){CCLOG("FMOD error! (%d) %s=====>[[%s]]", result, FMOD_ErrorString(result), __FUNCTION__);/*exit(-1);*/}


std::string getVoiceFullPath(std::string fileName)
{
	FileUtils *fileUtile=FileUtils::getInstance();
	std::string pathToSave=fileUtile->getWritablePath();
	pathToSave += "voice/";

#if (CC_TARGET_PLATFORM == CC_PLATFORM_WIN32)
	CreateDirectoryA(pathToSave.c_str(), nullptr);
#else
    DIR *pDir = NULL;
    //打开该路径
    pDir = opendir (pathToSave.c_str());
    if (! pDir)
    {
       //创建该路径
        mkdir(pathToSave.c_str(), S_IRWXU | S_IRWXG | S_IRWXO);
    }
#endif
	pathToSave+=fileName;

	return pathToSave;
}

std::string getAssetsFullPath(std::string fileName)
{
	FileUtils *fileUtile=FileUtils::getInstance();
	std::string pathToSave=fileUtile->getWritablePath();
	pathToSave += "assets/";

#if (CC_TARGET_PLATFORM == CC_PLATFORM_WIN32)
	CreateDirectoryA(pathToSave.c_str(), nullptr);
#else
    DIR *pDir = NULL;
    //打开该路径
    pDir = opendir (pathToSave.c_str());
    if (! pDir)
    {
       //创建该路径
        mkdir(pathToSave.c_str(), S_IRWXU | S_IRWXG | S_IRWXO);
    }
#endif
	pathToSave += "src/";
	#if (CC_TARGET_PLATFORM == CC_PLATFORM_WIN32)
	CreateDirectoryA(pathToSave.c_str(), nullptr);
#else
    //打开该路径
    pDir = opendir (pathToSave.c_str());
    if (! pDir)
    {
       //创建该路径
        mkdir(pathToSave.c_str(), S_IRWXU | S_IRWXG | S_IRWXO);
    }
#endif
	pathToSave+=fileName;

	return pathToSave;
}

std::string getApkFullPath(std::string fileName)
{
	FileUtils *fileUtile=FileUtils::getInstance();
	std::string pathToSave=fileUtile->getWritablePath();

#if (CC_TARGET_PLATFORM == CC_PLATFORM_WIN32)
	CreateDirectoryA(pathToSave.c_str(), nullptr);
#else
    DIR *pDir = NULL;
    //打开该路径
    pDir = opendir (pathToSave.c_str());
    if (! pDir)
    {
       //创建该路径
        mkdir(pathToSave.c_str(), S_IRWXU | S_IRWXG | S_IRWXO);
    }
#endif
	#if (CC_TARGET_PLATFORM == CC_PLATFORM_WIN32)
	CreateDirectoryA(pathToSave.c_str(), nullptr);
#else
    //打开该路径
    pDir = opendir (pathToSave.c_str());
    if (! pDir)
    {
       //创建该路径
        mkdir(pathToSave.c_str(), S_IRWXU | S_IRWXG | S_IRWXO);
    }
#endif
	pathToSave+=fileName;

	return pathToSave;
}

std::string getAssetsResPath(std::string fileName)
{
	FileUtils *fileUtile = FileUtils::getInstance();
	std::string pathToSave = fileUtile->getWritablePath();
	pathToSave += "assets/";

#if (CC_TARGET_PLATFORM == CC_PLATFORM_WIN32)
	CreateDirectoryA(pathToSave.c_str(), nullptr);
#else
	DIR *pDir = NULL;
	//打开该路径
	pDir = opendir(pathToSave.c_str());
	if (!pDir)
	{
		//创建该路径
		mkdir(pathToSave.c_str(), S_IRWXU | S_IRWXG | S_IRWXO);
	}
	else
	{
		closedir(pDir);
	}
#endif
	pathToSave += fileName;

	return pathToSave;
}

//#if defined(WIN32) || defined(__WATCOMC__) || defined(_WIN32) || defined(__WIN32__)
    #define __PACKED                         /* dummy */
//#else
//    #define __PACKED __attribute__((packed)) /* gcc packed */
//#endif


//std::function<void(int, std::string)> FmodexManager::m_voiceFunc = NULL;

FmodexManager * FmodexManager::getInstance()
{
	static FmodexManager* self;
	if(!self)
	{
		self = new (std::nothrow) FmodexManager;
	}
	return self;
}

FmodexManager::FmodexManager()
// :_isInit(false)
{


	CURLcode cURLcode;  
    cURLcode = curl_global_init(CURL_GLOBAL_SSL);      
    if(CURLE_OK != cURLcode)      
    {      
        curl_global_cleanup();
    }

	// Director::getInstance()->getScheduler()->schedule(CC_SCHEDULE_SELECTOR(FmodexManager::update), this, 0, false);

	// _isInit = true;


	m_curlThread=new std::thread(&FmodexManager::executeCurlTask, this);;
	m_curl_quit = false;

}

FmodexManager::~FmodexManager()
{
	curl_global_cleanup();

}

void FmodexManager::destroyInstance()
{

}

/*
void FmodexManager::update(float t)
{
    
}

void FmodexManager::startRecord(std::string filename, int f_type)
{
   
}


void FmodexManager::stopRecord()
{

}

void FmodexManager::preloadSoundFile(std::string str)
{

}

void FmodexManager::releaseSound(std::string str)
{

	
}

void FmodexManager::playGameSound(std::string str)
{

	
}

void FmodexManager::pauseGameMusic(bool pause){
}

void FmodexManager::playGameMusic(std::string str, bool loop)
{

}

void FmodexManager::setGameSoundVolume(float v)
{
}

void FmodexManager::setRecordVolume(float v)
{
}

void FmodexManager::setMusicVolume(float v)
{
}

void FmodexManager::playSound(std::string str){
    
}
*/

static size_t write_data(uint8_t *dataBack, size_t size, size_t nmemb, void *user_p)      
{      
    //string szData = string((char*)dataBack); //返回的结果      
      
    return size * nmemb;      
}    

static size_t read_data(void *buffer, size_t size, size_t nmemb, void *user_p)
{
	//fread(buffer, size, nmemb, (FILE *)user_p);
	//return fread(buffer, size, nmemb, (FILE *)user_p);

	FILE *f = (FILE*)user_p;  
    size_t n;  
    if (ferror(f))  
		return CURL_READFUNC_ABORT;  
    n = fread(buffer, size, nmemb, f) * size;  
    return n; 
}

size_t discardfunc(void *ptr, size_t size, size_t nmemb, void *stream)  
{  
    return size * nmemb;   
} 

size_t downLoadPackage(void *ptr, size_t size, size_t nmemb, void *userdata)
{
    FILE *fp = (FILE*)userdata;
    size_t written = fwrite(ptr, size, nmemb, fp);
    return written;
	//return size * nmemb;
}
void FmodexManager::uploadFile(std::string str)
{
}
void FmodexManager::stopVoiceRecognition()
{
}
void FmodexManager::downloadRes(std::string addr, std::string str)
{
	stCurlTask *data = new stCurlTask;
	data->file_name = str;
	data->type = stCurlTask::eDownloadRes;
	data->address = addr;
	m_curlMutex.lock();
	m_taskQueue.push(data);
	m_curlMutex.unlock();
	m_sleepCondition.notify_one();
}

void FmodexManager::_downloadRes(std::string addr, std::string outFileName)
{
	std::string pathToSave = getAssetsResPath(outFileName);

	CURL *_curl;
	CURLcode cURLcode;

	_curl = curl_easy_init();
	if (!_curl)
	{
		return;
	}

	LuaHelper::getInstance()->addLuaFunc("print", 000, pathToSave.c_str());
	FILE *fp = fopen(pathToSave.c_str(), "wb");
	if (!fp)
	{
		return;
	}

	CURLcode res;
	std::string str = addr;
	curl_easy_setopt(_curl, CURLOPT_URL, str.c_str());
	curl_easy_setopt(_curl, CURLOPT_SSL_VERIFYPEER, 0L);
	curl_easy_setopt(_curl, CURLOPT_WRITEFUNCTION, downLoadPackage);
	curl_easy_setopt(_curl, CURLOPT_WRITEDATA, fp);
	curl_easy_setopt(_curl, CURLOPT_TIMEOUT, 60);//超时时间10秒
	curl_easy_setopt(_curl, CURLOPT_NOPROGRESS, true);
	curl_easy_setopt(_curl, CURLOPT_NOSIGNAL, 1L);
	curl_easy_setopt(_curl, CURLOPT_CONNECTTIMEOUT, 8L);
	curl_easy_setopt(_curl, CURLOPT_LOW_SPEED_LIMIT, 1L);
	curl_easy_setopt(_curl, CURLOPT_LOW_SPEED_TIME, 5L);
	curl_easy_setopt(_curl, CURLOPT_FOLLOWLOCATION, 1);
	curl_easy_setopt(_curl, CURLOPT_FORBID_REUSE, 1);
	res = curl_easy_perform(_curl);
	fclose(fp);
	curl_easy_cleanup(_curl);
	LuaHelper::getInstance()->addLuaFunc("OnFileDownloadRes", res, outFileName);
}

void FmodexManager::downloadFile(std::string str)
{
	stCurlTask *data= new stCurlTask;
	data->file_name = str;
	data->type = stCurlTask::eDownload;
	data->address = _downAddress;
	m_curlMutex.lock();
	m_taskQueue.push(data);
	m_curlMutex.unlock();
	m_sleepCondition.notify_one();
}

void FmodexManager::downloadOtherFile(std::string str, std::string str2)
{
	stCurlTask *data= new stCurlTask;
	data->file_name = str2;
	data->type = stCurlTask::eDownloadOther;
	data->address = str;
	m_curlMutex.lock();
	m_taskQueue.push(data);
	m_curlMutex.unlock();
	m_sleepCondition.notify_one();
}

void FmodexManager::downloadApkFile(std::string str, std::string str2)
{
	stCurlTask *data= new stCurlTask;
	data->file_name = str2;
	data->type = stCurlTask::eDownloadApk;
	data->address = str;
	m_curlMutex.lock();
	m_taskQueue.push(data);
	m_curlMutex.unlock();
	m_sleepCondition.notify_one();
}


void FmodexManager::uploadOtherFile(std::string str, std::string str2)
{
	stCurlTask *data= new stCurlTask;
	data->file_name = str2;
	data->type = stCurlTask::eUploadOther;
	data->address = str;
	m_curlMutex.lock();
	m_taskQueue.push(data);
	m_curlMutex.unlock();
	m_sleepCondition.notify_one();
}

void FmodexManager::executeCurlTask()
{
	
	stCurlTask* data = NULL;
	while(true)
	{
		m_curlMutex.lock(); // get async struct from queue
		std::queue<stCurlTask *> *pQueue = &m_taskQueue;
		if (pQueue->empty())
		{
			//_state = LoadingState::finish;
			m_curlMutex.unlock();
			//if (m_curl_quit)
			{
				//break;
			}
			//else
			{
				std::unique_lock<std::mutex> lk(m_sleepMutex);
				m_sleepCondition.wait(lk);
				continue;
			}
		}
		else
		{
			data = pQueue->front();
			//CCLOG("pop==============>%s", data->json_path.c_str());
			pQueue->pop();
			m_curlMutex.unlock();
		}
		if(data->type == stCurlTask::eDownload)
		{
			_downloadFile(data->address, data->file_name);
		}
		else if(data->type == stCurlTask::eDownloadOther)
		{
			_downloadOtherFile(data->address, data->file_name);
		}
		else if(data->type == stCurlTask::eDownloadRes)
		{
			_downloadRes(data->address, data->file_name);
		}
		else if(data->type == stCurlTask::eDownloadApk)
		{
			_downloadApkFile(data->address, data->file_name);
		}
		else 
		{
			_uploadOtherFile(data->address, data->file_name);
		}

		CC_SAFE_DELETE(data);
	}

}

void FmodexManager::_uploadOtherFile(std::string addr, std::string str)
{
    CURLcode cURLcode;      
    CURL *cURL;      
	if(!FileUtils::getInstance()->isFileExist(str))
	{
		CCLOG("ERROR: FILE %s not found!", str.c_str());
		return;
	}
          
    cURL = curl_easy_init();      
    if(!cURL)      
    {      
        curl_easy_cleanup(cURL);      
        curl_global_cleanup();      
        return ;      
    }      
    curl_httppost *post = NULL;
    curl_httppost *last = NULL;     
	//CCLOG("addr=====>%s", addr.c_str());
	//CCLOG("file=====>%s", str.c_str());

	FILE* fp = fopen(str.c_str(), "rb");
	if (! fp)
    {
        //Director::getInstance()->getScheduler()->performFunctionInCocosThread([&, this]{
        //    if (this->_delegate)
        //        this->_delegate->onError(ErrorCode::CREATE_FILE);
        //});
        CCLOG("can not create file %s", str.c_str());
        return;
    }
	fseek(fp, 0, SEEK_END);
	int fileSize = (int)ftell(fp);
	CCLOG("upload file size==>%d", fileSize);
	rewind(fp);
      
	std::string upPath = addr;
    curl_easy_setopt(cURL, CURLOPT_URL, upPath.c_str());  
    curl_easy_setopt(cURL, CURLOPT_TIMEOUT,5);//超时时间10秒      

	curl_easy_setopt(cURL, CURLOPT_PUT, 1L);
	curl_easy_setopt(cURL, CURLOPT_READFUNCTION, read_data);
	curl_easy_setopt(cURL, CURLOPT_READDATA, fp);
	curl_easy_setopt(cURL, CURLOPT_WRITEFUNCTION, discardfunc);
	curl_easy_setopt(cURL, CURLOPT_INFILESIZE, (curl_off_t)fileSize);

	CURLcode res;
	for(int i=0;i<NETWORK_RETRY_TIMES;i++)
	{
		res = curl_easy_perform(cURL);  
		CCLOG("upload file===>%s,[[%d]]", (addr+str).c_str(), res);
		if(res == CURLE_OK)
		{
			break;
		}
	}
	if(res != CURLE_OK)
	{
		CCLOG("error when upload file===>%s!!!!!!!!!!!!!!!!!!!!!", str.c_str());
	}
          
    curl_easy_cleanup(cURL);   
	fclose(fp);

	LuaHelper::getInstance()->addLuaFunc("OnFileUploadResult", res, str);

}

void FmodexManager::_downloadOtherFile(std::string addr, std::string outFileName)
{
	std::string pathToSave = getAssetsFullPath(outFileName);

	CURL *_curl;         
	CURLcode cURLcode;    

    //cURLcode = curl_global_init(CURL_GLOBAL_SSL);      
    //if(CURLE_OK != cURLcode)      
    //{      
    //    curl_global_cleanup();      
    //    return ;      
    //}      
          
    _curl = curl_easy_init();      
    if(!_curl)      
    {      
        curl_easy_cleanup(_curl);      
        curl_global_cleanup();      
        return ;      
    }   


    FILE *fp = fopen(pathToSave.c_str(), "wb");
    if (! fp)
    {
        //Director::getInstance()->getScheduler()->performFunctionInCocosThread([&, this]{
        //    if (this->_delegate)
        //        this->_delegate->onError(ErrorCode::CREATE_FILE);
        //});
        CCLOG("can not create file %s", pathToSave.c_str());
        return;
    }
    
    // Download pacakge
    CURLcode res;

	std::string str = addr;
	//CCLOG("ad====>%s", str.c_str());
    curl_easy_setopt(_curl, CURLOPT_URL, str.c_str());
	curl_easy_setopt(_curl, CURLOPT_SSL_VERIFYPEER, 0L);
    curl_easy_setopt(_curl, CURLOPT_WRITEFUNCTION, downLoadPackage);
    curl_easy_setopt(_curl, CURLOPT_WRITEDATA, fp);
	curl_easy_setopt(_curl, CURLOPT_TIMEOUT,5);//超时时间10秒
    //curl_easy_setopt(_curl, CURLOPT_NOPROGRESS, false);
	//curl_easy_setopt(_curl, CURLOPT_PROGRESSFUNCTION, FmodexManagerProgressFunc);
	//curl_easy_setopt(_curl, CURLOPT_PROGRESSDATA, this);
    curl_easy_setopt(_curl, CURLOPT_NOSIGNAL, 1L);
	//curl_easy_setopt(_curl, CURLOPT_TIMEOUT,10);
    curl_easy_setopt(_curl, CURLOPT_LOW_SPEED_LIMIT, 1L);
    curl_easy_setopt(_curl, CURLOPT_LOW_SPEED_TIME, 5L);
    curl_easy_setopt(_curl, CURLOPT_FOLLOWLOCATION, 1);
	// curl_easy_setopt(_curl, CURLOPT_VERBOSE, 1L);


	for(int i=0;i<NETWORK_RETRY_TIMES;i++)
	{
		res = curl_easy_perform(_curl);  
		CCLOG("download file===>%s,[[%d == %d]]", (str).c_str(), res, CURLE_OK);
		if(res == CURLE_OK)
		{
			break;
		}
	}
	if(res != CURLE_OK)
	{
		CCLOG("error when download file===>%s!!!!!!!!!!!!!!!!!!!!!", str.c_str());
	}

	curl_easy_cleanup(_curl);
	fclose(fp);

	LuaHelper::getInstance()->addLuaFunc("OnFileDownloadResult", res, outFileName);
}

int downLoadApkProgressFunc(void *ptr, double totalToDownload, double nowDownloaded, double totalToUpLoad, double nowUpLoaded)
{
    static int percent = 0;
    int tmp = (int)(nowDownloaded / totalToDownload * 100);

    if (percent != tmp)
    {
        percent = tmp;
		char msg[256] = {0};
		sprintf(msg, "%.f", totalToDownload/1000);
		string str(msg);
        Director::getInstance()->getScheduler()->performFunctionInCocosThread([=]{
			LuaHelper::getInstance()->addLuaFunc("downLoadApkProcess", percent, str);
        });
        
        CCLOG("downloading... %d%%,sum:%s", percent, msg);
    }
    
    return 0;
}

void FmodexManager::_downloadApkFile(std::string addr, std::string outFileName)
{
	std::string pathToSave = getApkFullPath(outFileName);

	CURL *_curl;         
	CURLcode cURLcode;    

    //cURLcode = curl_global_init(CURL_GLOBAL_SSL);      
    //if(CURLE_OK != cURLcode)      
    //{      
    //    curl_global_cleanup();      
    //    return ;      
    //}      
          
    _curl = curl_easy_init();      
    if(!_curl)      
    {      
        curl_easy_cleanup(_curl);      
        curl_global_cleanup();      
        return ;      
    }   


    FILE *fp = fopen(pathToSave.c_str(), "wb");
    if (! fp)
    {
        //Director::getInstance()->getScheduler()->performFunctionInCocosThread([&, this]{
        //    if (this->_delegate)
        //        this->_delegate->onError(ErrorCode::CREATE_FILE);
        //});
        CCLOG("can not create file %s", pathToSave.c_str());
        return;
    }
    
    // Download pacakge
    CURLcode res;

	std::string str = addr;
	//CCLOG("ad====>%s", str.c_str());
    curl_easy_setopt(_curl, CURLOPT_URL, str.c_str());
	curl_easy_setopt(_curl, CURLOPT_SSL_VERIFYPEER, 0L);
    curl_easy_setopt(_curl, CURLOPT_WRITEFUNCTION, downLoadPackage);
    curl_easy_setopt(_curl, CURLOPT_WRITEDATA, fp);
	curl_easy_setopt(_curl, CURLOPT_TIMEOUT,5);//超时时间10秒
    curl_easy_setopt(_curl, CURLOPT_NOPROGRESS, false);
	curl_easy_setopt(_curl, CURLOPT_PROGRESSFUNCTION, downLoadApkProgressFunc);
	//curl_easy_setopt(_curl, CURLOPT_PROGRESSDATA, this);
    curl_easy_setopt(_curl, CURLOPT_NOSIGNAL, 1L);
	//curl_easy_setopt(_curl, CURLOPT_TIMEOUT,10);
    curl_easy_setopt(_curl, CURLOPT_LOW_SPEED_LIMIT, 1L);
    curl_easy_setopt(_curl, CURLOPT_LOW_SPEED_TIME, 5L);
    curl_easy_setopt(_curl, CURLOPT_FOLLOWLOCATION, 1);
	// curl_easy_setopt(_curl, CURLOPT_VERBOSE, 1L);


	for(int i=0;i<NETWORK_RETRY_TIMES;i++)
	{
		res = curl_easy_perform(_curl);  
		CCLOG("download file===>%s,[[%d == %d]]", (str).c_str(), res, CURLE_OK);
		if(res == CURLE_OK)
		{
			break;
		}
	}
	if(res != CURLE_OK)
	{
		CCLOG("error when download file===>%s!!!!!!!!!!!!!!!!!!!!!", str.c_str());
	}

	curl_easy_cleanup(_curl);
	fclose(fp);

	LuaHelper::getInstance()->addLuaFunc("OnFileDownloadResult", res, outFileName);
}

void FmodexManager::_downloadFile(std::string addr, std::string outFileName)
{
	std::string filePath = getVoiceFullPath(outFileName);
	if(FileUtils::getInstance()->isFileExist(filePath))
		return;

	CURL *_curl;         
	CURLcode cURLcode;    

    //cURLcode = curl_global_init(CURL_GLOBAL_SSL);      
    //if(CURLE_OK != cURLcode)      
    //{      
    //    curl_global_cleanup();      
    //    return ;      
    //}      
          
    _curl = curl_easy_init();      
    if(!_curl)      
    {      
        curl_easy_cleanup(_curl);      
        curl_global_cleanup();      
        return ;      
    }   


    FILE *fp = fopen(filePath.c_str(), "wb");
    if (! fp)
    {
        //Director::getInstance()->getScheduler()->performFunctionInCocosThread([&, this]{
        //    if (this->_delegate)
        //        this->_delegate->onError(ErrorCode::CREATE_FILE);
        //});
        CCLOG("can not create file %s", outFileName.c_str());
        return;
    }
    
    // Download pacakge
    CURLcode res;

	std::string str = addr+outFileName;
	//CCLOG("ad====>%s", str.c_str());
    curl_easy_setopt(_curl, CURLOPT_URL, str.c_str());
	curl_easy_setopt(_curl, CURLOPT_SSL_VERIFYPEER, 0L);
    curl_easy_setopt(_curl, CURLOPT_WRITEFUNCTION, downLoadPackage);
    curl_easy_setopt(_curl, CURLOPT_WRITEDATA, fp);
	curl_easy_setopt(_curl, CURLOPT_TIMEOUT,5);//超时时间10秒
    //curl_easy_setopt(_curl, CURLOPT_NOPROGRESS, false);
	//curl_easy_setopt(_curl, CURLOPT_PROGRESSFUNCTION, FmodexManagerProgressFunc);
	//curl_easy_setopt(_curl, CURLOPT_PROGRESSDATA, this);
    curl_easy_setopt(_curl, CURLOPT_NOSIGNAL, 1L);
	//curl_easy_setopt(_curl, CURLOPT_TIMEOUT,10);
    curl_easy_setopt(_curl, CURLOPT_LOW_SPEED_LIMIT, 1L);
    curl_easy_setopt(_curl, CURLOPT_LOW_SPEED_TIME, 5L);
    curl_easy_setopt(_curl, CURLOPT_FOLLOWLOCATION, 1);
	// curl_easy_setopt(_curl, CURLOPT_VERBOSE, 1L);


	for(int i=0;i<NETWORK_RETRY_TIMES;i++)
	{
		res = curl_easy_perform(_curl);  
		CCLOG("download file===>%s,[[%d == %d]]", (str).c_str(), res, CURLE_OK);
		if(res == CURLE_OK)
		{
			break;
		}
	}
	if(res != CURLE_OK)
	{
		Director::getInstance()->getScheduler()->performFunctionInCocosThread([=]{
			FileUtils::getInstance()->removeFile(filePath);
		});
		CCLOG("error when download file===>%s!!!!!!!!!!!!!!!!!!!!!", str.c_str());
	}

	curl_easy_cleanup(_curl);
	fclose(fp);

	LuaHelper::getInstance()->addLuaFunc("OnVoiceDownloadResult", res, outFileName);
}

void FmodexManager::setUploadAddress(std::string str)
{
	_upAddress = str;
}

void FmodexManager::setDownloadAddress(std::string str)
{
	_downAddress = str;
}


NS_CC_END
