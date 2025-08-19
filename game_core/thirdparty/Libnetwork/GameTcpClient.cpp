#include "Libnetwork/GameTcpClient.h"

#include <event2/event.h>

#include <event2/buffer.h>

#include <event2/bufferevent.h>

#include <assert.h>

#include "Libnetwork/TcpMessage.h"

namespace GameNet
{
    GameTcpClient::GameTcpClient()
    {
        
    }
    
    GameTcpClient::~GameTcpClient()
    {
        
    }

	bool GameTcpClient::Send( NetID netid, short cmd, const char *data, unsigned int len )
	{
		InnerClientMsgHead head;
		head.len = (unsigned short)sizeof(head.cmd) + (unsigned short)len;
		head.cmd = cmd;

		char* buf = m_send_buf;
		buf += WriteItemToBuf(buf, head.len);
		buf += WriteItemToBuf(buf, head.cmd);
		memcpy(buf, data, len);
		buf += len;
		return SendBinaryImpl(netid, m_send_buf, head.len + sizeof(int));
	}

	void GameTcpClient::RecvBinaryImpl( ConnectPoint* cp )
	{
		//char buf[1024];
		//int n;
		struct evbuffer *input = bufferevent_get_input(cp->bev);
		//while ((n = evbuffer_remove(input, buf, sizeof(buf))) > 0) {
		//	fwrite(buf, 1, n, stdout);
		//}

		do 
		{
			size_t total_len = evbuffer_get_length(input);
			if (total_len < sizeof(InnerServerMsgHead))
			{
				break;		//no enough head size
			}

			char read_buf[sizeof(InnerServerMsgHead)];
			char* tmp_buf = read_buf;

			evbuffer_copyout(input, tmp_buf, sizeof(InnerServerMsgHead));
		
			InnerServerMsgHead server_head;
			int read_size = 0;
			server_head.len = ReadItemFromBuf(tmp_buf, (int)0, read_size);


			tmp_buf += read_size;
			server_head.cmd = ReadItemFromBuf(tmp_buf, (unsigned short)0, read_size);
			tmp_buf += read_size;
			//int flag = ReadItemFromBuf(tmp_buf, (char)0, read_size);
			//tmp_buf += read_size;
			if (server_head.len + sizeof(int) > total_len || server_head.len == 0)
			{
				break;		//no enough message size, handle next time
			} 
			evbuffer_drain(input, sizeof(InnerServerMsgHead));	//remove head 
			
			TcpMessageRecvData* recv_data_msg = new TcpMessageRecvData(server_head.len - sizeof(short), cp->net_id, server_head.cmd, false);
			if (recv_data_msg->save_data_len > 0)
			{
				int real_read_len = evbuffer_remove(input, recv_data_msg->save_data_ptr, recv_data_msg->save_data_len);
				assert(real_read_len == recv_data_msg->save_data_len && "evbuffer remove not enough data length!");
			}
			AddToMessageArray(recv_data_msg);
			
		} while (1);
	}

}
