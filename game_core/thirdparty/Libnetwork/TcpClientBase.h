#ifndef TcpClientBase_h__
#define TcpClientBase_h__

#include <vector>
#include <map>
#include <string>

#include "TcpPrerequires.h"
#include "Common/platform/thread/thread.h"
#include "Common/platform/thread/mutex.h"
#include "platform/CCPlatformMacros.h"

extern "C"
{
	struct event_base;
	struct evdns_base;
	struct event;
	struct timeval;
	struct bufferevent;
};

namespace GameNet
{
	class TcpTask;
	typedef std::vector<TcpTask*> TcpTaskArray;

	class TcpMessage;
	typedef std::vector<TcpMessage*> TcpMessageArray;

	class TcpClientBase;
	struct ConnectPoint
	{
		TcpClientBase*	parent;
		bufferevent*	bev;
		NetID			net_id;
		std::string		host_name;
		Port			host_port;
	};

	typedef std::map<NetID, ConnectPoint*> ConnectPointMap;


	typedef void (*MsgFuncRecvData)(NetID, short, bool, const char*, unsigned int);
	typedef void (*MsgFuncDisconnect)(NetID, bool, const std::string&);
	typedef void (*MsgFuncConnect)(bool, NetID, const std::string&, Port);

	class CC_DLL TcpClientBase
	{
	public:
		TcpClientBase();
		virtual ~TcpClientBase();

		void Start();

		void Stop();

		void Update();

		////bool Connect(IP ip, Port port, NetID *netid_out);

		bool Connect(const char *ip, Port port, NetID *netid_out);

		bool ConnectAsyn(const char *ip, Port port, NetID *handle, unsigned long time_out=3000);

		////bool ConnectAsyn(IP ip, Port port, int *handle, unsigned long time_out=3000);

		void Disconnect(NetID id);

		bool SendBinaryImpl(NetID netid, const char *data, unsigned int len);

		const char* GetPeerName(NetID netid);

		void _OnHandleQuestTimer();

		void _OnHandleCPReadData(ConnectPoint* cp);

		void _OnHandleCPConnect(ConnectPoint* cp);

		void _OnHandleCPDisconnect(ConnectPoint* cp, bool has_error, const std::string& error_msg);
	
		void BindCallbacks(MsgFuncConnect conn_func, 
			MsgFuncDisconnect disconn_func,
			MsgFuncRecvData recv_func);
		void ClearCallbacks();
		void ThreadHandle();
	protected:
		void InitCommonTimeout(event_base* base);
		
		void AddToTaskArray(TcpTask* task);
		void AddStopServiceTask();

		void AddToMessageArray(TcpMessage* msg);

		//need override for divide messages
		virtual void RecvBinaryImpl(ConnectPoint* cp);
		//ConnectPointPtr GetConnectPoint(NetID id);
	protected:
		event_base* m_event_base;
		evdns_base* m_evdns_base;
		event* m_quest_timer;
		Thread m_thread;
		int m_net_id_count;
		Mutex m_net_id_mutex;

		Mutex m_tcp_task_mutex;
		TcpTaskArray m_task_array;

		timeval* m_common_timeout;

		ConnectPointMap m_connect_point_map;
		Mutex m_cp_mutex;

		Mutex m_tcp_msg_mutex;
		TcpMessageArray m_message_array;

		MsgFuncRecvData		m_recv_data_callback;
		MsgFuncDisconnect	m_disconnect_callback;
		MsgFuncConnect		m_connect_callback;
        bool m_conning_lock = false;

	};

}


#endif // TcpClientBase_h__
