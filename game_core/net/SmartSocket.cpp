/**
 * socket接口 和 数据 打包 解包处理
 * @author whjing2012@gmail.com
 */
#include "net/SmartSocket.h"
#include "Libnetwork/TcpClientBase.h"
#include "Libnetwork/GameTcpClient.h"
#include "cocos2d.h"
// #include "CCStrUtil.h"
#include "CCLuaEngine.h"
#include "CCLuaEngineExt.h"
// #include "Test.h"
#include <string>
#include <iostream> 
#include <sstream> 

NS_CC_BEGIN 

static SmartSocket* instance = 0;
static const char *Handshake = "game_client------------";

SmartSocket::SmartSocket()
{
    m_tcp_client = new GameNet::GameTcpClient();
}


SmartSocket::~SmartSocket()
{
    instance = 0;
    delete m_tcp_client;
    m_tcp_client = 0;
}

// 删除自身信息.
void SmartSocket::DeleteMe(){
    if(instance != 0){
        delete instance;
        instance = 0;
    }
}

// 获取单例接口.
SmartSocket* SmartSocket::getInstance() 
{
    if(instance == 0){
        instance = new SmartSocket();
    }
    return instance;
}

// 销毁对象 .
void SmartSocket::destroy(){
    CC_SAFE_DELETE(instance);
}

// 开始连接接口.
void SmartSocket::Start(){
    m_tcp_client->BindCallbacks(
            SmartSocket::OnConnect,
            SmartSocket::OnDisconnect,
            SmartSocket::OnRecv
            );
    m_tcp_client->Start();
}

// 更新连接接口.
void SmartSocket::Update(){
    m_tcp_client->Update();
}

// 停止关闭连接接口.
void SmartSocket::Stop(){
    m_tcp_client->Stop();
}

// 同步建立连接接口.
int SmartSocket::Connect(const char *ip, int port, unsigned long timeout)
{
    GameNet::NetID out_id = 0;
    if(!m_tcp_client->Connect(ip, port, &out_id)){
        return -1;
    }
    return out_id;
}

// 异步建立连接接口.
int SmartSocket::ConnectAsyn(const char *ip, int port, unsigned long timeout)
{
    GameNet::NetID out_id = 0;
    if(!m_tcp_client->ConnectAsyn(ip, port, &out_id)){
        return -1;
    }
    return out_id;
}

// 断开连接接口调用 .
void SmartSocket::Disconnect(GameNet::NetID netid){
    return m_tcp_client->Disconnect(netid);
}

// 加载发送协议描述信息.
bool SmartSocket::loadSendMateData(lua_State* tolua_S){
    return loadMateData(tolua_S, sendMatedata, "send", lua_gettop(tolua_S));
}

// 加载接收协议描述信息.
bool SmartSocket::loadRecvMateData(lua_State* tolua_S){
    return loadMateData(tolua_S, recvMatedata, "recv", lua_gettop(tolua_S));
}

// 加载协议描述字段.
bool SmartSocket::loadMateData(lua_State* tolua_S, SmartSocket::CmdMap &mate, std::string label, int idx){
    try{
        lua_pushnil(tolua_S);
        while(lua_next(tolua_S, idx) != 0){
            unsigned int cmd = (unsigned int)lua_tonumber(tolua_S, -2);
            // GAME_INFO("cmd=%s===%d==%d\n", label.c_str(), cmd, idx);
            mate[cmd] = loadMateDataFields(tolua_S);
            lua_pop(tolua_S, 1);
        }
        return true;
    }catch(...){
        return false;
    }
}

// 加载协议描述信息 同数据字段.
SmartSocket::FieldInfo SmartSocket::loadMateDataFields(lua_State* tolua_S){
    SmartSocket::FieldInfo fields;
    int idx = lua_gettop(tolua_S);
    lua_pushnil(tolua_S);
    while(lua_next(tolua_S, idx) != 0){
        fields.push_back(loadMateDataField(tolua_S));
        lua_pop(tolua_S, 1);
    }
    return fields;
}

// 加载协议描述信息 一个字段.
SmartSocket::Field SmartSocket::loadMateDataField(lua_State* tolua_S){
    SmartSocket::Field field;
    int idx = lua_gettop(tolua_S);
    lua_pushnil(tolua_S);
    while(lua_next(tolua_S, idx) != 0){
        std::string key = lua_tostring(tolua_S, -2);
        if(key == "name"){
            field.name = lua_tostring(tolua_S, -1);
        }else if(key == "type"){
            std::string type = lua_tostring(tolua_S, -1);
            if(type == "int8"){
                field.type = SmartSocket::Int8;
            }else if(type == "uint8"){
                field.type = SmartSocket::UInt8;
            }else if(type == "int16"){
                field.type = SmartSocket::Int16;
            }else if(type == "uint16"){
                field.type = SmartSocket::UInt16;
            }else if(type == "int32"){
                field.type = SmartSocket::Int32;
            }else if(type == "uint32"){
                field.type = SmartSocket::UInt32;
            }else if(type == "int64"){
                field.type = SmartSocket::Int64;
            }else if(type == "uint64"){
                field.type = SmartSocket::UInt64;
            }else if(type == "string"){
                field.type = SmartSocket::String;
            }else if(type == "byte"){
                field.type = SmartSocket::Byte;
            }else if(type == "array"){
                field.type = SmartSocket::Array;
            }else{
                GAME_ERR("cocos2d:error: unknow field type[%s]\n", type.c_str());
                throw "proto_field_type_error";
            }
        }else if(key == "fields"){
            field.SubFields = loadMateDataFields(tolua_S);
        }else{
            GAME_ERR("cocos2d:error: unknow field[%s]\n", key.c_str());
            throw "proto field define error";
        }
        lua_pop(tolua_S, 1);
    }
    return field;
}

// 从接口中读取table数据.
SmartSocket::LuaTable SmartSocket::genLuaTable(lua_State* tolua_S){
    SmartSocket::LuaTable table;
    int idx = lua_gettop(tolua_S);
    lua_pushnil(tolua_S);
    while(lua_next(tolua_S, idx) != 0){
        std::string key = lua_tostring(tolua_S, -2);
        int valueType = lua_type(tolua_S, -1);
        switch(valueType){
            case LUA_TNIL:
                break;
            case LUA_TNUMBER: 
                {
                    SmartSocket::Value value;
                    value.num = lua_tonumber(tolua_S, -1);
                    table[key] = value;
                    break;
                }
            case LUA_TSTRING:
                {
                    SmartSocket::Value value;
                    value.str = lua_tostring(tolua_S, -1);
                    table[key] = value;
                    break;
                }
            case LUA_TTABLE:
                {
                    table[key] = genSubTable(tolua_S);
                    break;
                }
            default:
                GAME_ERR("cocos2d:error: %s type illegal %d\n", key.c_str(), valueType);
                throw "lua type illegal";
        }
        lua_pop(tolua_S, 1);
    }
    return table;
}

// 读取subTable数据 .
SmartSocket::Value SmartSocket::genSubTable(lua_State* tolua_S){
    SmartSocket::Value value;
    int idx = lua_gettop(tolua_S);
    lua_pushnil(tolua_S);
    while(lua_next(tolua_S, idx) != 0){
        int valueType = lua_type(tolua_S, -1);
        if(valueType != LUA_TTABLE){ 
            GAME_ERR("cocos2d:error: get lua data fail，data is not array\n");
            throw "get_lua_data_fail_data_is_not_array";
        }
        Value sub_value;
        sub_value.subTable = genLuaTable(tolua_S);
        value.list.push_back(sub_value);
        lua_pop(tolua_S, 1);
    }
    return value;
}

// 数据发送接口.
bool SmartSocket::Send(unsigned int netid, unsigned int cmd, lua_State* tolua_S){
    SmartSocket::CmdMap::iterator send_cmd_iter = sendMatedata.find(cmd);
    if(send_cmd_iter == sendMatedata.end()){
        GAME_ERR("cocos2d:error: not found cmd {%d} matedata, send data fail\n", cmd);
        return false;
    }
    try{
        SmartSocket::LuaTable table = genLuaTable(tolua_S);
        m_send_message_index = 0;
        PackData(send_cmd_iter->second, table, m_send_message_cache, m_send_message_index, M_MAX_MSG_LENGTH);
        // memcpy(m_recv_message_cache, m_send_message_cache, m_send_message_index);
        // m_recv_message_index = 0;
        // unPackData(tolua_S, send_cmd_iter->second, m_recv_message_cache, m_recv_message_index);
        // lua_setglobal(tolua_S, "recv_srv_data");
        return m_tcp_client->Send(netid, cmd, m_send_message_cache, m_send_message_index);
    }catch(...){
        GAME_ERR("cocos2d:error: send_data_fail===%d\n", cmd);
        return false;
    }
}

// 数据解包处理.
int SmartSocket::unPackData(lua_State* tolua_S, SmartSocket::FieldInfo fields, char *msg, int &msg_idx, int max_len){
    lua_newtable(tolua_S);
    for (FieldInfo::const_iterator field = fields.begin(); field != fields.end(); field++)
    {
        lua_pushstring(tolua_S, field->name.c_str());
        switch(field->type){
            case SmartSocket::Int8:
                {
                    char value = ReadData((char)0, msg, msg_idx, max_len);
                    lua_pushnumber(tolua_S, value);
                    break;
                }
            case SmartSocket::UInt8:
                {
                    unsigned char value = ReadData((unsigned char)0, msg, msg_idx, max_len);
                    lua_pushnumber(tolua_S, value);
                    break;
                }
            case SmartSocket::Int16:
                {
                    short value = ReadData((short)0, msg, msg_idx, max_len);
                    lua_pushnumber(tolua_S, value);
                    break;
                }
            case SmartSocket::UInt16:
                {
                    unsigned short value = ReadData((unsigned short)0, msg, msg_idx, max_len);
                    lua_pushnumber(tolua_S, value);
                    break;
                }
            case SmartSocket::Int32:
                {
                    int value = ReadData((int)0, msg, msg_idx, max_len);
                    lua_pushnumber(tolua_S, value);
                    break;
                }
            case SmartSocket::UInt32:
                {
                    unsigned int value = ReadData((unsigned int)0, msg, msg_idx, max_len);
                    lua_pushnumber(tolua_S, value);
                    break;
                }
            case SmartSocket::Int64:
                {
                    int value = ReadData((int64c)0, msg, msg_idx, max_len);
                    lua_pushnumber(tolua_S, value);
                    break;
                }
            case SmartSocket::UInt64:
                {
                    unsigned int value = ReadData((uint64c)0, msg, msg_idx, max_len);
                    lua_pushnumber(tolua_S, value);
                    break;
                }
            case SmartSocket::String:
                {
                    unsigned short str_len = ReadData((unsigned short)0, msg, msg_idx, max_len);
                    std::string value = ReadDataStr(str_len, msg, msg_idx, max_len);
                    lua_pushstring(tolua_S, value.c_str());
                    break;
                }
            case SmartSocket::Byte:
                {
                    unsigned int str_len = ReadData((unsigned int)0, msg, msg_idx, max_len);
                    std::string value = ReadDataStr(str_len, msg, msg_idx, max_len);
                    lua_pushlstring(tolua_S, value.c_str(), str_len);
                    break;
                }
            case SmartSocket::Array:
                {
                    lua_newtable(tolua_S);
                    unsigned short len = ReadData((unsigned short)0, msg, msg_idx, max_len);
                    for (int i = 1; i <= len; i++) {
                        lua_pushnumber(tolua_S, i);
                        unPackData(tolua_S, field->SubFields, msg, msg_idx, max_len);
                        lua_rawset(tolua_S,-3);
                    }
                    break;
                }
            default: 
                throw "not found type";
        }
        lua_rawset(tolua_S,-3);
    }
    return 1;
}

// 数据打包处理.
void SmartSocket::PackData(SmartSocket::FieldInfo fields, SmartSocket::LuaTable table, char *msg, int &msg_idx, int max_len){
    for (FieldInfo::const_iterator field = fields.begin(); field != fields.end(); field++)
    {
        SmartSocket::LuaTable::iterator value  = table.find(field->name);
        if(value == table.end()){
            GAME_ERR("cocos2d:error: pack data fail, not found field: %s\n", field->name.c_str());
            throw "pack data fail";
        }
        switch(field->type){
            case SmartSocket::Int8:
                {
                    WriteData((char)value->second.num, msg, msg_idx, max_len);
                    break;
                }
            case SmartSocket::UInt8:
                {
                    WriteData((unsigned char)value->second.num, msg, msg_idx, max_len);
                    break;
                }
            case SmartSocket::Int16:
                {
                    WriteData((short)value->second.num, msg, msg_idx, max_len);
                    break;
                }
            case SmartSocket::UInt16:
                {
                    WriteData((unsigned short)value->second.num, msg, msg_idx, max_len);
                    break;
                }
            case SmartSocket::Int32:
                {
                    WriteData((int)value->second.num, msg, msg_idx, max_len);
                    break;
                }
            case SmartSocket::UInt32:
                {
                    WriteData((unsigned int)value->second.num, msg, msg_idx, max_len);
                    break;
                }
            case SmartSocket::Int64:
                {
                    WriteData((int64c)value->second.num, msg, msg_idx, max_len);
                    break;
                }
            case SmartSocket::UInt64:
                {
                    WriteData((uint64c)value->second.num, msg, msg_idx, max_len);
                    break;
                }
            case SmartSocket::String:
                {
                    const char* str = value->second.str;
                    unsigned short str_len = strlen(str);
                    WriteDataStr((unsigned short)str_len, str, msg, msg_idx, max_len);
                    break;
                }
            case SmartSocket::Byte:
                {
                    SmartSocket::LuaTable::iterator value_len  = table.find(field->name+"_len");
                    if(value_len == table.end()){
                        GAME_ERR("cocos2d:error: pack data fail, not found field (byte_need_data_length): %s_len\n", field->name.c_str());
                        throw "pack data fail";
                    }
                    unsigned int str_len = value_len->second.num;
                    WriteDataStr((unsigned int)str_len, value->second.str, msg, msg_idx, max_len);
                    break;
                }
            case SmartSocket::Array:
                {
                    std::vector<Value> list = value->second.list;
                    WriteData((unsigned short)list.size(), msg, msg_idx, max_len);
                    for (std::vector<Value>::const_iterator iter = list.begin(); iter != list.end(); iter++){
                        PackData(field->SubFields, iter->subTable, msg, msg_idx, max_len);
                    }
                    break;
                }
            default: 
                GAME_ERR("cocos2d:error: not found data type\n");
                throw "not found data type";
        }
    }    
}

// 获得协议包数据.
int SmartSocket::GetRecv(lua_State* tolua_S){
    unsigned int cmd = (unsigned int)lua_tonumber(tolua_S, -1);
    SmartSocket::CmdMap::iterator cmd_iter = recvMatedata.find(cmd);
    if(cmd_iter == recvMatedata.end()){
        GAME_ERR("cocos2d:error: not found cmd {%d} matedata recv data fail \n", cmd);
        lua_pushboolean(tolua_S, false);
        return 1;
    }
    try{
        m_recv_message_index = 0;
        unPackData(tolua_S, cmd_iter->second, m_recv_message_cache, m_recv_message_index, m_recv_message_len);
        // lua_setglobal(tolua_S, "recv_srv_data");
        lua_pushboolean(tolua_S, true);
        return 2;
    }catch(...){
        GAME_ERR("cocos2d:error: unpack_data_fail===%d\n", cmd),
        lua_pushboolean(tolua_S, false);
        return 1;
    }
}

// 接收到信息时回调函数.
void SmartSocket::OnRecv(GameNet::NetID netid, short cmd, bool is_zip, const char *msg, unsigned int length){
    if(length > SmartSocket::M_MAX_MSG_LENGTH){
        GAME_ERR("cocos2d:error: recv_cmd {%d} data to long %d > %d\n", cmd, length, SmartSocket::M_MAX_MSG_LENGTH);
        return;
    }
    SmartSocket::getInstance()->OnRecvDo(netid, cmd, is_zip, msg, length);
} 
void SmartSocket::OnRecvDo(GameNet::NetID netid, short cmd, bool is_zip, const char *msg, unsigned int length)
{
	memcpy(m_recv_message_cache, msg, length);
    m_recv_message_len = length;
	CCLuaEngineExt::getInstance()->CallGlobalFunctionAdv("OnNetRecv", "iii", cmd, netid, length);
}

// 连接断开时回调函数 .
void SmartSocket::OnDisconnect(GameNet::NetID netid, bool has_error, const std::string &error_str){
    CCLuaEngineExt::getInstance()->CallGlobalFunctionAdv("OnNetDisconnect", "I", netid);
}

// 连接成功时回调函数.
void SmartSocket::OnConnect(bool result, GameNet::NetID netid, const std::string &host_name, GameNet::Port port){
    SmartSocket::getInstance()->SendHandshake(netid);
    CCLuaEngineExt::getInstance()->CallGlobalFunctionAdv("OnNetAsyncConnected", "iI", (int)result, (unsigned int)netid);
}

// 连接成功握手信息发送.
void SmartSocket::SendHandshake(GameNet::NetID netid){
    // m_tcp_client->SendBinaryImpl(netid, Handshake, 23 - sizeof(int));
    m_tcp_client->SendBinaryImpl(netid, Handshake, 23);
}

NS_CC_END
