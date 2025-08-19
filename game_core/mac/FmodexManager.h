#ifndef __FMODEX_MANAGER_H__
#define __FMODEX_MANAGER_H__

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

#define MAX_RECORD_TIME 15
#define NETWORK_RETRY_TIMES 3

struct stCurlTask
{
	enum eTaskType
	{
		eUpload,
		eDownload,
		eDownloadOther,
		eDownloadApk,
		eUploadOther,
		eDownloadRes,
	};
	eTaskType type;
	std::string file_name;
	std::string address;
};


class CC_DLL FmodexManager : public Ref
{
    /*enum FmodexState
    {
        eSLEEP,
        eSTART_RECORD,
        eRECORDING,
        eSTOP_RECORD,
        ePLAY_SOUND,
    };
    */
    std::queue<stCurlTask*> m_taskQueue;
	void executeCurlTask();
	std::thread *m_curlThread;
	std::mutex m_curlMutex;
	std::mutex m_sleepMutex;
	bool m_curl_quit;
	std::condition_variable		m_sleepCondition;
public:
    /** Returns the shared instance of the cache */
    static FmodexManager * getInstance();

    /** purges the cache. It releases the retained instance.
     @since v0.99.0
     */
    static void destroyInstance();

    /*
	void startRecord(std::string str, int f_type);

	void stopRecord();

	void playSound(std::string str);

	void playGameSound(std::string str);

	void preloadSoundFile(std::string str);

	void releaseSound(std::string str);

	void playGameMusic(std::string str, bool loop=true);

	void pauseGameMusic(bool pause);

	void setMusicVolume(float v);

	void setGameSoundVolume(float v);

	void setRecordVolume(float v);
    */

	void uploadOtherFile(std::string addr, std::string str);

	void downloadFile(std::string str);

	void downloadOtherFile(std::string str, std::string str2);

	void downloadApkFile(std::string str, std::string str2);
	void downloadRes(std::string addr, std::string str);

	// void update(float t);

	void setUploadAddress(std::string str);

	void setDownloadAddress(std::string str);

	void stopVoiceRecognition();
	void uploadFile(std::string str);

    /**
     * @js ctor
     */
    FmodexManager();
    /**
     * @js NA
     * @lua NA
     */
    virtual ~FmodexManager();

	// void changeState(FmodexState state);
private:

	void _downloadFile(std::string addr, std::string str);

	void _downloadOtherFile(std::string addr, std::string str);

	void _downloadApkFile(std::string addr, std::string str);

	void _uploadOtherFile(std::string addr, std::string str);

	void _downloadRes(std::string addr, std::string outFileName);

	// bool				_isInit;

	std::string			_upAddress;
	std::string			_downAddress;

	void initCurl();

	bool _need_quit;

};

// end of textures group
/// @}

NS_CC_END

#endif //__FMODEX_MANAGER_H__

