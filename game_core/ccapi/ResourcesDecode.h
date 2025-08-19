//
//  ResourcesDecode.h
//  newGame
//
//  Created by jinda.w on 14-7-28.
//
//

#ifndef __newGame__ResourcesDecode__
#define __newGame__ResourcesDecode__

#include "platform/CCPlatformMacros.h"
#include "platform/CCFileUtils.h"
#include <iostream>

class CC_DLL ResourcesDecode
{
public:
    unsigned char* getFileData(const char* pszFileName, const char* pszMode, ssize_t *pSize);
    
    unsigned char* decodeData(unsigned char* buf, ssize_t size, ssize_t *pSize);
    
    static ResourcesDecode* sharedDecode();
    
    void setXXTeaKey(const char* xxtea, int xxteakeyLen, const char* xxteaSign, int xxteaSignLen);
    void cleanupXXTEAKeyAndSign(void);
    
private:
    static ResourcesDecode* m_resourcesDecode;
    ResourcesDecode();
    ResourcesDecode(ResourcesDecode& other);
    const ResourcesDecode& operator= (ResourcesDecode& other);
    unsigned char* delSyLine(unsigned char* buf, ssize_t size, ssize_t *pSize);
public:
    bool m_xxteaEnabled;
    char* m_xxteaKey;
    int m_xxteaKeyLen;
    char* m_xxteaSign;
    int m_xxteaSignLen;
    char* m_descLine;
    int m_descLineLen;
};

#endif /* defined(__newGame__ResourcesDecode__) */
