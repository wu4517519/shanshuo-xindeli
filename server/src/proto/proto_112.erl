%%----------------------------------------------------
%%  
%% 该文件由程序生成，不要手动修改
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(proto_112).
-export([
        pack/3
        ,unpack/3
        ,pack_mate/1
        ,convert_data/2
    ]
).
-include("formation.hrl").
-define(pcd(D, P, T), proto_lib:convert_data(D, P, T)).

%%----------------------------------------------------
%% @doc 打包命令
%%----------------------------------------------------
-spec pack(srv | cli, non_neg_integer(), tuple()) ->
    {ok, binary()} | {error, {unknown_pack_command, non_neg_integer()}}.

pack(11200, cli, {}) ->
    {ok, <<2:32, 11200:16>>};

pack(11200, srv, {#formation_base_p{id = V0_id, pos_info = V0_pos_info, formation_list = V0_formation_list, hallows_id = V0_hallows_id}}) ->
    D_a_t_a = <<V0_id:8, (length(V0_pos_info)):16, (list_to_binary([<<V1_pos:8, V1_id:8>> || #formation_pos{pos = V1_pos, id = V1_id} <- V0_pos_info]))/binary, (length(V0_formation_list)):16, (list_to_binary([<<V1_id:8>> || V1_id <- V0_formation_list]))/binary, V0_hallows_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11200:16, D_a_t_a/binary>>};

pack(11201, cli, {V0_id, V0_pos_info, V0_hallows_id}) ->
    D_a_t_a = <<V0_id:8, (length(V0_pos_info)):16, (list_to_binary([<<V1_pos:8, V1_id:8>> || {V1_pos, V1_id} <- V0_pos_info]))/binary, V0_hallows_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11201:16, D_a_t_a/binary>>};

pack(11201, srv, {V0_flag, V0_msg}) ->
    D_a_t_a = <<V0_flag:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11201:16, D_a_t_a/binary>>};

pack(11211, cli, {V0_type}) ->
    D_a_t_a = <<V0_type:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11211:16, D_a_t_a/binary>>};

pack(11211, srv, {V0_type, V0_formation_type, V0_pos_info, V0_hallows_id}) ->
    D_a_t_a = <<V0_type:8, V0_formation_type:8, (length(V0_pos_info)):16, (list_to_binary([<<V1_pos:8, V1_id:32>> || #formation_pos{pos = V1_pos, id = V1_id} <- V0_pos_info]))/binary, V0_hallows_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11211:16, D_a_t_a/binary>>};

pack(11212, cli, {V0_type, V0_formation_type, V0_pos_info, V0_hallows_id}) ->
    D_a_t_a = <<V0_type:8, V0_formation_type:8, (length(V0_pos_info)):16, (list_to_binary([<<V1_pos:8, V1_id:32>> || {V1_pos, V1_id} <- V0_pos_info]))/binary, V0_hallows_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11212:16, D_a_t_a/binary>>};

pack(11212, srv, {V0_code, V0_msg, V0_type}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_type:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11212:16, D_a_t_a/binary>>};

pack(11213, cli, {V0_type_list}) ->
    D_a_t_a = <<(length(V0_type_list)):16, (list_to_binary([<<V1_type:8>> || V1_type <- V0_type_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11213:16, D_a_t_a/binary>>};

pack(11213, srv, {V0_info}) ->
    D_a_t_a = <<(length(V0_info)):16, (list_to_binary([<<V1_type:8, V1_formation_type:8, (length(V1_pos_info)):16, (list_to_binary([<<V2_pos:8, V2_id:32>> || #formation_pos{pos = V2_pos, id = V2_id} <- V1_pos_info]))/binary, V1_hallows_id:32>> || {V1_type, V1_formation_type, V1_pos_info, V1_hallows_id} <- V0_info]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11213:16, D_a_t_a/binary>>};

pack(Code, _Type, _Data) ->
    {error, {unknown_pack_command, Code}}.

%%----------------------------------------------------
%% @doc 解包命令
%%----------------------------------------------------
-spec unpack(srv | cli, non_neg_integer(), binary()) ->
    {ok, tuple()} | {error, {unknown_unpack_command, non_neg_integer()}}.

unpack(11200, srv, _B0) ->
    {ok, {}};

unpack(11200, cli, _B0) ->
    {V1_id, _B1} = protocol:uint8(_B0),
    {V1_pos_info, _B6} = protocol:array(_B1, fun(_B2) ->
        {V2_pos, _B3} = protocol:uint8(_B2),
        {V2_id, _B4} = protocol:uint8(_B3),
        {{V2_pos, V2_id}, _B4}
    end),
    {V1_formation_list, _B10} = protocol:array(_B6, fun(_B7) ->
        {V2_id, _B8} = protocol:uint8(_B7),
        {V2_id, _B8}
    end),
    {V1_hallows_id, _B11} = protocol:uint32(_B10),
    {ok, {V1_id, V1_pos_info, V1_formation_list, V1_hallows_id}};

unpack(11201, srv, _B0) ->
    {V1_id, _B1} = protocol:uint8(_B0),
    {V1_pos_info, _B6} = protocol:array(_B1, fun(_B2) ->
        {V2_pos, _B3} = protocol:uint8(_B2),
        {V2_id, _B4} = protocol:uint8(_B3),
        {{V2_pos, V2_id}, _B4}
    end),
    {V1_hallows_id, _B7} = protocol:uint32(_B6),
    {ok, {V1_id, V1_pos_info, V1_hallows_id}};

unpack(11201, cli, _B0) ->
    {V1_flag, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_flag, V1_msg}};

unpack(11211, srv, _B0) ->
    {V1_type, _B1} = protocol:uint8(_B0),
    {ok, {V1_type}};

unpack(11211, cli, _B0) ->
    {V1_type, _B1} = protocol:uint8(_B0),
    {V1_formation_type, _B2} = protocol:uint8(_B1),
    {V1_pos_info, _B7} = protocol:array(_B2, fun(_B3) ->
        {V2_pos, _B4} = protocol:uint8(_B3),
        {V2_id, _B5} = protocol:uint32(_B4),
        {{V2_pos, V2_id}, _B5}
    end),
    {V1_hallows_id, _B8} = protocol:uint32(_B7),
    {ok, {V1_type, V1_formation_type, V1_pos_info, V1_hallows_id}};

unpack(11212, srv, _B0) ->
    {V1_type, _B1} = protocol:uint8(_B0),
    {V1_formation_type, _B2} = protocol:uint8(_B1),
    {V1_pos_info, _B7} = protocol:array(_B2, fun(_B3) ->
        {V2_pos, _B4} = protocol:uint8(_B3),
        {V2_id, _B5} = protocol:uint32(_B4),
        {{V2_pos, V2_id}, _B5}
    end),
    {V1_hallows_id, _B8} = protocol:uint32(_B7),
    {ok, {V1_type, V1_formation_type, V1_pos_info, V1_hallows_id}};

unpack(11212, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_type, _B3} = protocol:uint8(_B2),
    {ok, {V1_code, V1_msg, V1_type}};

unpack(11213, srv, _B0) ->
    {V1_type_list, _B4} = protocol:array(_B0, fun(_B1) ->
        {V2_type, _B2} = protocol:uint8(_B1),
        {V2_type, _B2}
    end),
    {ok, {V1_type_list}};

unpack(11213, cli, _B0) ->
    {V1_info, _B11} = protocol:array(_B0, fun(_B1) ->
        {V2_type, _B2} = protocol:uint8(_B1),
        {V2_formation_type, _B3} = protocol:uint8(_B2),
        {V2_pos_info, _B8} = protocol:array(_B3, fun(_B4) ->
            {V3_pos, _B5} = protocol:uint8(_B4),
            {V3_id, _B6} = protocol:uint32(_B5),
            {{V3_pos, V3_id}, _B6}
        end),
        {V2_hallows_id, _B9} = protocol:uint32(_B8),
        {{V2_type, V2_formation_type, V2_pos_info, V2_hallows_id}, _B9}
    end),
    {ok, {V1_info}};

unpack(Code, _Type, _Data) ->
    {error, {unknown_unpack_command, Code}}.

%% 协议打包解释

pack_mate(_Code) -> <<0>>.

%% 数据版本转换处理

convert_data(_Code, Data) -> Data.
