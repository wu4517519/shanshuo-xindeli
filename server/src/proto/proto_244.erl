%%----------------------------------------------------
%% 远征 
%% 该文件由程序生成，不要手动修改
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(proto_244).
-export([
        pack/3
        ,unpack/3
        ,pack_mate/1
        ,convert_data/2
    ]
).
-include("common.hrl").
-include("expedition.hrl").
-include("combat.hrl").
-define(pcd(D, P, T), proto_lib:convert_data(D, P, T)).

%%----------------------------------------------------
%% @doc 打包命令
%%----------------------------------------------------
-spec pack(srv | cli, non_neg_integer(), tuple()) ->
    {ok, binary()} | {error, {unknown_pack_command, non_neg_integer()}}.

pack(24400, cli, {}) ->
    {ok, <<2:32, 24400:16>>};

pack(24400, srv, {V0_guard_id, V0_difficulty, V0_max_difficulty, V0_reward, V0_rewards}) ->
    D_a_t_a = <<V0_guard_id:32, V0_difficulty:8, V0_max_difficulty:8, (length(V0_reward)):16, (list_to_binary([<<V1_reward_id:32>> || V1_reward_id <- V0_reward]))/binary, (length(V0_rewards)):16, (list_to_binary([<<V1_bid:32, V1_num:32>> || {V1_bid, V1_num} <- V0_rewards]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24400:16, D_a_t_a/binary>>};

pack(24401, cli, {V0_id}) ->
    D_a_t_a = <<V0_id:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24401:16, D_a_t_a/binary>>};

pack(24401, srv, {V0_id, V0_rid, V0_srv_id, V0_name, V0_face, V0_lev, V0_power, V0_guards, V0_rewards, V0_is_holiday, V0_status}) ->
    D_a_t_a = <<V0_id:8, V0_rid:32, (protocol:pack(string, V0_srv_id))/binary, (protocol:pack(string, V0_name))/binary, V0_face:32, V0_lev:8, V0_power:32, (length(V0_guards)):16, (list_to_binary([<<V1_pos:8, V1_bid:32, V1_lev:16, V1_star:8, V1_hp_per:8, (length(V1_ext_data)):16, (list_to_binary([<<V2_key:32, V2_val:32>> || {V2_key, V2_val} <- V1_ext_data]))/binary>> || {V1_pos, V1_bid, V1_lev, V1_star, V1_hp_per, V1_ext_data} <- V0_guards]))/binary, (length(V0_rewards)):16, (list_to_binary([<<V1_bid:32, V1_num:32>> || {V1_bid, V1_num} <- V0_rewards]))/binary, V0_is_holiday:8, V0_status:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24401:16, D_a_t_a/binary>>};

pack(24402, cli, {V0_id}) ->
    D_a_t_a = <<V0_id:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24402:16, D_a_t_a/binary>>};

pack(24402, srv, {V0_code, V0_msg, V0_id}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_id:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24402:16, D_a_t_a/binary>>};

pack(24403, cli, {V0_formation_type, V0_pos_info, V0_hallows_id}) ->
    D_a_t_a = <<V0_formation_type:8, (length(V0_pos_info)):16, (list_to_binary([<<V1_pos:8, V1_owner_id:32, (protocol:pack(string, V1_owner_srv_id))/binary, V1_id:32>> || {V1_pos, V1_owner_id, V1_owner_srv_id, V1_id} <- V0_pos_info]))/binary, V0_hallows_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24403:16, D_a_t_a/binary>>};

pack(24403, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24403:16, D_a_t_a/binary>>};

pack(24405, cli, {}) ->
    {ok, <<2:32, 24405:16>>};

pack(24405, srv, {V0_list}) ->
    D_a_t_a = <<(length(V0_list)):16, (list_to_binary([<<V1_id:32, V1_bid:32, V1_lev:16, V1_star:8, V1_power:32, (length(V1_ext_data)):16, (list_to_binary([<<V2_key:32, V2_val:32>> || {V2_key, V2_val} <- V1_ext_data]))/binary>> || {V1_id, V1_bid, V1_lev, V1_star, V1_power, V1_ext_data} <- V0_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24405:16, D_a_t_a/binary>>};

pack(24406, cli, {}) ->
    {ok, <<2:32, 24406:16>>};

pack(24406, srv, {V0_list}) ->
    D_a_t_a = <<(length(V0_list)):16, (list_to_binary([<<V1_rid:32, (protocol:pack(string, V1_srv_id))/binary, (protocol:pack(string, V1_name))/binary, V1_id:32, V1_bid:32, V1_lev:16, V1_star:8, V1_power:32, V1_is_employ:8, (length(V1_ext_data)):16, (list_to_binary([<<V2_key:32, V2_val:32>> || {V2_key, V2_val} <- V1_ext_data]))/binary>> || {V1_rid, V1_srv_id, V1_name, V1_id, V1_bid, V1_lev, V1_star, V1_power, V1_is_employ, V1_ext_data} <- V0_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24406:16, D_a_t_a/binary>>};

pack(24407, cli, {V0_id}) ->
    D_a_t_a = <<V0_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24407:16, D_a_t_a/binary>>};

pack(24407, srv, {V0_code, V0_msg, V0_id}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24407:16, D_a_t_a/binary>>};

pack(24408, cli, {V0_rid, V0_srv_id, V0_id}) ->
    D_a_t_a = <<V0_rid:32, (protocol:pack(string, V0_srv_id))/binary, V0_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24408:16, D_a_t_a/binary>>};

pack(24408, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24408:16, D_a_t_a/binary>>};

pack(24409, cli, {}) ->
    {ok, <<2:32, 24409:16>>};

pack(24409, srv, {V0_list, V0_p_list}) ->
    D_a_t_a = <<(length(V0_list)):16, (list_to_binary([<<V1_rid:32, (protocol:pack(string, V1_srv_id))/binary, (protocol:pack(string, V1_name))/binary, V1_id:32, V1_bid:32, V1_lev:16, V1_star:8, V1_power:32, V1_is_used:8, V1_hp_per:8, (length(V1_ext_data)):16, (list_to_binary([<<V2_key:32, V2_val:32>> || {V2_key, V2_val} <- V1_ext_data]))/binary>> || {V1_rid, V1_srv_id, V1_name, V1_id, V1_bid, V1_lev, V1_star, V1_power, V1_is_used, V1_hp_per, V1_ext_data} <- V0_list]))/binary, (length(V0_p_list)):16, (list_to_binary([<<V1_id:32, V1_hp_per:8>> || {V1_id, V1_hp_per} <- V0_p_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24409:16, D_a_t_a/binary>>};

pack(24410, cli, {}) ->
    {ok, <<2:32, 24410:16>>};

pack(24410, srv, {V0_is_show}) ->
    D_a_t_a = <<V0_is_show:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24410:16, D_a_t_a/binary>>};

pack(24411, cli, {}) ->
    {ok, <<2:32, 24411:16>>};

pack(24411, srv, {V0_is_show}) ->
    D_a_t_a = <<V0_is_show:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24411:16, D_a_t_a/binary>>};

pack(24412, cli, {V0_difficulty}) ->
    D_a_t_a = <<V0_difficulty:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24412:16, D_a_t_a/binary>>};

pack(24412, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24412:16, D_a_t_a/binary>>};

pack(24413, srv, {}) ->
    {ok, <<2:32, 24413:16>>};

pack(24414, srv, {V0_guard_id, V0_floor_id, V0_rewards}) ->
    D_a_t_a = <<V0_guard_id:32, V0_floor_id:32, (length(V0_rewards)):16, (list_to_binary([<<V1_bid:32, V1_num:32>> || {V1_bid, V1_num} <- V0_rewards]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24414:16, D_a_t_a/binary>>};

pack(24415, cli, {V0_guard_id}) ->
    D_a_t_a = <<V0_guard_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24415:16, D_a_t_a/binary>>};

pack(24415, srv, {V0_replay_infos}) ->
    D_a_t_a = <<(length(V0_replay_infos)):16, (list_to_binary([<<V1_id:32, V1_round:8, V1_ret:8, V1_time:32, V1_guard_id:32, V1_difficulty:8, V1_rid:32, (protocol:pack(string, V1_srv_id))/binary, (protocol:pack(string, V1_a_name))/binary, V1_a_lev:16, V1_a_power:32, V1_a_formation_type:32, V1_a_end_hp:8, V1_b_rid:32, (protocol:pack(string, V1_b_srv_id))/binary, (protocol:pack(string, V1_b_name))/binary, V1_b_lev:16, V1_b_power:32, V1_b_formation_type:32, V1_b_end_hp:8, (length(V1_a_plist)):16, (list_to_binary([<<V2_pos:8, V2_bid:32, V2_lev:16, V2_star:8, (length(V2_ext)):16, (list_to_binary([<<V3_key:32, V3_val:32>> || {V3_key, V3_val} <- V2_ext]))/binary>> || #expedition_replay_partner{pos = V2_pos, bid = V2_bid, lev = V2_lev, star = V2_star, ext = V2_ext} <- V1_a_plist]))/binary, (length(V1_b_plist)):16, (list_to_binary([<<V2_pos:8, V2_bid:32, V2_lev:16, V2_star:8, (length(V2_ext)):16, (list_to_binary([<<V3_key:32, V3_val:32>> || {V3_key, V3_val} <- V2_ext]))/binary>> || #expedition_replay_partner{pos = V2_pos, bid = V2_bid, lev = V2_lev, star = V2_star, ext = V2_ext} <- V1_b_plist]))/binary, (length(V1_hurt_statistics)):16, (list_to_binary([<<V2_type:8, (length(V2_partner_hurts)):16, (list_to_binary([<<V3_rid:32, (protocol:pack(string, V3_srvid))/binary, V3_id:32, V3_bid:32, V3_star:32, V3_lev:32, V3_camp_type:32, V3_dps:32, V3_cure:32, (length(V3_ext_data)):16, (list_to_binary([<<V4_key:32, V4_val:32>> || {V4_key, V4_val} <- V3_ext_data]))/binary, V3_be_hurt:32>> || #partner_hurt{master_id = {V3_rid, V3_srvid}, id = V3_id, bid = V3_bid, star = V3_star, lev = V3_lev, camp_type = V3_camp_type, dps = V3_dps, cure = V3_cure, ext_data = V3_ext_data, be_hurt = V3_be_hurt} <- V2_partner_hurts]))/binary>> || {V2_type, V2_partner_hurts} <- V1_hurt_statistics]))/binary>> || {#expedition_replay{id = V1_id, round = V1_round, ret = V1_ret, time = V1_time, guard_id = V1_guard_id, difficulty = V1_difficulty, a_id = {V1_rid, V1_srv_id}, a_name = V1_a_name, a_lev = V1_a_lev, a_power = V1_a_power, a_formation_type = V1_a_formation_type, a_end_hp = V1_a_end_hp, b_id = {V1_b_rid, V1_b_srv_id}, b_name = V1_b_name, b_lev = V1_b_lev, b_power = V1_b_power, b_formation_type = V1_b_formation_type, b_end_hp = V1_b_end_hp, a_plist = V1_a_plist, b_plist = V1_b_plist}, V1_hurt_statistics} <- V0_replay_infos]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24415:16, D_a_t_a/binary>>};

pack(Code, _Type, _Data) ->
    {error, {unknown_pack_command, Code}}.

%%----------------------------------------------------
%% @doc 解包命令
%%----------------------------------------------------
-spec unpack(srv | cli, non_neg_integer(), binary()) ->
    {ok, tuple()} | {error, {unknown_unpack_command, non_neg_integer()}}.

unpack(24400, srv, _B0) ->
    {ok, {}};

unpack(24400, cli, _B0) ->
    {V1_guard_id, _B1} = protocol:uint32(_B0),
    {V1_difficulty, _B2} = protocol:uint8(_B1),
    {V1_max_difficulty, _B3} = protocol:uint8(_B2),
    {V1_reward, _B7} = protocol:array(_B3, fun(_B4) ->
        {V2_reward_id, _B5} = protocol:uint32(_B4),
        {V2_reward_id, _B5}
    end),
    {V1_rewards, _B12} = protocol:array(_B7, fun(_B8) ->
        {V2_bid, _B9} = protocol:uint32(_B8),
        {V2_num, _B10} = protocol:uint32(_B9),
        {{V2_bid, V2_num}, _B10}
    end),
    {ok, {V1_guard_id, V1_difficulty, V1_max_difficulty, V1_reward, V1_rewards}};

unpack(24401, srv, _B0) ->
    {V1_id, _B1} = protocol:uint8(_B0),
    {ok, {V1_id}};

unpack(24401, cli, _B0) ->
    {V1_id, _B1} = protocol:uint8(_B0),
    {V1_rid, _B2} = protocol:uint32(_B1),
    {V1_srv_id, _B3} = protocol:string(_B2),
    {V1_name, _B4} = protocol:string(_B3),
    {V1_face, _B5} = protocol:uint32(_B4),
    {V1_lev, _B6} = protocol:uint8(_B5),
    {V1_power, _B7} = protocol:uint32(_B6),
    {V1_guards, _B20} = protocol:array(_B7, fun(_B8) ->
        {V2_pos, _B9} = protocol:uint8(_B8),
        {V2_bid, _B10} = protocol:uint32(_B9),
        {V2_lev, _B11} = protocol:uint16(_B10),
        {V2_star, _B12} = protocol:uint8(_B11),
        {V2_hp_per, _B13} = protocol:uint8(_B12),
        {V2_ext_data, _B18} = protocol:array(_B13, fun(_B14) ->
            {V3_key, _B15} = protocol:uint32(_B14),
            {V3_val, _B16} = protocol:uint32(_B15),
            {{V3_key, V3_val}, _B16}
        end),
        {{V2_pos, V2_bid, V2_lev, V2_star, V2_hp_per, V2_ext_data}, _B18}
    end),
    {V1_rewards, _B25} = protocol:array(_B20, fun(_B21) ->
        {V2_bid, _B22} = protocol:uint32(_B21),
        {V2_num, _B23} = protocol:uint32(_B22),
        {{V2_bid, V2_num}, _B23}
    end),
    {V1_is_holiday, _B26} = protocol:uint8(_B25),
    {V1_status, _B27} = protocol:uint8(_B26),
    {ok, {V1_id, V1_rid, V1_srv_id, V1_name, V1_face, V1_lev, V1_power, V1_guards, V1_rewards, V1_is_holiday, V1_status}};

unpack(24402, srv, _B0) ->
    {V1_id, _B1} = protocol:uint8(_B0),
    {ok, {V1_id}};

unpack(24402, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_id, _B3} = protocol:uint8(_B2),
    {ok, {V1_code, V1_msg, V1_id}};

unpack(24403, srv, _B0) ->
    {V1_formation_type, _B1} = protocol:uint8(_B0),
    {V1_pos_info, _B8} = protocol:array(_B1, fun(_B2) ->
        {V2_pos, _B3} = protocol:uint8(_B2),
        {V2_owner_id, _B4} = protocol:uint32(_B3),
        {V2_owner_srv_id, _B5} = protocol:string(_B4),
        {V2_id, _B6} = protocol:uint32(_B5),
        {{V2_pos, V2_owner_id, V2_owner_srv_id, V2_id}, _B6}
    end),
    {V1_hallows_id, _B9} = protocol:uint32(_B8),
    {ok, {V1_formation_type, V1_pos_info, V1_hallows_id}};

unpack(24403, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(24405, srv, _B0) ->
    {ok, {}};

unpack(24405, cli, _B0) ->
    {V1_list, _B13} = protocol:array(_B0, fun(_B1) ->
        {V2_id, _B2} = protocol:uint32(_B1),
        {V2_bid, _B3} = protocol:uint32(_B2),
        {V2_lev, _B4} = protocol:uint16(_B3),
        {V2_star, _B5} = protocol:uint8(_B4),
        {V2_power, _B6} = protocol:uint32(_B5),
        {V2_ext_data, _B11} = protocol:array(_B6, fun(_B7) ->
            {V3_key, _B8} = protocol:uint32(_B7),
            {V3_val, _B9} = protocol:uint32(_B8),
            {{V3_key, V3_val}, _B9}
        end),
        {{V2_id, V2_bid, V2_lev, V2_star, V2_power, V2_ext_data}, _B11}
    end),
    {ok, {V1_list}};

unpack(24406, srv, _B0) ->
    {ok, {}};

unpack(24406, cli, _B0) ->
    {V1_list, _B17} = protocol:array(_B0, fun(_B1) ->
        {V2_rid, _B2} = protocol:uint32(_B1),
        {V2_srv_id, _B3} = protocol:string(_B2),
        {V2_name, _B4} = protocol:string(_B3),
        {V2_id, _B5} = protocol:uint32(_B4),
        {V2_bid, _B6} = protocol:uint32(_B5),
        {V2_lev, _B7} = protocol:uint16(_B6),
        {V2_star, _B8} = protocol:uint8(_B7),
        {V2_power, _B9} = protocol:uint32(_B8),
        {V2_is_employ, _B10} = protocol:uint8(_B9),
        {V2_ext_data, _B15} = protocol:array(_B10, fun(_B11) ->
            {V3_key, _B12} = protocol:uint32(_B11),
            {V3_val, _B13} = protocol:uint32(_B12),
            {{V3_key, V3_val}, _B13}
        end),
        {{V2_rid, V2_srv_id, V2_name, V2_id, V2_bid, V2_lev, V2_star, V2_power, V2_is_employ, V2_ext_data}, _B15}
    end),
    {ok, {V1_list}};

unpack(24407, srv, _B0) ->
    {V1_id, _B1} = protocol:uint32(_B0),
    {ok, {V1_id}};

unpack(24407, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_id, _B3} = protocol:uint32(_B2),
    {ok, {V1_code, V1_msg, V1_id}};

unpack(24408, srv, _B0) ->
    {V1_rid, _B1} = protocol:uint32(_B0),
    {V1_srv_id, _B2} = protocol:string(_B1),
    {V1_id, _B3} = protocol:uint32(_B2),
    {ok, {V1_rid, V1_srv_id, V1_id}};

unpack(24408, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(24409, srv, _B0) ->
    {ok, {}};

unpack(24409, cli, _B0) ->
    {V1_list, _B18} = protocol:array(_B0, fun(_B1) ->
        {V2_rid, _B2} = protocol:uint32(_B1),
        {V2_srv_id, _B3} = protocol:string(_B2),
        {V2_name, _B4} = protocol:string(_B3),
        {V2_id, _B5} = protocol:uint32(_B4),
        {V2_bid, _B6} = protocol:uint32(_B5),
        {V2_lev, _B7} = protocol:uint16(_B6),
        {V2_star, _B8} = protocol:uint8(_B7),
        {V2_power, _B9} = protocol:uint32(_B8),
        {V2_is_used, _B10} = protocol:uint8(_B9),
        {V2_hp_per, _B11} = protocol:uint8(_B10),
        {V2_ext_data, _B16} = protocol:array(_B11, fun(_B12) ->
            {V3_key, _B13} = protocol:uint32(_B12),
            {V3_val, _B14} = protocol:uint32(_B13),
            {{V3_key, V3_val}, _B14}
        end),
        {{V2_rid, V2_srv_id, V2_name, V2_id, V2_bid, V2_lev, V2_star, V2_power, V2_is_used, V2_hp_per, V2_ext_data}, _B16}
    end),
    {V1_p_list, _B23} = protocol:array(_B18, fun(_B19) ->
        {V2_id, _B20} = protocol:uint32(_B19),
        {V2_hp_per, _B21} = protocol:uint8(_B20),
        {{V2_id, V2_hp_per}, _B21}
    end),
    {ok, {V1_list, V1_p_list}};

unpack(24410, srv, _B0) ->
    {ok, {}};

unpack(24410, cli, _B0) ->
    {V1_is_show, _B1} = protocol:uint8(_B0),
    {ok, {V1_is_show}};

unpack(24411, srv, _B0) ->
    {ok, {}};

unpack(24411, cli, _B0) ->
    {V1_is_show, _B1} = protocol:uint8(_B0),
    {ok, {V1_is_show}};

unpack(24412, srv, _B0) ->
    {V1_difficulty, _B1} = protocol:uint8(_B0),
    {ok, {V1_difficulty}};

unpack(24412, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(24413, cli, _B0) ->
    {ok, {}};

unpack(24414, cli, _B0) ->
    {V1_guard_id, _B1} = protocol:uint32(_B0),
    {V1_floor_id, _B2} = protocol:uint32(_B1),
    {V1_rewards, _B7} = protocol:array(_B2, fun(_B3) ->
        {V2_bid, _B4} = protocol:uint32(_B3),
        {V2_num, _B5} = protocol:uint32(_B4),
        {{V2_bid, V2_num}, _B5}
    end),
    {ok, {V1_guard_id, V1_floor_id, V1_rewards}};

unpack(24415, srv, _B0) ->
    {V1_guard_id, _B1} = protocol:uint32(_B0),
    {ok, {V1_guard_id}};

unpack(24415, cli, _B0) ->
    {V1_replay_infos, _B69} = protocol:array(_B0, fun(_B1) ->
        {V2_id, _B2} = protocol:uint32(_B1),
        {V2_round, _B3} = protocol:uint8(_B2),
        {V2_ret, _B4} = protocol:uint8(_B3),
        {V2_time, _B5} = protocol:uint32(_B4),
        {V2_guard_id, _B6} = protocol:uint32(_B5),
        {V2_difficulty, _B7} = protocol:uint8(_B6),
        {V2_rid, _B8} = protocol:uint32(_B7),
        {V2_srv_id, _B9} = protocol:string(_B8),
        {V2_a_name, _B10} = protocol:string(_B9),
        {V2_a_lev, _B11} = protocol:uint16(_B10),
        {V2_a_power, _B12} = protocol:uint32(_B11),
        {V2_a_formation_type, _B13} = protocol:uint32(_B12),
        {V2_a_end_hp, _B14} = protocol:uint8(_B13),
        {V2_b_rid, _B15} = protocol:uint32(_B14),
        {V2_b_srv_id, _B16} = protocol:string(_B15),
        {V2_b_name, _B17} = protocol:string(_B16),
        {V2_b_lev, _B18} = protocol:uint16(_B17),
        {V2_b_power, _B19} = protocol:uint32(_B18),
        {V2_b_formation_type, _B20} = protocol:uint32(_B19),
        {V2_b_end_hp, _B21} = protocol:uint8(_B20),
        {V2_a_plist, _B33} = protocol:array(_B21, fun(_B22) ->
            {V3_pos, _B23} = protocol:uint8(_B22),
            {V3_bid, _B24} = protocol:uint32(_B23),
            {V3_lev, _B25} = protocol:uint16(_B24),
            {V3_star, _B26} = protocol:uint8(_B25),
            {V3_ext, _B31} = protocol:array(_B26, fun(_B27) ->
                {V4_key, _B28} = protocol:uint32(_B27),
                {V4_val, _B29} = protocol:uint32(_B28),
                {{V4_key, V4_val}, _B29}
            end),
            {{V3_pos, V3_bid, V3_lev, V3_star, V3_ext}, _B31}
        end),
        {V2_b_plist, _B45} = protocol:array(_B33, fun(_B34) ->
            {V3_pos, _B35} = protocol:uint8(_B34),
            {V3_bid, _B36} = protocol:uint32(_B35),
            {V3_lev, _B37} = protocol:uint16(_B36),
            {V3_star, _B38} = protocol:uint8(_B37),
            {V3_ext, _B43} = protocol:array(_B38, fun(_B39) ->
                {V4_key, _B40} = protocol:uint32(_B39),
                {V4_val, _B41} = protocol:uint32(_B40),
                {{V4_key, V4_val}, _B41}
            end),
            {{V3_pos, V3_bid, V3_lev, V3_star, V3_ext}, _B43}
        end),
        {V2_hurt_statistics, _B67} = protocol:array(_B45, fun(_B46) ->
            {V3_type, _B47} = protocol:uint8(_B46),
            {V3_partner_hurts, _B65} = protocol:array(_B47, fun(_B48) ->
                {V4_rid, _B49} = protocol:uint32(_B48),
                {V4_srvid, _B50} = protocol:string(_B49),
                {V4_id, _B51} = protocol:uint32(_B50),
                {V4_bid, _B52} = protocol:uint32(_B51),
                {V4_star, _B53} = protocol:uint32(_B52),
                {V4_lev, _B54} = protocol:uint32(_B53),
                {V4_camp_type, _B55} = protocol:uint32(_B54),
                {V4_dps, _B56} = protocol:uint32(_B55),
                {V4_cure, _B57} = protocol:uint32(_B56),
                {V4_ext_data, _B62} = protocol:array(_B57, fun(_B58) ->
                    {V5_key, _B59} = protocol:uint32(_B58),
                    {V5_val, _B60} = protocol:uint32(_B59),
                    {{V5_key, V5_val}, _B60}
                end),
                {V4_be_hurt, _B63} = protocol:uint32(_B62),
                {{V4_rid, V4_srvid, V4_id, V4_bid, V4_star, V4_lev, V4_camp_type, V4_dps, V4_cure, V4_ext_data, V4_be_hurt}, _B63}
            end),
            {{V3_type, V3_partner_hurts}, _B65}
        end),
        {{V2_id, V2_round, V2_ret, V2_time, V2_guard_id, V2_difficulty, V2_rid, V2_srv_id, V2_a_name, V2_a_lev, V2_a_power, V2_a_formation_type, V2_a_end_hp, V2_b_rid, V2_b_srv_id, V2_b_name, V2_b_lev, V2_b_power, V2_b_formation_type, V2_b_end_hp, V2_a_plist, V2_b_plist, V2_hurt_statistics}, _B67}
    end),
    {ok, {V1_replay_infos}};

unpack(Code, _Type, _Data) ->
    {error, {unknown_unpack_command, Code}}.

%% 协议打包解释

pack_mate(_Code) -> <<0>>.

%% 数据版本转换处理

convert_data(_Code, Data) -> Data.
