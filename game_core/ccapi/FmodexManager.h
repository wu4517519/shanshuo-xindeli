#ifndef __FMODEX_MANAGER_H__
#define __FMODEX_MANAGER_H__

#include "game_core.h"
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
//extern "C"
//{
//#include "fmod.h"
//}
//#include "fmod.hpp"
//struct FMOD_SYSTEM;
//struct FMOD_SOUND;
//struct FMOD_CHANNEL;
/*
struct FMOD_CREATESOUNDEXINFO;
namespace FMOD
{
    class System;
    class Sound;
    class Channel;
}
*/
// #ifndef lame_global_flags
// struct lame_global_struct;
// typedef struct lame_global_struct lame_global_flags;
// #endif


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
    /*
	enum FmodexState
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

    /**
     * @js ctor
     */
    FmodexManager();
    /**
     * @js NA
     * @lua NA
     */
    virtual ~FmodexManager();

    /*
	void changeState(FmodexState state);
    */
private:

	void _processing();

    /*
	bool _startRecord();

	void _stopRecord();

	void _playSound();
    */

	void _downloadFile(std::string addr, std::string str);

	void _downloadOtherFile(std::string addr, std::string str);

	void _downloadApkFile(std::string addr, std::string str);

	void _downloadRes(std::string addr, std::string outFileName);

	void _uploadOtherFile(std::string addr, std::string str);

	// bool				_isInit;
   
    /*
    FMOD::System   *m_system;
    FMOD::Sound    *m_recordSound;
    FMOD::Sound     *m_musicSound;
    FMOD::Channel     *m_recordChannel;
    FMOD::Channel  *m_musicChannel;
    FMOD_CREATESOUNDEXINFO *m_exinfo;
    */

    /*
	time_t				m_record_start;
	bool				m_musicOn;
	int					m_playSoundCnt;
	std::string			m_playFileName;
    */
    
//	FMOD_SYSTEM           *_system;
//	FMOD_SOUND            *_sound;
//	FMOD_CHANNEL          *_channel;
//	FMOD_CHANNEL		*_loop_channel;
//	FMOD_CREATESOUNDEXINFO *_exinfo;
	//char				*_wavData;
	//char				*_currentWavPos;
    /*
	FILE                  *_record_fp;

	unsigned int		_lastRecordPos;
	unsigned int        _soundLength;
	unsigned int		_dataLength;

	FILE				*_mp3_fp;
	FILE				*_raw_fp;
	lame_global_flags*	_gfp;
	int					_bufferSize;
	//unsigned long		_numSamples;
	unsigned char*		_mp3Buffer;
	//short*				_wavBuffer;
	//std::string			_fileName;
    */

	std::string			_upAddress;
	std::string			_downAddress;

    /*
	unsigned char *		_music_file;
	ssize_t				_music_size;
	float				_record_volume;
	float				_sound_volume;
	float				_music_volume;

	int _playDriver, _recordDriver, _isRecording, _isPlaying, _file_type;
    */
	//unsigned int _recordPos, _recordLength;

	//void saveToMp3();

	// void initLame();

	void initCurl();

	bool _need_quit;

	
    /*
	FmodexState _state;

	struct stSoundData
	{
		stSoundData(unsigned char* f, FMOD::Sound* s)
		{
			file=f;
			sound=s;
		}
		unsigned char* file;
		FMOD::Sound* sound;
	};

	//stSoundData* _createSound(FMOD_MODE mode);

	std::map<std::string, stSoundData*> m_sound_map;
    */
};

// end of textures group
/// @}

NS_CC_END

#endif //__FMODEX_MANAGER_H__

