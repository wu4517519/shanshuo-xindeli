%%----------------------------------------------------
%% 元旦充值返利 
%% 该文件由程序生成，不要手动修改
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(proto_281).
-export([
        pack/3
        ,unpack/3
        ,pack_mate/1
        ,convert_data/2
    ]
).
-include("common.hrl").
-include("quest.hrl").
-define(pcd(D, P, T), proto_lib:convert_data(D, P, T)).

%%----------------------------------------------------
%% @doc 打包命令
%%----------------------------------------------------
-spec pack(srv | cli, non_neg_integer(), tuple()) ->
    {ok, binary()} | {error, {unknown_pack_command, non_neg_integer()}}.

pack(28100, cli, {}) ->
    {ok, <<2:32, 28100:16>>};

pack(28100, srv, {V0_start_time, V0_end_time, V0_rsidue_gold}) ->
    D_a_t_a = <<V0_start_time:32, V0_end_time:32, V0_rsidue_gold:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 28100:16, D_a_t_a/binary>>};

pack(28101, cli, {}) ->
    {ok, <<2:32, 28101:16>>};

pack(28101, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 28101:16, D_a_t_a/binary>>};

pack(28102, cli, {}) ->
    {ok, <<2:32, 28102:16>>};

pack(28102, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 28102:16, D_a_t_a/binary>>};

pack(28103, cli, {}) ->
    {ok, <<2:32, 28103:16>>};

pack(28103, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 28103:16, D_a_t_a/binary>>};

pack(Code, _Type, _Data) ->
    {error, {unknown_pack_command, Code}}.

%%----------------------------------------------------
%% @doc 解包命令
%%----------------------------------------------------
-spec unpack(srv | cli, non_neg_integer(), binary()) ->
    {ok, tuple()} | {error, {unknown_unpack_command, non_neg_integer()}}.

unpack(28100, srv, _B0) ->
    {ok, {}};

unpack(28100, cli, _B0) ->
    {V1_start_time, _B1} = protocol:uint32(_B0),
    {V1_end_time, _B2} = protocol:uint32(_B1),
    {V1_rsidue_gold, _B3} = protocol:uint32(_B2),
    {ok, {V1_start_time, V1_end_time, V1_rsidue_gold}};

unpack(28101, srv, _B0) ->
    {ok, {}};

unpack(28101, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(28102, srv, _B0) ->
    {ok, {}};

unpack(28102, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(28103, srv, _B0) ->
    {ok, {}};

unpack(28103, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(Code, _Type, _Data) ->
    {error, {unknown_unpack_command, Code}}.

%% 协议打包解释

pack_mate(_Code) -> <<0>>.

%% 数据版本转换处理

convert_data(_Code, Data) -> Data.
