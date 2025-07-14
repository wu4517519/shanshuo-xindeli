%%----------------------------------------------------
%% 开学副本 
%% 该文件由程序生成，不要手动修改
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(proto_290).
-export([
        pack/3
        ,unpack/3
        ,pack_mate/1
        ,convert_data/2
    ]
).
-include("common.hrl").
-include("arena_team.hrl").
-include("combat.hrl").
-include("holiday_arena_team.hrl").
-define(pcd(D, P, T), proto_lib:convert_data(D, P, T)).

%%----------------------------------------------------
%% @doc 打包命令
%%----------------------------------------------------
-spec pack(srv | cli, non_neg_integer(), tuple()) ->
    {ok, binary()} | {error, {unknown_pack_command, non_neg_integer()}}.

pack(29000, cli, {}) ->
    {ok, <<2:32, 29000:16>>};

pack(29000, srv, {V0_end_time, V0_state, V0_count, V0_buy_count, V0_team_members, V0_award_list, V0_team_count}) ->
    D_a_t_a = <<V0_end_time:32, V0_state:16, V0_count:16, V0_buy_count:16, (length(V0_team_members)):16, (list_to_binary([<<V1_rid:32, (protocol:pack(string, V1_sid))/binary, (protocol:pack(string, V1_name))/binary, V1_face_id:32, V1_power:32, V1_avatar_bid:32, V1_lev:32, V1_pos:16, V1_is_leader:8, V1_rank:32, V1_score:32, V1_score_lev:32, V1_face_update_time:32, (protocol:pack(string, V1_face_file))/binary, V1_is_online:8>> || #holiday_arena_team_member{id = {V1_rid, V1_sid}, name = V1_name, face_id = V1_face_id, power = V1_power, avatar_bid = V1_avatar_bid, lev = V1_lev, pos = V1_pos, is_leader = V1_is_leader, rank = V1_rank, score = V1_score, score_lev = V1_score_lev, face_update_time = V1_face_update_time, face_file = V1_face_file, is_online = V1_is_online} <- V0_team_members]))/binary, (length(V0_award_list)):16, (list_to_binary([<<V1_award_id:32, V1_status:8>> || {V1_award_id, V1_status} <- V0_award_list]))/binary, V0_team_count:16>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 29000:16, D_a_t_a/binary>>};

pack(29001, cli, {V0_name}) ->
    D_a_t_a = <<(protocol:pack(string, V0_name))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 29001:16, D_a_t_a/binary>>};

pack(29001, srv, {V0_team_members}) ->
    D_a_t_a = <<(length(V0_team_members)):16, (list_to_binary([<<V1_rid:32, (protocol:pack(string, V1_sid))/binary, (protocol:pack(string, V1_name))/binary, V1_face_id:32, V1_power:32, V1_avatar_bid:32, V1_lev:32, V1_pos:16, V1_is_leader:8, V1_rank:32, V1_score:32, V1_score_lev:32, V1_face_update_time:32, (protocol:pack(string, V1_face_file))/binary, V1_is_online:8>> || #holiday_arena_team_member{id = {V1_rid, V1_sid}, name = V1_name, face_id = V1_face_id, power = V1_power, avatar_bid = V1_avatar_bid, lev = V1_lev, pos = V1_pos, is_leader = V1_is_leader, rank = V1_rank, score = V1_score, score_lev = V1_score_lev, face_update_time = V1_face_update_time, face_file = V1_face_file, is_online = V1_is_online} <- V0_team_members]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 29001:16, D_a_t_a/binary>>};

pack(29002, cli, {V0_rid, V0_srv_id}) ->
    D_a_t_a = <<V0_rid:32, (protocol:pack(string, V0_srv_id))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 29002:16, D_a_t_a/binary>>};

pack(29002, srv, {V0_code, V0_msg, V0_rid, V0_srv_id}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_rid:32, (protocol:pack(string, V0_srv_id))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 29002:16, D_a_t_a/binary>>};

pack(29003, cli, {}) ->
    {ok, <<2:32, 29003:16>>};

pack(29003, srv, {V0_team_members}) ->
    D_a_t_a = <<(length(V0_team_members)):16, (list_to_binary([<<V1_rid:32, (protocol:pack(string, V1_sid))/binary, (protocol:pack(string, V1_name))/binary, V1_face_id:32, V1_power:32, V1_avatar_bid:32, V1_lev:32, V1_pos:16, V1_is_leader:8, V1_rank:32, V1_score:32, V1_score_lev:32, V1_face_update_time:32, (protocol:pack(string, V1_face_file))/binary, V1_is_online:8>> || #holiday_arena_team_member{id = {V1_rid, V1_sid}, name = V1_name, face_id = V1_face_id, power = V1_power, avatar_bid = V1_avatar_bid, lev = V1_lev, pos = V1_pos, is_leader = V1_is_leader, rank = V1_rank, score = V1_score, score_lev = V1_score_lev, face_update_time = V1_face_update_time, face_file = V1_face_file, is_online = V1_is_online} <- V0_team_members]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 29003:16, D_a_t_a/binary>>};

pack(29004, cli, {V0_rid, V0_srv_id, V0_type}) ->
    D_a_t_a = <<V0_rid:32, (protocol:pack(string, V0_srv_id))/binary, V0_type:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 29004:16, D_a_t_a/binary>>};

pack(29004, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 29004:16, D_a_t_a/binary>>};

pack(29005, cli, {}) ->
    {ok, <<2:32, 29005:16>>};

pack(29005, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 29005:16, D_a_t_a/binary>>};

pack(29006, cli, {}) ->
    {ok, <<2:32, 29006:16>>};

pack(29006, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 29006:16, D_a_t_a/binary>>};

pack(29007, cli, {V0_rid, V0_srv_id}) ->
    D_a_t_a = <<V0_rid:32, (protocol:pack(string, V0_srv_id))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 29007:16, D_a_t_a/binary>>};

pack(29007, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 29007:16, D_a_t_a/binary>>};

pack(29008, cli, {}) ->
    {ok, <<2:32, 29008:16>>};

pack(29008, srv, {V0_team_members}) ->
    D_a_t_a = <<(length(V0_team_members)):16, (list_to_binary([<<V1_rid:32, (protocol:pack(string, V1_sid))/binary, (protocol:pack(string, V1_name))/binary, V1_face_id:32, V1_power:32, V1_avatar_bid:32, V1_lev:32, V1_pos:16, V1_is_leader:8, V1_rank:32, V1_score:32, V1_score_lev:32, V1_face_update_time:32, (protocol:pack(string, V1_face_file))/binary, V1_is_online:8>> || #holiday_arena_team_member{id = {V1_rid, V1_sid}, name = V1_name, face_id = V1_face_id, power = V1_power, avatar_bid = V1_avatar_bid, lev = V1_lev, pos = V1_pos, is_leader = V1_is_leader, rank = V1_rank, score = V1_score, score_lev = V1_score_lev, face_update_time = V1_face_update_time, face_file = V1_face_file, is_online = V1_is_online} <- V0_team_members]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 29008:16, D_a_t_a/binary>>};

pack(29009, cli, {}) ->
    {ok, <<2:32, 29009:16>>};

pack(29009, srv, {V0_team_members}) ->
    D_a_t_a = <<(length(V0_team_members)):16, (list_to_binary([<<V1_rid:32, (protocol:pack(string, V1_sid))/binary, (protocol:pack(string, V1_name))/binary, V1_face_id:32, V1_power:32, V1_avatar_bid:32, V1_lev:32, V1_pos:16, V1_is_leader:8, V1_rank:32, V1_score:32, V1_score_lev:32, V1_face_update_time:32, (protocol:pack(string, V1_face_file))/binary, V1_is_online:8>> || #holiday_arena_team_member{id = {V1_rid, V1_sid}, name = V1_name, face_id = V1_face_id, power = V1_power, avatar_bid = V1_avatar_bid, lev = V1_lev, pos = V1_pos, is_leader = V1_is_leader, rank = V1_rank, score = V1_score, score_lev = V1_score_lev, face_update_time = V1_face_update_time, face_file = V1_face_file, is_online = V1_is_online} <- V0_team_members]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 29009:16, D_a_t_a/binary>>};

pack(29010, cli, {}) ->
    {ok, <<2:32, 29010:16>>};

pack(29010, srv, {V0_invite_list}) ->
    D_a_t_a = <<(length(V0_invite_list)):16, (list_to_binary([<<V1_rid:32, (protocol:pack(string, V1_sid))/binary>> || {V1_rid, V1_sid} <- V0_invite_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 29010:16, D_a_t_a/binary>>};

pack(29016, cli, {}) ->
    {ok, <<2:32, 29016:16>>};

pack(29016, srv, {V0_code, V0_msg, V0_atk_team_members, V0_def_team_members, V0_ref_count, V0_end_time, V0_is_enter}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, (length(V0_atk_team_members)):16, (list_to_binary([<<V1_rid:32, (protocol:pack(string, V1_sid))/binary, (protocol:pack(string, V1_name))/binary, V1_face_id:32, V1_power:32, V1_avatar_bid:32, V1_lev:32, V1_pos:16, V1_is_leader:8, V1_rank:32, V1_score:32, V1_score_lev:32, V1_face_update_time:32, (protocol:pack(string, V1_face_file))/binary, V1_formation_type:32, V1_hallows_id:32, V1_hallows_look_id:32, V1_sprite_lev:32, (length(V1_sprites)):16, (list_to_binary([<<V2_pos:8, V2_item_bid:32>> || {V2_pos, V2_item_bid} <- V1_sprites]))/binary, (length(V1_partner_infos)):16, (list_to_binary([<<V2_pos:8, V2_bid:32, V2_lev:16, V2_star:8, V2_use_skin:32, V2_resonate_lev:32>> || #holiday_arena_team_partners_info{pos = V2_pos, bid = V2_bid, lev = V2_lev, star = V2_star, use_skin = V2_use_skin, resonate_lev = V2_resonate_lev} <- V1_partner_infos]))/binary>> || #holiday_arena_team_defense_role{id = {V1_rid, V1_sid}, name = V1_name, face_id = V1_face_id, power = V1_power, avatar_bid = V1_avatar_bid, lev = V1_lev, pos = V1_pos, is_leader = V1_is_leader, rank = V1_rank, score = V1_score, score_lev = V1_score_lev, face_update_time = V1_face_update_time, face_file = V1_face_file, formation_type = V1_formation_type, hallows_id = V1_hallows_id, hallows_look_id = V1_hallows_look_id, sprite_lev = V1_sprite_lev, sprites = V1_sprites, partner_infos = V1_partner_infos} <- V0_atk_team_members]))/binary, (length(V0_def_team_members)):16, (list_to_binary([<<V1_rid:32, (protocol:pack(string, V1_sid))/binary, (protocol:pack(string, V1_name))/binary, V1_face_id:32, V1_power:32, V1_avatar_bid:32, V1_lev:32, V1_pos:16, V1_is_leader:8, V1_rank:32, V1_score:32, V1_score_lev:32, V1_face_update_time:32, (protocol:pack(string, V1_face_file))/binary, V1_formation_type:32, V1_hallows_id:32, V1_hallows_look_id:32, V1_sprite_lev:32, (length(V1_sprites)):16, (list_to_binary([<<V2_pos:8, V2_item_bid:32>> || {V2_pos, V2_item_bid} <- V1_sprites]))/binary, (length(V1_partner_infos)):16, (list_to_binary([<<V2_pos:8, V2_bid:32, V2_lev:16, V2_star:8, V2_use_skin:32, V2_resonate_lev:32>> || #holiday_arena_team_partners_info{pos = V2_pos, bid = V2_bid, lev = V2_lev, star = V2_star, use_skin = V2_use_skin, resonate_lev = V2_resonate_lev} <- V1_partner_infos]))/binary>> || #holiday_arena_team_defense_role{id = {V1_rid, V1_sid}, name = V1_name, face_id = V1_face_id, power = V1_power, avatar_bid = V1_avatar_bid, lev = V1_lev, pos = V1_pos, is_leader = V1_is_leader, rank = V1_rank, score = V1_score, score_lev = V1_score_lev, face_update_time = V1_face_update_time, face_file = V1_face_file, formation_type = V1_formation_type, hallows_id = V1_hallows_id, hallows_look_id = V1_hallows_look_id, sprite_lev = V1_sprite_lev, sprites = V1_sprites, partner_infos = V1_partner_infos} <- V0_def_team_members]))/binary, V0_ref_count:8, V0_end_time:32, V0_is_enter:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 29016:16, D_a_t_a/binary>>};

pack(29017, cli, {}) ->
    {ok, <<2:32, 29017:16>>};

pack(29017, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 29017:16, D_a_t_a/binary>>};

pack(29018, cli, {}) ->
    {ok, <<2:32, 29018:16>>};

pack(29018, srv, {}) ->
    {ok, <<2:32, 29018:16>>};

pack(29019, cli, {V0_pos_info}) ->
    D_a_t_a = <<(length(V0_pos_info)):16, (list_to_binary([<<V1_rid:32, (protocol:pack(string, V1_sid))/binary, V1_pos:16>> || {{V1_rid, V1_sid}, V1_pos} <- V0_pos_info]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 29019:16, D_a_t_a/binary>>};

pack(29019, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 29019:16, D_a_t_a/binary>>};

pack(29020, cli, {}) ->
    {ok, <<2:32, 29020:16>>};

pack(29020, srv, {V0_result, V0_win_count, V0_lose_count, V0_score_lev, V0_new_score_lev, V0_score, V0_new_score, V0_rank, V0_new_rank, V0_all_hurt_statistics}) ->
    D_a_t_a = <<V0_result:8, V0_win_count:32, V0_lose_count:32, V0_score_lev:32/signed, V0_new_score_lev:32/signed, V0_score:32/signed, V0_new_score:32/signed, V0_rank:32/signed, V0_new_rank:32/signed, (length(V0_all_hurt_statistics)):16, (list_to_binary([<<V1_type:8, V1_a_round:8, V1_b_round:8, (length(V1_hurt_statistics)):16, (list_to_binary([<<V2_type:8, (length(V2_partner_hurts)):16, (list_to_binary([<<V3_rid:32, (protocol:pack(string, V3_srvid))/binary, V3_id:32, V3_bid:32, V3_star:32, V3_lev:32, V3_camp_type:32, V3_dps:32, V3_cure:32, (length(V3_ext_data)):16, (list_to_binary([<<V4_key:32, V4_val:32>> || {V4_key, V4_val} <- V3_ext_data]))/binary, V3_be_hurt:32>> || #partner_hurt{master_id = {V3_rid, V3_srvid}, id = V3_id, bid = V3_bid, star = V3_star, lev = V3_lev, camp_type = V3_camp_type, dps = V3_dps, cure = V3_cure, ext_data = V3_ext_data, be_hurt = V3_be_hurt} <- V2_partner_hurts]))/binary>> || {V2_type, V2_partner_hurts} <- V1_hurt_statistics]))/binary, V1_replay_id:32, (protocol:pack(string, V1_a_name))/binary, (protocol:pack(string, V1_b_name))/binary, V1_ret:8>> || {V1_type, V1_a_round, V1_b_round, V1_hurt_statistics, V1_replay_id, V1_a_name, V1_b_name, V1_ret} <- V0_all_hurt_statistics]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 29020:16, D_a_t_a/binary>>};

pack(29021, cli, {}) ->
    {ok, <<2:32, 29021:16>>};

pack(29021, srv, {#holiday_arena_team_defense_role{id = {V0_rid, V0_sid}, name = V0_name, face_id = V0_face_id, power = V0_power, avatar_bid = V0_avatar_bid, lev = V0_lev, pos = V0_pos, is_leader = V0_is_leader, rank = V0_rank, score = V0_score, score_lev = V0_score_lev, face_update_time = V0_face_update_time, face_file = V0_face_file, formation_type = V0_formation_type, hallows_id = V0_hallows_id, hallows_look_id = V0_hallows_look_id, sprite_lev = V0_sprite_lev, sprites = V0_sprites, partner_infos = V0_partner_infos}}) ->
    D_a_t_a = <<V0_rid:32, (protocol:pack(string, V0_sid))/binary, (protocol:pack(string, V0_name))/binary, V0_face_id:32, V0_power:32, V0_avatar_bid:32, V0_lev:32, V0_pos:16, V0_is_leader:8, V0_rank:32, V0_score:32, V0_score_lev:32, V0_face_update_time:32, (protocol:pack(string, V0_face_file))/binary, V0_formation_type:32, V0_hallows_id:32, V0_hallows_look_id:32, V0_sprite_lev:32, (length(V0_sprites)):16, (list_to_binary([<<V1_pos:8, V1_item_bid:32>> || {V1_pos, V1_item_bid} <- V0_sprites]))/binary, (length(V0_partner_infos)):16, (list_to_binary([<<V1_pos:8, V1_bid:32, V1_lev:16, V1_star:8, V1_use_skin:32, V1_resonate_lev:32>> || #holiday_arena_team_partners_info{pos = V1_pos, bid = V1_bid, lev = V1_lev, star = V1_star, use_skin = V1_use_skin, resonate_lev = V1_resonate_lev} <- V0_partner_infos]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 29021:16, D_a_t_a/binary>>};

pack(29022, cli, {V0_pos_info}) ->
    D_a_t_a = <<(length(V0_pos_info)):16, (list_to_binary([<<V1_rid:32, (protocol:pack(string, V1_sid))/binary, V1_pos:16>> || {{V1_rid, V1_sid}, V1_pos} <- V0_pos_info]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 29022:16, D_a_t_a/binary>>};

pack(29022, srv, {}) ->
    {ok, <<2:32, 29022:16>>};

pack(29025, cli, {V0_start_num, V0_end_num}) ->
    D_a_t_a = <<V0_start_num:32, V0_end_num:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 29025:16, D_a_t_a/binary>>};

pack(29025, srv, {V0_rank, V0_team_members}) ->
    D_a_t_a = <<V0_rank:32, (length(V0_team_members)):16, (list_to_binary([<<V1_rid:32, (protocol:pack(string, V1_sid))/binary, (protocol:pack(string, V1_name))/binary, V1_face_id:32, V1_power:32, V1_avatar_bid:32, V1_lev:32, V1_pos:16, V1_is_leader:8, V1_rank:32, V1_score:32, V1_score_lev:32, V1_face_update_time:32, (protocol:pack(string, V1_face_file))/binary, V1_is_online:8>> || #holiday_arena_team_member{id = {V1_rid, V1_sid}, name = V1_name, face_id = V1_face_id, power = V1_power, avatar_bid = V1_avatar_bid, lev = V1_lev, pos = V1_pos, is_leader = V1_is_leader, rank = V1_rank, score = V1_score, score_lev = V1_score_lev, face_update_time = V1_face_update_time, face_file = V1_face_file, is_online = V1_is_online} <- V0_team_members]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 29025:16, D_a_t_a/binary>>};

pack(29026, cli, {}) ->
    {ok, <<2:32, 29026:16>>};

pack(29026, srv, {V0_holiday_arena_team_log}) ->
    D_a_t_a = <<(length(V0_holiday_arena_team_log)):16, (list_to_binary([<<V1_id:32, V1_is_atk:8, V1_rid:32, (protocol:pack(string, V1_srv_id))/binary, (protocol:pack(string, V1_atk_name))/binary, (length(V1_atk_face)):16, (list_to_binary([<<V2_pos:8, V2_rid:32, (protocol:pack(string, V2_srv_id))/binary, V2_face_id:32, V2_avatar_bid:32, V2_is_leader:32, V2_lev:16, V2_face_update_time:32, (protocol:pack(string, V2_face_file))/binary>> || #holiday_arena_team_log_face{pos = V2_pos, id = {V2_rid, V2_srv_id}, face_id = V2_face_id, avatar_bid = V2_avatar_bid, is_leader = V2_is_leader, lev = V2_lev, face_update_time = V2_face_update_time, face_file = V2_face_file} <- V1_atk_face]))/binary, V1_atk_ole_rank:32, V1_atk_rank:32, V1_atk_ole_score:32, V1_atk_score:32, V1_def_rid:32, (protocol:pack(string, V1_def_srv_id))/binary, (protocol:pack(string, V1_def_name))/binary, (length(V1_def_face)):16, (list_to_binary([<<V2_pos:8, V2_rid:32, (protocol:pack(string, V2_srv_id))/binary, V2_face_id:32, V2_avatar_bid:32, V2_is_leader:32, V2_lev:16, V2_face_update_time:32, (protocol:pack(string, V2_face_file))/binary>> || #holiday_arena_team_log_face{pos = V2_pos, id = {V2_rid, V2_srv_id}, face_id = V2_face_id, avatar_bid = V2_avatar_bid, is_leader = V2_is_leader, lev = V2_lev, face_update_time = V2_face_update_time, face_file = V2_face_file} <- V1_def_face]))/binary, V1_def_ole_rank:32, V1_def_rank:32, V1_def_ole_score:32, V1_def_score:32, V1_ret:8, V1_win_count:8, V1_lose_count:8, V1_time:32, V1_atk_power:32, V1_def_power:32>> || #holiday_arena_team_log{id = V1_id, is_atk = V1_is_atk, atk_id = {V1_rid, V1_srv_id}, atk_name = V1_atk_name, atk_face = V1_atk_face, atk_ole_rank = V1_atk_ole_rank, atk_rank = V1_atk_rank, atk_ole_score = V1_atk_ole_score, atk_score = V1_atk_score, def_id = {V1_def_rid, V1_def_srv_id}, def_name = V1_def_name, def_face = V1_def_face, def_ole_rank = V1_def_ole_rank, def_rank = V1_def_rank, def_ole_score = V1_def_ole_score, def_score = V1_def_score, ret = V1_ret, win_count = V1_win_count, lose_count = V1_lose_count, time = V1_time, atk_power = V1_atk_power, def_power = V1_def_power} <- V0_holiday_arena_team_log]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 29026:16, D_a_t_a/binary>>};

pack(29027, cli, {V0_id}) ->
    D_a_t_a = <<V0_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 29027:16, D_a_t_a/binary>>};

pack(29027, srv, {V0_id, V0_replay_infos}) ->
    D_a_t_a = <<V0_id:32, (length(V0_replay_infos)):16, (list_to_binary([<<V1_order:8, V1_id:32, V1_round:8, V1_ret:8, V1_time:32, V1_rid:32, (protocol:pack(string, V1_srv_id))/binary, V1_a_power:32, V1_a_formation_type:32, V1_a_order:8, V1_a_end_hp:8, V1_a_sprite_lev:16, (length(V1_a_sprites)):16, (list_to_binary([<<V2_pos:8, V2_item_bid:32>> || {V2_pos, V2_item_bid} <- V1_a_sprites]))/binary, V1_b_rid:32, (protocol:pack(string, V1_b_srv_id))/binary, V1_b_power:32, V1_b_formation_type:32, V1_b_order:8, V1_b_end_hp:8, V1_b_sprite_lev:16, (length(V1_b_sprites)):16, (list_to_binary([<<V2_pos:8, V2_item_bid:32>> || {V2_pos, V2_item_bid} <- V1_b_sprites]))/binary, (length(V1_a_plist)):16, (list_to_binary([<<V2_pos:8, V2_id:32, V2_bid:32, V2_lev:16, V2_star:8, V2_power:32, V2_skin_id:32, V2_resonate_lev:32, V2_hurt:32, V2_curt:32, V2_be_hurt:32>> || #holiday_arena_team_log_partner{pos = V2_pos, id = V2_id, bid = V2_bid, lev = V2_lev, star = V2_star, power = V2_power, skin_id = V2_skin_id, resonate_lev = V2_resonate_lev, hurt = V2_hurt, curt = V2_curt, be_hurt = V2_be_hurt} <- V1_a_plist]))/binary, (length(V1_b_plist)):16, (list_to_binary([<<V2_pos:8, V2_id:32, V2_bid:32, V2_lev:16, V2_star:8, V2_power:32, V2_skin_id:32, V2_resonate_lev:32, V2_hurt:32, V2_curt:32, V2_be_hurt:32>> || #holiday_arena_team_log_partner{pos = V2_pos, id = V2_id, bid = V2_bid, lev = V2_lev, star = V2_star, power = V2_power, skin_id = V2_skin_id, resonate_lev = V2_resonate_lev, hurt = V2_hurt, curt = V2_curt, be_hurt = V2_be_hurt} <- V1_b_plist]))/binary, (protocol:pack(string, V1_a_name))/binary, (protocol:pack(string, V1_b_name))/binary>> || {V1_order, #holiday_arena_team_log_info{id = V1_id, round = V1_round, ret = V1_ret, time = V1_time, a_id = {V1_rid, V1_srv_id}, a_power = V1_a_power, a_formation_type = V1_a_formation_type, a_order = V1_a_order, a_end_hp = V1_a_end_hp, a_sprite_lev = V1_a_sprite_lev, a_sprites = V1_a_sprites, b_id = {V1_b_rid, V1_b_srv_id}, b_power = V1_b_power, b_formation_type = V1_b_formation_type, b_order = V1_b_order, b_end_hp = V1_b_end_hp, b_sprite_lev = V1_b_sprite_lev, b_sprites = V1_b_sprites, a_plist = V1_a_plist, b_plist = V1_b_plist, a_name = V1_a_name, b_name = V1_b_name}} <- V0_replay_infos]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 29027:16, D_a_t_a/binary>>};

pack(29028, cli, {}) ->
    {ok, <<2:32, 29028:16>>};

pack(29028, srv, {V0_point}) ->
    D_a_t_a = <<V0_point:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 29028:16, D_a_t_a/binary>>};

pack(29030, cli, {}) ->
    {ok, <<2:32, 29030:16>>};

pack(29030, srv, {V0_code, V0_msg, V0_count, V0_buy_count}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_count:16, V0_buy_count:16>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 29030:16, D_a_t_a/binary>>};

pack(29031, cli, {V0_id}) ->
    D_a_t_a = <<V0_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 29031:16, D_a_t_a/binary>>};

pack(29031, srv, {V0_code, V0_msg, V0_id, V0_award_list}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_id:32, (length(V0_award_list)):16, (list_to_binary([<<V1_award_id:32, V1_status:8>> || {V1_award_id, V1_status} <- V0_award_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 29031:16, D_a_t_a/binary>>};

pack(29035, cli, {}) ->
    {ok, <<2:32, 29035:16>>};

pack(29035, srv, {}) ->
    {ok, <<2:32, 29035:16>>};

pack(Code, _Type, _Data) ->
    {error, {unknown_pack_command, Code}}.

%%----------------------------------------------------
%% @doc 解包命令
%%----------------------------------------------------
-spec unpack(srv | cli, non_neg_integer(), binary()) ->
    {ok, tuple()} | {error, {unknown_unpack_command, non_neg_integer()}}.

unpack(29000, srv, _B0) ->
    {ok, {}};

unpack(29000, cli, _B0) ->
    {V1_end_time, _B1} = protocol:uint32(_B0),
    {V1_state, _B2} = protocol:uint16(_B1),
    {V1_count, _B3} = protocol:uint16(_B2),
    {V1_buy_count, _B4} = protocol:uint16(_B3),
    {V1_team_members, _B22} = protocol:array(_B4, fun(_B5) ->
        {V2_rid, _B6} = protocol:uint32(_B5),
        {V2_sid, _B7} = protocol:string(_B6),
        {V2_name, _B8} = protocol:string(_B7),
        {V2_face_id, _B9} = protocol:uint32(_B8),
        {V2_power, _B10} = protocol:uint32(_B9),
        {V2_avatar_bid, _B11} = protocol:uint32(_B10),
        {V2_lev, _B12} = protocol:uint32(_B11),
        {V2_pos, _B13} = protocol:uint16(_B12),
        {V2_is_leader, _B14} = protocol:uint8(_B13),
        {V2_rank, _B15} = protocol:uint32(_B14),
        {V2_score, _B16} = protocol:uint32(_B15),
        {V2_score_lev, _B17} = protocol:uint32(_B16),
        {V2_face_update_time, _B18} = protocol:uint32(_B17),
        {V2_face_file, _B19} = protocol:string(_B18),
        {V2_is_online, _B20} = protocol:uint8(_B19),
        {{V2_rid, V2_sid, V2_name, V2_face_id, V2_power, V2_avatar_bid, V2_lev, V2_pos, V2_is_leader, V2_rank, V2_score, V2_score_lev, V2_face_update_time, V2_face_file, V2_is_online}, _B20}
    end),
    {V1_award_list, _B27} = protocol:array(_B22, fun(_B23) ->
        {V2_award_id, _B24} = protocol:uint32(_B23),
        {V2_status, _B25} = protocol:uint8(_B24),
        {{V2_award_id, V2_status}, _B25}
    end),
    {V1_team_count, _B28} = protocol:uint16(_B27),
    {ok, {V1_end_time, V1_state, V1_count, V1_buy_count, V1_team_members, V1_award_list, V1_team_count}};

unpack(29001, srv, _B0) ->
    {V1_name, _B1} = protocol:string(_B0),
    {ok, {V1_name}};

unpack(29001, cli, _B0) ->
    {V1_team_members, _B18} = protocol:array(_B0, fun(_B1) ->
        {V2_rid, _B2} = protocol:uint32(_B1),
        {V2_sid, _B3} = protocol:string(_B2),
        {V2_name, _B4} = protocol:string(_B3),
        {V2_face_id, _B5} = protocol:uint32(_B4),
        {V2_power, _B6} = protocol:uint32(_B5),
        {V2_avatar_bid, _B7} = protocol:uint32(_B6),
        {V2_lev, _B8} = protocol:uint32(_B7),
        {V2_pos, _B9} = protocol:uint16(_B8),
        {V2_is_leader, _B10} = protocol:uint8(_B9),
        {V2_rank, _B11} = protocol:uint32(_B10),
        {V2_score, _B12} = protocol:uint32(_B11),
        {V2_score_lev, _B13} = protocol:uint32(_B12),
        {V2_face_update_time, _B14} = protocol:uint32(_B13),
        {V2_face_file, _B15} = protocol:string(_B14),
        {V2_is_online, _B16} = protocol:uint8(_B15),
        {{V2_rid, V2_sid, V2_name, V2_face_id, V2_power, V2_avatar_bid, V2_lev, V2_pos, V2_is_leader, V2_rank, V2_score, V2_score_lev, V2_face_update_time, V2_face_file, V2_is_online}, _B16}
    end),
    {ok, {V1_team_members}};

unpack(29002, srv, _B0) ->
    {V1_rid, _B1} = protocol:uint32(_B0),
    {V1_srv_id, _B2} = protocol:string(_B1),
    {ok, {V1_rid, V1_srv_id}};

unpack(29002, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_rid, _B3} = protocol:uint32(_B2),
    {V1_srv_id, _B4} = protocol:string(_B3),
    {ok, {V1_code, V1_msg, V1_rid, V1_srv_id}};

unpack(29003, srv, _B0) ->
    {ok, {}};

unpack(29003, cli, _B0) ->
    {V1_team_members, _B18} = protocol:array(_B0, fun(_B1) ->
        {V2_rid, _B2} = protocol:uint32(_B1),
        {V2_sid, _B3} = protocol:string(_B2),
        {V2_name, _B4} = protocol:string(_B3),
        {V2_face_id, _B5} = protocol:uint32(_B4),
        {V2_power, _B6} = protocol:uint32(_B5),
        {V2_avatar_bid, _B7} = protocol:uint32(_B6),
        {V2_lev, _B8} = protocol:uint32(_B7),
        {V2_pos, _B9} = protocol:uint16(_B8),
        {V2_is_leader, _B10} = protocol:uint8(_B9),
        {V2_rank, _B11} = protocol:uint32(_B10),
        {V2_score, _B12} = protocol:uint32(_B11),
        {V2_score_lev, _B13} = protocol:uint32(_B12),
        {V2_face_update_time, _B14} = protocol:uint32(_B13),
        {V2_face_file, _B15} = protocol:string(_B14),
        {V2_is_online, _B16} = protocol:uint8(_B15),
        {{V2_rid, V2_sid, V2_name, V2_face_id, V2_power, V2_avatar_bid, V2_lev, V2_pos, V2_is_leader, V2_rank, V2_score, V2_score_lev, V2_face_update_time, V2_face_file, V2_is_online}, _B16}
    end),
    {ok, {V1_team_members}};

unpack(29004, srv, _B0) ->
    {V1_rid, _B1} = protocol:uint32(_B0),
    {V1_srv_id, _B2} = protocol:string(_B1),
    {V1_type, _B3} = protocol:uint8(_B2),
    {ok, {V1_rid, V1_srv_id, V1_type}};

unpack(29004, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(29005, srv, _B0) ->
    {ok, {}};

unpack(29005, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(29006, srv, _B0) ->
    {ok, {}};

unpack(29006, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(29007, srv, _B0) ->
    {V1_rid, _B1} = protocol:uint32(_B0),
    {V1_srv_id, _B2} = protocol:string(_B1),
    {ok, {V1_rid, V1_srv_id}};

unpack(29007, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(29008, srv, _B0) ->
    {ok, {}};

unpack(29008, cli, _B0) ->
    {V1_team_members, _B18} = protocol:array(_B0, fun(_B1) ->
        {V2_rid, _B2} = protocol:uint32(_B1),
        {V2_sid, _B3} = protocol:string(_B2),
        {V2_name, _B4} = protocol:string(_B3),
        {V2_face_id, _B5} = protocol:uint32(_B4),
        {V2_power, _B6} = protocol:uint32(_B5),
        {V2_avatar_bid, _B7} = protocol:uint32(_B6),
        {V2_lev, _B8} = protocol:uint32(_B7),
        {V2_pos, _B9} = protocol:uint16(_B8),
        {V2_is_leader, _B10} = protocol:uint8(_B9),
        {V2_rank, _B11} = protocol:uint32(_B10),
        {V2_score, _B12} = protocol:uint32(_B11),
        {V2_score_lev, _B13} = protocol:uint32(_B12),
        {V2_face_update_time, _B14} = protocol:uint32(_B13),
        {V2_face_file, _B15} = protocol:string(_B14),
        {V2_is_online, _B16} = protocol:uint8(_B15),
        {{V2_rid, V2_sid, V2_name, V2_face_id, V2_power, V2_avatar_bid, V2_lev, V2_pos, V2_is_leader, V2_rank, V2_score, V2_score_lev, V2_face_update_time, V2_face_file, V2_is_online}, _B16}
    end),
    {ok, {V1_team_members}};

unpack(29009, srv, _B0) ->
    {ok, {}};

unpack(29009, cli, _B0) ->
    {V1_team_members, _B18} = protocol:array(_B0, fun(_B1) ->
        {V2_rid, _B2} = protocol:uint32(_B1),
        {V2_sid, _B3} = protocol:string(_B2),
        {V2_name, _B4} = protocol:string(_B3),
        {V2_face_id, _B5} = protocol:uint32(_B4),
        {V2_power, _B6} = protocol:uint32(_B5),
        {V2_avatar_bid, _B7} = protocol:uint32(_B6),
        {V2_lev, _B8} = protocol:uint32(_B7),
        {V2_pos, _B9} = protocol:uint16(_B8),
        {V2_is_leader, _B10} = protocol:uint8(_B9),
        {V2_rank, _B11} = protocol:uint32(_B10),
        {V2_score, _B12} = protocol:uint32(_B11),
        {V2_score_lev, _B13} = protocol:uint32(_B12),
        {V2_face_update_time, _B14} = protocol:uint32(_B13),
        {V2_face_file, _B15} = protocol:string(_B14),
        {V2_is_online, _B16} = protocol:uint8(_B15),
        {{V2_rid, V2_sid, V2_name, V2_face_id, V2_power, V2_avatar_bid, V2_lev, V2_pos, V2_is_leader, V2_rank, V2_score, V2_score_lev, V2_face_update_time, V2_face_file, V2_is_online}, _B16}
    end),
    {ok, {V1_team_members}};

unpack(29010, srv, _B0) ->
    {ok, {}};

unpack(29010, cli, _B0) ->
    {V1_invite_list, _B5} = protocol:array(_B0, fun(_B1) ->
        {V2_rid, _B2} = protocol:uint32(_B1),
        {V2_sid, _B3} = protocol:string(_B2),
        {V2_rid, V2_sid, _B3}
    end),
    {ok, {V1_invite_list}};

unpack(29016, srv, _B0) ->
    {ok, {}};

unpack(29016, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_atk_team_members, _B37} = protocol:array(_B2, fun(_B3) ->
        {V2_rid, _B4} = protocol:uint32(_B3),
        {V2_sid, _B5} = protocol:string(_B4),
        {V2_name, _B6} = protocol:string(_B5),
        {V2_face_id, _B7} = protocol:uint32(_B6),
        {V2_power, _B8} = protocol:uint32(_B7),
        {V2_avatar_bid, _B9} = protocol:uint32(_B8),
        {V2_lev, _B10} = protocol:uint32(_B9),
        {V2_pos, _B11} = protocol:uint16(_B10),
        {V2_is_leader, _B12} = protocol:uint8(_B11),
        {V2_rank, _B13} = protocol:uint32(_B12),
        {V2_score, _B14} = protocol:uint32(_B13),
        {V2_score_lev, _B15} = protocol:uint32(_B14),
        {V2_face_update_time, _B16} = protocol:uint32(_B15),
        {V2_face_file, _B17} = protocol:string(_B16),
        {V2_formation_type, _B18} = protocol:uint32(_B17),
        {V2_hallows_id, _B19} = protocol:uint32(_B18),
        {V2_hallows_look_id, _B20} = protocol:uint32(_B19),
        {V2_sprite_lev, _B21} = protocol:uint32(_B20),
        {V2_sprites, _B26} = protocol:array(_B21, fun(_B22) ->
            {V3_pos, _B23} = protocol:uint8(_B22),
            {V3_item_bid, _B24} = protocol:uint32(_B23),
            {{V3_pos, V3_item_bid}, _B24}
        end),
        {V2_partner_infos, _B35} = protocol:array(_B26, fun(_B27) ->
            {V3_pos, _B28} = protocol:uint8(_B27),
            {V3_bid, _B29} = protocol:uint32(_B28),
            {V3_lev, _B30} = protocol:uint16(_B29),
            {V3_star, _B31} = protocol:uint8(_B30),
            {V3_use_skin, _B32} = protocol:uint32(_B31),
            {V3_resonate_lev, _B33} = protocol:uint32(_B32),
            {{V3_pos, V3_bid, V3_lev, V3_star, V3_use_skin, V3_resonate_lev}, _B33}
        end),
        {{V2_rid, V2_sid, V2_name, V2_face_id, V2_power, V2_avatar_bid, V2_lev, V2_pos, V2_is_leader, V2_rank, V2_score, V2_score_lev, V2_face_update_time, V2_face_file, V2_formation_type, V2_hallows_id, V2_hallows_look_id, V2_sprite_lev, V2_sprites, V2_partner_infos}, _B35}
    end),
    {V1_def_team_members, _B72} = protocol:array(_B37, fun(_B38) ->
        {V2_rid, _B39} = protocol:uint32(_B38),
        {V2_sid, _B40} = protocol:string(_B39),
        {V2_name, _B41} = protocol:string(_B40),
        {V2_face_id, _B42} = protocol:uint32(_B41),
        {V2_power, _B43} = protocol:uint32(_B42),
        {V2_avatar_bid, _B44} = protocol:uint32(_B43),
        {V2_lev, _B45} = protocol:uint32(_B44),
        {V2_pos, _B46} = protocol:uint16(_B45),
        {V2_is_leader, _B47} = protocol:uint8(_B46),
        {V2_rank, _B48} = protocol:uint32(_B47),
        {V2_score, _B49} = protocol:uint32(_B48),
        {V2_score_lev, _B50} = protocol:uint32(_B49),
        {V2_face_update_time, _B51} = protocol:uint32(_B50),
        {V2_face_file, _B52} = protocol:string(_B51),
        {V2_formation_type, _B53} = protocol:uint32(_B52),
        {V2_hallows_id, _B54} = protocol:uint32(_B53),
        {V2_hallows_look_id, _B55} = protocol:uint32(_B54),
        {V2_sprite_lev, _B56} = protocol:uint32(_B55),
        {V2_sprites, _B61} = protocol:array(_B56, fun(_B57) ->
            {V3_pos, _B58} = protocol:uint8(_B57),
            {V3_item_bid, _B59} = protocol:uint32(_B58),
            {{V3_pos, V3_item_bid}, _B59}
        end),
        {V2_partner_infos, _B70} = protocol:array(_B61, fun(_B62) ->
            {V3_pos, _B63} = protocol:uint8(_B62),
            {V3_bid, _B64} = protocol:uint32(_B63),
            {V3_lev, _B65} = protocol:uint16(_B64),
            {V3_star, _B66} = protocol:uint8(_B65),
            {V3_use_skin, _B67} = protocol:uint32(_B66),
            {V3_resonate_lev, _B68} = protocol:uint32(_B67),
            {{V3_pos, V3_bid, V3_lev, V3_star, V3_use_skin, V3_resonate_lev}, _B68}
        end),
        {{V2_rid, V2_sid, V2_name, V2_face_id, V2_power, V2_avatar_bid, V2_lev, V2_pos, V2_is_leader, V2_rank, V2_score, V2_score_lev, V2_face_update_time, V2_face_file, V2_formation_type, V2_hallows_id, V2_hallows_look_id, V2_sprite_lev, V2_sprites, V2_partner_infos}, _B70}
    end),
    {V1_ref_count, _B73} = protocol:uint8(_B72),
    {V1_end_time, _B74} = protocol:uint32(_B73),
    {V1_is_enter, _B75} = protocol:uint8(_B74),
    {ok, {V1_code, V1_msg, V1_atk_team_members, V1_def_team_members, V1_ref_count, V1_end_time, V1_is_enter}};

unpack(29017, srv, _B0) ->
    {ok, {}};

unpack(29017, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(29018, srv, _B0) ->
    {ok, {}};

unpack(29018, cli, _B0) ->
    {ok, {}};

unpack(29019, srv, _B0) ->
    {V1_pos_info, _B6} = protocol:array(_B0, fun(_B1) ->
        {V2_rid, _B2} = protocol:uint32(_B1),
        {V2_sid, _B3} = protocol:string(_B2),
        {V2_pos, _B4} = protocol:uint16(_B3),
        {{V2_rid, V2_sid, V2_pos}, _B4}
    end),
    {ok, {V1_pos_info}};

unpack(29019, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(29020, srv, _B0) ->
    {ok, {}};

unpack(29020, cli, _B0) ->
    {V1_result, _B1} = protocol:uint8(_B0),
    {V1_win_count, _B2} = protocol:uint32(_B1),
    {V1_lose_count, _B3} = protocol:uint32(_B2),
    {V1_score_lev, _B4} = protocol:int32(_B3),
    {V1_new_score_lev, _B5} = protocol:int32(_B4),
    {V1_score, _B6} = protocol:int32(_B5),
    {V1_new_score, _B7} = protocol:int32(_B6),
    {V1_rank, _B8} = protocol:int32(_B7),
    {V1_new_rank, _B9} = protocol:int32(_B8),
    {V1_all_hurt_statistics, _B41} = protocol:array(_B9, fun(_B10) ->
        {V2_type, _B11} = protocol:uint8(_B10),
        {V2_a_round, _B12} = protocol:uint8(_B11),
        {V2_b_round, _B13} = protocol:uint8(_B12),
        {V2_hurt_statistics, _B35} = protocol:array(_B13, fun(_B14) ->
            {V3_type, _B15} = protocol:uint8(_B14),
            {V3_partner_hurts, _B33} = protocol:array(_B15, fun(_B16) ->
                {V4_rid, _B17} = protocol:uint32(_B16),
                {V4_srvid, _B18} = protocol:string(_B17),
                {V4_id, _B19} = protocol:uint32(_B18),
                {V4_bid, _B20} = protocol:uint32(_B19),
                {V4_star, _B21} = protocol:uint32(_B20),
                {V4_lev, _B22} = protocol:uint32(_B21),
                {V4_camp_type, _B23} = protocol:uint32(_B22),
                {V4_dps, _B24} = protocol:uint32(_B23),
                {V4_cure, _B25} = protocol:uint32(_B24),
                {V4_ext_data, _B30} = protocol:array(_B25, fun(_B26) ->
                    {V5_key, _B27} = protocol:uint32(_B26),
                    {V5_val, _B28} = protocol:uint32(_B27),
                    {{V5_key, V5_val}, _B28}
                end),
                {V4_be_hurt, _B31} = protocol:uint32(_B30),
                {{V4_rid, V4_srvid, V4_id, V4_bid, V4_star, V4_lev, V4_camp_type, V4_dps, V4_cure, V4_ext_data, V4_be_hurt}, _B31}
            end),
            {{V3_type, V3_partner_hurts}, _B33}
        end),
        {V2_replay_id, _B36} = protocol:uint32(_B35),
        {V2_a_name, _B37} = protocol:string(_B36),
        {V2_b_name, _B38} = protocol:string(_B37),
        {V2_ret, _B39} = protocol:uint8(_B38),
        {{V2_type, V2_a_round, V2_b_round, V2_hurt_statistics, V2_replay_id, V2_a_name, V2_b_name, V2_ret}, _B39}
    end),
    {ok, {V1_result, V1_win_count, V1_lose_count, V1_score_lev, V1_new_score_lev, V1_score, V1_new_score, V1_rank, V1_new_rank, V1_all_hurt_statistics}};

unpack(29021, srv, _B0) ->
    {ok, {}};

unpack(29021, cli, _B0) ->
    {V1_rid, _B1} = protocol:uint32(_B0),
    {V1_sid, _B2} = protocol:string(_B1),
    {V1_name, _B3} = protocol:string(_B2),
    {V1_face_id, _B4} = protocol:uint32(_B3),
    {V1_power, _B5} = protocol:uint32(_B4),
    {V1_avatar_bid, _B6} = protocol:uint32(_B5),
    {V1_lev, _B7} = protocol:uint32(_B6),
    {V1_pos, _B8} = protocol:uint16(_B7),
    {V1_is_leader, _B9} = protocol:uint8(_B8),
    {V1_rank, _B10} = protocol:uint32(_B9),
    {V1_score, _B11} = protocol:uint32(_B10),
    {V1_score_lev, _B12} = protocol:uint32(_B11),
    {V1_face_update_time, _B13} = protocol:uint32(_B12),
    {V1_face_file, _B14} = protocol:string(_B13),
    {V1_formation_type, _B15} = protocol:uint32(_B14),
    {V1_hallows_id, _B16} = protocol:uint32(_B15),
    {V1_hallows_look_id, _B17} = protocol:uint32(_B16),
    {V1_sprite_lev, _B18} = protocol:uint32(_B17),
    {V1_sprites, _B23} = protocol:array(_B18, fun(_B19) ->
        {V2_pos, _B20} = protocol:uint8(_B19),
        {V2_item_bid, _B21} = protocol:uint32(_B20),
        {{V2_pos, V2_item_bid}, _B21}
    end),
    {V1_partner_infos, _B32} = protocol:array(_B23, fun(_B24) ->
        {V2_pos, _B25} = protocol:uint8(_B24),
        {V2_bid, _B26} = protocol:uint32(_B25),
        {V2_lev, _B27} = protocol:uint16(_B26),
        {V2_star, _B28} = protocol:uint8(_B27),
        {V2_use_skin, _B29} = protocol:uint32(_B28),
        {V2_resonate_lev, _B30} = protocol:uint32(_B29),
        {{V2_pos, V2_bid, V2_lev, V2_star, V2_use_skin, V2_resonate_lev}, _B30}
    end),
    {ok, {V1_rid, V1_sid, V1_name, V1_face_id, V1_power, V1_avatar_bid, V1_lev, V1_pos, V1_is_leader, V1_rank, V1_score, V1_score_lev, V1_face_update_time, V1_face_file, V1_formation_type, V1_hallows_id, V1_hallows_look_id, V1_sprite_lev, V1_sprites, V1_partner_infos}};

unpack(29022, srv, _B0) ->
    {V1_pos_info, _B6} = protocol:array(_B0, fun(_B1) ->
        {V2_rid, _B2} = protocol:uint32(_B1),
        {V2_sid, _B3} = protocol:string(_B2),
        {V2_pos, _B4} = protocol:uint16(_B3),
        {{V2_rid, V2_sid, V2_pos}, _B4}
    end),
    {ok, {V1_pos_info}};

unpack(29022, cli, _B0) ->
    {ok, {}};

unpack(29025, srv, _B0) ->
    {V1_start_num, _B1} = protocol:uint32(_B0),
    {V1_end_num, _B2} = protocol:uint32(_B1),
    {ok, {V1_start_num, V1_end_num}};

unpack(29025, cli, _B0) ->
    {V1_rank, _B1} = protocol:uint32(_B0),
    {V1_team_members, _B19} = protocol:array(_B1, fun(_B2) ->
        {V2_rid, _B3} = protocol:uint32(_B2),
        {V2_sid, _B4} = protocol:string(_B3),
        {V2_name, _B5} = protocol:string(_B4),
        {V2_face_id, _B6} = protocol:uint32(_B5),
        {V2_power, _B7} = protocol:uint32(_B6),
        {V2_avatar_bid, _B8} = protocol:uint32(_B7),
        {V2_lev, _B9} = protocol:uint32(_B8),
        {V2_pos, _B10} = protocol:uint16(_B9),
        {V2_is_leader, _B11} = protocol:uint8(_B10),
        {V2_rank, _B12} = protocol:uint32(_B11),
        {V2_score, _B13} = protocol:uint32(_B12),
        {V2_score_lev, _B14} = protocol:uint32(_B13),
        {V2_face_update_time, _B15} = protocol:uint32(_B14),
        {V2_face_file, _B16} = protocol:string(_B15),
        {V2_is_online, _B17} = protocol:uint8(_B16),
        {{V2_rid, V2_sid, V2_name, V2_face_id, V2_power, V2_avatar_bid, V2_lev, V2_pos, V2_is_leader, V2_rank, V2_score, V2_score_lev, V2_face_update_time, V2_face_file, V2_is_online}, _B17}
    end),
    {ok, {V1_rank, V1_team_members}};

unpack(29026, srv, _B0) ->
    {ok, {}};

unpack(29026, cli, _B0) ->
    {V1_holiday_arena_team_log, _B49} = protocol:array(_B0, fun(_B1) ->
        {V2_id, _B2} = protocol:uint32(_B1),
        {V2_is_atk, _B3} = protocol:uint8(_B2),
        {V2_rid, _B4} = protocol:uint32(_B3),
        {V2_srv_id, _B5} = protocol:string(_B4),
        {V2_atk_name, _B6} = protocol:string(_B5),
        {V2_atk_face, _B18} = protocol:array(_B6, fun(_B7) ->
            {V3_pos, _B8} = protocol:uint8(_B7),
            {V3_rid, _B9} = protocol:uint32(_B8),
            {V3_srv_id, _B10} = protocol:string(_B9),
            {V3_face_id, _B11} = protocol:uint32(_B10),
            {V3_avatar_bid, _B12} = protocol:uint32(_B11),
            {V3_is_leader, _B13} = protocol:uint32(_B12),
            {V3_lev, _B14} = protocol:uint16(_B13),
            {V3_face_update_time, _B15} = protocol:uint32(_B14),
            {V3_face_file, _B16} = protocol:string(_B15),
            {{V3_pos, V3_rid, V3_srv_id, V3_face_id, V3_avatar_bid, V3_is_leader, V3_lev, V3_face_update_time, V3_face_file}, _B16}
        end),
        {V2_atk_ole_rank, _B19} = protocol:uint32(_B18),
        {V2_atk_rank, _B20} = protocol:uint32(_B19),
        {V2_atk_ole_score, _B21} = protocol:uint32(_B20),
        {V2_atk_score, _B22} = protocol:uint32(_B21),
        {V2_def_rid, _B23} = protocol:uint32(_B22),
        {V2_def_srv_id, _B24} = protocol:string(_B23),
        {V2_def_name, _B25} = protocol:string(_B24),
        {V2_def_face, _B37} = protocol:array(_B25, fun(_B26) ->
            {V3_pos, _B27} = protocol:uint8(_B26),
            {V3_rid, _B28} = protocol:uint32(_B27),
            {V3_srv_id, _B29} = protocol:string(_B28),
            {V3_face_id, _B30} = protocol:uint32(_B29),
            {V3_avatar_bid, _B31} = protocol:uint32(_B30),
            {V3_is_leader, _B32} = protocol:uint32(_B31),
            {V3_lev, _B33} = protocol:uint16(_B32),
            {V3_face_update_time, _B34} = protocol:uint32(_B33),
            {V3_face_file, _B35} = protocol:string(_B34),
            {{V3_pos, V3_rid, V3_srv_id, V3_face_id, V3_avatar_bid, V3_is_leader, V3_lev, V3_face_update_time, V3_face_file}, _B35}
        end),
        {V2_def_ole_rank, _B38} = protocol:uint32(_B37),
        {V2_def_rank, _B39} = protocol:uint32(_B38),
        {V2_def_ole_score, _B40} = protocol:uint32(_B39),
        {V2_def_score, _B41} = protocol:uint32(_B40),
        {V2_ret, _B42} = protocol:uint8(_B41),
        {V2_win_count, _B43} = protocol:uint8(_B42),
        {V2_lose_count, _B44} = protocol:uint8(_B43),
        {V2_time, _B45} = protocol:uint32(_B44),
        {V2_atk_power, _B46} = protocol:uint32(_B45),
        {V2_def_power, _B47} = protocol:uint32(_B46),
        {{V2_id, V2_is_atk, V2_rid, V2_srv_id, V2_atk_name, V2_atk_face, V2_atk_ole_rank, V2_atk_rank, V2_atk_ole_score, V2_atk_score, V2_def_rid, V2_def_srv_id, V2_def_name, V2_def_face, V2_def_ole_rank, V2_def_rank, V2_def_ole_score, V2_def_score, V2_ret, V2_win_count, V2_lose_count, V2_time, V2_atk_power, V2_def_power}, _B47}
    end),
    {ok, {V1_holiday_arena_team_log}};

unpack(29027, srv, _B0) ->
    {V1_id, _B1} = protocol:uint32(_B0),
    {ok, {V1_id}};

unpack(29027, cli, _B0) ->
    {V1_id, _B1} = protocol:uint32(_B0),
    {V1_replay_infos, _B63} = protocol:array(_B1, fun(_B2) ->
        {V2_order, _B3} = protocol:uint8(_B2),
        {V2_id, _B4} = protocol:uint32(_B3),
        {V2_round, _B5} = protocol:uint8(_B4),
        {V2_ret, _B6} = protocol:uint8(_B5),
        {V2_time, _B7} = protocol:uint32(_B6),
        {V2_rid, _B8} = protocol:uint32(_B7),
        {V2_srv_id, _B9} = protocol:string(_B8),
        {V2_a_power, _B10} = protocol:uint32(_B9),
        {V2_a_formation_type, _B11} = protocol:uint32(_B10),
        {V2_a_order, _B12} = protocol:uint8(_B11),
        {V2_a_end_hp, _B13} = protocol:uint8(_B12),
        {V2_a_sprite_lev, _B14} = protocol:uint16(_B13),
        {V2_a_sprites, _B19} = protocol:array(_B14, fun(_B15) ->
            {V3_pos, _B16} = protocol:uint8(_B15),
            {V3_item_bid, _B17} = protocol:uint32(_B16),
            {{V3_pos, V3_item_bid}, _B17}
        end),
        {V2_b_rid, _B20} = protocol:uint32(_B19),
        {V2_b_srv_id, _B21} = protocol:string(_B20),
        {V2_b_power, _B22} = protocol:uint32(_B21),
        {V2_b_formation_type, _B23} = protocol:uint32(_B22),
        {V2_b_order, _B24} = protocol:uint8(_B23),
        {V2_b_end_hp, _B25} = protocol:uint8(_B24),
        {V2_b_sprite_lev, _B26} = protocol:uint16(_B25),
        {V2_b_sprites, _B31} = protocol:array(_B26, fun(_B27) ->
            {V3_pos, _B28} = protocol:uint8(_B27),
            {V3_item_bid, _B29} = protocol:uint32(_B28),
            {{V3_pos, V3_item_bid}, _B29}
        end),
        {V2_a_plist, _B45} = protocol:array(_B31, fun(_B32) ->
            {V3_pos, _B33} = protocol:uint8(_B32),
            {V3_id, _B34} = protocol:uint32(_B33),
            {V3_bid, _B35} = protocol:uint32(_B34),
            {V3_lev, _B36} = protocol:uint16(_B35),
            {V3_star, _B37} = protocol:uint8(_B36),
            {V3_power, _B38} = protocol:uint32(_B37),
            {V3_skin_id, _B39} = protocol:uint32(_B38),
            {V3_resonate_lev, _B40} = protocol:uint32(_B39),
            {V3_hurt, _B41} = protocol:uint32(_B40),
            {V3_curt, _B42} = protocol:uint32(_B41),
            {V3_be_hurt, _B43} = protocol:uint32(_B42),
            {{V3_pos, V3_id, V3_bid, V3_lev, V3_star, V3_power, V3_skin_id, V3_resonate_lev, V3_hurt, V3_curt, V3_be_hurt}, _B43}
        end),
        {V2_b_plist, _B59} = protocol:array(_B45, fun(_B46) ->
            {V3_pos, _B47} = protocol:uint8(_B46),
            {V3_id, _B48} = protocol:uint32(_B47),
            {V3_bid, _B49} = protocol:uint32(_B48),
            {V3_lev, _B50} = protocol:uint16(_B49),
            {V3_star, _B51} = protocol:uint8(_B50),
            {V3_power, _B52} = protocol:uint32(_B51),
            {V3_skin_id, _B53} = protocol:uint32(_B52),
            {V3_resonate_lev, _B54} = protocol:uint32(_B53),
            {V3_hurt, _B55} = protocol:uint32(_B54),
            {V3_curt, _B56} = protocol:uint32(_B55),
            {V3_be_hurt, _B57} = protocol:uint32(_B56),
            {{V3_pos, V3_id, V3_bid, V3_lev, V3_star, V3_power, V3_skin_id, V3_resonate_lev, V3_hurt, V3_curt, V3_be_hurt}, _B57}
        end),
        {V2_a_name, _B60} = protocol:string(_B59),
        {V2_b_name, _B61} = protocol:string(_B60),
        {{V2_order, V2_id, V2_round, V2_ret, V2_time, V2_rid, V2_srv_id, V2_a_power, V2_a_formation_type, V2_a_order, V2_a_end_hp, V2_a_sprite_lev, V2_a_sprites, V2_b_rid, V2_b_srv_id, V2_b_power, V2_b_formation_type, V2_b_order, V2_b_end_hp, V2_b_sprite_lev, V2_b_sprites, V2_a_plist, V2_b_plist, V2_a_name, V2_b_name}, _B61}
    end),
    {ok, {V1_id, V1_replay_infos}};

unpack(29028, srv, _B0) ->
    {ok, {}};

unpack(29028, cli, _B0) ->
    {V1_point, _B1} = protocol:uint8(_B0),
    {ok, {V1_point}};

unpack(29030, srv, _B0) ->
    {ok, {}};

unpack(29030, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_count, _B3} = protocol:uint16(_B2),
    {V1_buy_count, _B4} = protocol:uint16(_B3),
    {ok, {V1_code, V1_msg, V1_count, V1_buy_count}};

unpack(29031, srv, _B0) ->
    {V1_id, _B1} = protocol:uint32(_B0),
    {ok, {V1_id}};

unpack(29031, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_id, _B3} = protocol:uint32(_B2),
    {V1_award_list, _B8} = protocol:array(_B3, fun(_B4) ->
        {V2_award_id, _B5} = protocol:uint32(_B4),
        {V2_status, _B6} = protocol:uint8(_B5),
        {{V2_award_id, V2_status}, _B6}
    end),
    {ok, {V1_code, V1_msg, V1_id, V1_award_list}};

unpack(29035, srv, _B0) ->
    {ok, {}};

unpack(29035, cli, _B0) ->
    {ok, {}};

unpack(Code, _Type, _Data) ->
    {error, {unknown_unpack_command, Code}}.

%% 协议打包解释

pack_mate(_Code) -> <<0>>.

%% 数据版本转换处理

convert_data(_Code, Data) -> Data.
