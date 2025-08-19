

#ifndef LS_SEMAPHORE_H
#define LS_SEMAPHORE_H



#if defined(__linux__) || defined(CC_TARGET_OS_IPHONE) || defined(ANDROID) || defined(CC_TARGET_OS_MAC)
#if defined(CC_TARGET_OS_IPHONE) || defined(CC_TARGET_OS_MAC)
#include <sys/time.h>
#endif
#include "Common/platform/semaphore.h"
#endif


#ifdef WIN32
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#endif

#ifndef PTW32_CONFIG_H
#  if defined(WINCE)
#    define NEED_ERRNO
#    define NEED_SEM
#  endif
#  if defined(_UWIN) || defined(__MINGW32__)
#    define HAVE_MODE_T
#  endif
#endif

class Semaphore
{
public:

	enum
	{
		Fail = -1,
		Succeed = 0,
		Timeout = 1,
	};
	Semaphore(int initcount);
	~Semaphore();

	int TryDown(unsigned long timeout_millsec);
	void Down();
	void Up();
private:
	Semaphore(const Semaphore&);
	Semaphore& operator=(const Semaphore&);

#ifdef WIN32
	HANDLE m_Semaphore;
#endif

#if defined(CC_TARGET_OS_IPHONE) || defined(CC_TARGET_OS_MAC)
	sem_t *m_Semaphore;
	char sem_name[50];
#endif
#ifdef ANDROID
	sem_t m_Semaphore;
#endif

};


#endif
