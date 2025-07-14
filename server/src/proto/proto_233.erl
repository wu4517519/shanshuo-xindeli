%%----------------------------------------------------
%% 称号协议 
%% 该文件由程序生成，不要手动修改
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(proto_233).
-export([
        pack/3
        ,unpack/3
        ,pack_mate/1
        ,convert_data/2
    ]
).
-include("common.hrl").
-include("honor.hrl").
-define(pcd(D, P, T), proto_lib:convert_data(D, P, T)).

%%----------------------------------------------------
%% @doc 打包命令
%%----------------------------------------------------
-spec pack(srv | cli, non_neg_integer(), tuple()) ->
    {ok, binary()} | {error, {unknown_pack_command, non_neg_integer()}}.

pack(23300, cli, {}) ->
    {ok, <<2:32, 23300:16>>};

pack(23300, srv, {V0_base_id, V0_honor}) ->
    D_a_t_a = <<V0_base_id:32, (length(V0_honor)):16, (list_to_binary([<<V1_base_id:32, V1_expire_time:32>> || #honor{base_id = V1_base_id, expire_time = V1_expire_time} <- V0_honor]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 23300:16, D_a_t_a/binary>>};

pack(23301, cli, {V0_base_id}) ->
    D_a_t_a = <<V0_base_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 23301:16, D_a_t_a/binary>>};

pack(23301, srv, {V0_base_id}) ->
    D_a_t_a = <<V0_base_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 23301:16, D_a_t_a/binary>>};

pack(23302, cli, {}) ->
    {ok, <<2:32, 23302:16>>};

pack(23302, srv, {V0_honor}) ->
    D_a_t_a = <<(length(V0_honor)):16, (list_to_binary([<<V1_base_id:32, V1_expire_time:32>> || #honor{base_id = V1_base_id, expire_time = V1_expire_time} <- V0_honor]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 23302:16, D_a_t_a/binary>>};

pack(23303, cli, {V0_base_id}) ->
    D_a_t_a = <<V0_base_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 23303:16, D_a_t_a/binary>>};

pack(23303, srv, {V0_honor}) ->
    D_a_t_a = <<(length(V0_honor)):16, (list_to_binary([<<V1_base_id:32, V1_expire_time:32>> || #honor{base_id = V1_base_id, expire_time = V1_expire_time} <- V0_honor]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 23303:16, D_a_t_a/binary>>};

pack(Code, _Type, _Data) ->
    {error, {unknown_pack_command, Code}}.

%%----------------------------------------------------
%% @doc 解包命令
%%----------------------------------------------------
-spec unpack(srv | cli, non_neg_integer(), binary()) ->
    {ok, tuple()} | {error, {unknown_unpack_command, non_neg_integer()}}.

unpack(23300, srv, _B0) ->
    {ok, {}};

unpack(23300, cli, _B0) ->
    {V1_base_id, _B1} = protocol:uint32(_B0),
    {V1_honor, _B6} = protocol:array(_B1, fun(_B2) ->
        {V2_base_id, _B3} = protocol:uint32(_B2),
        {V2_expire_time, _B4} = protocol:uint32(_B3),
        {{V2_base_id, V2_expire_time}, _B4}
    end),
    {ok, {V1_base_id, V1_honor}};

unpack(23301, srv, _B0) ->
    {V1_base_id, _B1} = protocol:uint32(_B0),
    {ok, {V1_base_id}};

unpack(23301, cli, _B0) ->
    {V1_base_id, _B1} = protocol:uint32(_B0),
    {ok, {V1_base_id}};

unpack(23302, srv, _B0) ->
    {ok, {}};

unpack(23302, cli, _B0) ->
    {V1_honor, _B5} = protocol:array(_B0, fun(_B1) ->
        {V2_base_id, _B2} = protocol:uint32(_B1),
        {V2_expire_time, _B3} = protocol:uint32(_B2),
        {{V2_base_id, V2_expire_time}, _B3}
    end),
    {ok, {V1_honor}};

unpack(23303, srv, _B0) ->
    {V1_base_id, _B1} = protocol:uint32(_B0),
    {ok, {V1_base_id}};

unpack(23303, cli, _B0) ->
    {V1_honor, _B5} = protocol:array(_B0, fun(_B1) ->
        {V2_base_id, _B2} = protocol:uint32(_B1),
        {V2_expire_time, _B3} = protocol:uint32(_B2),
        {{V2_base_id, V2_expire_time}, _B3}
    end),
    {ok, {V1_honor}};

unpack(Code, _Type, _Data) ->
    {error, {unknown_unpack_command, Code}}.

%% 协议打包解释

pack_mate(_Code) -> <<0>>.

%% 数据版本转换处理

convert_data(_Code, Data) -> Data.
