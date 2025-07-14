%%----------------------------------------------------
%% 新手训练营 
%% 该文件由程序生成，不要手动修改
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(proto_276).
-export([
        pack/3
        ,unpack/3
        ,pack_mate/1
        ,convert_data/2
    ]
).
-include("common.hrl").
-include("formation.hrl").
-define(pcd(D, P, T), proto_lib:convert_data(D, P, T)).

%%----------------------------------------------------
%% @doc 打包命令
%%----------------------------------------------------
-spec pack(srv | cli, non_neg_integer(), tuple()) ->
    {ok, binary()} | {error, {unknown_pack_command, non_neg_integer()}}.

pack(27600, cli, {}) ->
    {ok, <<2:32, 27600:16>>};

pack(27600, srv, {V0_ids, V0_flag}) ->
    D_a_t_a = <<(length(V0_ids)):16, (list_to_binary([<<V1_id:32>> || V1_id <- V0_ids]))/binary, V0_flag:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27600:16, D_a_t_a/binary>>};

pack(27601, cli, {V0_id, V0_formation_type, V0_pos_info}) ->
    D_a_t_a = <<V0_id:32, V0_formation_type:16, (length(V0_pos_info)):16, (list_to_binary([<<V1_pos:8, V1_id:32>> || #formation_pos{pos = V1_pos, id = V1_id} <- V0_pos_info]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27601:16, D_a_t_a/binary>>};

pack(27601, srv, {V0_flag, V0_msg}) ->
    D_a_t_a = <<V0_flag:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27601:16, D_a_t_a/binary>>};

pack(27602, cli, {V0_id}) ->
    D_a_t_a = <<V0_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27602:16, D_a_t_a/binary>>};

pack(27602, srv, {V0_flag, V0_msg, V0_is_first, V0_is_formation}) ->
    D_a_t_a = <<V0_flag:8, (protocol:pack(string, V0_msg))/binary, V0_is_first:8, V0_is_formation:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27602:16, D_a_t_a/binary>>};

pack(27603, cli, {V0_id}) ->
    D_a_t_a = <<V0_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27603:16, D_a_t_a/binary>>};

pack(27603, srv, {}) ->
    {ok, <<2:32, 27603:16>>};

pack(Code, _Type, _Data) ->
    {error, {unknown_pack_command, Code}}.

%%----------------------------------------------------
%% @doc 解包命令
%%----------------------------------------------------
-spec unpack(srv | cli, non_neg_integer(), binary()) ->
    {ok, tuple()} | {error, {unknown_unpack_command, non_neg_integer()}}.

unpack(27600, srv, _B0) ->
    {ok, {}};

unpack(27600, cli, _B0) ->
    {V1_ids, _B4} = protocol:array(_B0, fun(_B1) ->
        {V2_id, _B2} = protocol:uint32(_B1),
        {V2_id, _B2}
    end),
    {V1_flag, _B5} = protocol:uint8(_B4),
    {ok, {V1_ids, V1_flag}};

unpack(27601, srv, _B0) ->
    {V1_id, _B1} = protocol:uint32(_B0),
    {V1_formation_type, _B2} = protocol:uint16(_B1),
    {V1_pos_info, _B7} = protocol:array(_B2, fun(_B3) ->
        {V2_pos, _B4} = protocol:uint8(_B3),
        {V2_id, _B5} = protocol:uint32(_B4),
        {{V2_pos, V2_id}, _B5}
    end),
    {ok, {V1_id, V1_formation_type, V1_pos_info}};

unpack(27601, cli, _B0) ->
    {V1_flag, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_flag, V1_msg}};

unpack(27602, srv, _B0) ->
    {V1_id, _B1} = protocol:uint32(_B0),
    {ok, {V1_id}};

unpack(27602, cli, _B0) ->
    {V1_flag, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_is_first, _B3} = protocol:uint8(_B2),
    {V1_is_formation, _B4} = protocol:uint8(_B3),
    {ok, {V1_flag, V1_msg, V1_is_first, V1_is_formation}};

unpack(27603, srv, _B0) ->
    {V1_id, _B1} = protocol:uint32(_B0),
    {ok, {V1_id}};

unpack(27603, cli, _B0) ->
    {ok, {}};

unpack(Code, _Type, _Data) ->
    {error, {unknown_unpack_command, Code}}.

%% 协议打包解释

pack_mate(_Code) -> <<0>>.

%% 数据版本转换处理

convert_data(_Code, Data) -> Data.
