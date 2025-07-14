%%----------------------------------------------------
%% 成就协议 
%% 该文件由程序生成，不要手动修改
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(proto_164).
-export([
        pack/3
        ,unpack/3
        ,pack_mate/1
        ,convert_data/2
    ]
).
-include("feat.hrl").
-include("quest.hrl").
-define(pcd(D, P, T), proto_lib:convert_data(D, P, T)).

%%----------------------------------------------------
%% @doc 打包命令
%%----------------------------------------------------
-spec pack(srv | cli, non_neg_integer(), tuple()) ->
    {ok, binary()} | {error, {unknown_pack_command, non_neg_integer()}}.

pack(16400, cli, {}) ->
    {ok, <<2:32, 16400:16>>};

pack(16400, srv, {V0_feat_list}) ->
    D_a_t_a = <<(length(V0_feat_list)):16, (list_to_binary([<<V1_id:32, V1_finish:8, V1_end_time:32, V1_finish_time:32, (length(V1_progress)):16, (list_to_binary([<<V2_id:16, V2_finish:8, V2_target:32, V2_target_val:32, V2_value:32>> || #quest_progress{id = V2_id, finish = V2_finish, target = V2_target, target_val = V2_target_val, value = V2_value} <- V1_progress]))/binary>> || #quest{id = V1_id, finish = V1_finish, end_time = V1_end_time, finish_time = V1_finish_time, progress = V1_progress} <- V0_feat_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 16400:16, D_a_t_a/binary>>};

pack(16401, cli, {}) ->
    {ok, <<2:32, 16401:16>>};

pack(16401, srv, {V0_feat_list}) ->
    D_a_t_a = <<(length(V0_feat_list)):16, (list_to_binary([<<V1_id:32, V1_finish:8, V1_end_time:32, V1_finish_time:32, (length(V1_progress)):16, (list_to_binary([<<V2_id:16, V2_finish:8, V2_target:32, V2_target_val:32, V2_value:32>> || #quest_progress{id = V2_id, finish = V2_finish, target = V2_target, target_val = V2_target_val, value = V2_value} <- V1_progress]))/binary>> || #quest{id = V1_id, finish = V1_finish, end_time = V1_end_time, finish_time = V1_finish_time, progress = V1_progress} <- V0_feat_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 16401:16, D_a_t_a/binary>>};

pack(16402, cli, {V0_id}) ->
    D_a_t_a = <<V0_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 16402:16, D_a_t_a/binary>>};

pack(16402, srv, {V0_code, V0_msg, V0_id}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 16402:16, D_a_t_a/binary>>};

pack(Code, _Type, _Data) ->
    {error, {unknown_pack_command, Code}}.

%%----------------------------------------------------
%% @doc 解包命令
%%----------------------------------------------------
-spec unpack(srv | cli, non_neg_integer(), binary()) ->
    {ok, tuple()} | {error, {unknown_unpack_command, non_neg_integer()}}.

unpack(16400, srv, _B0) ->
    {ok, {}};

unpack(16400, cli, _B0) ->
    {V1_feat_list, _B15} = protocol:array(_B0, fun(_B1) ->
        {V2_id, _B2} = protocol:uint32(_B1),
        {V2_finish, _B3} = protocol:uint8(_B2),
        {V2_end_time, _B4} = protocol:uint32(_B3),
        {V2_finish_time, _B5} = protocol:uint32(_B4),
        {V2_progress, _B13} = protocol:array(_B5, fun(_B6) ->
            {V3_id, _B7} = protocol:uint16(_B6),
            {V3_finish, _B8} = protocol:uint8(_B7),
            {V3_target, _B9} = protocol:uint32(_B8),
            {V3_target_val, _B10} = protocol:uint32(_B9),
            {V3_value, _B11} = protocol:uint32(_B10),
            {{V3_id, V3_finish, V3_target, V3_target_val, V3_value}, _B11}
        end),
        {{V2_id, V2_finish, V2_end_time, V2_finish_time, V2_progress}, _B13}
    end),
    {ok, {V1_feat_list}};

unpack(16401, srv, _B0) ->
    {ok, {}};

unpack(16401, cli, _B0) ->
    {V1_feat_list, _B15} = protocol:array(_B0, fun(_B1) ->
        {V2_id, _B2} = protocol:uint32(_B1),
        {V2_finish, _B3} = protocol:uint8(_B2),
        {V2_end_time, _B4} = protocol:uint32(_B3),
        {V2_finish_time, _B5} = protocol:uint32(_B4),
        {V2_progress, _B13} = protocol:array(_B5, fun(_B6) ->
            {V3_id, _B7} = protocol:uint16(_B6),
            {V3_finish, _B8} = protocol:uint8(_B7),
            {V3_target, _B9} = protocol:uint32(_B8),
            {V3_target_val, _B10} = protocol:uint32(_B9),
            {V3_value, _B11} = protocol:uint32(_B10),
            {{V3_id, V3_finish, V3_target, V3_target_val, V3_value}, _B11}
        end),
        {{V2_id, V2_finish, V2_end_time, V2_finish_time, V2_progress}, _B13}
    end),
    {ok, {V1_feat_list}};

unpack(16402, srv, _B0) ->
    {V1_id, _B1} = protocol:uint32(_B0),
    {ok, {V1_id}};

unpack(16402, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_id, _B3} = protocol:uint32(_B2),
    {ok, {V1_code, V1_msg, V1_id}};

unpack(Code, _Type, _Data) ->
    {error, {unknown_unpack_command, Code}}.

%% 协议打包解释

pack_mate(_Code) -> <<0>>.

%% 数据版本转换处理

convert_data(_Code, Data) -> Data.
