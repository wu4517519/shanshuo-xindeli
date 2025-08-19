
#ifndef SEMAPHORE_H
#define SEMAPHORE_H


/*
  need -lrt in linux
*/
#if defined(CC_TARGET_OS_IPHONE) || defined(__unix) || defined(ANDROID) || defined(CC_TARGET_OS_MAC)
#include <pthread.h>
#endif

#ifdef WIN32
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#endif

class Event
{
 public:
	enum
	{	
		Fail = -1,
		Succeed = 0,
		Timeout = 1,
	};
	
	Event();
	~Event();

	bool Wait();
	//return 0 if wait complete, return 1 if timeout, return -1 if error
	int Wait(unsigned long millsecond);
	bool Signal();
private:
	Event(const Event&); 
	Event& operator=(const Event&);
	
#if defined(CC_TARGET_OS_IPHONE) || defined(__unix) || defined(ANDROID) || defined(CC_TARGET_OS_MAC)
	pthread_cond_t m_Cond;
	pthread_mutex_t m_Mutex;
#endif

#ifdef WIN32
	HANDLE m_Event;
#endif
};


#endif /* SEMAPHORE_H */
