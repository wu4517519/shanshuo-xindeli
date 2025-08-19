//
//  ResourcesDecode.cpp
//  newGame
//
//  Created by jinda.w on 14-7-28.
//
//

//extern "C"

#include "../../external/xxtea/xxtea.h"


#include "ResourcesDecode.h"

#include "cocos2d.h"

USING_NS_CC;

ResourcesDecode* ResourcesDecode::m_resourcesDecode = NULL;

ResourcesDecode* ResourcesDecode::sharedDecode()
{
    if (m_resourcesDecode)
    {
        return m_resourcesDecode;
    }
    else
    {
        m_resourcesDecode = new ResourcesDecode();
        return m_resourcesDecode;
    }
}

ResourcesDecode::ResourcesDecode()
{
    m_descLine = "--syline";
    m_descLineLen = 8;
}

void ResourcesDecode::setXXTeaKey(const char *key, int keyLen, const char *sign, int signLen)
{
    if (key && keyLen && sign && signLen)
    {
        m_xxteaKey = (char*)malloc(keyLen);
        memcpy(m_xxteaKey, key, keyLen);
        m_xxteaKeyLen = keyLen;
        
        m_xxteaSign = (char*)malloc(signLen);
        memcpy(m_xxteaSign, sign, signLen);
        m_xxteaSignLen = signLen;
        
        m_xxteaEnabled = true;
    }
    else
    {
        m_xxteaEnabled = false;
    }
}
void ResourcesDecode::cleanupXXTEAKeyAndSign(void)
{
    if (m_xxteaKey)
    {
        free(m_xxteaKey);
        m_xxteaKey = NULL;
        m_xxteaKeyLen = 0;
    }
    if (m_xxteaSign)
    {
        free(m_xxteaSign);
        m_xxteaSign = NULL;
        m_xxteaSignLen = 0;
    }
    
}

unsigned char* ResourcesDecode::getFileData(const char* pszFileName, const char* pszMode, ssize_t *pSize)
{
    ssize_t  size1;
    unsigned char* buf = cocos2d::CCFileUtils::sharedFileUtils()->getFileData(pszFileName, pszMode, &size1);
    
    if (NULL == buf)
    {
        return NULL;
    }

    ssize_t  size;
    buf = delSyLine(buf, size1, &size);

    unsigned char* buffer = NULL;
    ResourcesDecode* decode = ResourcesDecode::sharedDecode();
    bool isXXTEA = decode && decode->m_xxteaEnabled && decode->m_xxteaSignLen > 0;
    
    for (ssize_t i = 0; isXXTEA && i < decode->m_xxteaSignLen && i < size; ++i)
    {
        isXXTEA = buf[i] = decode->m_xxteaSign[i];
    }
    
    if (isXXTEA)
    {
        //decrypt XXTEA
        xxtea_long  len = 0;
        buffer = xxtea_decrypt(buf+decode->m_xxteaSignLen, (xxtea_long)size -(xxtea_long)decode->m_xxteaSignLen, (unsigned char*)decode->m_xxteaKey, (xxtea_long)decode->m_xxteaKeyLen, &len);
        delete [] buf;
        buf = NULL;
        size = len;
    }
    else
    {
        buffer = buf;
    }
    
    if (pSize)
    {
        *pSize = size;
    }
    return buffer;
}

unsigned char* ResourcesDecode::decodeData(unsigned char* buf, ssize_t size1, ssize_t *pSize)
{
    CCAssert(buf != NULL, "decodeData buf not NULL");

    ssize_t  size;
    buf = delSyLine(buf, size1, &size);

    unsigned char* buffer = NULL;
    ResourcesDecode* decode = ResourcesDecode::sharedDecode();
    bool isXXTEA = decode && decode->m_xxteaEnabled && decode->m_xxteaSignLen > 0;
    for (ssize_t i = 0; isXXTEA && i < decode->m_xxteaSignLen && i < size; ++i)
    {
        isXXTEA = (buf[i] == decode->m_xxteaSign[i]);
		if(!isXXTEA)break;
    }
    
    if (isXXTEA)
    {
        //decrypt XXTEA
        xxtea_long  len = 0;
        buffer = xxtea_decrypt(buf+decode->m_xxteaSignLen, (xxtea_long)size -(xxtea_long)decode->m_xxteaSignLen, (unsigned char*)decode->m_xxteaKey, (xxtea_long)decode->m_xxteaKeyLen, &len);
        delete [] buf;
        buf = NULL;
        //cocos2d::log("decodeData=b===%d == %d", size, len);
        size = len;
    }
    else
    {
        buffer = buf;
    }
    
    if (pSize)
    {
        *pSize = size;
    }
    return buffer;
}

unsigned char* ResourcesDecode::delSyLine(unsigned char* buf, ssize_t size, ssize_t *pSize){
#if (CC_TARGET_PLATFORM == CC_PLATFORM_IOS) 
    bool isDescLine = true;
    int n = 0;
    for (n = 0; isDescLine && n < m_descLineLen && n < size; ++n)
    {
        isDescLine = (buf[n] == m_descLine[n]);
    }
    if(isDescLine) {
        while((++n) < size){
            if(buf[n] == '\n' || buf[n] == '\r') break;
        }
        ++n;
        //cocos2d::log("delSyLine=b===%d == %d", n, size);
        size = size - n;
        unsigned char* buffer = (unsigned char*)malloc(sizeof(unsigned char) * size);
        memcpy(buffer, buf + n, size);
        delete [] buf;
        buf = NULL;
        *pSize = size;
        return buffer;
    } else {
        *pSize = size;
        return buf;
    }
#endif
    *pSize = size;
    return buf;
}
