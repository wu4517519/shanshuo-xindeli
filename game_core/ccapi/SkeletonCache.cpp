#include "SkeletonCache.h"
#include "spine/extension.h"
#include "spine/Cocos2dAttachmentLoader.h"
#include "game_core.h"
#include "renderer/CCTexture2D.h"

using namespace std;
using namespace cocos2d;

NS_CC_BEGIN

static SkeletonCache* instance = 0;
SkeletonCache* SkeletonCache::getInstance()
{
	if (instance == 0) {
		instance = new SkeletonCache();
	}
	return instance;
}

GLProgram* SkeletonCache::cacheShaderFilterData(const std::string& filterPath)
{
	string prefix = filterPath;
	prefix = prefix.substr(0, prefix.find("."));
	std::map<string, GLProgram*>::iterator iter = m_shaderFilterData.find(prefix);
	if (m_shaderFilterData.end() != iter)
	{
		return iter->second;
	}
	else
	{
		auto fragStr = FileUtils::getInstance()->getStringFromFile(FileUtils::getInstance()->fullPathForFilename(filterPath));
		GLchar * fragSource = (GLchar*)fragStr.c_str();
		GLProgram* program = GLProgram::createWithByteArrays(ccPositionTextureColor_noMVP_vert, fragSource);
		m_shaderFilterData[prefix] = program;
		return program;
	}
}

spSkeletonData* SkeletonCache::cacheSkeletonBinaryData(const std::string& skeletonDataFile, const std::string& atlasFile, float scale, const std::string& oldPrefix, Texture2D::PixelFormat pf)
{
	string prefix = skeletonDataFile;
	prefix = prefix.substr(0, prefix.find("."));
	std::map<string, CacheData*>::iterator iter = m_dicSkeletonData.find(prefix);
	if (m_dicSkeletonData.end() != iter)
	{
		(iter->second)->rc += 1;
		return (iter->second)->skeleton;
	}
	else
	{
		Texture2D::PixelFormat currentFormat = Texture2D::getDefaultAlphaPixelFormat();
		Texture2D::setDefaultAlphaPixelFormat(pf);

		CacheData *data = new CacheData;
		data->rc = 0;
		data->atlas = spAtlas_createFromFile(atlasFile.c_str(), 0);
		CCAssert(data->atlas, "Error reading atlas file.");

		//还原颜色深度值模式.
		Texture2D::setDefaultAlphaPixelFormat(currentFormat);

		//读取动作描述.
		data->loader = SUPER(Cocos2dAttachmentLoader_create(data->atlas));
		spSkeletonBinary* binary = spSkeletonBinary_createWithLoader(data->loader);
		binary->scale = scale;
		data->skeleton = spSkeletonBinary_readSkeletonDataFile(binary, skeletonDataFile.c_str());
		CCAssert(data->skeleton, binary->error ? binary->error : "Error reading skeleton data file.");
		spSkeletonBinary_dispose(binary);

		//缓存起来.
		m_dicSkeletonData[prefix] = data;
		data->rc += 1;
		return data->skeleton;
	}
}

spSkeletonData* SkeletonCache::cacheSkeletonData(const std::string& skeletonDataFile, const std::string& atlasFile, float scale, const std::string& oldPrefix, Texture2D::PixelFormat pf)
{
	string prefix = skeletonDataFile;
	prefix = prefix.substr(0, prefix.find("."));
	std::map<string, CacheData*>::iterator iter = m_dicSkeletonData.find(prefix);
	//表示已经存在.
	if (m_dicSkeletonData.end() != iter)
	{
		(iter->second)->rc += 1;
		return (iter->second)->skeleton;
	}
	else
	{
		Texture2D::PixelFormat currentFormat = Texture2D::getDefaultAlphaPixelFormat();
		Texture2D::setDefaultAlphaPixelFormat(pf);

		CacheData *data = new CacheData;
		data->rc = 0;
		data->atlas = spAtlas_createFromFile(atlasFile.c_str(), 0);
		CCAssert(data->atlas, "Error reading atlas file.");

		//还原颜色深度值模式.
		Texture2D::setDefaultAlphaPixelFormat(currentFormat);

		//读取动作描述.
		data->loader = SUPER(Cocos2dAttachmentLoader_create(data->atlas));
		spSkeletonJson* json = spSkeletonJson_createWithLoader(data->loader);
		json->scale = scale;
		data->skeleton = spSkeletonJson_readSkeletonDataFile(json, skeletonDataFile.c_str());
		CCAssert(data->skeleton, json->error ? json->error : "Error reading skeleton data file.");
		spSkeletonJson_dispose(json);

		//缓存起来.
		m_dicSkeletonData[prefix] = data;
		data->rc += 1;
		return data->skeleton;
	}
}

bool SkeletonCache::checkPrefixIsExistence(const std::string& prefix)
{
	if (m_dicSkeletonData.find(prefix) != m_dicSkeletonData.end())
	{
		//GAME_INFO("SkeletonCache存在纹理 [%s] 的数据.", prefix.c_str());
		return true;
	}
	else
	{
		return false;
	}
}

void SkeletonCache::disposeAllCache()
{
	for (std::map<std::string, CacheData*>::iterator iter = m_dicSkeletonData.begin(); iter != m_dicSkeletonData.end(); /*++iter*/) 
	{
		string prefix = (*iter).first;
		if (isCanRemove(prefix)) 
		{
			CacheData* data = (*iter).second;
			if (data) 
			{
				removeSkeletonTextureByPrefix(prefix);
				spSkeletonData_dispose(data->skeleton);
				spAtlas_dispose(data->atlas);
				spAttachmentLoader_dispose(data->loader);
				m_dicSkeletonData.erase(iter++);
				delete data;
				data = 0;
			}
			else
			{
				iter++;
			}
		}
		else
		{
			iter++;
		}
	}
}

void SkeletonCache::removeSkeletonTextureByPrefix(const std::string& prefix)
{
	if (!isCanRemove(prefix)) {
		return;
	}
	string atlasFile = prefix + ".atlas";

	const char* path = atlasFile.c_str();
	int dirLength1;
	char *dir;

	const char* lastForwardSlash = strrchr(path, '/');
	const char* lastBackwardSlash = strrchr(path, '\\');
	const char* lastSlash = lastForwardSlash > lastBackwardSlash ? lastForwardSlash : lastBackwardSlash;
	if (lastSlash == path) lastSlash++;
	dirLength1 = (int)(lastSlash ? lastSlash - path : 0);
	dir = new char[dirLength1 + 1];
	memcpy(dir, path, dirLength1);
	dir[dirLength1] = '\0';

	ssize_t length = 0;
	//long length = 0;
	const char* begin = (const char*)CCFileUtils::sharedFileUtils()->getFileData(CCFileUtils::sharedFileUtils()->fullPathForFilename(path).c_str(), "r", &length);
	if (begin) {
		const char* end = begin + length;
		int dirLength = (int)strlen(dir);
		int needsSlash = dirLength > 0 && dir[dirLength - 1] != '/' && dir[dirLength - 1] != '\\';

		StringIter str;
		bool page = true;

		atlasReadLine(begin, 0, 0);
		while (atlasReadLine(0, end, &str)) {
			if (str.end - str.begin == 0) {
				page = false;
			}
			else if (!page) {
				int length = (int)(str.end - str.begin);
				char* name = new char[length + 1];
				memcpy(name, str.begin, length);
				name[length] = '\0';

				size_t totalLen = dirLength + needsSlash + length + 1;
				char* pathX = new char[totalLen];
				memset(pathX, 0, totalLen);
				memcpy(pathX, dir, dirLength);
				if (needsSlash) pathX[dirLength] = '/';
				memcpy(pathX + dirLength + needsSlash, name, length);

				page = true;
				delete[] name;

				CCTexture2D* texture = CCTextureCache::sharedTextureCache()->textureForKey(pathX);
				if (texture) {
					CCTextureCache::sharedTextureCache()->removeTexture(texture);
				}
				delete[] pathX;
			}
		}
		delete[] begin;
	}
	delete[] dir;
}

bool SkeletonCache::atlasReadLine(const char* begin, const char* end, StringIter* str) 
{
	static const char* nextStart;
	if (begin) {
		nextStart = begin;
		return true;
	}
	if (nextStart == end) return false;
	str->begin = nextStart;
	while (nextStart != end && *nextStart != '\n')
		nextStart++;
	str->end = nextStart;
	while (isspace(*str->begin) && str->begin < str->end)
		(str->begin)++;
	if (str->begin != str->end) {
		str->end--;
		while (isspace(*str->end) && str->end >= str->begin)
			str->end--;
		str->end++;
	}
	if (nextStart != end) nextStart++;
	return true;
}


cocos2d::CacheData* cocos2d::SkeletonCache::getCacheData(const std::string& skeletonDataFile)
{
	string prefix = skeletonDataFile;
	prefix = prefix.substr(0, prefix.find("."));
	std::map<string, CacheData*>::iterator iter = m_dicSkeletonData.find(prefix);
	//表示已经存在.
	if (m_dicSkeletonData.end() != iter)
	{
		return iter->second;
	}
	return nullptr;
}

bool SkeletonCache::isCanRemove(const std::string& prefix)
{
	std::map<string, CacheData*>::iterator iter = m_dicSkeletonData.find(prefix);
	if (m_dicSkeletonData.end() != iter)
	{
		return (iter->second)->rc <= 0;
	}
	else
	{
		return true;
	}
}

void SkeletonCache::handleSkeletonDataRc(const std::string& prefix)
{
	std::map<string, CacheData*>::iterator iter = m_dicSkeletonData.find(prefix);
	if (m_dicSkeletonData.end() != iter)
	{
		if (iter->second)
		{
			(iter->second)->rc -= 1;
		}
	}
}

SkeletonCache::SkeletonCache()
{

}

SkeletonCache::~SkeletonCache()
{

}
NS_CC_END
