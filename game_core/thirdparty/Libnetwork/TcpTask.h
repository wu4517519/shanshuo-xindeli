#ifndef TcpTask_h__
#define TcpTask_h__

#include <event2/util.h>
#include "TcpPrerequires.h"

namespace GameNet
{
	enum TcpTaskType
	{
		TTT_UNKNOWN = 0,
		TTT_ADD_SYNC_CONNECT = 1,
		TTT_ADD_ASYNC_CONNECT = 2,
		TTT_SEND_DATA = 3,		//when event not create, use task to send data
		TTT_DISCONNECT = 4,		
		TTT_STOP_SERVICE = 5,
	};


	class TcpTask
	{
	public:
		TcpTask():task_type(TTT_UNKNOWN){}

		virtual ~TcpTask(){}

		TcpTaskType task_type;
	};

	class TcpTaskAddSyncConnect:public TcpTask
	{
	public:
		TcpTaskAddSyncConnect()
		{
			task_type = TTT_ADD_SYNC_CONNECT;
			sync_conn_socket = 0;
			net_id = 0;
		}

		evutil_socket_t sync_conn_socket;
		NetID			net_id;
	};

	class TcpTaskAddAsyncConnect:public TcpTask
	{
	public:
		TcpTaskAddAsyncConnect()
		{
			task_type = TTT_ADD_ASYNC_CONNECT;
			port = 0;
			memset(home_name, 0, sizeof(home_name));
		}

		char			home_name[256];
		Port			port;
		NetID			net_id;
	};

	class TcpTaskSendData:public TcpTask
	{
	public:
		TcpTaskSendData(const char* data_ptr, unsigned int data_len)
		{
			task_type = TTT_SEND_DATA;
			save_data_len = data_len;
			if(data_len > 0)
			{
				save_data_ptr = new char[data_len];
				memcpy(save_data_ptr, data_ptr, data_len);
			}
			else
			{
				save_data_ptr = 0;
			}
		}

		~TcpTaskSendData()
		{
			delete save_data_ptr;
			save_data_ptr = 0;
			save_data_len = 0;
		}

		char*			save_data_ptr;
		unsigned int	save_data_len;
		NetID			net_id;
	};

	class TcpTaskDisconnect:public TcpTask
	{
	public:
		TcpTaskDisconnect()
		{
			task_type = TTT_DISCONNECT;
		}
		~TcpTaskDisconnect(){}

		NetID net_id;
	};

	class TcpTaskStopService:public TcpTask
	{
	public:
		TcpTaskStopService()
		{
			task_type = TTT_STOP_SERVICE;
		}
		~TcpTaskStopService(){}
	};
}


#endif // TcpTask_h__
