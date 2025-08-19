#ifndef GameTcpClient_h__
#define GameTcpClient_h__

#include "TcpClientBase.h"



namespace GameNet
{
#pragma pack(push) 
#pragma pack(1)

	//message head for received server info
	struct InnerServerMsgHead
	{
		int	len;					//current message len
		short	cmd;					//current message type
		//char	zip_flag;				//is current message use zip to compress
	};

	//message head for send to server client info 
	struct InnerClientMsgHead
	{
		int	len;			//message len
		short	cmd;			//message type
	};
#pragma pack(pop)


	class CC_DLL GameTcpClient: public TcpClientBase
	{
	public:
		GameTcpClient();
		~GameTcpClient();

		bool Send(NetID netid, short cmd, const char *data, unsigned int len);
	protected:
		virtual void RecvBinaryImpl(ConnectPoint* cp);

		template<typename T>
		int WriteItemToBuf(char* write_buf, T val)
		{
			int write_len = (int)sizeof(T);
			const char* tmp_ptr = (const char*)&val;
			for (int i = 0; i < write_len; ++i)
			{
				write_buf[write_len - 1 - i] =tmp_ptr[i];	
			}
			return write_len;
		}

		template<typename T>
		T ReadItemFromBuf(const char* buf, T default_val, int& out_read_len)
		{
			T val = default_val;
			char* val_ptr = (char*)&val;
			for (size_t i = 0; i < sizeof(T); ++i)
			{
				val_ptr[sizeof(T) - 1 - i] = buf[i];
			}

			out_read_len = (int)sizeof(T);
			return val;
		}
	protected:
		char m_send_buf[65535];

	};
}



#endif // GameTcpClient_h__
