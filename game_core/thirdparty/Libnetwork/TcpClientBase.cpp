#include "TcpClientBase.h"

#include <errno.h>

#include <event2/event.h>
#include <event2/buffer.h>
#include <event2/bufferevent.h>
#include <event2/thread.h>
#include <event2/dns.h>

#include <assert.h>

#include "TcpTask.h"
#include "TcpMessage.h"
#include "game_core.h"

#if defined(ANDROID)
#   include <sys/select.h>
#   include <sys/socket.h>
#   include <arpa/inet.h>
#endif


namespace GameNet
{

	void quest_handle_timer_cb(int sock, short which, void *arg) {
		TcpClientBase* tcp_base = (TcpClientBase*)arg;
		tcp_base->_OnHandleQuestTimer();
	}


	void conn_point_read_cb(struct bufferevent *bev, void *ptr)
	{
		ConnectPoint* cp = (ConnectPoint*)ptr;
		cp->parent->_OnHandleCPReadData(cp);
	}

	void conn_point_event_cb(struct bufferevent *bev, short events, void *ptr)
	{
		ConnectPoint* cp = (ConnectPoint*)ptr;

		if (events & BEV_EVENT_CONNECTED) 
		{
			cp->parent->_OnHandleCPConnect(cp);
            printf("net id %d connected!\n", cp->net_id);
		} 
		else if (events & (BEV_EVENT_ERROR|BEV_EVENT_EOF)) 
		{
			//struct event_base *base = ptr;
			if (events & BEV_EVENT_ERROR) {
				int err = bufferevent_socket_get_dns_error(bev);
				if (err)
                {
					printf("DNS error: %s\n", evutil_gai_strerror(err));
                }

				evutil_socket_t sock = bufferevent_getfd(cp->bev);
				err = evutil_socket_geterror(sock);
				if(err)
				{
					printf("Sock error: %s\n", evutil_socket_error_to_string(err));
				}
			}
			cp->parent->_OnHandleCPDisconnect(cp, true, "event disconnect cb");
			//bufferevent_free(bev);
			////event_base_loopexit(base, NULL);
		}
	}
	//-------------------------------------------------------------
	static DWORD EventLoop(void *param)
	{
		TcpClientBase *client_base = (TcpClientBase *)param;
		client_base->ThreadHandle();

		return 0;
	}

	TcpClientBase::TcpClientBase():
		m_event_base(0)
		,m_evdns_base(0)
		,m_quest_timer(0)
		,m_net_id_count(0)
	{
		m_common_timeout = new timeval();
		m_common_timeout->tv_sec = 0;
		m_common_timeout->tv_usec = 10*1000; //10ms
	}

	TcpClientBase::~TcpClientBase()
	{
		delete m_common_timeout;
		m_common_timeout = NULL;
	}

	void TcpClientBase::Start()
	{
#ifdef WIN32
		struct WSAData wsa;
		WORD sockVersion = MAKEWORD(2, 2);
		int ret = (int)WSAStartup(sockVersion, &wsa);	
		evthread_use_windows_threads();
#else
		evthread_use_pthreads();
#endif
		m_thread.Run(EventLoop, this);
	}

	void TcpClientBase::Stop()
	{
		//m_need_stop = true;
		AddStopServiceTask();
		m_thread.Join();

		for (int i = 0; i < (int)m_task_array.size(); i++)
		{
			TcpTask* base_task = m_task_array[i];
			delete base_task;
			base_task = NULL;
		}
		m_task_array.clear();


		for (int i = 0; i < (int)m_message_array.size(); i++)
		{
			TcpMessage* tcp_msg = m_message_array[i];
			delete tcp_msg;
			tcp_msg = NULL;
		}
		m_message_array.clear();

#ifdef WIN32
		WSACleanup();
#endif
	}

	void TcpClientBase::Update()
	{
		TcpMessageArray tmp_array;
		m_tcp_msg_mutex.Lock();
		tmp_array.swap(m_message_array);
		m_tcp_msg_mutex.Unlock();

		for (int i = 0; i < (int)tmp_array.size(); i++)
		{
			TcpMessage* tcp_msg = tmp_array[i];
			switch (tcp_msg->message_type)
			{
			case TcpMessage::MT_CONNECTED:
				{
					TcpMessageConnect* conn_msg = (TcpMessageConnect*)tcp_msg;
					if(m_connect_callback)
					{
                        //conn_msg->host_name, conn_msg->host_port
						m_connect_callback(conn_msg->is_async, conn_msg->net_id, conn_msg->host_name, conn_msg->host_port);
					}
				}
				break;
			case TcpMessage::MT_RECV_DATA:
				{
					TcpMessageRecvData* recv_msg = (TcpMessageRecvData*)tcp_msg;
					if(m_recv_data_callback)
					{
						m_recv_data_callback(recv_msg->net_id, recv_msg->cmd, recv_msg->is_zip, recv_msg->save_data_ptr, recv_msg->save_data_len);
					}
				}
				break;
			case TcpMessage::MT_DISSCONNECT:
				{
					TcpMessageDisconnect* disconnect_msg = (TcpMessageDisconnect*)tcp_msg;
					if(m_disconnect_callback)
					{
						m_disconnect_callback(disconnect_msg->net_id, disconnect_msg->has_error, disconnect_msg->error_message);
					}
				}
				break;
			default:
				break;
			}

			delete tcp_msg;
			tcp_msg = NULL;
		}
		tmp_array.clear();
	}

	////bool TcpClientBase::Connect( IP ip, Port port, NetID *netid_out)
	////{
	////	int ret = 0;
	////	*netid_out = 0;
	////	sockaddr_in server_adr;
	////	memset(&server_adr, 0, sizeof(sockaddr_in));
	////	server_adr.sin_family = AF_INET;
	////	server_adr.sin_addr.s_addr = htonl(ip);
	////	server_adr.sin_port = htons(port);

	////	evutil_socket_t sock = socket(AF_INET, SOCK_STREAM, IPPROTO_TCP);
	////	if(sock < 0)
	////	{
	////		return false;
	////	}

	////	/* 尝试连线*/
	////	if(connect(sock, (sockaddr*)&server_adr,sizeof(server_adr))<0)
	////	{
	////		evutil_closesocket(sock);
	////		return false;
	////	}
	////	else
	////	{
	////		evutil_make_socket_nonblocking(sock);
	////		NetID client_id = ++m_net_id_count;
	////		*netid_out = client_id;
	////		TcpTaskAddSyncConnect* sync_conn_task = new TcpTaskAddSyncConnect();
	////		sync_conn_task->net_id = client_id;
	////		sync_conn_task->sync_conn_socket = sock;
	////		{
	////			std::lock_guard<std::mutex> lock(m_tcp_task_mutex);
	////			m_task_array.push_back(TcpTaskPtr(sync_conn_task));
	////		}
	////		return true;
	////	}
	////	return false;
	////}

	bool TcpClientBase::Connect( const char *ip, Port port, NetID *netid_out)
	{
		*netid_out = 0;
		char port_buf[6];
		struct evutil_addrinfo hints;
		struct evutil_addrinfo *answer = NULL;
		int err;
		evutil_socket_t sock;

		/* Convert the port to decimal. */
		evutil_snprintf(port_buf, sizeof(port_buf), "%d", (int)port);

		/* Build the hints to tell getaddrinfo how to act. */
		memset(&hints, 0, sizeof(hints));
		hints.ai_family = AF_UNSPEC; /* v4 or v6 is fine. */
		hints.ai_socktype = SOCK_STREAM;
		hints.ai_protocol = IPPROTO_TCP; /* We want a TCP socket */
		/* Only return addresses we can use. */
		hints.ai_flags = EVUTIL_AI_ADDRCONFIG;

		/* Look up the hostname. */
		err = evutil_getaddrinfo(ip, port_buf, &hints, &answer);
		if (err != 0) {
			fprintf(stderr, "Error while resolving '%s': %s",
				ip, evutil_gai_strerror(err));
			return false;
		}

		/* If there was no error, we should have at least one answer. */
		assert(answer);
		/* Just use the first answer. */
		sock = socket(answer->ai_family,
					  answer->ai_socktype,
					  answer->ai_protocol);
		if (sock < 0)
		{
			return false;
		}
		if (connect(sock, answer->ai_addr, answer->ai_addrlen) < 0) 
		{
			/* Note that we're doing a blocking connect in this function.
			 * If this were nonblocking, we'd need to treat some errors
			 * (like EINTR and EAGAIN) specially. */
			evutil_closesocket(sock);
			return false;
		}
		else
		{
			evutil_make_socket_nonblocking(sock);
			m_net_id_mutex.Lock();
			NetID client_id = ++m_net_id_count;
			m_net_id_mutex.Unlock();
			*netid_out = client_id;
			TcpTaskAddSyncConnect* sync_conn_task = new TcpTaskAddSyncConnect();
			sync_conn_task->net_id = client_id;
			sync_conn_task->sync_conn_socket = sock;
			AddToTaskArray(sync_conn_task);
			return true;
		}
	}

	bool TcpClientBase::ConnectAsyn( const char *ip, Port port, NetID *handle, unsigned long time_out/*=3000*/ )
	{
		int ret = 0;
		*handle = 0;

		m_net_id_mutex.Lock();
		NetID client_id = ++m_net_id_count;
		m_net_id_mutex.Unlock();
		*handle = client_id;
		TcpTaskAddAsyncConnect* async_conn_task = new TcpTaskAddAsyncConnect();
		async_conn_task->net_id = client_id;
		strncpy(async_conn_task->home_name, ip, sizeof(async_conn_task->home_name));
		async_conn_task->port = port;
		AddToTaskArray(async_conn_task);

		return true;
	}

	////bool TcpClientBase::ConnectAsyn( IP ip, Port port, int *handle, unsigned long time_out/*=3000*/ )
	////{
	////	return false;
	////}

	void TcpClientBase::Disconnect( NetID id )
	{
		TcpTaskDisconnect* dis_conn_task = new TcpTaskDisconnect();
		dis_conn_task->net_id = id;
		AddToTaskArray(dis_conn_task);
	}

	bool TcpClientBase::SendBinaryImpl( NetID netid, const char *data, unsigned int len )
	{
		m_cp_mutex.Lock();

		ConnectPoint *tmp_ptr;
		bufferevent* inner_be = 0;
		//len = len - sizeof(short);   // 补充包头
		tmp_ptr = m_connect_point_map[netid];
		if(tmp_ptr)
		{
			inner_be = tmp_ptr->bev;
			bufferevent_lock(inner_be);
			// int ret = bufferevent_write(inner_be, data, len + sizeof(int));
			int ret = bufferevent_write(inner_be, data, len);
			bufferevent_unlock(inner_be);
		}
		else
		{
			// TcpTaskSendData* send_data_task = new TcpTaskSendData(data, len + sizeof(int));
			TcpTaskSendData* send_data_task = new TcpTaskSendData(data, len);
			send_data_task->net_id = netid;
			AddToTaskArray(send_data_task);
		}
		m_cp_mutex.Unlock();
		return true;
	}

	const char* TcpClientBase::GetPeerName( NetID netid )
	{
		return 0;
	}

	void TcpClientBase::ThreadHandle()
	{
		m_event_base = event_base_new();
		// m_evdns_base = evdns_base_new(m_event_base, 1);
		InitCommonTimeout(m_event_base);
		m_quest_timer = evtimer_new(m_event_base, quest_handle_timer_cb, this);
		evtimer_add(m_quest_timer, m_common_timeout);

		event_base_loop(m_event_base, 0);

		event_free(m_quest_timer);
		// evdns_base_free(m_evdns_base, 0);
		event_base_free(m_event_base);
		m_evdns_base = 0;
		m_event_base = 0;
		m_quest_timer = 0;
	}

	void TcpClientBase::InitCommonTimeout(event_base* base)
	{
		timeval tv_in = *m_common_timeout;
		const timeval *tv_out = event_base_init_common_timeout(base, &tv_in);
		memcpy(m_common_timeout, tv_out, sizeof(struct timeval));
	}

	void TcpClientBase::_OnHandleQuestTimer()
	{
		int ret = 0;

		if (!evtimer_pending(m_quest_timer, NULL)) {
			event_del(m_quest_timer);
			evtimer_add(m_quest_timer, m_common_timeout);
		}


		//handle quest
		TcpTaskArray tmp_array;
		m_tcp_task_mutex.Lock();
		tmp_array.swap(m_task_array);
		m_tcp_task_mutex.Unlock();

		for (size_t i = 0; i < tmp_array.size(); i++)
		{
			TcpTask* base_task = tmp_array[i];
			switch (tmp_array[i]->task_type)
			{
			case TTT_ADD_SYNC_CONNECT:
				{
					m_cp_mutex.Lock();

					TcpTaskAddSyncConnect* sync_conn_task = (TcpTaskAddSyncConnect*)base_task;
					int opt = BEV_OPT_CLOSE_ON_FREE | BEV_OPT_THREADSAFE;
					bufferevent* bev = bufferevent_socket_new(m_event_base, sync_conn_task->sync_conn_socket, opt);
					ConnectPoint* point = new ConnectPoint();
					point->bev = bev;
					point->net_id = sync_conn_task->net_id;
					point->parent = this;
                    m_conning_lock = true;
					bufferevent_setcb(bev, conn_point_read_cb, NULL, conn_point_event_cb, point);
					m_connect_point_map[point->net_id] = point;
					bufferevent_enable(bev, EV_READ|EV_WRITE);

                    m_conning_lock = false;
					m_cp_mutex.Unlock();
				}
				break;
			case TTT_ADD_ASYNC_CONNECT:
				{
                    // GAME_T_INFO("=================async_start");
					m_cp_mutex.Lock();
                    TcpTaskAddAsyncConnect* async_conn_task = (TcpTaskAddAsyncConnect*)base_task;
                    int opt = BEV_OPT_CLOSE_ON_FREE | BEV_OPT_THREADSAFE;
                    bufferevent* bev = bufferevent_socket_new(m_event_base, -1, opt);
                    ConnectPoint* point = new ConnectPoint();
                    point->bev = bev;
                    point->net_id = async_conn_task->net_id;
                    point->parent = this;
                    point->host_name = async_conn_task->home_name;
                    point->host_port = async_conn_task->port;
                    bufferevent_setcb(bev, conn_point_read_cb, NULL, conn_point_event_cb, point);
                    m_connect_point_map[point->net_id] = point;
                    ret = bufferevent_enable(bev, EV_READ|EV_WRITE);
                    m_conning_lock = true;
                    // GAME_T_INFO("=================async_connect");
                    ret = bufferevent_socket_connect_hostname(
                            bev, m_evdns_base, AF_UNSPEC, async_conn_task->home_name, async_conn_task->port);
                    m_conning_lock = false;
                    // GAME_T_INFO("=================async_end");
					m_cp_mutex.Unlock();
				}
				break;
			case TTT_STOP_SERVICE:
				{
					m_cp_mutex.Lock();
					event_base_loopexit(m_event_base, 0);
					m_cp_mutex.Unlock();
				}
				break;
			case TTT_SEND_DATA:
				{
					m_cp_mutex.Lock();

					ConnectPoint *cp;
					TcpTaskSendData* send_data_task = (TcpTaskSendData*)base_task;
					cp = m_connect_point_map[send_data_task->net_id];
					if(cp)
					{
						bufferevent_write(cp->bev, send_data_task->save_data_ptr, send_data_task->save_data_len);
					}

					m_cp_mutex.Unlock();
				}
				break;
			case TTT_DISCONNECT:
				{
					m_cp_mutex.Lock();

					TcpTaskDisconnect* dis_conn_task = (TcpTaskDisconnect*)base_task;
					ConnectPoint *cp_ptr = m_connect_point_map[dis_conn_task->net_id];
					if(cp_ptr)
					{
						m_connect_point_map.erase(dis_conn_task->net_id);
						bufferevent_free(cp_ptr->bev);		//free the bufferevent

						TcpMessageDisconnect* dis_conn = new TcpMessageDisconnect();
						dis_conn->has_error = true;
						dis_conn->error_message = "disconnect self";
						dis_conn->net_id = cp_ptr->net_id;

						AddToMessageArray(dis_conn);
						delete cp_ptr;
					}

					m_cp_mutex.Unlock();
				}
				break;
			default:
				break;
			}

			delete base_task;
			base_task = NULL;
		}
	}

	void TcpClientBase::_OnHandleCPReadData( ConnectPoint* cp )
	{
		RecvBinaryImpl(cp);
	}

	void TcpClientBase::_OnHandleCPConnect( ConnectPoint* cp )
	{
		TcpMessageConnect* conn = new TcpMessageConnect();
		conn->net_id = cp->net_id;
		conn->is_async = true;
		conn->host_name = cp->host_name;
		conn->host_port = cp->host_port;
		AddToMessageArray(conn);
	}

	void TcpClientBase::_OnHandleCPDisconnect( ConnectPoint* cp, bool has_error, const std::string& error_msg )
	{
        if(m_conning_lock){
            m_cp_mutex.Unlock();
        }
		TcpMessageDisconnect* dis_conn = new TcpMessageDisconnect();
		dis_conn->has_error = has_error;
		dis_conn->error_message = error_msg;
		dis_conn->net_id = cp->net_id;

		AddToMessageArray(dis_conn);

		bufferevent* bev = cp->bev;
		m_cp_mutex.Lock();
		m_connect_point_map.erase(cp->net_id);
		delete cp;
		bufferevent_free(bev);		//free the bufferevent
		m_cp_mutex.Unlock();
	}

	void TcpClientBase::AddToTaskArray( TcpTask* task )
	{
		m_tcp_task_mutex.Lock();
		m_task_array.push_back(task);
		m_tcp_task_mutex.Unlock();
	}

	void TcpClientBase::AddStopServiceTask()
	{
		TcpTask* stop_task = new TcpTaskStopService();
		AddToTaskArray(stop_task);
	}

	void TcpClientBase::AddToMessageArray( TcpMessage* msg )
	{
		m_tcp_msg_mutex.Lock();
		m_message_array.push_back(msg);
		m_tcp_msg_mutex.Unlock();
	}

	void TcpClientBase::RecvBinaryImpl( ConnectPoint* cp )
	{
		char buf[1024];
		int n;
		struct evbuffer *input = bufferevent_get_input(cp->bev);
		while ((n = evbuffer_remove(input, buf, sizeof(buf))) > 0) {
			fwrite(buf, 1, n, stdout);
		}
	}

	void TcpClientBase::BindCallbacks(MsgFuncConnect conn_func, MsgFuncDisconnect disconn_func, MsgFuncRecvData recv_func )
	{
		m_connect_callback = conn_func;
		m_disconnect_callback = disconn_func;
		m_recv_data_callback = recv_func;
	}

	void TcpClientBase::ClearCallbacks()
	{
		m_connect_callback = MsgFuncConnect();
		m_disconnect_callback = MsgFuncDisconnect();
		m_recv_data_callback = MsgFuncRecvData();
	}



}

