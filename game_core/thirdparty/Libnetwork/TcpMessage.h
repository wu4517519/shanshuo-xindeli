#ifndef TcpMessage_h__
#define TcpMessage_h__

#include <string>

#include "TcpPrerequires.h"

namespace GameNet
{
	class TcpMessage
	{
	public:
		enum MessageType
		{
			MT_UNKNOWN = 0,
			MT_CONNECTED = 1,
			MT_RECV_DATA = 2,
			MT_DISSCONNECT = 3,
		};

		TcpMessage():message_type(MT_UNKNOWN){}

		virtual ~TcpMessage(){}

		MessageType message_type;
	};

	class TcpMessageConnect: public TcpMessage
	{
	public:
		TcpMessageConnect()
		{
			message_type = MT_CONNECTED;
			net_id = 0;
			is_async = false;
			host_port = 0;
		}

		NetID		net_id;
		bool		is_async;
		std::string host_name;
		Port		host_port;
	};

	class TcpMessageDisconnect: public TcpMessage
	{
	public:
		TcpMessageDisconnect()
		{
			message_type = MT_DISSCONNECT;
			net_id = 0;
			has_error = false;
		}

		NetID net_id;
		bool  has_error;
		std::string error_message;
	};

	class TcpMessageRecvData: public TcpMessage
	{
	public:
		TcpMessageRecvData(char* data_ptr, unsigned int data_len, NetID src_net_id, short src_cmd, bool src_zip)
		{
			message_type = MT_RECV_DATA;

			save_data_len = data_len;
			if(data_len > 0 && data_len < 65536)
			{
				save_data_ptr = new char[data_len];
				memcpy(save_data_ptr, data_ptr, data_len);
			}
			else
			{
				save_data_ptr = 0;
				save_data_len = 0;
			}

			net_id = src_net_id;
			cmd = src_cmd;
			is_zip = src_zip;
		}

		TcpMessageRecvData(unsigned int data_len, NetID src_net_id, short src_cmd, bool src_zip)
		{
			message_type = MT_RECV_DATA;

			save_data_len = data_len;
			if(data_len > 0 && data_len < 65536)
			{
				save_data_ptr = new char[data_len];
			}
			else
			{
				save_data_ptr = 0;
				save_data_len = 0;
			}

			net_id = src_net_id;
			cmd = src_cmd;
			is_zip = src_zip;
		}

		~TcpMessageRecvData()
		{
			if(save_data_ptr)
			{
				delete save_data_ptr;
				save_data_ptr = 0;
				save_data_len = 0;
			}
		}

		NetID net_id;
		short cmd;
		bool  is_zip;

		char*			save_data_ptr;
		unsigned int	save_data_len;
	};
}

#endif // TcpMessage_h__
