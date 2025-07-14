%%----------------------------------------------------
%%  
%% 该文件由程序生成，不要手动修改
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(proto_136).
-export([
        pack/3
        ,unpack/3
        ,pack_mate/1
        ,convert_data/2
    ]
).
-include("guild.hrl").
-include("day_goals.hrl").
-include("quest.hrl").
-define(pcd(D, P, T), proto_lib:convert_data(D, P, T)).

%%----------------------------------------------------
%% @doc 打包命令
%%----------------------------------------------------
-spec pack(srv | cli, non_neg_integer(), tuple()) ->
    {ok, binary()} | {error, {unknown_pack_command, non_neg_integer()}}.

pack(13601, cli, {}) ->
    {ok, <<2:32, 13601:16>>};

pack(13601, srv, {V0_flag, V0_msg, V0_period, V0_charge, V0_cur_day, V0_num, V0_end_time, V0_welfare_list, V0_grow_list, V0_price_list, V0_finish_list}) ->
    D_a_t_a = <<V0_flag:8, (protocol:pack(string, V0_msg))/binary, V0_period:8, V0_charge:32, V0_cur_day:32, V0_num:32, V0_end_time:32, (length(V0_welfare_list)):16, (list_to_binary([<<V1_day:32, V1_goal_id:32, V1_status:8, V1_target_val:32, V1_value:32>> || {V1_day, V1_goal_id, V1_status, V1_target_val, V1_value} <- V0_welfare_list]))/binary, (length(V0_grow_list)):16, (list_to_binary([<<V1_day:32, V1_goal_id:32, V1_condition:32, V1_lev:32, V1_status:8, V1_target_type:8, (length(V1_progress)):16, (list_to_binary([<<V2_id:16, V2_finish:8, V2_target:32, V2_target_val:32, V2_value:32>> || #quest_progress{id = V2_id, finish = V2_finish, target = V2_target, target_val = V2_target_val, value = V2_value} <- V1_progress]))/binary>> || #grow_data{day = V1_day, goal_id = V1_goal_id, condition = V1_condition, lev = V1_lev, status = V1_status, target_type = V1_target_type, progress = V1_progress} <- V0_grow_list]))/binary, (length(V0_price_list)):16, (list_to_binary([<<V1_day:32, V1_status:8>> || {V1_day, V1_status} <- V0_price_list]))/binary, (length(V0_finish_list)):16, (list_to_binary([<<V1_goal_id:32, V1_status:8>> || {V1_goal_id, V1_status} <- V0_finish_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 13601:16, D_a_t_a/binary>>};

pack(13602, cli, {V0_type, V0_day_type, V0_id, V0_item}) ->
    D_a_t_a = <<V0_type:8, V0_day_type:32, V0_id:32, V0_item:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 13602:16, D_a_t_a/binary>>};

pack(13602, srv, {V0_flag, V0_msg, V0_type, V0_day_type, V0_id, V0_item, V0_status, V0_num}) ->
    D_a_t_a = <<V0_flag:8, (protocol:pack(string, V0_msg))/binary, V0_type:8, V0_day_type:32, V0_id:32, V0_item:32, V0_status:8, V0_num:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 13602:16, D_a_t_a/binary>>};

pack(13603, cli, {}) ->
    {ok, <<2:32, 13603:16>>};

pack(13603, srv, {V0_grow_list}) ->
    D_a_t_a = <<(length(V0_grow_list)):16, (list_to_binary([<<V1_day:32, V1_goal_id:32, V1_condition:32, V1_lev:32, V1_status:8, V1_target_type:8, (length(V1_progress)):16, (list_to_binary([<<V2_id:16, V2_finish:8, V2_target:32, V2_target_val:32, V2_value:32>> || #quest_progress{id = V2_id, finish = V2_finish, target = V2_target, target_val = V2_target_val, value = V2_value} <- V1_progress]))/binary>> || #grow_data{day = V1_day, goal_id = V1_goal_id, condition = V1_condition, lev = V1_lev, status = V1_status, target_type = V1_target_type, progress = V1_progress} <- V0_grow_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 13603:16, D_a_t_a/binary>>};

pack(13604, cli, {}) ->
    {ok, <<2:32, 13604:16>>};

pack(13604, srv, {V0_period, V0_cur_day, V0_end_time, V0_lev, V0_exp, V0_list}) ->
    D_a_t_a = <<V0_period:8, V0_cur_day:32, V0_end_time:32, V0_lev:32, V0_exp:32, (length(V0_list)):16, (list_to_binary([<<V1_id:32, V1_finish:8, V1_target_val:32, V1_value:32>> || {V1_id, V1_finish, V1_target_val, V1_value} <- V0_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 13604:16, D_a_t_a/binary>>};

pack(13605, cli, {}) ->
    {ok, <<2:32, 13605:16>>};

pack(13605, srv, {V0_list}) ->
    D_a_t_a = <<(length(V0_list)):16, (list_to_binary([<<V1_id:32, V1_finish:8, V1_target_val:32, V1_value:32>> || {V1_id, V1_finish, V1_target_val, V1_value} <- V0_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 13605:16, D_a_t_a/binary>>};

pack(13606, cli, {V0_id}) ->
    D_a_t_a = <<V0_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 13606:16, D_a_t_a/binary>>};

pack(13606, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 13606:16, D_a_t_a/binary>>};

pack(13607, cli, {}) ->
    {ok, <<2:32, 13607:16>>};

pack(13607, srv, {V0_lev, V0_reward_list}) ->
    D_a_t_a = <<V0_lev:32, (length(V0_reward_list)):16, (list_to_binary([<<V1_id:16>> || V1_id <- V0_reward_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 13607:16, D_a_t_a/binary>>};

pack(13608, cli, {V0_id}) ->
    D_a_t_a = <<V0_id:16>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 13608:16, D_a_t_a/binary>>};

pack(13608, srv, {V0_flag, V0_msg}) ->
    D_a_t_a = <<V0_flag:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 13608:16, D_a_t_a/binary>>};

pack(13609, cli, {}) ->
    {ok, <<2:32, 13609:16>>};

pack(13609, srv, {V0_lev, V0_exp}) ->
    D_a_t_a = <<V0_lev:32, V0_exp:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 13609:16, D_a_t_a/binary>>};

pack(Code, _Type, _Data) ->
    {error, {unknown_pack_command, Code}}.

%%----------------------------------------------------
%% @doc 解包命令
%%----------------------------------------------------
-spec unpack(srv | cli, non_neg_integer(), binary()) ->
    {ok, tuple()} | {error, {unknown_unpack_command, non_neg_integer()}}.

unpack(13601, srv, _B0) ->
    {ok, {}};

unpack(13601, cli, _B0) ->
    {V1_flag, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_period, _B3} = protocol:uint8(_B2),
    {V1_charge, _B4} = protocol:uint32(_B3),
    {V1_cur_day, _B5} = protocol:uint32(_B4),
    {V1_num, _B6} = protocol:uint32(_B5),
    {V1_end_time, _B7} = protocol:uint32(_B6),
    {V1_welfare_list, _B15} = protocol:array(_B7, fun(_B8) ->
        {V2_day, _B9} = protocol:uint32(_B8),
        {V2_goal_id, _B10} = protocol:uint32(_B9),
        {V2_status, _B11} = protocol:uint8(_B10),
        {V2_target_val, _B12} = protocol:uint32(_B11),
        {V2_value, _B13} = protocol:uint32(_B12),
        {{V2_day, V2_goal_id, V2_status, V2_target_val, V2_value}, _B13}
    end),
    {V1_grow_list, _B32} = protocol:array(_B15, fun(_B16) ->
        {V2_day, _B17} = protocol:uint32(_B16),
        {V2_goal_id, _B18} = protocol:uint32(_B17),
        {V2_condition, _B19} = protocol:uint32(_B18),
        {V2_lev, _B20} = protocol:uint32(_B19),
        {V2_status, _B21} = protocol:uint8(_B20),
        {V2_target_type, _B22} = protocol:uint8(_B21),
        {V2_progress, _B30} = protocol:array(_B22, fun(_B23) ->
            {V3_id, _B24} = protocol:uint16(_B23),
            {V3_finish, _B25} = protocol:uint8(_B24),
            {V3_target, _B26} = protocol:uint32(_B25),
            {V3_target_val, _B27} = protocol:uint32(_B26),
            {V3_value, _B28} = protocol:uint32(_B27),
            {{V3_id, V3_finish, V3_target, V3_target_val, V3_value}, _B28}
        end),
        {{V2_day, V2_goal_id, V2_condition, V2_lev, V2_status, V2_target_type, V2_progress}, _B30}
    end),
    {V1_price_list, _B37} = protocol:array(_B32, fun(_B33) ->
        {V2_day, _B34} = protocol:uint32(_B33),
        {V2_status, _B35} = protocol:uint8(_B34),
        {{V2_day, V2_status}, _B35}
    end),
    {V1_finish_list, _B42} = protocol:array(_B37, fun(_B38) ->
        {V2_goal_id, _B39} = protocol:uint32(_B38),
        {V2_status, _B40} = protocol:uint8(_B39),
        {{V2_goal_id, V2_status}, _B40}
    end),
    {ok, {V1_flag, V1_msg, V1_period, V1_charge, V1_cur_day, V1_num, V1_end_time, V1_welfare_list, V1_grow_list, V1_price_list, V1_finish_list}};

unpack(13602, srv, _B0) ->
    {V1_type, _B1} = protocol:uint8(_B0),
    {V1_day_type, _B2} = protocol:uint32(_B1),
    {V1_id, _B3} = protocol:uint32(_B2),
    {V1_item, _B4} = protocol:uint32(_B3),
    {ok, {V1_type, V1_day_type, V1_id, V1_item}};

unpack(13602, cli, _B0) ->
    {V1_flag, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_type, _B3} = protocol:uint8(_B2),
    {V1_day_type, _B4} = protocol:uint32(_B3),
    {V1_id, _B5} = protocol:uint32(_B4),
    {V1_item, _B6} = protocol:uint32(_B5),
    {V1_status, _B7} = protocol:uint8(_B6),
    {V1_num, _B8} = protocol:uint32(_B7),
    {ok, {V1_flag, V1_msg, V1_type, V1_day_type, V1_id, V1_item, V1_status, V1_num}};

unpack(13603, srv, _B0) ->
    {ok, {}};

unpack(13603, cli, _B0) ->
    {V1_grow_list, _B17} = protocol:array(_B0, fun(_B1) ->
        {V2_day, _B2} = protocol:uint32(_B1),
        {V2_goal_id, _B3} = protocol:uint32(_B2),
        {V2_condition, _B4} = protocol:uint32(_B3),
        {V2_lev, _B5} = protocol:uint32(_B4),
        {V2_status, _B6} = protocol:uint8(_B5),
        {V2_target_type, _B7} = protocol:uint8(_B6),
        {V2_progress, _B15} = protocol:array(_B7, fun(_B8) ->
            {V3_id, _B9} = protocol:uint16(_B8),
            {V3_finish, _B10} = protocol:uint8(_B9),
            {V3_target, _B11} = protocol:uint32(_B10),
            {V3_target_val, _B12} = protocol:uint32(_B11),
            {V3_value, _B13} = protocol:uint32(_B12),
            {{V3_id, V3_finish, V3_target, V3_target_val, V3_value}, _B13}
        end),
        {{V2_day, V2_goal_id, V2_condition, V2_lev, V2_status, V2_target_type, V2_progress}, _B15}
    end),
    {ok, {V1_grow_list}};

unpack(13604, srv, _B0) ->
    {ok, {}};

unpack(13604, cli, _B0) ->
    {V1_period, _B1} = protocol:uint8(_B0),
    {V1_cur_day, _B2} = protocol:uint32(_B1),
    {V1_end_time, _B3} = protocol:uint32(_B2),
    {V1_lev, _B4} = protocol:uint32(_B3),
    {V1_exp, _B5} = protocol:uint32(_B4),
    {V1_list, _B12} = protocol:array(_B5, fun(_B6) ->
        {V2_id, _B7} = protocol:uint32(_B6),
        {V2_finish, _B8} = protocol:uint8(_B7),
        {V2_target_val, _B9} = protocol:uint32(_B8),
        {V2_value, _B10} = protocol:uint32(_B9),
        {{V2_id, V2_finish, V2_target_val, V2_value}, _B10}
    end),
    {ok, {V1_period, V1_cur_day, V1_end_time, V1_lev, V1_exp, V1_list}};

unpack(13605, srv, _B0) ->
    {ok, {}};

unpack(13605, cli, _B0) ->
    {V1_list, _B7} = protocol:array(_B0, fun(_B1) ->
        {V2_id, _B2} = protocol:uint32(_B1),
        {V2_finish, _B3} = protocol:uint8(_B2),
        {V2_target_val, _B4} = protocol:uint32(_B3),
        {V2_value, _B5} = protocol:uint32(_B4),
        {{V2_id, V2_finish, V2_target_val, V2_value}, _B5}
    end),
    {ok, {V1_list}};

unpack(13606, srv, _B0) ->
    {V1_id, _B1} = protocol:uint32(_B0),
    {ok, {V1_id}};

unpack(13606, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(13607, srv, _B0) ->
    {ok, {}};

unpack(13607, cli, _B0) ->
    {V1_lev, _B1} = protocol:uint32(_B0),
    {V1_reward_list, _B5} = protocol:array(_B1, fun(_B2) ->
        {V2_id, _B3} = protocol:uint16(_B2),
        {V2_id, _B3}
    end),
    {ok, {V1_lev, V1_reward_list}};

unpack(13608, srv, _B0) ->
    {V1_id, _B1} = protocol:uint16(_B0),
    {ok, {V1_id}};

unpack(13608, cli, _B0) ->
    {V1_flag, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_flag, V1_msg}};

unpack(13609, srv, _B0) ->
    {ok, {}};

unpack(13609, cli, _B0) ->
    {V1_lev, _B1} = protocol:uint32(_B0),
    {V1_exp, _B2} = protocol:uint32(_B1),
    {ok, {V1_lev, V1_exp}};

unpack(Code, _Type, _Data) ->
    {error, {unknown_unpack_command, Code}}.

%% 协议打包解释

pack_mate(_Code) -> <<0>>.

%% 数据版本转换处理

convert_data(_Code, Data) -> Data.
