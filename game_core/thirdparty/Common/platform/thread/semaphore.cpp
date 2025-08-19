


#include "semaphore.h"
#include <time.h>
#include <stdio.h>
#include <string.h>

#ifdef WIN32

static const long INIFINIT_COUNT = 999999;

Semaphore::Semaphore(int initcount)
{
	m_Semaphore = CreateSemaphore(NULL, initcount, INIFINIT_COUNT, NULL); 
}
Semaphore::~Semaphore()
{
	CloseHandle(m_Semaphore);
}

int Semaphore::TryDown(unsigned long timeout_millsec)
{
	DWORD ret = WaitForSingleObject(m_Semaphore, timeout_millsec);
	if ( ret == WAIT_OBJECT_0 )
	{
		return Succeed;
	}
	else if ( ret == WAIT_TIMEOUT )
	{
		return Timeout;
	}
	else
	{
		return Fail;
	}
}

void Semaphore::Down()
{
	WaitForSingleObject(m_Semaphore, INFINITE);
}
void Semaphore::Up()
{
	ReleaseSemaphore(m_Semaphore, 1, NULL);
}

#endif


#if defined(CC_TARGET_OS_IPHONE) || defined(__unix) || defined(ANDROID) || defined(CC_TARGET_OS_MAC)
#include <errno.h>
//#if defined(ANDROID) || defined(CC_TARGET_OS_MAC)
#include <fcntl.h>
//#endif
Semaphore::Semaphore(int initcount)
{
#ifdef ANDROID
    sem_init(&m_Semaphore, 0, initcount);
#else
	timeval temp_timeval;
	gettimeofday(&temp_timeval, NULL);
	memset(sem_name, 0,50);
	sprintf(sem_name, "Semaphore%ld%d", temp_timeval.tv_sec, temp_timeval.tv_usec);
    m_Semaphore = sem_open(sem_name, O_CREAT, 0644, initcount);
    //m_Semaphore = sem_open(sem_name, 0x1200, 0644, initcount);
#endif
}
Semaphore::~Semaphore()
{
#ifdef ANDROID
	sem_destroy(&m_Semaphore);
#else
	sem_close(m_Semaphore);
	sem_unlink(sem_name);
#endif
}

int Semaphore::TryDown(unsigned long timeout_millsec)
{
#if defined(CC_TARGET_OS_IPHONE) || defined(__unix) || defined(ANDROID) || defined(CC_TARGET_OS_MAC)
	timeval t;
	gettimeofday(&t, NULL);
	t.tv_sec += timeout_millsec / 1000;
	t.tv_usec += (timeout_millsec % 1000) * 1000 * 1000;
	while(1){
	    timeval t_in_while;
	    gettimeofday(&t_in_while, NULL);
#ifdef ANDROID
	    int res = sem_trywait(&m_Semaphore);
#else
	    int res = sem_trywait(m_Semaphore);
#endif
	    if (res == 0)
	    {
		    return Succeed;
	    }
	    if (t_in_while.tv_sec > t.tv_sec || (t_in_while.tv_sec == t.tv_sec && t_in_while.tv_sec > t.tv_usec))
	    {
			return Timeout;
	    }
	}
	if ( errno == ETIMEDOUT )
	{
		return Timeout;
	}
	else if(errno != EAGAIN)
	{
		return Fail;
	}
#else
	timespec t;
	clock_gettime(CLOCK_REALTIME, &t);
	t.tv_sec += timeout_millsec / 1000;
	t.tv_nsec += (timeout_millsec % 1000) * 1000 * 1000;
	if ( 0 == sem_timedwait(&m_Semaphore, &t) )
	{
		return Succeed;
	}
	
	if ( errno == ETIMEDOUT )
	{
		return Timeout;
	}
	else
	{
		return Fail;
	}
#endif
}

void Semaphore::Down()
{
#ifdef ANDROID
    sem_wait(&m_Semaphore);
#else
    sem_wait(m_Semaphore);
#endif
}
void Semaphore::Up()
{
#ifdef ANDROID
    sem_post(&m_Semaphore);
#else
    sem_post(m_Semaphore);
#endif
}


#endif
