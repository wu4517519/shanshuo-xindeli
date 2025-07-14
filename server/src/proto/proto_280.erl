%%----------------------------------------------------
%% 个推触发礼包 
%% 该文件由程序生成，不要手动修改
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(proto_280).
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

pack(28000, cli, {}) ->
    {ok, <<2:32, 28000:16>>};

pack(28000, srv, {V0_gifts}) ->
    D_a_t_a = <<(length(V0_gifts)):16, (list_to_binary([<<V1_end_time:32, V1_count:8, V1_award_id:32>> || {V1_end_time, V1_count, V1_award_id} <- V0_gifts]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 28000:16, D_a_t_a/binary>>};

pack(Code, _Type, _Data) ->
    {error, {unknown_pack_command, Code}}.

%%----------------------------------------------------
%% @doc 解包命令
%%----------------------------------------------------
-spec unpack(srv | cli, non_neg_integer(), binary()) ->
    {ok, tuple()} | {error, {unknown_unpack_command, non_neg_integer()}}.

unpack(28000, srv, _B0) ->
    {ok, {}};

unpack(28000, cli, _B0) ->
    {V1_gifts, _B6} = protocol:array(_B0, fun(_B1) ->
        {V2_end_time, _B2} = protocol:uint32(_B1),
        {V2_count, _B3} = protocol:uint8(_B2),
        {V2_award_id, _B4} = protocol:uint32(_B3),
        {{V2_end_time, V2_count, V2_award_id}, _B4}
    end),
    {ok, {V1_gifts}};

unpack(Code, _Type, _Data) ->
    {error, {unknown_unpack_command, Code}}.

%% 协议打包解释

pack_mate(_Code) -> <<0>>.

%% 数据版本转换处理

convert_data(_Code, Data) -> Data.
