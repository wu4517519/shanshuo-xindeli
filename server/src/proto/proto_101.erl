%%----------------------------------------------------
%%  
%% 该文件由程序生成，不要手动修改
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(proto_101).
-export([
        pack/3
        ,unpack/3
        ,pack_mate/1
        ,convert_data/2
    ]
).
-include("role.hrl").
-define(pcd(D, P, T), proto_lib:convert_data(D, P, T)).

%%----------------------------------------------------
%% @doc 打包命令
%%----------------------------------------------------
-spec pack(srv | cli, non_neg_integer(), tuple()) ->
    {ok, binary()} | {error, {unknown_pack_command, non_neg_integer()}}.

pack(10101, cli, {V0_sex, V0_name, V0_career, V0_playform}) ->
    D_a_t_a = <<V0_sex:8, (protocol:pack(string, V0_name))/binary, V0_career:16/signed, (protocol:pack(string, V0_playform))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 10101:16, D_a_t_a/binary>>};

pack(10101, srv, {V0_code, V0_msg, V0_rid, V0_srv_id, V0_name, V0_reg_time}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_rid:32, (protocol:pack(string, V0_srv_id))/binary, (protocol:pack(string, V0_name))/binary, V0_reg_time:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 10101:16, D_a_t_a/binary>>};

pack(10102, cli, {V0_rid, V0_srv_id}) ->
    D_a_t_a = <<V0_rid:32, (protocol:pack(string, V0_srv_id))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 10102:16, D_a_t_a/binary>>};

pack(10102, srv, {V0_code, V0_msg, V0_timestamp, V0_world_lev}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_timestamp:32, V0_world_lev:16>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 10102:16, D_a_t_a/binary>>};

pack(10103, cli, {V0_rid, V0_srv_id}) ->
    D_a_t_a = <<V0_rid:32, (protocol:pack(string, V0_srv_id))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 10103:16, D_a_t_a/binary>>};

pack(10103, srv, {V0_code, V0_msg, V0_timestamp, V0_world_lev}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_timestamp:32, V0_world_lev:16>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 10103:16, D_a_t_a/binary>>};

pack(Code, _Type, _Data) ->
    {error, {unknown_pack_command, Code}}.

%%----------------------------------------------------
%% @doc 解包命令
%%----------------------------------------------------
-spec unpack(srv | cli, non_neg_integer(), binary()) ->
    {ok, tuple()} | {error, {unknown_unpack_command, non_neg_integer()}}.

unpack(10101, srv, _B0) ->
    {V1_sex, _B1} = protocol:uint8(_B0),
    {V1_name, _B2} = protocol:string(_B1),
    {V1_career, _B3} = protocol:int16(_B2),
    {V1_playform, _B4} = protocol:string(_B3),
    {ok, {V1_sex, V1_name, V1_career, V1_playform}};

unpack(10101, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_rid, _B3} = protocol:uint32(_B2),
    {V1_srv_id, _B4} = protocol:string(_B3),
    {V1_name, _B5} = protocol:string(_B4),
    {V1_reg_time, _B6} = protocol:uint32(_B5),
    {ok, {V1_code, V1_msg, V1_rid, V1_srv_id, V1_name, V1_reg_time}};

unpack(10102, srv, _B0) ->
    {V1_rid, _B1} = protocol:uint32(_B0),
    {V1_srv_id, _B2} = protocol:string(_B1),
    {ok, {V1_rid, V1_srv_id}};

unpack(10102, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_timestamp, _B3} = protocol:uint32(_B2),
    {V1_world_lev, _B4} = protocol:uint16(_B3),
    {ok, {V1_code, V1_msg, V1_timestamp, V1_world_lev}};

unpack(10103, srv, _B0) ->
    {V1_rid, _B1} = protocol:uint32(_B0),
    {V1_srv_id, _B2} = protocol:string(_B1),
    {ok, {V1_rid, V1_srv_id}};

unpack(10103, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_timestamp, _B3} = protocol:uint32(_B2),
    {V1_world_lev, _B4} = protocol:uint16(_B3),
    {ok, {V1_code, V1_msg, V1_timestamp, V1_world_lev}};

unpack(Code, _Type, _Data) ->
    {error, {unknown_unpack_command, Code}}.

%% 协议打包解释

pack_mate(_Code) -> <<0>>.

%% 数据版本转换处理

convert_data(_Code, Data) -> Data.
