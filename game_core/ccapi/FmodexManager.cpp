// #include "fmod.hpp"
// #include "fmod_errors.h"
#include "ccapi/FmodexManager.h"
#include "base/CCDirector.h"
#include "base/CCScheduler.h"
#include "platform/CCFileUtils.h"
#include "ccapi/LuaHelper.h"
#include "platform/CCPlatformMacros.h"


//upload file
#include "curl/curl.h"

//mp3 compress
// #include "lame.h"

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

// #if CC_TARGET_PLATFORM == CC_PLATFORM_IOS
// #include "fmodiphone.h"
// #endif



using namespace std;

NS_CC_BEGIN

// #define ERRCHECK(result) if (result != FMOD_OK){GAME_ERR("FMOD error! (%d) %s=====>[[%s]]", result, FMOD_ErrorString(result), __FUNCTION__);/*exit(-1);*/}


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
	pathToSave += "HASH/";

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
	std::string fullPath = FileUtils::getInstance()->fullPathForFilename(fileName);
	std::string hashPath = fileUtile->getdirpath();
	pathToSave += hashPath;
	const std::string preffixPath = pathToSave.substr(0, pathToSave.rfind('/') + 1);
#if (CC_TARGET_PLATFORM == CC_PLATFORM_WIN32)
	CreateDirectoryA(preffixPath.c_str(), nullptr);
#else
	//打开该路径
	pDir = opendir(preffixPath.c_str());
	if (!pDir)
	{
		//创建该路径
		mkdir(preffixPath.c_str(), S_IRWXU | S_IRWXG | S_IRWXO);
	}
#endif
	//CCLOGERROR("getAssetsFullPath pathToSave=================%s, hashPath------------------%s, preffixPath------------------------:%s", pathToSave.c_str(), hashPath.c_str(), preffixPath.c_str());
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
//     #define __PACKED                         /* dummy */
//#else
//    #define __PACKED __attribute__((packed)) /* gcc packed */
//#endif


// char* WriteWavHeader(FILE* fp, FMOD_SOUND *sound, int length)
// {
//     int             channels, bits;
//     float           rate;
// 
//     if (!sound)
//     {
// 		log("ERROR : sound data is NULL!");
//         return NULL;
//     }
// 	char* currentPos = NULL;
//     fseek(fp, 0, SEEK_SET);
// 
// 
//     FMOD_Sound_GetFormat  (sound, 0, 0, &channels, &bits);
//     FMOD_Sound_GetDefaults(sound, &rate, 0, 0, 0);
// 
//     #if defined(WIN32) || defined(_WIN64) || defined(__WATCOMC__) || defined(_WIN32) || defined(__WIN32__)
//     #pragma pack(1)
//     #endif
//         
//     /*
//         WAV Structures
//     */
//     typedef struct
//     {
// 	    signed char id[4];
// 	    int 		size;
//     } RiffChunk;
//     
//     struct
//     {
//         RiffChunk       chunk           __PACKED;
//         unsigned short	wFormatTag      __PACKED;    /* format type  */
//         unsigned short	nChannels       __PACKED;    /* number of channels (i.e. mono, stereo...)  */
//         unsigned int	nSamplesPerSec  __PACKED;    /* sample rate  */
//         unsigned int	nAvgBytesPerSec __PACKED;    /* for buffer estimation  */
//         unsigned short	nBlockAlign     __PACKED;    /* block size of data  */
//         unsigned short	wBitsPerSample  __PACKED;    /* number of bits per sample of mono data */
//     } FmtChunk  = { {{'f','m','t',' '}, sizeof(FmtChunk) - sizeof(RiffChunk) }, 1, (unsigned short)channels, (unsigned int)rate, (unsigned int)(rate * channels * bits / 8), (unsigned short)(1 * channels * bits / 8), (unsigned short)bits } __PACKED;
// 
//     struct
//     {
//         RiffChunk   chunk;
//     } DataChunk = { {{'d','a','t','a'}, length } };
// 
//     struct
//     {
//         RiffChunk   chunk;
// 	    signed char rifftype[4];
//     } WavHeader = { {{'R','I','F','F'}, (int)(sizeof(FmtChunk) + sizeof(RiffChunk) + length) }, {'W','A','V','E'} };
// 
//     #if defined(WIN32) || defined(_WIN64) || defined(__WATCOMC__) || defined(_WIN32) || defined(__WIN32__)
//     #pragma pack()
//     #endif
//       
// 
//        // Write out the WAV header.
//     fwrite(&WavHeader, sizeof(WavHeader), 1, fp);
//     fwrite(&FmtChunk, sizeof(FmtChunk), 1, fp);
//     fwrite(&DataChunk, sizeof(DataChunk), 1, fp);
// 
// 	//currentPos = wavdata;
// 	//memcpy(currentPos, &WavHeader, sizeof(WavHeader));
// 	//currentPos += sizeof(WavHeader);
// 	//memcpy(currentPos, &FmtChunk, sizeof(FmtChunk));
// 	//currentPos += sizeof(FmtChunk);
// 	//memcpy(currentPos, &DataChunk, sizeof(DataChunk));
// 	//currentPos += sizeof(DataChunk);
// 
// 	return currentPos;
// 
// }
// 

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
// :_isInit(false),
// m_system(NULL),
// m_recordSound(NULL),
// m_musicSound(NULL),
// m_recordChannel(NULL),
// m_musicChannel(NULL),
// _lastRecordPos(0),
// _soundLength(0),
// _record_volume(1.0f),
// _sound_volume(1.0f),
// _music_volume(1.0f),
// _playDriver(0), _recordDriver(0), _isRecording(0), _isPlaying(0)
{
	//m_voiceFunc = NULL;
	//m_voiceNetworkFunc = NULL;
    // FMOD_RESULT             result      = FMOD_OK;
    // char                    buffer[200] = {0};
    // unsigned int            version     = 0;
    // FMOD_CREATESOUNDEXINFO  exinfo      = {0};
	// m_musicOn= false;
	// m_record_start = 0;
	// _mp3_fp = 0;
	// _raw_fp = 0;
	// _music_file = NULL;

    
    /*
     Create a System object and initialize
     */
    // result = FMOD::System_Create(&m_system);
    // ERRCHECK(result);

	// int driver_cnt, record_cnt;
	// m_system->getNumDrivers(&driver_cnt);
	// m_system->getRecordNumDrivers(&record_cnt);
    
//    result = m_system->getVersion(&version);
//    ERRCHECK(result);
//    
//    if (version < FMOD_VERSION)
//    {
//        fprintf(stderr, "You are using an old version of FMOD %08x.  This program requires %08x\n", version, FMOD_VERSION);
//        exit(-1);
//    }

	//m_system->setStreamBufferSize(1024 * 64, FMOD_TIMEUNIT_RAWBYTES);
// #if CC_TARGET_PLATFORM == CC_PLATFORM_ANDROID
// 	m_system->setDSPBufferSize(1024, 4);
// #endif
//     result = m_system->init(32, FMOD_INIT_NORMAL | FMOD_INIT_ENABLE_PROFILE, NULL);
//     ERRCHECK(result);
//     
//     m_exinfo = new FMOD_CREATESOUNDEXINFO;
//     memset(m_exinfo, 0, sizeof(FMOD_CREATESOUNDEXINFO));
//     
//     m_exinfo->cbsize           = sizeof(FMOD_CREATESOUNDEXINFO);
//     m_exinfo->numchannels      = 1;
//     m_exinfo->format           = FMOD_SOUND_FORMAT_PCM16;
//     m_exinfo->defaultfrequency = 16000;
//     m_exinfo->length           = m_exinfo->defaultfrequency * sizeof(short) * m_exinfo->numchannels * 1;
//     
// 	result = m_system->createSound(NULL, FMOD_2D | FMOD_SOFTWARE | FMOD_OPENUSER, m_exinfo, &m_recordSound);
// 	ERRCHECK(result);
// 
// 
// 	
//     
// //    [[NSString stringWithFormat:@"%@/wave.mp3", [[NSBundle mainBundle] resourcePath]] getCString:buffer maxLength:200 encoding:NSASCIIStringEncoding];
// //    result = system->createStream(buffer, FMOD_SOFTWARE | FMOD_LOOP_NORMAL, NULL, &sound2);
// //    result = system->playSound(FMOD_CHANNEL_FREE, sound2, false, NULL);
// 
// 	initLame();

	    //Init   
	CURLcode cURLcode;  
    cURLcode = curl_global_init(CURL_GLOBAL_SSL);      
    if(CURLE_OK != cURLcode)      
    {      
        curl_global_cleanup();
    }

// 	Director::getInstance()->getScheduler()->schedule(CC_SCHEDULE_SELECTOR(FmodexManager::update), this, 0, false);

//	_isInit = true;


	m_curlThread=new std::thread(&FmodexManager::executeCurlTask, this);;
	m_curl_quit = false;

}

// void FmodexManager::initLame()
// {
// 	_gfp = lame_init();
// 	lame_set_in_samplerate(_gfp, 16000);//8k采样率
// 	lame_set_bWriteVbrTag( _gfp, 0 );
// 	//lame_set_VBR(_gfp, vbr_default);
// 	lame_set_mode( _gfp, MONO);
//     lame_set_num_channels( _gfp, 1 );
// 	lame_set_brate( _gfp, 16 );//压缩比特率16k
// 	lame_set_quality( _gfp, 3 );//低品质
// 	lame_set_scale(_gfp, 3.0f);
// 	lame_init_params( _gfp );
// 
// 	int _numSamples= 4096 * lame_get_num_channels( _gfp );//for mpeg1
// 	_bufferSize=(unsigned long)( 1.25 * ( _numSamples / lame_get_num_channels( _gfp ) ) + 7200 );
// 
// 	// Allocate MP3 buffer
// 	_mp3Buffer = new unsigned char[_bufferSize];
// 
// 	// Allocate WAV buffer
// 	//_wavBuffer = new short[_numSamples];
// }

FmodexManager::~FmodexManager()
{
	// FMOD_RESULT            result;

	curl_global_cleanup();

	// delete[] _mp3Buffer;
    // 
    // m_recordSound->release();
    // m_musicSound->release();
    // m_system->release();
}

// void FmodexManager::update(float dt)
// {
// 	FMOD_RESULT            result;
// 
// 	if(_isRecording && _isInit)
// 	{
//         unsigned int recordpos = 0;
//         result = m_system->getRecordPosition(_recordDriver, &recordpos);
//         ERRCHECK(result);
// 
//         if (recordpos != _lastRecordPos)        
//         {
//             void *ptr1, *ptr2;
//             int blocklength;
//             unsigned int len1, len2;
//             
//             blocklength = (int)recordpos - (int)_lastRecordPos;
//             if (blocklength < 0)
//             {
//                 blocklength += _soundLength;
//             }
// 
//             /*
//                 Lock the sound to get access to the raw data.
//             */
//             m_recordSound->lock(_lastRecordPos * m_exinfo->numchannels * 2, blocklength * m_exinfo->numchannels * 2, &ptr1, &ptr2, &len1, &len2);   /* * exinfo.numchannels * 2 = stereo 16bit.  1 sample = 4 bytes. */
// 
//             /*
//                 Write it to disk.
//             */
//             if (ptr1 && len1)
//             {
//                 if(_file_type == 0){
//                     _dataLength += fwrite(ptr1, 1, len1, _raw_fp);
//                     int mp3_bytes = lame_encode_buffer(_gfp, (const short*)ptr1, (const short*)ptr1, (const int)len1/2, _mp3Buffer, _bufferSize);
//                     fwrite(_mp3Buffer, 1, mp3_bytes, _mp3_fp);
//                 }else if(_file_type == 2){
//                     _dataLength += fwrite(ptr1, 1, len1, _raw_fp);
//                 }else{
//                     int mp3_bytes = lame_encode_buffer(_gfp, (const short*)ptr1, (const short*)ptr1, (const int)len1/2, _mp3Buffer, _bufferSize);
//                     fwrite(_mp3Buffer, 1, mp3_bytes, _mp3_fp);
//                 }
//             }
//             if (ptr2 && len2)
//             {
//                 //_dataLength += fwrite(ptr2, 1, len2, _record_fp);
//             }
// 
//             /*
//                 Unlock the sound to allow FMOD to use it again.
//             */
//             m_recordSound->unlock(ptr1, ptr2, len1, len2);
//         }
// 
//         _lastRecordPos = recordpos;
// 
// 		static int s_record_check = 0;
// 		s_record_check++;
// 		if(s_record_check%20==0)
// 		{
// 			time_t now = time(NULL);
// 			if(now - m_record_start > MAX_RECORD_TIME)
// 			{
// 				GAME_INFO("record time too long==>%d, %d",m_record_start, now);
// 				stopRecord();
// 			}
// 		}
// 	}
// 
//     m_system->update();
// }

void FmodexManager::destroyInstance()
{

}


// void FmodexManager::startRecord(std::string filename, int f_type)
// {
//     //m_musicChannel->setPaused(true);
// 	//CCLOG("%s", __FUNCTION__);
//     GAME_DEBUG("startRecord");
//     
// 	FMOD_RESULT            result;
// 	if(!_isInit)
// 	{
// 		GAME_ERR("ERROR: can not record before init!");
// 		return;
// 	}
//     if (f_type != 0 && f_type != 1 && f_type != 2){
// 		GAME_ERR("ERROR: f_type error:%d!", f_type);
//         return;
//     }
// 	if(_isRecording == 1)
// 	{
// 		stopRecord();
// 	}
// 
// 	result = m_system->recordStart(_recordDriver, m_recordSound, true);
// 	ERRCHECK(result);
// 
// 
// 	//CCLOG("full path =====> %s", getVoiceFullPath(_fileName).c_str());
// 	//_fileName = (filename);
//     if(_mp3_fp)
//     {
//         fclose(_mp3_fp);
//         _mp3_fp = 0;
//     }
//     if(_raw_fp)
//     {
//         fclose(_raw_fp);
//         _raw_fp = 0;
//     }
//     if(f_type == 0){
//         _raw_fp = fopen(getVoiceFullPath(filename + ".wav").c_str(), "wb");
//         _mp3_fp = fopen(getVoiceFullPath(filename + ".mp3").c_str(), "wb");
//     }else if(f_type == 2){
//         _raw_fp = fopen(getVoiceFullPath(filename + ".wav").c_str(), "wb");
//     }else if(f_type == 1){
//         _mp3_fp = fopen(getVoiceFullPath(filename + ".mp3").c_str(), "wb");
//     }
//     _file_type = f_type;
// 	_isRecording = 1;
// 	_lastRecordPos = 0;
// 	_dataLength = 0;
// 
// 	m_record_start = time(NULL);
// 
// 	//WriteWavHeader(_record_fp, _sound, 0);
// 
// 	//result = FMOD_Sound_GetLength(_sound, &_soundLength, FMOD_TIMEUNIT_PCM);
//  //   ERRCHECK(result);
// }


// void FmodexManager::stopRecord()
// {
//     GAME_INFO("stopRecord");
// 	FMOD_RESULT            result;
// 	if(_isRecording == 0)return;
// 	
// 	result = m_system->recordStop(_recordDriver);
// 	ERRCHECK(result);
// 
// 	if(_mp3_fp && (_file_type == 0 || _file_type == 1))
// 	{
// 		int mp3_bytes = lame_encode_flush(_gfp, _mp3Buffer, _bufferSize);
// 		if(mp3_bytes > 0)
// 		{
// 			fwrite(_mp3Buffer, 1, mp3_bytes, _mp3_fp);
// 		}
// 		fclose(_mp3_fp);
// 		_mp3_fp = 0;
// 	}
// 	if(_raw_fp && (_file_type == 0 || _file_type == 2))
// 	{
// 		fclose(_raw_fp);
// 		_raw_fp = 0;
// 	}
// 
// 	_isRecording = 0;
// 
// 	//m_musicChannel->setPaused(false);
// }
//str	std::__1::string	"http://121.14.59.233/voice/upload/2379970/demo_1/demo_1_75_1427981646"

// void FmodexManager::playSound(std::string filename)
// {
// 	//int* a = NULL;
// 	//*a=1;
// 	FMOD_RESULT            result;
// 	if(!_isInit)
// 	{
// 		GAME_ERR("ERROR: can not play sound before init!");
// 		return;
// 	}
// 	if(_isRecording == 1)
// 	{
// 		stopRecord();
// 	}
// 
// 	std::string fullpath =getVoiceFullPath(filename);
// 	if(FileUtils::getInstance()->isFileExist(fullpath))
// 	{
// 		const char* path = fullpath.c_str();
// 		FMOD::Sound *sound;
// 		FMOD::Channel *channel;
// 		result = m_system->createSound(path, FMOD_SOFTWARE | FMOD_LOOP_OFF | FMOD_2D, 0, &sound);
// 		if(result == FMOD_OK)
// 		{
// 			result = m_system->playSound(FMOD_CHANNEL_FREE, sound, true, &channel);
// 			channel->setVolume(_record_volume);
// 			channel->setPaused(false);
// 		}
// 		ERRCHECK(result);
// 	}
// 	else
// 	{
// 		GAME_ERR("file not found %s", fullpath.c_str());
// 	}
// }

// void FmodexManager::preloadSoundFile(std::string str)
// {
// 	FMOD_RESULT result;
// 	FMOD_CREATESOUNDEXINFO  exinfo = { 0 };
// 	exinfo.cbsize = sizeof(FMOD_CREATESOUNDEXINFO);
// 	ssize_t size = 0;
// 	unsigned char* file;
// 	map<std::string, stSoundData*>::const_iterator ptr;
// 	FMOD::Sound* sound = NULL;
// 	ptr = m_sound_map.find(str);
// 	if(ptr == m_sound_map.end())
// 	{
// 		file = FileUtils::getInstance()->getFileData(str, "r", &size);
// 		exinfo.length = size;
// 		FMOD_MODE sound_mode;
// 		sound_mode= FMOD_SOFTWARE | FMOD_OPENMEMORY | FMOD_2D;
// 		
// 		result = m_system->createSound((const char*)file, sound_mode, &exinfo, &sound);
// 		
// 		if(result==FMOD_OK)
// 		{
// 			stSoundData* newSound = new stSoundData(file, sound);
// 			m_sound_map.insert(std::pair<std::string, stSoundData*>(str, newSound));
// 		}
// 		//CC_SAFE_FREE(file);
// 	}
// }
// 
// void FmodexManager::releaseSound(std::string str)
// {
// 	map<std::string, stSoundData*>::const_iterator ptr;
// 	stSoundData* sound = NULL;
// 	ptr = m_sound_map.find(str);
// 	if(ptr != m_sound_map.end())
// 	{
// 		sound = ptr->second;
// 		CC_SAFE_FREE(sound->file);
// 		CC_SAFE_DELETE(sound);
// 		m_sound_map.erase(ptr);
// 	}
// 	
// }
// 
// void FmodexManager::playGameSound(std::string str)
// {
// 
// 	FMOD_RESULT            result;
// 	if (!_isInit)
// 	{
// 		GAME_ERR("ERROR: can not play sound before init!");
// 		return;
// 	}
// 
// 	FMOD_CREATESOUNDEXINFO  exinfo = { 0 };
// 	exinfo.cbsize = sizeof(FMOD_CREATESOUNDEXINFO);
// 
// 	ssize_t size = 0;
// 	unsigned char* file;
// 	map<std::string, stSoundData*>::const_iterator ptr;
// 	FMOD::Sound* sound = NULL;
// 	ptr = m_sound_map.find(str);
// 	if(ptr == m_sound_map.end())
// 	{
// 		file = FileUtils::getInstance()->getFileData(str, "r", &size);
// 		exinfo.length = size;
// 		FMOD_MODE sound_mode = FMOD_SOFTWARE | FMOD_OPENMEMORY | FMOD_2D | FMOD_LOOP_OFF;
// 		
// 		result = m_system->createSound((const char*)file, sound_mode, &exinfo, &sound);
// 		if(result==FMOD_OK)
// 		{
// 			stSoundData* newSound = new stSoundData(file, sound);
// 			m_sound_map.insert(std::pair<std::string, stSoundData*>(str, newSound));
// 		}
// 		//CC_SAFE_FREE(file);
// 		
// 	}
// 	else
// 	{
// 		sound = ptr->second->sound;
// 		FMOD_MODE sound_mode;
// 		sound->getMode(&sound_mode);
// 		sound->setMode(sound_mode | FMOD_LOOP_OFF);
// 	}
// 	if (sound)
// 	{
// 		FMOD::Channel *channel;
// 		result = m_system->playSound(FMOD_CHANNEL_FREE, sound, true, &channel);
// 		channel->setVolume(_sound_volume);
// 		channel->setPaused(false);
// 		ERRCHECK(result);
// 		//CC_SAFE_FREE(file);
// 	}
// 	
// }

//FmodexManager::stSoundData* FmodexManager::_createSound(FMOD_MODE mode)
//{
//	return NULL;
//}

// void FmodexManager::playGameMusic(std::string str, bool loop)
// {
// 	FMOD_RESULT            result;
// 	if(!_isInit)
// 	{
// 		GAME_ERR("ERROR: can not play sound before init!");
// 		return;
// 	}
// 	if(m_musicChannel)
// 	{
// 		m_musicChannel->stop();
// 	}
// 
// 	FMOD_CREATESOUNDEXINFO  exinfo = { 0 };
// 	exinfo.cbsize = sizeof(FMOD_CREATESOUNDEXINFO);
// 
// 	ssize_t size = 0;
// 	unsigned char* file;
// 	map<std::string, stSoundData*>::const_iterator ptr;
// 	FMOD::Sound* sound=NULL;
// 	ptr = m_sound_map.find(str);
// 	if(ptr == m_sound_map.end())
// 	{
// 		file = FileUtils::getInstance()->getFileData(str, "r", &size);
// 		exinfo.length = size;
// 		FMOD_MODE sound_mode = FMOD_SOFTWARE | FMOD_OPENMEMORY | FMOD_2D | FMOD_LOOP_NORMAL | FMOD_CREATESTREAM;
// 		
// 		result = m_system->createSound((const char*)file, sound_mode, &exinfo, &sound);
// 		if(result==FMOD_OK)
// 		{
// 			stSoundData* newSound = new stSoundData(file, sound);
// 			m_sound_map.insert(std::pair<std::string, stSoundData*>(str, newSound));
// 		}
// 		//CC_SAFE_FREE(file);
// 	}
// 	else
// 	{
// 		sound = ptr->second->sound;
// 		FMOD_MODE sound_mode;
// 		sound->getMode(&sound_mode);
// 		sound->setMode(sound_mode | FMOD_LOOP_NORMAL | FMOD_CREATESTREAM);
// 	}
// 	if (sound)
// 	{
// 		result = m_system->playSound(FMOD_CHANNEL_FREE, sound, true, &m_musicChannel);
// 		m_musicChannel->setVolume(_music_volume);
// 		m_musicChannel->setPaused(false);
// 		ERRCHECK(result);
// 	}
// }
// 
// void FmodexManager::setGameSoundVolume(float v)
// {
// 	_sound_volume = v;
// }
// 
// void FmodexManager::setRecordVolume(float v)
// {
// 	_record_volume = v;
// }
// 
// void FmodexManager::setMusicVolume(float v)
// {
// 	_music_volume = v;
// 	if(m_musicChannel)
// 		m_musicChannel->setVolume(v);
// //	if(_loop_channel)FMOD_Channel_SetVolume(_loop_channel, v);
// }
//_downAddress	std::__1::string	"http://121.14.59.233/voice/upload/2379970/demo_1/"
//_upAddress	std::__1::string	"http://121.14.59.233/voice/receive_file.php?srv_id=demo_1&rid=145&ts=1427982066"

// void FmodexManager::pauseGameMusic(bool pause)
// {
//     //CCLOG("stopGameMusic+++++++++++++++");
// 	if(m_musicChannel)
// 		m_musicChannel->setPaused(pause);
// //	if(_loop_channel)
// //	{
// //		FMOD_Channel_Stop(_loop_channel);
// //		_loop_channel=NULL;
// //	}
// }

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
		else if(data->type == stCurlTask::eDownloadApk)
		{
			_downloadApkFile(data->address, data->file_name);
		}
		else if(data->type == stCurlTask::eDownloadRes)
		{
			_downloadRes(data->address, data->file_name);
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
		GAME_ERR("ERROR: FILE %s not found!", str.c_str());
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
        GAME_ERR("can not create file %s", str.c_str());
        return;
    }
	fseek(fp, 0, SEEK_END);
	int fileSize = (int)ftell(fp);
	GAME_INFO("upload file size==>%d", fileSize);
	rewind(fp);
      
	std::string upPath = addr;
    curl_easy_setopt(cURL, CURLOPT_URL, upPath.c_str());  
    curl_easy_setopt(cURL, CURLOPT_TIMEOUT,20);//超时时间10秒      

	curl_easy_setopt(cURL, CURLOPT_PUT, 1L);
	curl_easy_setopt(cURL, CURLOPT_READFUNCTION, read_data);
	curl_easy_setopt(cURL, CURLOPT_READDATA, fp);
	curl_easy_setopt(cURL, CURLOPT_WRITEFUNCTION, discardfunc);
	curl_easy_setopt(cURL, CURLOPT_INFILESIZE, (curl_off_t)fileSize);

	CURLcode res;
	for(int i=0;i<NETWORK_RETRY_TIMES;i++)
	{
		res = curl_easy_perform(cURL);  
		GAME_INFO("upload file===>%s,[[%d]]", (addr+str).c_str(), res);
		if(res == CURLE_OK)
		{
			break;
		}
	}
	if(res != CURLE_OK)
	{
		GAME_ERR("error when upload file===>%s!!!!!!!!!!!!!!!!!!!!!", str.c_str());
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
        GAME_ERR("can not create file %s", pathToSave.c_str());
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
	curl_easy_setopt(_curl, CURLOPT_TIMEOUT,20);//超时时间10秒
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
		GAME_DEBUG("download file===>%s,[[%d == %d]]", (str).c_str(), res, CURLE_OK);
		if(res == CURLE_OK)
		{
			break;
		}
	}
	if(res != CURLE_OK)
	{
		GAME_ERR("error when download file===>%s!!!!!!!!!!!!!!!!!!!!!", str.c_str());
	}

	curl_easy_cleanup(_curl);
	fclose(fp);
	GAME_DEBUG("download file  pathToSave ===>%s",pathToSave.c_str());
	LuaHelper::getInstance()->addLuaFunc("OnFileDownloadResult", res, pathToSave);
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
        
        GAME_DEBUG("downloading... %d%%,sum:%s", percent, msg);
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
        GAME_ERR("can not create file %s", pathToSave.c_str());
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
		GAME_DEBUG("download file===>%s,[[%d == %d]]", (str).c_str(), res, CURLE_OK);
		if(res == CURLE_OK)
		{
			break;
		}
	}
	if(res != CURLE_OK)
	{
		GAME_ERR("error when download file===>%s!!!!!!!!!!!!!!!!!!!!!", str.c_str());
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
        GAME_ERR("can not create file %s", outFileName.c_str());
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
		GAME_DEBUG("download file===>%s,[[%d == %d]]", (str).c_str(), res, CURLE_OK);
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
		GAME_ERR("error when download file===>%s!!!!!!!!!!!!!!!!!!!!!", str.c_str());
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


NS_CC_END
