%%----------------------------------------------------
%% 冒险协议 
%% 该文件由程序生成，不要手动修改
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(proto_206).
-export([
        pack/3
        ,unpack/3
        ,pack_mate/1
        ,convert_data/2
    ]
).
-include("adventure.hrl").
-include("partner.hrl").
-include("attr.hrl").
-include("star.hrl").
-include("item.hrl").
-include("adventure_mine.hrl").
-include("combat.hrl").
-define(pcd(D, P, T), proto_lib:convert_data(D, P, T)).

%%----------------------------------------------------
%% @doc 打包命令
%%----------------------------------------------------
-spec pack(srv | cli, non_neg_integer(), tuple()) ->
    {ok, binary()} | {error, {unknown_pack_command, non_neg_integer()}}.

pack(20600, cli, {}) ->
    {ok, <<2:32, 20600:16>>};

pack(20600, srv, {V0_pass_id, V0_pass_num, V0_id, V0_room, V0_is_kill_boss, V0_map_id, V0_is_all_finish, V0_start_time, V0_end_time, V0_current_id}) ->
    D_a_t_a = <<V0_pass_id:8, V0_pass_num:8, V0_id:8, V0_room:8, V0_is_kill_boss:8, V0_map_id:8, V0_is_all_finish:8, V0_start_time:32, V0_end_time:32, V0_current_id:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20600:16, D_a_t_a/binary>>};

pack(20601, cli, {}) ->
    {ok, <<2:32, 20601:16>>};

pack(20601, srv, {V0_buff_list, V0_holiday_buff_list}) ->
    D_a_t_a = <<(length(V0_buff_list)):16, (list_to_binary([<<V1_bid:32, V1_time:32>> || {V1_bid, V1_time} <- V0_buff_list]))/binary, (length(V0_holiday_buff_list)):16, (list_to_binary([<<V1_bid:32, V1_time:32>> || {V1_bid, V1_time} <- V0_holiday_buff_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20601:16, D_a_t_a/binary>>};

pack(20602, cli, {}) ->
    {ok, <<2:32, 20602:16>>};

pack(20602, srv, {V0_room_list}) ->
    D_a_t_a = <<(length(V0_room_list)):16, (list_to_binary([<<V1_id:8, V1_status:8, V1_lock:8, V1_evt_id:32, V1_res_id:8>> || {V1_id, V1_status, V1_lock, V1_evt_id, V1_res_id} <- V0_room_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20602:16, D_a_t_a/binary>>};

pack(20603, srv, {V0_room_list}) ->
    D_a_t_a = <<(length(V0_room_list)):16, (list_to_binary([<<V1_id:8, V1_status:8, V1_lock:8, V1_evt_id:32, V1_res_id:8>> || {V1_id, V1_status, V1_lock, V1_evt_id, V1_res_id} <- V0_room_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20603:16, D_a_t_a/binary>>};

pack(20604, cli, {}) ->
    {ok, <<2:32, 20604:16>>};

pack(20604, srv, {V0_id, V0_combat_num, V0_partners}) ->
    D_a_t_a = <<V0_id:32, V0_combat_num:32, (length(V0_partners)):16, (list_to_binary([<<V1_now_hp:32, V1_partner_id:32, V1_bid:32, V1_lev:16, V1_star:8, (length(V1_skills)):16, (list_to_binary([<<V2_pos:8, V2_skill_bid:32>> || {V2_pos, V2_skill_bid} <- V1_skills]))/binary, V1_break_lev:8, V1_power:32, (length(V1_is_lock)):16, (list_to_binary([<<V2_lock_type:32, V2_is_lock:8>> || {V2_lock_type, V2_is_lock} <- V1_is_lock]))/binary, V1_use_skin:32, V1_end_time:32, V1_resonate_lev:32, V1_resonate_break_lev:32, V1_atk:32, V1_def_p:32, V1_def_s:32, V1_hp:32, V1_speed:32, V1_hit_rate:32, V1_dodge_rate:32, V1_crit_rate:32, V1_crit_ratio:32, V1_hit_magic:32, V1_dodge_magic:32, V1_def:32, V1_atk2:32, V1_hp2:32, V1_def2:32, V1_speed2:32, (length(V1_eqms)):16, (list_to_binary([<<V2_id:32, V2_base_id:32, V2_type:32>> || #item{id = V2_id, base_id = V2_base_id, type = V2_type} <- V1_eqms]))/binary, (length(V1_artifacts)):16, (list_to_binary([<<V2_artifact_pos:8, V2_id:32, V2_base_id:32, V2_enchant:32, (length(V2_attr)):16, (list_to_binary([<<V3_attr_id:32, V3_attr_val:32>> || {V3_attr_id, V3_attr_val} <- V2_attr]))/binary, (length(V2_extra_attr)):16, (list_to_binary([<<V3_attr_id:32, V3_attr_val:32>> || {V3_attr_id, V3_attr_val} <- V2_extra_attr]))/binary, (length(V2_extra)):16, (list_to_binary([<<V3_extra_k:32, V3_extra_v:32>> || {V3_extra_k, V3_extra_v} <- V2_extra]))/binary>> || {V2_artifact_pos, #item{id = V2_id, base_id = V2_base_id, enchant = V2_enchant, attr = V2_attr, extra_attr = V2_extra_attr, extra = V2_extra}} <- V1_artifacts]))/binary, (length(V1_dower_skill)):16, (list_to_binary([<<V2_pos:8, V2_skill_id:32>> || {V2_pos, V2_skill_id} <- V1_dower_skill]))/binary>> || {{V1_now_hp, {#partner_base_p{partner_id = V1_partner_id, bid = V1_bid, lev = V1_lev, star = V1_star, skills = V1_skills, break_lev = V1_break_lev, power = V1_power, is_lock = V1_is_lock, use_skin = V1_use_skin, end_time = V1_end_time, resonate_lev = V1_resonate_lev, resonate_break_lev = V1_resonate_break_lev}, #attr{atk = V1_atk, def_p = V1_def_p, def_s = V1_def_s, hp_max = V1_hp, speed = V1_speed, hit_rate = V1_hit_rate, dodge_rate = V1_dodge_rate, crit_rate = V1_crit_rate, crit_ratio = V1_crit_ratio, hit_magic = V1_hit_magic, dodge_magic = V1_dodge_magic, def = V1_def}, #group_attr{atk = V1_atk2, hp_max = V1_hp2, def = V1_def2, speed = V1_speed2}, V1_eqms, V1_artifacts, V1_dower_skill}}} <- V0_partners]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20604:16, D_a_t_a/binary>>};

pack(20605, cli, {V0_plist}) ->
    D_a_t_a = <<(length(V0_plist)):16, (list_to_binary([<<V1_id:32>> || V1_id <- V0_plist]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20605:16, D_a_t_a/binary>>};

pack(20605, srv, {V0_code, V0_msg, V0_last_num}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_last_num:16>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20605:16, D_a_t_a/binary>>};

pack(20606, cli, {}) ->
    {ok, <<2:32, 20606:16>>};

pack(20606, srv, {V0_items_list, V0_vip_buff}) ->
    D_a_t_a = <<(length(V0_items_list)):16, (list_to_binary([<<V1_bid:32, V1_num:32>> || {V1_bid, V1_num} <- V0_items_list]))/binary, V0_vip_buff:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20606:16, D_a_t_a/binary>>};

pack(20607, cli, {V0_skill_id, V0_val}) ->
    D_a_t_a = <<V0_skill_id:32, V0_val:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20607:16, D_a_t_a/binary>>};

pack(20607, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20607:16, D_a_t_a/binary>>};

pack(20608, cli, {V0_room_id}) ->
    D_a_t_a = <<V0_room_id:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20608:16, D_a_t_a/binary>>};

pack(20608, srv, {V0_code, V0_msg, V0_room_id}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_room_id:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20608:16, D_a_t_a/binary>>};

pack(20609, cli, {}) ->
    {ok, <<2:32, 20609:16>>};

pack(20609, srv, {V0_skill_list}) ->
    D_a_t_a = <<(length(V0_skill_list)):16, (list_to_binary([<<V1_bid:32, V1_num:32, V1_use_count:32>> || {V1_bid, V1_num, V1_use_count} <- V0_skill_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20609:16, D_a_t_a/binary>>};

pack(20610, cli, {V0_id}) ->
    D_a_t_a = <<V0_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20610:16, D_a_t_a/binary>>};

pack(20610, srv, {V0_code, V0_msg, V0_id}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20610:16, D_a_t_a/binary>>};

pack(20611, cli, {}) ->
    {ok, <<2:32, 20611:16>>};

pack(20611, srv, {V0_room_list}) ->
    D_a_t_a = <<(length(V0_room_list)):16, (list_to_binary([<<V1_id:8, V1_evt_id:32>> || {V1_id, V1_evt_id} <- V0_room_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20611:16, D_a_t_a/binary>>};

pack(20612, srv, {}) ->
    {ok, <<2:32, 20612:16>>};

pack(20620, cli, {V0_room_id, V0_action, V0_ext_list}) ->
    D_a_t_a = <<V0_room_id:8, V0_action:8, (length(V0_ext_list)):16, (list_to_binary([<<V1_type:8, V1_val:32>> || {V1_type, V1_val} <- V0_ext_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20620:16, D_a_t_a/binary>>};

pack(20620, srv, {V0_code, V0_msg, V0_room_id, V0_action}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_room_id:8, V0_action:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20620:16, D_a_t_a/binary>>};

pack(20621, srv, {V0_sel_val, V0_ret_val, V0_ret, V0_items}) ->
    D_a_t_a = <<V0_sel_val:8, V0_ret_val:8, V0_ret:8, (length(V0_items)):16, (list_to_binary([<<V1_bid:32, V1_num:32, V1_move_to:8>> || {V1_bid, V1_num, V1_move_to} <- V0_items]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20621:16, D_a_t_a/binary>>};

pack(20623, srv, {V0_ret, V0_sel_val, V0_right, V0_num, V0_max, V0_bid, V0_ret_msg, V0_now_items, V0_max_items, V0_ret_items}) ->
    D_a_t_a = <<V0_ret:8, V0_sel_val:8, V0_right:8, V0_num:8, V0_max:8, V0_bid:32, (protocol:pack(string, V0_ret_msg))/binary, (length(V0_now_items)):16, (list_to_binary([<<V1_bid:32, V1_num:32>> || {V1_bid, V1_num} <- V0_now_items]))/binary, (length(V0_max_items)):16, (list_to_binary([<<V1_bid:32, V1_num:32>> || {V1_bid, V1_num} <- V0_max_items]))/binary, (length(V0_ret_items)):16, (list_to_binary([<<V1_bid:32, V1_num:32, V1_move_to:8>> || {V1_bid, V1_num, V1_move_to} <- V0_ret_items]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20623:16, D_a_t_a/binary>>};

pack(20624, srv, {V0_hp_per}) ->
    D_a_t_a = <<V0_hp_per:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20624:16, D_a_t_a/binary>>};

pack(20625, srv, {V0_id, V0_skill_id}) ->
    D_a_t_a = <<V0_id:8, V0_skill_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20625:16, D_a_t_a/binary>>};

pack(20627, srv, {V0_evt_id, V0_id}) ->
    D_a_t_a = <<V0_evt_id:32, V0_id:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20627:16, D_a_t_a/binary>>};

pack(20628, srv, {V0_msg, V0_items}) ->
    D_a_t_a = <<(protocol:pack(string, V0_msg))/binary, (length(V0_items)):16, (list_to_binary([<<V1_bid:32, V1_num:32, V1_move_to:8>> || {V1_bid, V1_num, V1_move_to} <- V0_items]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20628:16, D_a_t_a/binary>>};

pack(20630, srv, {V0_items}) ->
    D_a_t_a = <<(length(V0_items)):16, (list_to_binary([<<V1_bid:32, V1_num:32, V1_move_to:8>> || {V1_bid, V1_num, V1_move_to} <- V0_items]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20630:16, D_a_t_a/binary>>};

pack(20631, srv, {V0_type, V0_list}) ->
    D_a_t_a = <<V0_type:8, (length(V0_list)):16, (list_to_binary([<<V1_id:32, V1_pay_type:8, V1_pay_val:32, V1_bid:32, V1_num:32, V1_is_buy:8, V1_discount:8>> || #{id := V1_id, pay_type := V1_pay_type, pay_val := V1_pay_val, bid := V1_bid, num := V1_num, is_buy := V1_is_buy, discount := V1_discount} <- V0_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20631:16, D_a_t_a/binary>>};

pack(20632, cli, {}) ->
    {ok, <<2:32, 20632:16>>};

pack(20632, srv, {V0_list}) ->
    D_a_t_a = <<(length(V0_list)):16, (list_to_binary([<<V1_id:32, V1_pay_type:8, V1_pay_val:32, V1_bid:32, V1_num:32, V1_is_buy:8, V1_discount:8>> || #{id := V1_id, pay_type := V1_pay_type, pay_val := V1_pay_val, bid := V1_bid, num := V1_num, is_buy := V1_is_buy, discount := V1_discount} <- V0_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20632:16, D_a_t_a/binary>>};

pack(20633, cli, {V0_id}) ->
    D_a_t_a = <<V0_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20633:16, D_a_t_a/binary>>};

pack(20633, srv, {V0_code, V0_msg, V0_id}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_id:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20633:16, D_a_t_a/binary>>};

pack(20634, cli, {}) ->
    {ok, <<2:32, 20634:16>>};

pack(20634, srv, {V0_list, V0_kill_mon}) ->
    D_a_t_a = <<(length(V0_list)):16, (list_to_binary([<<V1_id:32, V1_status:8>> || {V1_id, V1_status} <- V0_list]))/binary, V0_kill_mon:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20634:16, D_a_t_a/binary>>};

pack(20635, cli, {V0_id}) ->
    D_a_t_a = <<V0_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20635:16, D_a_t_a/binary>>};

pack(20635, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20635:16, D_a_t_a/binary>>};

pack(20636, cli, {V0_num}) ->
    D_a_t_a = <<V0_num:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20636:16, D_a_t_a/binary>>};

pack(20636, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20636:16, D_a_t_a/binary>>};

pack(20640, cli, {V0_floor, V0_is_notice}) ->
    D_a_t_a = <<V0_floor:8, V0_is_notice:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20640:16, D_a_t_a/binary>>};

pack(20640, srv, {V0_floor, V0_count, V0_occupy_count, V0_list, V0_buy_count}) ->
    D_a_t_a = <<V0_floor:8, V0_count:8, V0_occupy_count:8, (length(V0_list)):16, (list_to_binary([<<V1_room_id:8, V1_rid:32, (protocol:pack(string, V1_srv_id))/binary, V1_lev:16, (protocol:pack(string, V1_name))/binary, V1_mine_id:32, V1_face:32, V1_status:8>> || {#adventure_mine_hole{room_id = V1_room_id, role_id = {V1_rid, V1_srv_id}, lev = V1_lev, name = V1_name, mine_id = V1_mine_id, face = V1_face}, V1_status} <- V0_list]))/binary, V0_buy_count:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20640:16, D_a_t_a/binary>>};

pack(20641, cli, {V0_floor, V0_room_id}) ->
    D_a_t_a = <<V0_floor:8, V0_room_id:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20641:16, D_a_t_a/binary>>};

pack(20641, srv, {V0_room_id, V0_mine_id, V0_rid, V0_srv_id, V0_name, V0_lev, V0_face, V0_power, V0_plunder_count, V0_occupy_time, V0_defense, V0_items, V0_id, V0_hallows_id}) ->
    D_a_t_a = <<V0_room_id:8, V0_mine_id:32, V0_rid:32, (protocol:pack(string, V0_srv_id))/binary, (protocol:pack(string, V0_name))/binary, V0_lev:16, V0_face:32, V0_power:32, V0_plunder_count:8, V0_occupy_time:32, (length(V0_defense)):16, (list_to_binary([<<V1_pos:8, V1_id:32, V1_bid:32, V1_lev:16, V1_star:8, V1_use_skin:32>> || {V1_pos, V1_id, V1_bid, V1_lev, V1_star, V1_use_skin} <- V0_defense]))/binary, (length(V0_items)):16, (list_to_binary([<<V1_item_id:32, V1_num:32>> || {V1_item_id, V1_num} <- V0_items]))/binary, V0_id:8, V0_hallows_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20641:16, D_a_t_a/binary>>};

pack(20642, cli, {}) ->
    {ok, <<2:32, 20642:16>>};

pack(20642, srv, {V0_defense}) ->
    D_a_t_a = <<(length(V0_defense)):16, (list_to_binary([<<V1_id:32>> || V1_id <- V0_defense]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20642:16, D_a_t_a/binary>>};

pack(20643, cli, {V0_floor, V0_room_id, V0_is_skip}) ->
    D_a_t_a = <<V0_floor:8, V0_room_id:8, V0_is_skip:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20643:16, D_a_t_a/binary>>};

pack(20643, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20643:16, D_a_t_a/binary>>};

pack(20644, cli, {}) ->
    {ok, <<2:32, 20644:16>>};

pack(20644, srv, {V0_log_list}) ->
    D_a_t_a = <<(length(V0_log_list)):16, (list_to_binary([<<V1_rid:32, (protocol:pack(string, V1_srv_id))/binary, (protocol:pack(string, V1_name))/binary, V1_lev:16, V1_face:32, V1_power:32, V1_floor:8, V1_room_id:8, V1_mine_id:32, V1_ret:8, V1_replay_id:32, V1_time:32, (length(V1_loss)):16, (list_to_binary([<<V2_item_id:32, V2_num:32>> || {V2_item_id, V2_num} <- V1_loss]))/binary>> || #adventure_mine_log{rid = {V1_rid, V1_srv_id}, name = V1_name, lev = V1_lev, face = V1_face, power = V1_power, floor = V1_floor, room_id = V1_room_id, mine_id = V1_mine_id, ret = V1_ret, replay_id = V1_replay_id, time = V1_time, loss = V1_loss} <- V0_log_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20644:16, D_a_t_a/binary>>};

pack(20646, cli, {V0_floor, V0_room_id, V0_id, V0_pos_info, V0_hallows_id}) ->
    D_a_t_a = <<V0_floor:8, V0_room_id:8, V0_id:8, (length(V0_pos_info)):16, (list_to_binary([<<V1_pos:8, V1_id:32>> || {V1_pos, V1_id} <- V0_pos_info]))/binary, V0_hallows_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20646:16, D_a_t_a/binary>>};

pack(20646, srv, {V0_flag, V0_msg}) ->
    D_a_t_a = <<V0_flag:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20646:16, D_a_t_a/binary>>};

pack(20647, cli, {}) ->
    {ok, <<2:32, 20647:16>>};

pack(20647, srv, {V0_had_combat_num, V0_num_list, V0_count}) ->
    D_a_t_a = <<V0_had_combat_num:16, (length(V0_num_list)):16, (list_to_binary([<<V1_num:8>> || V1_num <- V0_num_list]))/binary, V0_count:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20647:16, D_a_t_a/binary>>};

pack(20648, cli, {V0_num}) ->
    D_a_t_a = <<V0_num:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20648:16, D_a_t_a/binary>>};

pack(20648, srv, {V0_code, V0_msg, V0_num}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_num:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20648:16, D_a_t_a/binary>>};

pack(20649, srv, {V0_result, V0_floor, V0_room_id, V0_count, V0_award, V0_target_role_name, V0_hurt_statistics, V0_end_time}) ->
    D_a_t_a = <<V0_result:8, V0_floor:8, V0_room_id:8, V0_count:32, (length(V0_award)):16, (list_to_binary([<<V1_item_id:32, V1_num:32>> || {V1_item_id, V1_num} <- V0_award]))/binary, (protocol:pack(string, V0_target_role_name))/binary, (length(V0_hurt_statistics)):16, (list_to_binary([<<V1_type:8, (length(V1_partner_hurts)):16, (list_to_binary([<<V2_rid:32, (protocol:pack(string, V2_srvid))/binary, V2_id:32, V2_bid:32, V2_star:32, V2_lev:32, V2_camp_type:32, V2_dps:32, V2_cure:32, (length(V2_ext_data)):16, (list_to_binary([<<V3_key:32, V3_val:32>> || {V3_key, V3_val} <- V2_ext_data]))/binary, V2_be_hurt:32>> || #partner_hurt{master_id = {V2_rid, V2_srvid}, id = V2_id, bid = V2_bid, star = V2_star, lev = V2_lev, camp_type = V2_camp_type, dps = V2_dps, cure = V2_cure, ext_data = V2_ext_data, be_hurt = V2_be_hurt} <- V1_partner_hurts]))/binary>> || {V1_type, V1_partner_hurts} <- V0_hurt_statistics]))/binary, V0_end_time:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20649:16, D_a_t_a/binary>>};

pack(20651, cli, {V0_floor, V0_room_id}) ->
    D_a_t_a = <<V0_floor:8, V0_room_id:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20651:16, D_a_t_a/binary>>};

pack(20651, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20651:16, D_a_t_a/binary>>};

pack(20652, cli, {}) ->
    {ok, <<2:32, 20652:16>>};

pack(20652, srv, {V0_mine_list}) ->
    D_a_t_a = <<(length(V0_mine_list)):16, (list_to_binary([<<V1_floor:8, V1_room_id:8, V1_mine_id:32, V1_occupy_time:32, V1_primary_count:8, V1_senior_count:8, (length(V1_hook_items)):16, (list_to_binary([<<V2_item_id:32, V2_num:32>> || {V2_item_id, V2_num} <- V1_hook_items]))/binary>> || {V1_floor, V1_room_id, V1_mine_id, V1_occupy_time, V1_primary_count, V1_senior_count, V1_hook_items} <- V0_mine_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20652:16, D_a_t_a/binary>>};

pack(20653, cli, {}) ->
    {ok, <<2:32, 20653:16>>};

pack(20653, srv, {V0_floor_list}) ->
    D_a_t_a = <<(length(V0_floor_list)):16, (list_to_binary([<<V1_floor:8>> || V1_floor <- V0_floor_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20653:16, D_a_t_a/binary>>};

pack(20654, cli, {V0_floor, V0_room_id, V0_type}) ->
    D_a_t_a = <<V0_floor:8, V0_room_id:8, V0_type:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20654:16, D_a_t_a/binary>>};

pack(20654, srv, {V0_code, V0_msg, V0_floor, V0_room_id, V0_type}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_floor:8, V0_room_id:8, V0_type:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20654:16, D_a_t_a/binary>>};

pack(20655, cli, {}) ->
    {ok, <<2:32, 20655:16>>};

pack(20655, srv, {V0_code, V0_msg, V0_count, V0_buy_count}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_count:8, V0_buy_count:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20655:16, D_a_t_a/binary>>};

pack(20656, cli, {V0_rid, V0_srvid}) ->
    D_a_t_a = <<V0_rid:32, (protocol:pack(string, V0_srvid))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20656:16, D_a_t_a/binary>>};

pack(20656, srv, {V0_floor, V0_room_id}) ->
    D_a_t_a = <<V0_floor:8, V0_room_id:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20656:16, D_a_t_a/binary>>};

pack(20657, cli, {}) ->
    {ok, <<2:32, 20657:16>>};

pack(20657, srv, {V0_code}) ->
    D_a_t_a = <<V0_code:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20657:16, D_a_t_a/binary>>};

pack(20658, cli, {}) ->
    {ok, <<2:32, 20658:16>>};

pack(20658, srv, {V0_list}) ->
    D_a_t_a = <<(length(V0_list)):16, (list_to_binary([<<V1_floor:8, V1_room_id:8, V1_hallows_id:32>> || {V1_floor, V1_room_id, V1_hallows_id} <- V0_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20658:16, D_a_t_a/binary>>};

pack(20659, cli, {}) ->
    {ok, <<2:32, 20659:16>>};

pack(20659, srv, {V0_code}) ->
    D_a_t_a = <<V0_code:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20659:16, D_a_t_a/binary>>};

pack(20660, cli, {V0_floor, V0_room_id}) ->
    D_a_t_a = <<V0_floor:8, V0_room_id:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20660:16, D_a_t_a/binary>>};

pack(20660, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20660:16, D_a_t_a/binary>>};

pack(Code, _Type, _Data) ->
    {error, {unknown_pack_command, Code}}.

%%----------------------------------------------------
%% @doc 解包命令
%%----------------------------------------------------
-spec unpack(srv | cli, non_neg_integer(), binary()) ->
    {ok, tuple()} | {error, {unknown_unpack_command, non_neg_integer()}}.

unpack(20600, srv, _B0) ->
    {ok, {}};

unpack(20600, cli, _B0) ->
    {V1_pass_id, _B1} = protocol:uint8(_B0),
    {V1_pass_num, _B2} = protocol:uint8(_B1),
    {V1_id, _B3} = protocol:uint8(_B2),
    {V1_room, _B4} = protocol:uint8(_B3),
    {V1_is_kill_boss, _B5} = protocol:uint8(_B4),
    {V1_map_id, _B6} = protocol:uint8(_B5),
    {V1_is_all_finish, _B7} = protocol:uint8(_B6),
    {V1_start_time, _B8} = protocol:uint32(_B7),
    {V1_end_time, _B9} = protocol:uint32(_B8),
    {V1_current_id, _B10} = protocol:uint8(_B9),
    {ok, {V1_pass_id, V1_pass_num, V1_id, V1_room, V1_is_kill_boss, V1_map_id, V1_is_all_finish, V1_start_time, V1_end_time, V1_current_id}};

unpack(20601, srv, _B0) ->
    {ok, {}};

unpack(20601, cli, _B0) ->
    {V1_buff_list, _B5} = protocol:array(_B0, fun(_B1) ->
        {V2_bid, _B2} = protocol:uint32(_B1),
        {V2_time, _B3} = protocol:uint32(_B2),
        {{V2_bid, V2_time}, _B3}
    end),
    {V1_holiday_buff_list, _B10} = protocol:array(_B5, fun(_B6) ->
        {V2_bid, _B7} = protocol:uint32(_B6),
        {V2_time, _B8} = protocol:uint32(_B7),
        {{V2_bid, V2_time}, _B8}
    end),
    {ok, {V1_buff_list, V1_holiday_buff_list}};

unpack(20602, srv, _B0) ->
    {ok, {}};

unpack(20602, cli, _B0) ->
    {V1_room_list, _B8} = protocol:array(_B0, fun(_B1) ->
        {V2_id, _B2} = protocol:uint8(_B1),
        {V2_status, _B3} = protocol:uint8(_B2),
        {V2_lock, _B4} = protocol:uint8(_B3),
        {V2_evt_id, _B5} = protocol:uint32(_B4),
        {V2_res_id, _B6} = protocol:uint8(_B5),
        {{V2_id, V2_status, V2_lock, V2_evt_id, V2_res_id}, _B6}
    end),
    {ok, {V1_room_list}};

unpack(20603, cli, _B0) ->
    {V1_room_list, _B8} = protocol:array(_B0, fun(_B1) ->
        {V2_id, _B2} = protocol:uint8(_B1),
        {V2_status, _B3} = protocol:uint8(_B2),
        {V2_lock, _B4} = protocol:uint8(_B3),
        {V2_evt_id, _B5} = protocol:uint32(_B4),
        {V2_res_id, _B6} = protocol:uint8(_B5),
        {{V2_id, V2_status, V2_lock, V2_evt_id, V2_res_id}, _B6}
    end),
    {ok, {V1_room_list}};

unpack(20604, srv, _B0) ->
    {ok, {}};

unpack(20604, cli, _B0) ->
    {V1_id, _B1} = protocol:uint32(_B0),
    {V1_combat_num, _B2} = protocol:uint32(_B1),
    {V1_partners, _B7} = protocol:array(_B2, fun(_B3) ->
        {V2_now_hp, _B4} = protocol:uint32(_B3),
        {V2_info1, _B5} = protocol:tuple(_B4),
        {{V2_now_hp, V2_info1}, _B5}
    end),
    {ok, {V1_id, V1_combat_num, V1_partners}};

unpack(20605, srv, _B0) ->
    {V1_plist, _B4} = protocol:array(_B0, fun(_B1) ->
        {V2_id, _B2} = protocol:uint32(_B1),
        {V2_id, _B2}
    end),
    {ok, {V1_plist}};

unpack(20605, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_last_num, _B3} = protocol:uint16(_B2),
    {ok, {V1_code, V1_msg, V1_last_num}};

unpack(20606, srv, _B0) ->
    {ok, {}};

unpack(20606, cli, _B0) ->
    {V1_items_list, _B5} = protocol:array(_B0, fun(_B1) ->
        {V2_bid, _B2} = protocol:uint32(_B1),
        {V2_num, _B3} = protocol:uint32(_B2),
        {{V2_bid, V2_num}, _B3}
    end),
    {V1_vip_buff, _B6} = protocol:uint32(_B5),
    {ok, {V1_items_list, V1_vip_buff}};

unpack(20607, srv, _B0) ->
    {V1_skill_id, _B1} = protocol:uint32(_B0),
    {V1_val, _B2} = protocol:uint32(_B1),
    {ok, {V1_skill_id, V1_val}};

unpack(20607, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(20608, srv, _B0) ->
    {V1_room_id, _B1} = protocol:uint8(_B0),
    {ok, {V1_room_id}};

unpack(20608, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_room_id, _B3} = protocol:uint8(_B2),
    {ok, {V1_code, V1_msg, V1_room_id}};

unpack(20609, srv, _B0) ->
    {ok, {}};

unpack(20609, cli, _B0) ->
    {V1_skill_list, _B6} = protocol:array(_B0, fun(_B1) ->
        {V2_bid, _B2} = protocol:uint32(_B1),
        {V2_num, _B3} = protocol:uint32(_B2),
        {V2_use_count, _B4} = protocol:uint32(_B3),
        {{V2_bid, V2_num, V2_use_count}, _B4}
    end),
    {ok, {V1_skill_list}};

unpack(20610, srv, _B0) ->
    {V1_id, _B1} = protocol:uint32(_B0),
    {ok, {V1_id}};

unpack(20610, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_id, _B3} = protocol:uint32(_B2),
    {ok, {V1_code, V1_msg, V1_id}};

unpack(20611, srv, _B0) ->
    {ok, {}};

unpack(20611, cli, _B0) ->
    {V1_room_list, _B5} = protocol:array(_B0, fun(_B1) ->
        {V2_id, _B2} = protocol:uint8(_B1),
        {V2_evt_id, _B3} = protocol:uint32(_B2),
        {{V2_id, V2_evt_id}, _B3}
    end),
    {ok, {V1_room_list}};

unpack(20612, cli, _B0) ->
    {ok, {}};

unpack(20620, srv, _B0) ->
    {V1_room_id, _B1} = protocol:uint8(_B0),
    {V1_action, _B2} = protocol:uint8(_B1),
    {V1_ext_list, _B7} = protocol:array(_B2, fun(_B3) ->
        {V2_type, _B4} = protocol:uint8(_B3),
        {V2_val, _B5} = protocol:uint32(_B4),
        {{V2_type, V2_val}, _B5}
    end),
    {ok, {V1_room_id, V1_action, V1_ext_list}};

unpack(20620, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_room_id, _B3} = protocol:uint8(_B2),
    {V1_action, _B4} = protocol:uint8(_B3),
    {ok, {V1_code, V1_msg, V1_room_id, V1_action}};

unpack(20621, cli, _B0) ->
    {V1_sel_val, _B1} = protocol:uint8(_B0),
    {V1_ret_val, _B2} = protocol:uint8(_B1),
    {V1_ret, _B3} = protocol:uint8(_B2),
    {V1_items, _B9} = protocol:array(_B3, fun(_B4) ->
        {V2_bid, _B5} = protocol:uint32(_B4),
        {V2_num, _B6} = protocol:uint32(_B5),
        {V2_move_to, _B7} = protocol:uint8(_B6),
        {{V2_bid, V2_num, V2_move_to}, _B7}
    end),
    {ok, {V1_sel_val, V1_ret_val, V1_ret, V1_items}};

unpack(20623, cli, _B0) ->
    {V1_ret, _B1} = protocol:uint8(_B0),
    {V1_sel_val, _B2} = protocol:uint8(_B1),
    {V1_right, _B3} = protocol:uint8(_B2),
    {V1_num, _B4} = protocol:uint8(_B3),
    {V1_max, _B5} = protocol:uint8(_B4),
    {V1_bid, _B6} = protocol:uint32(_B5),
    {V1_ret_msg, _B7} = protocol:string(_B6),
    {V1_now_items, _B12} = protocol:array(_B7, fun(_B8) ->
        {V2_bid, _B9} = protocol:uint32(_B8),
        {V2_num, _B10} = protocol:uint32(_B9),
        {{V2_bid, V2_num}, _B10}
    end),
    {V1_max_items, _B17} = protocol:array(_B12, fun(_B13) ->
        {V2_bid, _B14} = protocol:uint32(_B13),
        {V2_num, _B15} = protocol:uint32(_B14),
        {{V2_bid, V2_num}, _B15}
    end),
    {V1_ret_items, _B23} = protocol:array(_B17, fun(_B18) ->
        {V2_bid, _B19} = protocol:uint32(_B18),
        {V2_num, _B20} = protocol:uint32(_B19),
        {V2_move_to, _B21} = protocol:uint8(_B20),
        {{V2_bid, V2_num, V2_move_to}, _B21}
    end),
    {ok, {V1_ret, V1_sel_val, V1_right, V1_num, V1_max, V1_bid, V1_ret_msg, V1_now_items, V1_max_items, V1_ret_items}};

unpack(20624, cli, _B0) ->
    {V1_hp_per, _B1} = protocol:uint8(_B0),
    {ok, {V1_hp_per}};

unpack(20625, cli, _B0) ->
    {V1_id, _B1} = protocol:uint8(_B0),
    {V1_skill_id, _B2} = protocol:uint32(_B1),
    {ok, {V1_id, V1_skill_id}};

unpack(20627, cli, _B0) ->
    {V1_evt_id, _B1} = protocol:uint32(_B0),
    {V1_id, _B2} = protocol:uint8(_B1),
    {ok, {V1_evt_id, V1_id}};

unpack(20628, cli, _B0) ->
    {V1_msg, _B1} = protocol:string(_B0),
    {V1_items, _B7} = protocol:array(_B1, fun(_B2) ->
        {V2_bid, _B3} = protocol:uint32(_B2),
        {V2_num, _B4} = protocol:uint32(_B3),
        {V2_move_to, _B5} = protocol:uint8(_B4),
        {{V2_bid, V2_num, V2_move_to}, _B5}
    end),
    {ok, {V1_msg, V1_items}};

unpack(20630, cli, _B0) ->
    {V1_items, _B6} = protocol:array(_B0, fun(_B1) ->
        {V2_bid, _B2} = protocol:uint32(_B1),
        {V2_num, _B3} = protocol:uint32(_B2),
        {V2_move_to, _B4} = protocol:uint8(_B3),
        {{V2_bid, V2_num, V2_move_to}, _B4}
    end),
    {ok, {V1_items}};

unpack(20631, cli, _B0) ->
    {V1_type, _B1} = protocol:uint8(_B0),
    {V1_list, _B11} = protocol:array(_B1, fun(_B2) ->
        {V2_id, _B3} = protocol:uint32(_B2),
        {V2_pay_type, _B4} = protocol:uint8(_B3),
        {V2_pay_val, _B5} = protocol:uint32(_B4),
        {V2_bid, _B6} = protocol:uint32(_B5),
        {V2_num, _B7} = protocol:uint32(_B6),
        {V2_is_buy, _B8} = protocol:uint8(_B7),
        {V2_discount, _B9} = protocol:uint8(_B8),
        {{V2_id, V2_pay_type, V2_pay_val, V2_bid, V2_num, V2_is_buy, V2_discount}, _B9}
    end),
    {ok, {V1_type, V1_list}};

unpack(20632, srv, _B0) ->
    {ok, {}};

unpack(20632, cli, _B0) ->
    {V1_list, _B10} = protocol:array(_B0, fun(_B1) ->
        {V2_id, _B2} = protocol:uint32(_B1),
        {V2_pay_type, _B3} = protocol:uint8(_B2),
        {V2_pay_val, _B4} = protocol:uint32(_B3),
        {V2_bid, _B5} = protocol:uint32(_B4),
        {V2_num, _B6} = protocol:uint32(_B5),
        {V2_is_buy, _B7} = protocol:uint8(_B6),
        {V2_discount, _B8} = protocol:uint8(_B7),
        {{V2_id, V2_pay_type, V2_pay_val, V2_bid, V2_num, V2_is_buy, V2_discount}, _B8}
    end),
    {ok, {V1_list}};

unpack(20633, srv, _B0) ->
    {V1_id, _B1} = protocol:uint32(_B0),
    {ok, {V1_id}};

unpack(20633, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_id, _B3} = protocol:uint8(_B2),
    {ok, {V1_code, V1_msg, V1_id}};

unpack(20634, srv, _B0) ->
    {ok, {}};

unpack(20634, cli, _B0) ->
    {V1_list, _B5} = protocol:array(_B0, fun(_B1) ->
        {V2_id, _B2} = protocol:uint32(_B1),
        {V2_status, _B3} = protocol:uint8(_B2),
        {{V2_id, V2_status}, _B3}
    end),
    {V1_kill_mon, _B6} = protocol:uint32(_B5),
    {ok, {V1_list, V1_kill_mon}};

unpack(20635, srv, _B0) ->
    {V1_id, _B1} = protocol:uint32(_B0),
    {ok, {V1_id}};

unpack(20635, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(20636, srv, _B0) ->
    {V1_num, _B1} = protocol:uint8(_B0),
    {ok, {V1_num}};

unpack(20636, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(20640, srv, _B0) ->
    {V1_floor, _B1} = protocol:uint8(_B0),
    {V1_is_notice, _B2} = protocol:uint8(_B1),
    {ok, {V1_floor, V1_is_notice}};

unpack(20640, cli, _B0) ->
    {V1_floor, _B1} = protocol:uint8(_B0),
    {V1_count, _B2} = protocol:uint8(_B1),
    {V1_occupy_count, _B3} = protocol:uint8(_B2),
    {V1_list, _B14} = protocol:array(_B3, fun(_B4) ->
        {V2_room_id, _B5} = protocol:uint8(_B4),
        {V2_rid, _B6} = protocol:uint32(_B5),
        {V2_srv_id, _B7} = protocol:string(_B6),
        {V2_lev, _B8} = protocol:uint16(_B7),
        {V2_name, _B9} = protocol:string(_B8),
        {V2_mine_id, _B10} = protocol:uint32(_B9),
        {V2_face, _B11} = protocol:uint32(_B10),
        {V2_status, _B12} = protocol:uint8(_B11),
        {{V2_room_id, V2_rid, V2_srv_id, V2_lev, V2_name, V2_mine_id, V2_face, V2_status}, _B12}
    end),
    {V1_buy_count, _B15} = protocol:uint8(_B14),
    {ok, {V1_floor, V1_count, V1_occupy_count, V1_list, V1_buy_count}};

unpack(20641, srv, _B0) ->
    {V1_floor, _B1} = protocol:uint8(_B0),
    {V1_room_id, _B2} = protocol:uint8(_B1),
    {ok, {V1_floor, V1_room_id}};

unpack(20641, cli, _B0) ->
    {V1_room_id, _B1} = protocol:uint8(_B0),
    {V1_mine_id, _B2} = protocol:uint32(_B1),
    {V1_rid, _B3} = protocol:uint32(_B2),
    {V1_srv_id, _B4} = protocol:string(_B3),
    {V1_name, _B5} = protocol:string(_B4),
    {V1_lev, _B6} = protocol:uint16(_B5),
    {V1_face, _B7} = protocol:uint32(_B6),
    {V1_power, _B8} = protocol:uint32(_B7),
    {V1_plunder_count, _B9} = protocol:uint8(_B8),
    {V1_occupy_time, _B10} = protocol:uint32(_B9),
    {V1_defense, _B19} = protocol:array(_B10, fun(_B11) ->
        {V2_pos, _B12} = protocol:uint8(_B11),
        {V2_id, _B13} = protocol:uint32(_B12),
        {V2_bid, _B14} = protocol:uint32(_B13),
        {V2_lev, _B15} = protocol:uint16(_B14),
        {V2_star, _B16} = protocol:uint8(_B15),
        {V2_use_skin, _B17} = protocol:uint32(_B16),
        {{V2_pos, V2_id, V2_bid, V2_lev, V2_star, V2_use_skin}, _B17}
    end),
    {V1_items, _B24} = protocol:array(_B19, fun(_B20) ->
        {V2_item_id, _B21} = protocol:uint32(_B20),
        {V2_num, _B22} = protocol:uint32(_B21),
        {{V2_item_id, V2_num}, _B22}
    end),
    {V1_id, _B25} = protocol:uint8(_B24),
    {V1_hallows_id, _B26} = protocol:uint32(_B25),
    {ok, {V1_room_id, V1_mine_id, V1_rid, V1_srv_id, V1_name, V1_lev, V1_face, V1_power, V1_plunder_count, V1_occupy_time, V1_defense, V1_items, V1_id, V1_hallows_id}};

unpack(20642, srv, _B0) ->
    {ok, {}};

unpack(20642, cli, _B0) ->
    {V1_defense, _B4} = protocol:array(_B0, fun(_B1) ->
        {V2_id, _B2} = protocol:uint32(_B1),
        {V2_id, _B2}
    end),
    {ok, {V1_defense}};

unpack(20643, srv, _B0) ->
    {V1_floor, _B1} = protocol:uint8(_B0),
    {V1_room_id, _B2} = protocol:uint8(_B1),
    {V1_is_skip, _B3} = protocol:uint8(_B2),
    {ok, {V1_floor, V1_room_id, V1_is_skip}};

unpack(20643, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(20644, srv, _B0) ->
    {ok, {}};

unpack(20644, cli, _B0) ->
    {V1_log_list, _B20} = protocol:array(_B0, fun(_B1) ->
        {V2_rid, _B2} = protocol:uint32(_B1),
        {V2_srv_id, _B3} = protocol:string(_B2),
        {V2_name, _B4} = protocol:string(_B3),
        {V2_lev, _B5} = protocol:uint16(_B4),
        {V2_face, _B6} = protocol:uint32(_B5),
        {V2_power, _B7} = protocol:uint32(_B6),
        {V2_floor, _B8} = protocol:uint8(_B7),
        {V2_room_id, _B9} = protocol:uint8(_B8),
        {V2_mine_id, _B10} = protocol:uint32(_B9),
        {V2_ret, _B11} = protocol:uint8(_B10),
        {V2_replay_id, _B12} = protocol:uint32(_B11),
        {V2_time, _B13} = protocol:uint32(_B12),
        {V2_loss, _B18} = protocol:array(_B13, fun(_B14) ->
            {V3_item_id, _B15} = protocol:uint32(_B14),
            {V3_num, _B16} = protocol:uint32(_B15),
            {{V3_item_id, V3_num}, _B16}
        end),
        {{V2_rid, V2_srv_id, V2_name, V2_lev, V2_face, V2_power, V2_floor, V2_room_id, V2_mine_id, V2_ret, V2_replay_id, V2_time, V2_loss}, _B18}
    end),
    {ok, {V1_log_list}};

unpack(20646, srv, _B0) ->
    {V1_floor, _B1} = protocol:uint8(_B0),
    {V1_room_id, _B2} = protocol:uint8(_B1),
    {V1_id, _B3} = protocol:uint8(_B2),
    {V1_pos_info, _B8} = protocol:array(_B3, fun(_B4) ->
        {V2_pos, _B5} = protocol:uint8(_B4),
        {V2_id, _B6} = protocol:uint32(_B5),
        {{V2_pos, V2_id}, _B6}
    end),
    {V1_hallows_id, _B9} = protocol:uint32(_B8),
    {ok, {V1_floor, V1_room_id, V1_id, V1_pos_info, V1_hallows_id}};

unpack(20646, cli, _B0) ->
    {V1_flag, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_flag, V1_msg}};

unpack(20647, srv, _B0) ->
    {ok, {}};

unpack(20647, cli, _B0) ->
    {V1_had_combat_num, _B1} = protocol:uint16(_B0),
    {V1_num_list, _B5} = protocol:array(_B1, fun(_B2) ->
        {V2_num, _B3} = protocol:uint8(_B2),
        {V2_num, _B3}
    end),
    {V1_count, _B6} = protocol:uint8(_B5),
    {ok, {V1_had_combat_num, V1_num_list, V1_count}};

unpack(20648, srv, _B0) ->
    {V1_num, _B1} = protocol:uint8(_B0),
    {ok, {V1_num}};

unpack(20648, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_num, _B3} = protocol:uint8(_B2),
    {ok, {V1_code, V1_msg, V1_num}};

unpack(20649, cli, _B0) ->
    {V1_result, _B1} = protocol:uint8(_B0),
    {V1_floor, _B2} = protocol:uint8(_B1),
    {V1_room_id, _B3} = protocol:uint8(_B2),
    {V1_count, _B4} = protocol:uint32(_B3),
    {V1_award, _B9} = protocol:array(_B4, fun(_B5) ->
        {V2_item_id, _B6} = protocol:uint32(_B5),
        {V2_num, _B7} = protocol:uint32(_B6),
        {{V2_item_id, V2_num}, _B7}
    end),
    {V1_target_role_name, _B10} = protocol:string(_B9),
    {V1_hurt_statistics, _B32} = protocol:array(_B10, fun(_B11) ->
        {V2_type, _B12} = protocol:uint8(_B11),
        {V2_partner_hurts, _B30} = protocol:array(_B12, fun(_B13) ->
            {V3_rid, _B14} = protocol:uint32(_B13),
            {V3_srvid, _B15} = protocol:string(_B14),
            {V3_id, _B16} = protocol:uint32(_B15),
            {V3_bid, _B17} = protocol:uint32(_B16),
            {V3_star, _B18} = protocol:uint32(_B17),
            {V3_lev, _B19} = protocol:uint32(_B18),
            {V3_camp_type, _B20} = protocol:uint32(_B19),
            {V3_dps, _B21} = protocol:uint32(_B20),
            {V3_cure, _B22} = protocol:uint32(_B21),
            {V3_ext_data, _B27} = protocol:array(_B22, fun(_B23) ->
                {V4_key, _B24} = protocol:uint32(_B23),
                {V4_val, _B25} = protocol:uint32(_B24),
                {{V4_key, V4_val}, _B25}
            end),
            {V3_be_hurt, _B28} = protocol:uint32(_B27),
            {{V3_rid, V3_srvid, V3_id, V3_bid, V3_star, V3_lev, V3_camp_type, V3_dps, V3_cure, V3_ext_data, V3_be_hurt}, _B28}
        end),
        {{V2_type, V2_partner_hurts}, _B30}
    end),
    {V1_end_time, _B33} = protocol:uint32(_B32),
    {ok, {V1_result, V1_floor, V1_room_id, V1_count, V1_award, V1_target_role_name, V1_hurt_statistics, V1_end_time}};

unpack(20651, srv, _B0) ->
    {V1_floor, _B1} = protocol:uint8(_B0),
    {V1_room_id, _B2} = protocol:uint8(_B1),
    {ok, {V1_floor, V1_room_id}};

unpack(20651, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(20652, srv, _B0) ->
    {ok, {}};

unpack(20652, cli, _B0) ->
    {V1_mine_list, _B14} = protocol:array(_B0, fun(_B1) ->
        {V2_floor, _B2} = protocol:uint8(_B1),
        {V2_room_id, _B3} = protocol:uint8(_B2),
        {V2_mine_id, _B4} = protocol:uint32(_B3),
        {V2_occupy_time, _B5} = protocol:uint32(_B4),
        {V2_primary_count, _B6} = protocol:uint8(_B5),
        {V2_senior_count, _B7} = protocol:uint8(_B6),
        {V2_hook_items, _B12} = protocol:array(_B7, fun(_B8) ->
            {V3_item_id, _B9} = protocol:uint32(_B8),
            {V3_num, _B10} = protocol:uint32(_B9),
            {{V3_item_id, V3_num}, _B10}
        end),
        {{V2_floor, V2_room_id, V2_mine_id, V2_occupy_time, V2_primary_count, V2_senior_count, V2_hook_items}, _B12}
    end),
    {ok, {V1_mine_list}};

unpack(20653, srv, _B0) ->
    {ok, {}};

unpack(20653, cli, _B0) ->
    {V1_floor_list, _B4} = protocol:array(_B0, fun(_B1) ->
        {V2_floor, _B2} = protocol:uint8(_B1),
        {V2_floor, _B2}
    end),
    {ok, {V1_floor_list}};

unpack(20654, srv, _B0) ->
    {V1_floor, _B1} = protocol:uint8(_B0),
    {V1_room_id, _B2} = protocol:uint8(_B1),
    {V1_type, _B3} = protocol:uint8(_B2),
    {ok, {V1_floor, V1_room_id, V1_type}};

unpack(20654, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_floor, _B3} = protocol:uint8(_B2),
    {V1_room_id, _B4} = protocol:uint8(_B3),
    {V1_type, _B5} = protocol:uint8(_B4),
    {ok, {V1_code, V1_msg, V1_floor, V1_room_id, V1_type}};

unpack(20655, srv, _B0) ->
    {ok, {}};

unpack(20655, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_count, _B3} = protocol:uint8(_B2),
    {V1_buy_count, _B4} = protocol:uint8(_B3),
    {ok, {V1_code, V1_msg, V1_count, V1_buy_count}};

unpack(20656, srv, _B0) ->
    {V1_rid, _B1} = protocol:uint32(_B0),
    {V1_srvid, _B2} = protocol:string(_B1),
    {ok, {V1_rid, V1_srvid}};

unpack(20656, cli, _B0) ->
    {V1_floor, _B1} = protocol:uint8(_B0),
    {V1_room_id, _B2} = protocol:uint8(_B1),
    {ok, {V1_floor, V1_room_id}};

unpack(20657, srv, _B0) ->
    {ok, {}};

unpack(20657, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {ok, {V1_code}};

unpack(20658, srv, _B0) ->
    {ok, {}};

unpack(20658, cli, _B0) ->
    {V1_list, _B6} = protocol:array(_B0, fun(_B1) ->
        {V2_floor, _B2} = protocol:uint8(_B1),
        {V2_room_id, _B3} = protocol:uint8(_B2),
        {V2_hallows_id, _B4} = protocol:uint32(_B3),
        {{V2_floor, V2_room_id, V2_hallows_id}, _B4}
    end),
    {ok, {V1_list}};

unpack(20659, srv, _B0) ->
    {ok, {}};

unpack(20659, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {ok, {V1_code}};

unpack(20660, srv, _B0) ->
    {V1_floor, _B1} = protocol:uint8(_B0),
    {V1_room_id, _B2} = protocol:uint8(_B1),
    {ok, {V1_floor, V1_room_id}};

unpack(20660, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(Code, _Type, _Data) ->
    {error, {unknown_unpack_command, Code}}.

%% 协议打包解释

pack_mate(_Code) -> <<0>>.

%% 数据版本转换处理

convert_data(_Code, Data) -> Data.
