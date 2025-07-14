%%----------------------------------------------------
%% 宠物出行 
%% 该文件由程序生成，不要手动修改
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(proto_263).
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

pack(26300, cli, {}) ->
    {ok, <<2:32, 26300:16>>};

pack(26300, srv, {V0_end_time, V0_count, V0_award_id}) ->
    D_a_t_a = <<V0_end_time:32, V0_count:8, V0_award_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26300:16, D_a_t_a/binary>>};

pack(26301, cli, {}) ->
    {ok, <<2:32, 26301:16>>};

pack(26301, srv, {V0_flag}) ->
    D_a_t_a = <<V0_flag:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26301:16, D_a_t_a/binary>>};

pack(Code, _Type, _Data) ->
    {error, {unknown_pack_command, Code}}.

%%----------------------------------------------------
%% @doc 解包命令
%%----------------------------------------------------
-spec unpack(srv | cli, non_neg_integer(), binary()) ->
    {ok, tuple()} | {error, {unknown_unpack_command, non_neg_integer()}}.

unpack(26300, srv, _B0) ->
    {ok, {}};

unpack(26300, cli, _B0) ->
    {V1_end_time, _B1} = protocol:uint32(_B0),
    {V1_count, _B2} = protocol:uint8(_B1),
    {V1_award_id, _B3} = protocol:uint32(_B2),
    {ok, {V1_end_time, V1_count, V1_award_id}};

unpack(26301, srv, _B0) ->
    {ok, {}};

unpack(26301, cli, _B0) ->
    {V1_flag, _B1} = protocol:uint8(_B0),
    {ok, {V1_flag}};

unpack(Code, _Type, _Data) ->
    {error, {unknown_unpack_command, Code}}.

%% 协议打包解释

pack_mate(_Code) -> <<0>>.

%% 数据版本转换处理

convert_data(_Code, Data) -> Data.
