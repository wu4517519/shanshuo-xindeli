%%----------------------------------------------------
%% 年兽 
%% 该文件由程序生成，不要手动修改
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(proto_282).
-export([
        pack/3
        ,unpack/3
        ,pack_mate/1
        ,convert_data/2
    ]
).
-include("common.hrl").
-include("holiday_nian.hrl").
-include("combat.hrl").
-define(pcd(D, P, T), proto_lib:convert_data(D, P, T)).

%%----------------------------------------------------
%% @doc 打包命令
%%----------------------------------------------------
-spec pack(srv | cli, non_neg_integer(), tuple()) ->
    {ok, binary()} | {error, {unknown_pack_command, non_neg_integer()}}.

pack(28200, cli, {}) ->
    {ok, <<2:32, 28200:16>>};

pack(28200, srv, {V0_camp_id, V0_val, V0_max_val, V0_flag, V0_end_time, V0_last_red_pacekt_num, V0_max_red_packet_num, V0_look_id, V0_list}) ->
    D_a_t_a = <<V0_camp_id:32, V0_val:32, V0_max_val:32, V0_flag:8, V0_end_time:32, V0_last_red_pacekt_num:32, V0_max_red_packet_num:32, V0_look_id:32, (length(V0_list)):16, (list_to_binary([<<V1_id:32>> || V1_id <- V0_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 28200:16, D_a_t_a/binary>>};

pack(28201, cli, {}) ->
    {ok, <<2:32, 28201:16>>};

pack(28201, srv, {V0_index, V0_map_id, V0_tile_list}) ->
    D_a_t_a = <<V0_index:32, V0_map_id:32, (length(V0_tile_list)):16, (list_to_binary([<<V1_index:32, V1_evtid:32, V1_is_walk:8, V1_res_id:32>> || #nian_tile{index = V1_index, evtid = V1_evtid, is_walk = V1_is_walk, res_id = V1_res_id} <- V0_tile_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 28201:16, D_a_t_a/binary>>};

pack(28202, cli, {V0_index}) ->
    D_a_t_a = <<V0_index:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 28202:16, D_a_t_a/binary>>};

pack(28202, srv, {V0_code, V0_msg, V0_index}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_index:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 28202:16, D_a_t_a/binary>>};

pack(28203, cli, {V0_index, V0_action, V0_ext_list}) ->
    D_a_t_a = <<V0_index:32, V0_action:8, (length(V0_ext_list)):16, (list_to_binary([<<V1_type:8, V1_val1:32, V1_val2:32>> || {V1_type, V1_val1, V1_val2} <- V0_ext_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 28203:16, D_a_t_a/binary>>};

pack(28203, srv, {V0_code, V0_msg, V0_index, V0_action}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_index:32, V0_action:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 28203:16, D_a_t_a/binary>>};

pack(28204, cli, {}) ->
    {ok, <<2:32, 28204:16>>};

pack(28204, srv, {V0_flag, V0_msg, V0_is_first}) ->
    D_a_t_a = <<V0_flag:8, (protocol:pack(string, V0_msg))/binary, V0_is_first:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 28204:16, D_a_t_a/binary>>};

pack(28205, cli, {}) ->
    {ok, <<2:32, 28205:16>>};

pack(28205, srv, {V0_index, V0_ext_list}) ->
    D_a_t_a = <<V0_index:32, (length(V0_ext_list)):16, (list_to_binary([<<V1_type:32, V1_val1:32, V1_val2:32>> || {V1_type, V1_val1, V1_val2} <- V0_ext_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 28205:16, D_a_t_a/binary>>};

pack(28206, cli, {}) ->
    {ok, <<2:32, 28206:16>>};

pack(28206, srv, {V0_holiday_nian_item}) ->
    D_a_t_a = <<(length(V0_holiday_nian_item)):16, (list_to_binary([<<V1_id:32, V1_base_id:32, V1_num:32>> || #holiday_nian_item{id = V1_id, base_id = V1_base_id, num = V1_num} <- V0_holiday_nian_item]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 28206:16, D_a_t_a/binary>>};

pack(28207, cli, {}) ->
    {ok, <<2:32, 28207:16>>};

pack(28207, srv, {V0_update_item}) ->
    D_a_t_a = <<(length(V0_update_item)):16, (list_to_binary([<<V1_id:32, V1_base_id:32, V1_num:32>> || {V1_id, V1_base_id, V1_num} <- V0_update_item]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 28207:16, D_a_t_a/binary>>};

pack(28208, cli, {}) ->
    {ok, <<2:32, 28208:16>>};

pack(28208, srv, {V0_delete_pos}) ->
    D_a_t_a = <<(length(V0_delete_pos)):16, (list_to_binary([<<V1_id:32>> || V1_id <- V0_delete_pos]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 28208:16, D_a_t_a/binary>>};

pack(28209, cli, {}) ->
    {ok, <<2:32, 28209:16>>};

pack(28209, srv, {V0_type, V0_all_dps, V0_best_partner, V0_bid, V0_lev, V0_star, V0_use_skin, V0_target_role_name, V0_hurt_statistics, V0_evt_index, V0_reward, V0_result}) ->
    D_a_t_a = <<V0_type:8, V0_all_dps:32, V0_best_partner:32, V0_bid:32, V0_lev:16, V0_star:8, V0_use_skin:32, (protocol:pack(string, V0_target_role_name))/binary, (length(V0_hurt_statistics)):16, (list_to_binary([<<V1_type:8, (length(V1_partner_hurts)):16, (list_to_binary([<<V2_rid:32, (protocol:pack(string, V2_srvid))/binary, V2_id:32, V2_bid:32, V2_star:32, V2_lev:32, V2_camp_type:32, V2_dps:32, V2_cure:32, (length(V2_ext_data)):16, (list_to_binary([<<V3_key:32, V3_val:32>> || {V3_key, V3_val} <- V2_ext_data]))/binary, V2_be_hurt:32>> || #partner_hurt{master_id = {V2_rid, V2_srvid}, id = V2_id, bid = V2_bid, star = V2_star, lev = V2_lev, camp_type = V2_camp_type, dps = V2_dps, cure = V2_cure, ext_data = V2_ext_data, be_hurt = V2_be_hurt} <- V1_partner_hurts]))/binary>> || {V1_type, V1_partner_hurts} <- V0_hurt_statistics]))/binary, V0_evt_index:32, (length(V0_reward)):16, (list_to_binary([<<V1_base_id:32, V1_num:32>> || {V1_base_id, V1_num} <- V0_reward]))/binary, V0_result:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 28209:16, D_a_t_a/binary>>};

pack(28210, cli, {}) ->
    {ok, <<2:32, 28210:16>>};

pack(28210, srv, {V0_unit_id, V0_unit_lev, V0_power}) ->
    D_a_t_a = <<V0_unit_id:32, V0_unit_lev:32, V0_power:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 28210:16, D_a_t_a/binary>>};

pack(28211, cli, {V0_num}) ->
    D_a_t_a = <<V0_num:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 28211:16, D_a_t_a/binary>>};

pack(28211, srv, {V0_flag, V0_msg}) ->
    D_a_t_a = <<V0_flag:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 28211:16, D_a_t_a/binary>>};

pack(28212, cli, {V0_type}) ->
    D_a_t_a = <<V0_type:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 28212:16, D_a_t_a/binary>>};

pack(28212, srv, {V0_flag, V0_msg}) ->
    D_a_t_a = <<V0_flag:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 28212:16, D_a_t_a/binary>>};

pack(28213, cli, {V0_type, V0_num}) ->
    D_a_t_a = <<V0_type:8, V0_num:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 28213:16, D_a_t_a/binary>>};

pack(28213, srv, {V0_dps_list}) ->
    D_a_t_a = <<(length(V0_dps_list)):16, (list_to_binary([<<V1_rid:32, (protocol:pack(string, V1_srv_id))/binary, V1_lev:32, V1_face_id:32, V1_avatar_bid:32, (protocol:pack(string, V1_name))/binary, V1_dps:32, V1_power:32, V1_rank:32>> || #role_monster_rank{r_id = {V1_rid, V1_srv_id}, lev = V1_lev, face_id = V1_face_id, avatar_bid = V1_avatar_bid, name = V1_name, dps = V1_dps, power = V1_power, rank = V1_rank} <- V0_dps_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 28213:16, D_a_t_a/binary>>};

pack(28214, cli, {}) ->
    {ok, <<2:32, 28214:16>>};

pack(28214, srv, {V0_flag, V0_last_num, V0_all_num, V0_role_num, V0_role_all_num, V0_information, V0_role_reward_list}) ->
    D_a_t_a = <<V0_flag:8, V0_last_num:32, V0_all_num:32, V0_role_num:32, V0_role_all_num:32, (length(V0_information)):16, (list_to_binary([<<V1_rid:32, (protocol:pack(string, V1_srv_id))/binary, (protocol:pack(string, V1_name))/binary, V1_face_id:32, V1_avatar_bid:32, (length(V1_reward_list)):16, (list_to_binary([<<V2_base_id:32, V2_num:32>> || {V2_base_id, V2_num} <- V1_reward_list]))/binary, V1_unixtime:32>> || {{V1_rid, V1_srv_id}, V1_name, V1_face_id, V1_avatar_bid, V1_reward_list, V1_unixtime} <- V0_information]))/binary, (length(V0_role_reward_list)):16, (list_to_binary([<<V1_role_base_id:32, V1_role_num:32>> || {V1_role_base_id, V1_role_num} <- V0_role_reward_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 28214:16, D_a_t_a/binary>>};

pack(28215, cli, {}) ->
    {ok, <<2:32, 28215:16>>};

pack(28215, srv, {V0_type, V0_unit_id, V0_combat_time, V0_buy_time, V0_last_time, V0_index}) ->
    D_a_t_a = <<V0_type:8, V0_unit_id:32, V0_combat_time:32, V0_buy_time:32, V0_last_time:32, V0_index:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 28215:16, D_a_t_a/binary>>};

pack(28216, cli, {V0_id, V0_num}) ->
    D_a_t_a = <<V0_id:32, V0_num:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 28216:16, D_a_t_a/binary>>};

pack(28216, srv, {V0_flag, V0_msg}) ->
    D_a_t_a = <<V0_flag:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 28216:16, D_a_t_a/binary>>};

pack(28217, cli, {}) ->
    {ok, <<2:32, 28217:16>>};

pack(28217, srv, {V0_collection}) ->
    D_a_t_a = <<(length(V0_collection)):16, (list_to_binary([<<V1_id:32, V1_last_num:32, V1_flag:8, V1_start_unixtime:32, V1_end_unixtime:32>> || {V1_id, V1_last_num, V1_flag, V1_start_unixtime, V1_end_unixtime} <- V0_collection]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 28217:16, D_a_t_a/binary>>};

pack(28218, cli, {}) ->
    {ok, <<2:32, 28218:16>>};

pack(28218, srv, {V0_tile_list}) ->
    D_a_t_a = <<(length(V0_tile_list)):16, (list_to_binary([<<V1_index:32, V1_evtid:32, V1_is_walk:8, V1_res_id:32>> || #nian_tile{index = V1_index, evtid = V1_evtid, is_walk = V1_is_walk, res_id = V1_res_id} <- V0_tile_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 28218:16, D_a_t_a/binary>>};

pack(28219, cli, {V0_face}) ->
    D_a_t_a = <<(length(V0_face)):16, (list_to_binary([<<V1_order:8, V1_face_id:32>> || {V1_order, V1_face_id} <- V0_face]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 28219:16, D_a_t_a/binary>>};

pack(28219, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 28219:16, D_a_t_a/binary>>};

pack(28220, cli, {}) ->
    {ok, <<2:32, 28220:16>>};

pack(28220, srv, {V0_face}) ->
    D_a_t_a = <<(length(V0_face)):16, (list_to_binary([<<V1_order:8, V1_face_id:32>> || {V1_order, V1_face_id} <- V0_face]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 28220:16, D_a_t_a/binary>>};

pack(28221, cli, {}) ->
    {ok, <<2:32, 28221:16>>};

pack(28221, srv, {V0_code, V0_msg, V0_reward}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, (length(V0_reward)):16, (list_to_binary([<<V1_base_id:32, V1_num:32>> || {V1_base_id, V1_num} <- V0_reward]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 28221:16, D_a_t_a/binary>>};

pack(28222, cli, {}) ->
    {ok, <<2:32, 28222:16>>};

pack(28222, srv, {V0_player}) ->
    D_a_t_a = <<(length(V0_player)):16, (list_to_binary([<<V1_rid:32, (protocol:pack(string, V1_srv_id))/binary, (protocol:pack(string, V1_name))/binary, V1_look_id:32, V1_honor_id:32, (length(V1_face)):16, (list_to_binary([<<V2_order:8, V2_face_id:32>> || {V2_order, V2_face_id} <- V1_face]))/binary>> || #player{r_id = {V1_rid, V1_srv_id}, name = V1_name, look_id = V1_look_id, honor_id = V1_honor_id, face = V1_face} <- V0_player]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 28222:16, D_a_t_a/binary>>};

pack(28223, cli, {}) ->
    {ok, <<2:32, 28223:16>>};

pack(28223, srv, {V0_flag}) ->
    D_a_t_a = <<V0_flag:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 28223:16, D_a_t_a/binary>>};

pack(28224, cli, {}) ->
    {ok, <<2:32, 28224:16>>};

pack(28224, srv, {V0_timer_flag, V0_gold_flag}) ->
    D_a_t_a = <<V0_timer_flag:8, V0_gold_flag:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 28224:16, D_a_t_a/binary>>};

pack(Code, _Type, _Data) ->
    {error, {unknown_pack_command, Code}}.

%%----------------------------------------------------
%% @doc 解包命令
%%----------------------------------------------------
-spec unpack(srv | cli, non_neg_integer(), binary()) ->
    {ok, tuple()} | {error, {unknown_unpack_command, non_neg_integer()}}.

unpack(28200, srv, _B0) ->
    {ok, {}};

unpack(28200, cli, _B0) ->
    {V1_camp_id, _B1} = protocol:uint32(_B0),
    {V1_val, _B2} = protocol:uint32(_B1),
    {V1_max_val, _B3} = protocol:uint32(_B2),
    {V1_flag, _B4} = protocol:uint8(_B3),
    {V1_end_time, _B5} = protocol:uint32(_B4),
    {V1_last_red_pacekt_num, _B6} = protocol:uint32(_B5),
    {V1_max_red_packet_num, _B7} = protocol:uint32(_B6),
    {V1_look_id, _B8} = protocol:uint32(_B7),
    {V1_list, _B12} = protocol:array(_B8, fun(_B9) ->
        {V2_id, _B10} = protocol:uint32(_B9),
        {V2_id, _B10}
    end),
    {ok, {V1_camp_id, V1_val, V1_max_val, V1_flag, V1_end_time, V1_last_red_pacekt_num, V1_max_red_packet_num, V1_look_id, V1_list}};

unpack(28201, srv, _B0) ->
    {ok, {}};

unpack(28201, cli, _B0) ->
    {V1_index, _B1} = protocol:uint32(_B0),
    {V1_map_id, _B2} = protocol:uint32(_B1),
    {V1_tile_list, _B9} = protocol:array(_B2, fun(_B3) ->
        {V2_index, _B4} = protocol:uint32(_B3),
        {V2_evtid, _B5} = protocol:uint32(_B4),
        {V2_is_walk, _B6} = protocol:uint8(_B5),
        {V2_res_id, _B7} = protocol:uint32(_B6),
        {{V2_index, V2_evtid, V2_is_walk, V2_res_id}, _B7}
    end),
    {ok, {V1_index, V1_map_id, V1_tile_list}};

unpack(28202, srv, _B0) ->
    {V1_index, _B1} = protocol:uint32(_B0),
    {ok, {V1_index}};

unpack(28202, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_index, _B3} = protocol:uint32(_B2),
    {ok, {V1_code, V1_msg, V1_index}};

unpack(28203, srv, _B0) ->
    {V1_index, _B1} = protocol:uint32(_B0),
    {V1_action, _B2} = protocol:uint8(_B1),
    {V1_ext_list, _B8} = protocol:array(_B2, fun(_B3) ->
        {V2_type, _B4} = protocol:uint8(_B3),
        {V2_val1, _B5} = protocol:uint32(_B4),
        {V2_val2, _B6} = protocol:uint32(_B5),
        {{V2_type, V2_val1, V2_val2}, _B6}
    end),
    {ok, {V1_index, V1_action, V1_ext_list}};

unpack(28203, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_index, _B3} = protocol:uint32(_B2),
    {V1_action, _B4} = protocol:uint8(_B3),
    {ok, {V1_code, V1_msg, V1_index, V1_action}};

unpack(28204, srv, _B0) ->
    {ok, {}};

unpack(28204, cli, _B0) ->
    {V1_flag, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_is_first, _B3} = protocol:uint8(_B2),
    {ok, {V1_flag, V1_msg, V1_is_first}};

unpack(28205, srv, _B0) ->
    {ok, {}};

unpack(28205, cli, _B0) ->
    {V1_index, _B1} = protocol:uint32(_B0),
    {V1_ext_list, _B7} = protocol:array(_B1, fun(_B2) ->
        {V2_type, _B3} = protocol:uint32(_B2),
        {V2_val1, _B4} = protocol:uint32(_B3),
        {V2_val2, _B5} = protocol:uint32(_B4),
        {{V2_type, V2_val1, V2_val2}, _B5}
    end),
    {ok, {V1_index, V1_ext_list}};

unpack(28206, srv, _B0) ->
    {ok, {}};

unpack(28206, cli, _B0) ->
    {V1_holiday_nian_item, _B6} = protocol:array(_B0, fun(_B1) ->
        {V2_id, _B2} = protocol:uint32(_B1),
        {V2_base_id, _B3} = protocol:uint32(_B2),
        {V2_num, _B4} = protocol:uint32(_B3),
        {{V2_id, V2_base_id, V2_num}, _B4}
    end),
    {ok, {V1_holiday_nian_item}};

unpack(28207, srv, _B0) ->
    {ok, {}};

unpack(28207, cli, _B0) ->
    {V1_update_item, _B6} = protocol:array(_B0, fun(_B1) ->
        {V2_id, _B2} = protocol:uint32(_B1),
        {V2_base_id, _B3} = protocol:uint32(_B2),
        {V2_num, _B4} = protocol:uint32(_B3),
        {{V2_id, V2_base_id, V2_num}, _B4}
    end),
    {ok, {V1_update_item}};

unpack(28208, srv, _B0) ->
    {ok, {}};

unpack(28208, cli, _B0) ->
    {V1_delete_pos, _B4} = protocol:array(_B0, fun(_B1) ->
        {V2_id, _B2} = protocol:uint32(_B1),
        {V2_id, _B2}
    end),
    {ok, {V1_delete_pos}};

unpack(28209, srv, _B0) ->
    {ok, {}};

unpack(28209, cli, _B0) ->
    {V1_type, _B1} = protocol:uint8(_B0),
    {V1_all_dps, _B2} = protocol:uint32(_B1),
    {V1_best_partner, _B3} = protocol:uint32(_B2),
    {V1_bid, _B4} = protocol:uint32(_B3),
    {V1_lev, _B5} = protocol:uint16(_B4),
    {V1_star, _B6} = protocol:uint8(_B5),
    {V1_use_skin, _B7} = protocol:uint32(_B6),
    {V1_target_role_name, _B8} = protocol:string(_B7),
    {V1_hurt_statistics, _B30} = protocol:array(_B8, fun(_B9) ->
        {V2_type, _B10} = protocol:uint8(_B9),
        {V2_partner_hurts, _B28} = protocol:array(_B10, fun(_B11) ->
            {V3_rid, _B12} = protocol:uint32(_B11),
            {V3_srvid, _B13} = protocol:string(_B12),
            {V3_id, _B14} = protocol:uint32(_B13),
            {V3_bid, _B15} = protocol:uint32(_B14),
            {V3_star, _B16} = protocol:uint32(_B15),
            {V3_lev, _B17} = protocol:uint32(_B16),
            {V3_camp_type, _B18} = protocol:uint32(_B17),
            {V3_dps, _B19} = protocol:uint32(_B18),
            {V3_cure, _B20} = protocol:uint32(_B19),
            {V3_ext_data, _B25} = protocol:array(_B20, fun(_B21) ->
                {V4_key, _B22} = protocol:uint32(_B21),
                {V4_val, _B23} = protocol:uint32(_B22),
                {{V4_key, V4_val}, _B23}
            end),
            {V3_be_hurt, _B26} = protocol:uint32(_B25),
            {{V3_rid, V3_srvid, V3_id, V3_bid, V3_star, V3_lev, V3_camp_type, V3_dps, V3_cure, V3_ext_data, V3_be_hurt}, _B26}
        end),
        {{V2_type, V2_partner_hurts}, _B28}
    end),
    {V1_evt_index, _B31} = protocol:uint32(_B30),
    {V1_reward, _B36} = protocol:array(_B31, fun(_B32) ->
        {V2_base_id, _B33} = protocol:uint32(_B32),
        {V2_num, _B34} = protocol:uint32(_B33),
        {{V2_base_id, V2_num}, _B34}
    end),
    {V1_result, _B37} = protocol:uint8(_B36),
    {ok, {V1_type, V1_all_dps, V1_best_partner, V1_bid, V1_lev, V1_star, V1_use_skin, V1_target_role_name, V1_hurt_statistics, V1_evt_index, V1_reward, V1_result}};

unpack(28210, srv, _B0) ->
    {ok, {}};

unpack(28210, cli, _B0) ->
    {V1_unit_id, _B1} = protocol:uint32(_B0),
    {V1_unit_lev, _B2} = protocol:uint32(_B1),
    {V1_power, _B3} = protocol:uint32(_B2),
    {ok, {V1_unit_id, V1_unit_lev, V1_power}};

unpack(28211, srv, _B0) ->
    {V1_num, _B1} = protocol:uint32(_B0),
    {ok, {V1_num}};

unpack(28211, cli, _B0) ->
    {V1_flag, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_flag, V1_msg}};

unpack(28212, srv, _B0) ->
    {V1_type, _B1} = protocol:uint8(_B0),
    {ok, {V1_type}};

unpack(28212, cli, _B0) ->
    {V1_flag, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_flag, V1_msg}};

unpack(28213, srv, _B0) ->
    {V1_type, _B1} = protocol:uint8(_B0),
    {V1_num, _B2} = protocol:uint8(_B1),
    {ok, {V1_type, V1_num}};

unpack(28213, cli, _B0) ->
    {V1_dps_list, _B12} = protocol:array(_B0, fun(_B1) ->
        {V2_rid, _B2} = protocol:uint32(_B1),
        {V2_srv_id, _B3} = protocol:string(_B2),
        {V2_lev, _B4} = protocol:uint32(_B3),
        {V2_face_id, _B5} = protocol:uint32(_B4),
        {V2_avatar_bid, _B6} = protocol:uint32(_B5),
        {V2_name, _B7} = protocol:string(_B6),
        {V2_dps, _B8} = protocol:uint32(_B7),
        {V2_power, _B9} = protocol:uint32(_B8),
        {V2_rank, _B10} = protocol:uint32(_B9),
        {{V2_rid, V2_srv_id, V2_lev, V2_face_id, V2_avatar_bid, V2_name, V2_dps, V2_power, V2_rank}, _B10}
    end),
    {ok, {V1_dps_list}};

unpack(28214, srv, _B0) ->
    {ok, {}};

unpack(28214, cli, _B0) ->
    {V1_flag, _B1} = protocol:uint8(_B0),
    {V1_last_num, _B2} = protocol:uint32(_B1),
    {V1_all_num, _B3} = protocol:uint32(_B2),
    {V1_role_num, _B4} = protocol:uint32(_B3),
    {V1_role_all_num, _B5} = protocol:uint32(_B4),
    {V1_information, _B19} = protocol:array(_B5, fun(_B6) ->
        {V2_rid, _B7} = protocol:uint32(_B6),
        {V2_srv_id, _B8} = protocol:string(_B7),
        {V2_name, _B9} = protocol:string(_B8),
        {V2_face_id, _B10} = protocol:uint32(_B9),
        {V2_avatar_bid, _B11} = protocol:uint32(_B10),
        {V2_reward_list, _B16} = protocol:array(_B11, fun(_B12) ->
            {V3_base_id, _B13} = protocol:uint32(_B12),
            {V3_num, _B14} = protocol:uint32(_B13),
            {{V3_base_id, V3_num}, _B14}
        end),
        {V2_unixtime, _B17} = protocol:uint32(_B16),
        {{V2_rid, V2_srv_id, V2_name, V2_face_id, V2_avatar_bid, V2_reward_list, V2_unixtime}, _B17}
    end),
    {V1_role_reward_list, _B24} = protocol:array(_B19, fun(_B20) ->
        {V2_role_base_id, _B21} = protocol:uint32(_B20),
        {V2_role_num, _B22} = protocol:uint32(_B21),
        {{V2_role_base_id, V2_role_num}, _B22}
    end),
    {ok, {V1_flag, V1_last_num, V1_all_num, V1_role_num, V1_role_all_num, V1_information, V1_role_reward_list}};

unpack(28215, srv, _B0) ->
    {ok, {}};

unpack(28215, cli, _B0) ->
    {V1_type, _B1} = protocol:uint8(_B0),
    {V1_unit_id, _B2} = protocol:uint32(_B1),
    {V1_combat_time, _B3} = protocol:uint32(_B2),
    {V1_buy_time, _B4} = protocol:uint32(_B3),
    {V1_last_time, _B5} = protocol:uint32(_B4),
    {V1_index, _B6} = protocol:uint32(_B5),
    {ok, {V1_type, V1_unit_id, V1_combat_time, V1_buy_time, V1_last_time, V1_index}};

unpack(28216, srv, _B0) ->
    {V1_id, _B1} = protocol:uint32(_B0),
    {V1_num, _B2} = protocol:uint32(_B1),
    {ok, {V1_id, V1_num}};

unpack(28216, cli, _B0) ->
    {V1_flag, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_flag, V1_msg}};

unpack(28217, srv, _B0) ->
    {ok, {}};

unpack(28217, cli, _B0) ->
    {V1_collection, _B8} = protocol:array(_B0, fun(_B1) ->
        {V2_id, _B2} = protocol:uint32(_B1),
        {V2_last_num, _B3} = protocol:uint32(_B2),
        {V2_flag, _B4} = protocol:uint8(_B3),
        {V2_start_unixtime, _B5} = protocol:uint32(_B4),
        {V2_end_unixtime, _B6} = protocol:uint32(_B5),
        {{V2_id, V2_last_num, V2_flag, V2_start_unixtime, V2_end_unixtime}, _B6}
    end),
    {ok, {V1_collection}};

unpack(28218, srv, _B0) ->
    {ok, {}};

unpack(28218, cli, _B0) ->
    {V1_tile_list, _B7} = protocol:array(_B0, fun(_B1) ->
        {V2_index, _B2} = protocol:uint32(_B1),
        {V2_evtid, _B3} = protocol:uint32(_B2),
        {V2_is_walk, _B4} = protocol:uint8(_B3),
        {V2_res_id, _B5} = protocol:uint32(_B4),
        {{V2_index, V2_evtid, V2_is_walk, V2_res_id}, _B5}
    end),
    {ok, {V1_tile_list}};

unpack(28219, srv, _B0) ->
    {V1_face, _B5} = protocol:array(_B0, fun(_B1) ->
        {V2_order, _B2} = protocol:uint8(_B1),
        {V2_face_id, _B3} = protocol:uint32(_B2),
        {{V2_order, V2_face_id}, _B3}
    end),
    {ok, {V1_face}};

unpack(28219, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(28220, srv, _B0) ->
    {ok, {}};

unpack(28220, cli, _B0) ->
    {V1_face, _B5} = protocol:array(_B0, fun(_B1) ->
        {V2_order, _B2} = protocol:uint8(_B1),
        {V2_face_id, _B3} = protocol:uint32(_B2),
        {{V2_order, V2_face_id}, _B3}
    end),
    {ok, {V1_face}};

unpack(28221, srv, _B0) ->
    {ok, {}};

unpack(28221, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_reward, _B7} = protocol:array(_B2, fun(_B3) ->
        {V2_base_id, _B4} = protocol:uint32(_B3),
        {V2_num, _B5} = protocol:uint32(_B4),
        {{V2_base_id, V2_num}, _B5}
    end),
    {ok, {V1_code, V1_msg, V1_reward}};

unpack(28222, srv, _B0) ->
    {ok, {}};

unpack(28222, cli, _B0) ->
    {V1_player, _B13} = protocol:array(_B0, fun(_B1) ->
        {V2_rid, _B2} = protocol:uint32(_B1),
        {V2_srv_id, _B3} = protocol:string(_B2),
        {V2_name, _B4} = protocol:string(_B3),
        {V2_look_id, _B5} = protocol:uint32(_B4),
        {V2_honor_id, _B6} = protocol:uint32(_B5),
        {V2_face, _B11} = protocol:array(_B6, fun(_B7) ->
            {V3_order, _B8} = protocol:uint8(_B7),
            {V3_face_id, _B9} = protocol:uint32(_B8),
            {{V3_order, V3_face_id}, _B9}
        end),
        {{V2_rid, V2_srv_id, V2_name, V2_look_id, V2_honor_id, V2_face}, _B11}
    end),
    {ok, {V1_player}};

unpack(28223, srv, _B0) ->
    {ok, {}};

unpack(28223, cli, _B0) ->
    {V1_flag, _B1} = protocol:uint8(_B0),
    {ok, {V1_flag}};

unpack(28224, srv, _B0) ->
    {ok, {}};

unpack(28224, cli, _B0) ->
    {V1_timer_flag, _B1} = protocol:uint8(_B0),
    {V1_gold_flag, _B2} = protocol:uint8(_B1),
    {ok, {V1_timer_flag, V1_gold_flag}};

unpack(Code, _Type, _Data) ->
    {error, {unknown_unpack_command, Code}}.

%% 协议打包解释

pack_mate(_Code) -> <<0>>.

%% 数据版本转换处理

convert_data(_Code, Data) -> Data.
