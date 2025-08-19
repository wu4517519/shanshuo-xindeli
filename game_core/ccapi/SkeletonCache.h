#pragma once
#include "cocos2d.h"
#include "spine/spine.h"
#include "renderer/CCTexture2D.h"
#include "renderer/CCGLProgram.h"

using namespace cocos2d;

NS_CC_BEGIN

//缓存数据的结构.
struct CacheData
{
	spAtlas* atlas;
	spSkeletonData* skeleton;
	spAttachmentLoader* loader;
	int rc;  //被引用次数,如果该次数为0了,则可以移除相关数据.
};

typedef struct {
	const char* begin;
	const char* end;
} StringIter;

class SkeletonCache :public Ref
{
public:
	SkeletonCache();
	~SkeletonCache();

	static SkeletonCache* getInstance();

	//加载创建骨骼时候,统一入口,如果已存在,直接返回缓存数据,否则创建并缓存起来, 二进制加载.
	spSkeletonData* cacheSkeletonBinaryData(const std::string& skeletonDataFile, const std::string& atlasFile, float scale, const std::string& oldPrefix, Texture2D::PixelFormat pf = Texture2D::PixelFormat::AUTO);

	//加载创建骨骼时候,统一入口,如果已存在,直接返回缓存数据,否则创建并缓存起来.
	spSkeletonData* cacheSkeletonData(const std::string& skeletonDataFile, const std::string& atlasFile, float scale, const std::string& oldPrefix, Texture2D::PixelFormat pf = Texture2D::PixelFormat::AUTO);
	
	//清除所有的缓存数据.
	void disposeAllCache();

	//移除一个指定的spine.
	bool removeSpineForKey(const std::string &skeletonDataFile);

	//根据路径检测资源是否被缓存.
	bool checkPrefixIsExistence(const std::string& prefix);

	//移除掉制定key下面的相关纹理.
	void removeSkeletonTextureByPrefix(const std::string& prefix);

	//判断指定缓存是否可以移除.
	bool isCanRemove(const std::string& prefix);

	//在spine被dispose的时候,要控制被引用的次数.
	void handleSkeletonDataRc(const std::string& prefix);

	//
	bool atlasReadLine(const char* begin, const char* end, StringIter* str);

	/*缓存shaderfilter数据*/
	GLProgram* cacheShaderFilterData(const std::string& filterPath);

	/*lsj:获取缓存CacheData*/
	CacheData* getCacheData(const std::string& skeletonDataFile);

private:
	std::map<std::string, CacheData*> m_dicSkeletonData;

	std::map<std::string, GLProgram*> m_shaderFilterData;
};
NS_CC_END
