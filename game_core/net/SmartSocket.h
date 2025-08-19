#ifndef SmartSocket_h__
#define SmartSocket_h__

#include "game_core.h"
#if (CC_TARGET_PLATFORM == CC_PLATFORM_ANDROID ) && !defined(__linux__)
#define __linux__
#endif
#include "Libnetwork/TcpPrerequires.h"
#include "Libnetwork/GameTcpClient.h"
// #include "CCStrUtil.h"
#include "scripting/lua-bindings/manual/CCLuaEngine.h"
#include "ccapi/CCGameEnv.h"

#include <vector>
#include <map>
#include <string>

extern "C"
{
#include "lua.h"
#include "lauxlib.h"
}

NS_CC_BEGIN

class SmartSocket: public Ref 
{
    public:
        // 字段类型枚举.
        enum FieldType {
            Int8 = 1,       // 有符号8位整型.
            UInt8 = 2,      // 无符号8位整型.
            Int16 = 3,      // 有符号16位整型.
            UInt16 = 4,     // 无符号16位整型.
            Int32 = 5,      // 有符号32位整型.
            UInt32 = 6,     // 无符号32位整型.
            Int64 = 7,      // 有符号64位整型.
            UInt64 = 8,     // 无符号64位整型.
            String = 9,     // 字符串.
            Byte = 10,       // 字节数组.
            Array = 11,      // 数组.
        };

        // 一个字段信息.
        struct Field 
        {
            std::string name;
            FieldType type;
            std::vector<Field> SubFields;
        };
        typedef std::vector<Field> FieldInfo;
        typedef std::map<unsigned int, FieldInfo> CmdMap;  // 协议描述信息.
        // 数据发送数值信息.
        struct Value{
            double num;
            const char* str;
            std::map<std::string, Value> subTable;
            std::vector<Value> list;
        };
        typedef std::map<std::string, Value> LuaTable;

#if defined( _MSC_VER )
	typedef unsigned __int64 uint64c;
	typedef __int64 int64c;
#else
	typedef unsigned long long uint64c;
	typedef long long int64c;
#endif

        // lua接口.
        static SmartSocket* getInstance();
        int Connect(const char *ip, int port, unsigned long timeout = 3000);
        int ConnectAsyn(const char *ip, int port, unsigned long timeout = 3000);
        void Disconnect(GameNet::NetID id);
        bool loadSendMateData(lua_State* tolua_S);
        bool loadRecvMateData(lua_State* tolua_S);
        bool Send(unsigned int netid, unsigned int cmd, lua_State* tolua_S);
        int GetRecv(lua_State* tolua_S);
        void Start();
        void Update();
        void Stop();
        void destroy();
        ~SmartSocket();
        void DeleteMe();
    protected:
        SmartSocket();
        // 连接回调函数.
        static void OnRecv(GameNet::NetID netid, short cmd, bool is_zip, const char *msg, unsigned int length);
        void OnRecvDo(GameNet::NetID netid, short cmd, bool is_zip, const char *msg, unsigned int length);
        static void OnDisconnect(GameNet::NetID netid, bool has_error, const std::string& error_str);
        static void OnConnect(bool is_async, GameNet::NetID netid, const std::string& host_name, GameNet::Port port);
        GameNet::GameTcpClient* m_tcp_client;
    private:
        // 辅助函数.
        bool loadMateData(lua_State* tolua_S, CmdMap &mate, std::string, int idx);
        FieldInfo loadMateDataFields(lua_State* tolua_S);
        Field loadMateDataField(lua_State* tolua_S);
        LuaTable genLuaTable(lua_State* tolua_S); 
        Value genSubTable(lua_State* tolua_S); 
        void PackData(FieldInfo fields, LuaTable table, char *msg, int &msg_idx, int max_len);
        int unPackData(lua_State* tolua_S, FieldInfo fields, char *msg, int &msg_idx, int max_len);
        void SendHandshake(GameNet::NetID netid);

        // 协议描述信息缓存 .
        CmdMap sendMatedata;
        CmdMap recvMatedata;

        static const int M_MAX_MSG_LENGTH = 1024 * 256;  // 信息最大长度 .

        // 接收信息相关.
        char m_recv_message_cache[SmartSocket::M_MAX_MSG_LENGTH];
        int m_recv_message_index;
	    int	m_recv_message_len;

        // 发送信息相关.
        char m_send_message_cache[SmartSocket::M_MAX_MSG_LENGTH];
        int m_send_message_index;

        // 读取协议数据 辅助函数.
        template<typename T>
        T ReadData(T default_val, char *msg, int &idx, int max_len){
            if(max_len < (int)sizeof(T) + idx){
                GAME_ERR("cocos2d:error: unpack_T_fail===%d\n", (int)sizeof(T));
                throw "cocos2d:ERROR SmartSocket_unpack_data length error";
            }
            T val;
            char* dst = (char*)(&val);
            for(int i = sizeof(T) - 1; i >= 0; --i){
                dst[i] = msg[idx++];
            }
            return val;
        }

        // 读取字符串 辅助函数 .
        template<typename T>
        std::string ReadDataStr(T str_len, char *msg, int &idx, int max_len){
            if(max_len < str_len + idx){
                GAME_ERR("cocos2d:error: unpack_Str_fail===%d\n", str_len);
                throw "cocos2d:ERROR SmartSocket_unpack_data length error";
            }
            std::string read_str(msg + idx, str_len);
            idx += str_len;
            return read_str;
        }

        // 写协议数据 辅助函数.
        template<typename T>
        void WriteData(T val, char *msg, int &idx, int max_len){
            if(max_len < (int)sizeof(T) + idx){
                GAME_ERR("cocos2d:error: pack_T_fail===%d\n", (int)sizeof(T));
                throw "cocos2d:ERROR SmartSocket_pack_data length error";
            }
            char* src = (char*)&val;
            for(int i = sizeof(T) - 1; i >= 0; --i){
                msg[idx++] = src[i];
            }
        }

        // 写字符串数据 辅助函数.
        template<typename T>
        void WriteDataStr(T str_len, const char *str, char *msg, int &idx, int max_len){
            if(max_len < str_len + idx){
                GAME_ERR("cocos2d:error: pack_Str_fail===%d\n", str_len);
                throw "cocos2d:ERROR SmartSocket_pack_data length error";
            }
            WriteData(str_len, msg, idx, max_len);
            char *v_p_str = msg + idx;
            memcpy(v_p_str, str, str_len);
            idx += str_len;
        }
};

NS_CC_END

#endif
