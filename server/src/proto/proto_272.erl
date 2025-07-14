%%----------------------------------------------------
%% 开学副本 
%% 该文件由程序生成，不要手动修改
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(proto_272).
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
-define(pcd(D, P, T), proto_lib:convert_data(D, P, T)).

%%----------------------------------------------------
%% @doc 打包命令
%%----------------------------------------------------
-spec pack(srv | cli, non_neg_integer(), tuple()) ->
    {ok, binary()} | {error, {unknown_pack_command, non_neg_integer()}}.

pack(27200, cli, {}) ->
    {ok, <<2:32, 27200:16>>};

pack(27200, srv, {V0_team_list, V0_do_join_list}) ->
    D_a_t_a = <<(length(V0_team_list)):16, (list_to_binary([<<V1_tid:32, (protocol:pack(string, V1_srv_id))/binary, (protocol:pack(string, V1_team_name))/binary, V1_team_power:32, V1_team_limit_power:32, V1_team_limit_lev:32, V1_team_is_check:8, (length(V1_team_members)):16, (list_to_binary([<<V2_rid:32, (protocol:pack(string, V2_sid))/binary, V2_face_id:32, V2_avatar_bid:32, V2_lev:32, V2_pos:16, (length(V2_ext)):16, (list_to_binary([<<V3_extra_key:16, V3_extra_val:32>> || {V3_extra_key, V3_extra_val} <- V2_ext]))/binary, V2_face_update_time:32, (protocol:pack(string, V2_face_file))/binary>> || #arena_team_member{id = {V2_rid, V2_sid}, face_id = V2_face_id, avatar_bid = V2_avatar_bid, lev = V2_lev, pos = V2_pos, ext = V2_ext, face_update_time = V2_face_update_time, face_file = V2_face_file} <- V1_team_members]))/binary>> || #arena_team{id = {V1_tid, V1_srv_id}, team_name = V1_team_name, team_power = V1_team_power, team_limit_power = V1_team_limit_power, team_limit_lev = V1_team_limit_lev, team_is_check = V1_team_is_check, team_members = V1_team_members} <- V0_team_list]))/binary, (length(V0_do_join_list)):16, (list_to_binary([<<V1_tid:32, (protocol:pack(string, V1_srv_id))/binary>> || {V1_tid, V1_srv_id} <- V0_do_join_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27200:16, D_a_t_a/binary>>};

pack(27201, cli, {V0_name, V0_limit_lev, V0_limit_power, V0_is_check}) ->
    D_a_t_a = <<(protocol:pack(string, V0_name))/binary, V0_limit_lev:16, V0_limit_power:32, V0_is_check:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27201:16, D_a_t_a/binary>>};

pack(27201, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27201:16, D_a_t_a/binary>>};

pack(27202, cli, {V0_tid, V0_srv_id}) ->
    D_a_t_a = <<V0_tid:32, (protocol:pack(string, V0_srv_id))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27202:16, D_a_t_a/binary>>};

pack(27202, srv, {V0_code, V0_msg, V0_tid, V0_srv_id}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_tid:32, (protocol:pack(string, V0_srv_id))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27202:16, D_a_t_a/binary>>};

pack(27203, cli, {}) ->
    {ok, <<2:32, 27203:16>>};

pack(27203, srv, {V0_arena_team_member}) ->
    D_a_t_a = <<(length(V0_arena_team_member)):16, (list_to_binary([<<V1_rid:32, (protocol:pack(string, V1_sid))/binary, (protocol:pack(string, V1_name))/binary, V1_lev:32, V1_power:32, V1_pos:32, V1_is_hide:8, V1_face_id:32, V1_avatar_bid:32, (length(V1_team_partner)):16, (list_to_binary([<<V2_pos:32, V2_bid:32, V2_lev:32, V2_star:16, V2_break_lev:16, V2_skin_id:32, (length(V2_ext)):16, (list_to_binary([<<V3_key:32, V3_val:32>> || {V3_key, V3_val} <- V2_ext]))/binary>> || #arena_team_partner{pos = V2_pos, bid = V2_bid, lev = V2_lev, star = V2_star, break_lev = V2_break_lev, skin_id = V2_skin_id, ext = V2_ext} <- V1_team_partner]))/binary, (length(V1_ext)):16, (list_to_binary([<<V2_extra_key:16, V2_extra_val:32>> || {V2_extra_key, V2_extra_val} <- V1_ext]))/binary, V1_face_update_time:32, (protocol:pack(string, V1_face_file))/binary>> || #arena_team_member{id = {V1_rid, V1_sid}, name = V1_name, lev = V1_lev, power = V1_power, pos = V1_pos, is_hide = V1_is_hide, face_id = V1_face_id, avatar_bid = V1_avatar_bid, team_partner = V1_team_partner, ext = V1_ext, face_update_time = V1_face_update_time, face_file = V1_face_file} <- V0_arena_team_member]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27203:16, D_a_t_a/binary>>};

pack(27204, cli, {V0_rid, V0_srv_id, V0_type}) ->
    D_a_t_a = <<V0_rid:32, (protocol:pack(string, V0_srv_id))/binary, V0_type:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27204:16, D_a_t_a/binary>>};

pack(27204, srv, {V0_code, V0_msg, V0_rid, V0_srv_id}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_rid:32, (protocol:pack(string, V0_srv_id))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27204:16, D_a_t_a/binary>>};

pack(27205, cli, {V0_rid, V0_srv_id}) ->
    D_a_t_a = <<V0_rid:32, (protocol:pack(string, V0_srv_id))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27205:16, D_a_t_a/binary>>};

pack(27205, srv, {V0_code, V0_msg, V0_rid, V0_srv_id}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_rid:32, (protocol:pack(string, V0_srv_id))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27205:16, D_a_t_a/binary>>};

pack(27206, cli, {}) ->
    {ok, <<2:32, 27206:16>>};

pack(27206, srv, {V0_team_list}) ->
    D_a_t_a = <<(length(V0_team_list)):16, (list_to_binary([<<V1_tid:32, (protocol:pack(string, V1_srv_id))/binary, (protocol:pack(string, V1_team_name))/binary, V1_team_power:32, V1_team_limit_power:32, V1_team_limit_lev:32, V1_team_is_check:8, (length(V1_team_members)):16, (list_to_binary([<<V2_rid:32, (protocol:pack(string, V2_sid))/binary, V2_face_id:32, V2_avatar_bid:32, V2_lev:32, V2_pos:16, (length(V2_ext)):16, (list_to_binary([<<V3_extra_key:16, V3_extra_val:32>> || {V3_extra_key, V3_extra_val} <- V2_ext]))/binary, V2_face_update_time:32, (protocol:pack(string, V2_face_file))/binary>> || #arena_team_member{id = {V2_rid, V2_sid}, face_id = V2_face_id, avatar_bid = V2_avatar_bid, lev = V2_lev, pos = V2_pos, ext = V2_ext, face_update_time = V2_face_update_time, face_file = V2_face_file} <- V1_team_members]))/binary>> || #arena_team{id = {V1_tid, V1_srv_id}, team_name = V1_team_name, team_power = V1_team_power, team_limit_power = V1_team_limit_power, team_limit_lev = V1_team_limit_lev, team_is_check = V1_team_is_check, team_members = V1_team_members} <- V0_team_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27206:16, D_a_t_a/binary>>};

pack(27207, cli, {V0_tid, V0_srv_id, V0_type}) ->
    D_a_t_a = <<V0_tid:32, (protocol:pack(string, V0_srv_id))/binary, V0_type:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27207:16, D_a_t_a/binary>>};

pack(27207, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27207:16, D_a_t_a/binary>>};

pack(27208, cli, {}) ->
    {ok, <<2:32, 27208:16>>};

pack(27208, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27208:16, D_a_t_a/binary>>};

pack(27210, cli, {V0_name}) ->
    D_a_t_a = <<(protocol:pack(string, V0_name))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27210:16, D_a_t_a/binary>>};

pack(27210, srv, {V0_code, V0_msg, V0_team_list}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, (length(V0_team_list)):16, (list_to_binary([<<V1_tid:32, (protocol:pack(string, V1_srv_id))/binary, (protocol:pack(string, V1_team_name))/binary, V1_team_power:32, V1_team_limit_power:32, V1_team_limit_lev:32, V1_team_is_check:8, (length(V1_team_members)):16, (list_to_binary([<<V2_rid:32, (protocol:pack(string, V2_sid))/binary, V2_face_id:32, V2_avatar_bid:32, V2_lev:32, V2_pos:16, (length(V2_ext)):16, (list_to_binary([<<V3_extra_key:16, V3_extra_val:32>> || {V3_extra_key, V3_extra_val} <- V2_ext]))/binary, V2_face_update_time:32, (protocol:pack(string, V2_face_file))/binary>> || #arena_team_member{id = {V2_rid, V2_sid}, face_id = V2_face_id, avatar_bid = V2_avatar_bid, lev = V2_lev, pos = V2_pos, ext = V2_ext, face_update_time = V2_face_update_time, face_file = V2_face_file} <- V1_team_members]))/binary>> || #arena_team{id = {V1_tid, V1_srv_id}, team_name = V1_team_name, team_power = V1_team_power, team_limit_power = V1_team_limit_power, team_limit_lev = V1_team_limit_lev, team_is_check = V1_team_is_check, team_members = V1_team_members} <- V0_team_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27210:16, D_a_t_a/binary>>};

pack(27211, cli, {}) ->
    {ok, <<2:32, 27211:16>>};

pack(27211, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27211:16, D_a_t_a/binary>>};

pack(27212, cli, {V0_rid, V0_srv_id}) ->
    D_a_t_a = <<V0_rid:32, (protocol:pack(string, V0_srv_id))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27212:16, D_a_t_a/binary>>};

pack(27212, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27212:16, D_a_t_a/binary>>};

pack(27213, cli, {V0_rid, V0_srv_id}) ->
    D_a_t_a = <<V0_rid:32, (protocol:pack(string, V0_srv_id))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27213:16, D_a_t_a/binary>>};

pack(27213, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27213:16, D_a_t_a/binary>>};

pack(27215, cli, {}) ->
    {ok, <<2:32, 27215:16>>};

pack(27215, srv, {V0_point}) ->
    D_a_t_a = <<(length(V0_point)):16, (list_to_binary([<<V1_type:8, V1_state:8>> || {V1_type, V1_state} <- V0_point]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27215:16, D_a_t_a/binary>>};

pack(27216, cli, {V0_do_join_list}) ->
    D_a_t_a = <<(length(V0_do_join_list)):16, (list_to_binary([<<V1_tid:32, (protocol:pack(string, V1_srv_id))/binary, V1_order:16>> || {V1_tid, V1_srv_id, V1_order} <- V0_do_join_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27216:16, D_a_t_a/binary>>};

pack(27216, srv, {V0_code, V0_msg, V0_do_join_list}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, (length(V0_do_join_list)):16, (list_to_binary([<<V1_tid:32, (protocol:pack(string, V1_srv_id))/binary>> || {V1_tid, V1_srv_id} <- V0_do_join_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27216:16, D_a_t_a/binary>>};

pack(27220, cli, {}) ->
    {ok, <<2:32, 27220:16>>};

pack(27220, srv, {{V0_tid, V0_srv_id}, V0_team_name, V0_team_power, V0_score, V0_team_members, V0_state, V0_end_time, V0_rank, V0_count, V0_do_count, V0_add_time, V0_award_list, V0_is_sign}) ->
    D_a_t_a = <<V0_tid:32, (protocol:pack(string, V0_srv_id))/binary, (protocol:pack(string, V0_team_name))/binary, V0_team_power:32, V0_score:32, (length(V0_team_members)):16, (list_to_binary([<<V1_rid:32, (protocol:pack(string, V1_sid))/binary, V1_face_id:32, V1_avatar_bid:32, V1_lev:32, V1_pos:16, (length(V1_ext)):16, (list_to_binary([<<V2_extra_key:16, V2_extra_val:32>> || {V2_extra_key, V2_extra_val} <- V1_ext]))/binary, V1_face_update_time:32, (protocol:pack(string, V1_face_file))/binary>> || #arena_team_member{id = {V1_rid, V1_sid}, face_id = V1_face_id, avatar_bid = V1_avatar_bid, lev = V1_lev, pos = V1_pos, ext = V1_ext, face_update_time = V1_face_update_time, face_file = V1_face_file} <- V0_team_members]))/binary, V0_state:8, V0_end_time:32, V0_rank:32, V0_count:32, V0_do_count:32, V0_add_time:32, (length(V0_award_list)):16, (list_to_binary([<<V1_award_id:32, V1_status:8>> || {V1_award_id, V1_status} <- V0_award_list]))/binary, V0_is_sign:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27220:16, D_a_t_a/binary>>};

pack(27221, cli, {}) ->
    {ok, <<2:32, 27221:16>>};

pack(27221, srv, {{V0_tid, V0_srv_id}, {V0_rid, V0_sid}, V0_team_name, V0_team_power, V0_team_limit_power, V0_team_limit_lev, V0_team_is_check, V0_arena_team_member, V0_is_sign}) ->
    D_a_t_a = <<V0_tid:32, (protocol:pack(string, V0_srv_id))/binary, V0_rid:32, (protocol:pack(string, V0_sid))/binary, (protocol:pack(string, V0_team_name))/binary, V0_team_power:32, V0_team_limit_power:32, V0_team_limit_lev:32, V0_team_is_check:8, (length(V0_arena_team_member)):16, (list_to_binary([<<V1_rid:32, (protocol:pack(string, V1_sid))/binary, (protocol:pack(string, V1_name))/binary, V1_lev:32, V1_power:32, V1_pos:32, V1_is_hide:8, V1_face_id:32, V1_avatar_bid:32, (length(V1_team_partner)):16, (list_to_binary([<<V2_pos:32, V2_bid:32, V2_lev:32, V2_star:16, V2_break_lev:16, V2_skin_id:32, (length(V2_ext)):16, (list_to_binary([<<V3_key:32, V3_val:32>> || {V3_key, V3_val} <- V2_ext]))/binary>> || #arena_team_partner{pos = V2_pos, bid = V2_bid, lev = V2_lev, star = V2_star, break_lev = V2_break_lev, skin_id = V2_skin_id, ext = V2_ext} <- V1_team_partner]))/binary, (length(V1_ext)):16, (list_to_binary([<<V2_extra_key:16, V2_extra_val:32>> || {V2_extra_key, V2_extra_val} <- V1_ext]))/binary, V1_face_update_time:32, (protocol:pack(string, V1_face_file))/binary>> || #arena_team_member{id = {V1_rid, V1_sid}, name = V1_name, lev = V1_lev, power = V1_power, pos = V1_pos, is_hide = V1_is_hide, face_id = V1_face_id, avatar_bid = V1_avatar_bid, team_partner = V1_team_partner, ext = V1_ext, face_update_time = V1_face_update_time, face_file = V1_face_file} <- V0_arena_team_member]))/binary, V0_is_sign:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27221:16, D_a_t_a/binary>>};

pack(27222, cli, {}) ->
    {ok, <<2:32, 27222:16>>};

pack(27222, srv, {V0_type}) ->
    D_a_t_a = <<V0_type:16>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27222:16, D_a_t_a/binary>>};

pack(27223, cli, {V0_start_rank, V0_end_rank}) ->
    D_a_t_a = <<V0_start_rank:16, V0_end_rank:16>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27223:16, D_a_t_a/binary>>};

pack(27223, srv, {V0_my_score, V0_my_rank, V0_ranks}) ->
    D_a_t_a = <<V0_my_score:32, V0_my_rank:32, (length(V0_ranks)):16, (list_to_binary([<<(protocol:pack(string, V1_team_name))/binary, V1_team_power:32, V1_score:32, V1_rank:32, (length(V1_team_members)):16, (list_to_binary([<<V2_rid:32, (protocol:pack(string, V2_sid))/binary, (protocol:pack(string, V2_name))/binary, V2_face_id:32, V2_avatar_bid:32, V2_lev:32, V2_pos:16, (length(V2_ext)):16, (list_to_binary([<<V3_extra_key:16, V3_extra_val:32>> || {V3_extra_key, V3_extra_val} <- V2_ext]))/binary, V2_face_update_time:32, (protocol:pack(string, V2_face_file))/binary>> || #arena_team_member{id = {V2_rid, V2_sid}, name = V2_name, face_id = V2_face_id, avatar_bid = V2_avatar_bid, lev = V2_lev, pos = V2_pos, ext = V2_ext, face_update_time = V2_face_update_time, face_file = V2_face_file} <- V1_team_members]))/binary>> || {V1_team_name, V1_team_power, V1_score, V1_rank, V1_team_members} <- V0_ranks]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27223:16, D_a_t_a/binary>>};

pack(27224, cli, {V0_id}) ->
    D_a_t_a = <<V0_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27224:16, D_a_t_a/binary>>};

pack(27224, srv, {V0_code, V0_msg, V0_id}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27224:16, D_a_t_a/binary>>};

pack(27225, cli, {V0_limit_lev, V0_limit_power, V0_is_check}) ->
    D_a_t_a = <<V0_limit_lev:16, V0_limit_power:32, V0_is_check:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27225:16, D_a_t_a/binary>>};

pack(27225, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27225:16, D_a_t_a/binary>>};

pack(27226, cli, {V0_name}) ->
    D_a_t_a = <<(protocol:pack(string, V0_name))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27226:16, D_a_t_a/binary>>};

pack(27226, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27226:16, D_a_t_a/binary>>};

pack(27227, cli, {}) ->
    {ok, <<2:32, 27227:16>>};

pack(27227, srv, {{V0_rid, V0_sid}, V0_is_online}) ->
    D_a_t_a = <<V0_rid:32, (protocol:pack(string, V0_sid))/binary, V0_is_online:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27227:16, D_a_t_a/binary>>};

pack(27228, cli, {}) ->
    {ok, <<2:32, 27228:16>>};

pack(27228, srv, {V0_arena_team_member}) ->
    D_a_t_a = <<(length(V0_arena_team_member)):16, (list_to_binary([<<V1_rid:32, (protocol:pack(string, V1_sid))/binary, (protocol:pack(string, V1_name))/binary, V1_lev:32, V1_power:32, V1_pos:32, V1_is_hide:8, V1_face_id:32, V1_avatar_bid:32, (length(V1_team_partner)):16, (list_to_binary([<<V2_pos:32, V2_bid:32, V2_lev:32, V2_star:16, V2_break_lev:16, V2_skin_id:32, (length(V2_ext)):16, (list_to_binary([<<V3_key:32, V3_val:32>> || {V3_key, V3_val} <- V2_ext]))/binary>> || #arena_team_partner{pos = V2_pos, bid = V2_bid, lev = V2_lev, star = V2_star, break_lev = V2_break_lev, skin_id = V2_skin_id, ext = V2_ext} <- V1_team_partner]))/binary, (length(V1_ext)):16, (list_to_binary([<<V2_extra_key:16, V2_extra_val:32>> || {V2_extra_key, V2_extra_val} <- V1_ext]))/binary, V1_face_update_time:32, (protocol:pack(string, V1_face_file))/binary>> || #arena_team_member{id = {V1_rid, V1_sid}, name = V1_name, lev = V1_lev, power = V1_power, pos = V1_pos, is_hide = V1_is_hide, face_id = V1_face_id, avatar_bid = V1_avatar_bid, team_partner = V1_team_partner, ext = V1_ext, face_update_time = V1_face_update_time, face_file = V1_face_file} <- V0_arena_team_member]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27228:16, D_a_t_a/binary>>};

pack(27229, cli, {V0_name}) ->
    D_a_t_a = <<(protocol:pack(string, V0_name))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27229:16, D_a_t_a/binary>>};

pack(27229, srv, {V0_arena_team_member}) ->
    D_a_t_a = <<(length(V0_arena_team_member)):16, (list_to_binary([<<V1_rid:32, (protocol:pack(string, V1_sid))/binary, (protocol:pack(string, V1_name))/binary, V1_lev:32, V1_power:32, V1_pos:32, V1_is_hide:8, V1_face_id:32, V1_avatar_bid:32, (length(V1_team_partner)):16, (list_to_binary([<<V2_pos:32, V2_bid:32, V2_lev:32, V2_star:16, V2_break_lev:16, V2_skin_id:32, (length(V2_ext)):16, (list_to_binary([<<V3_key:32, V3_val:32>> || {V3_key, V3_val} <- V2_ext]))/binary>> || #arena_team_partner{pos = V2_pos, bid = V2_bid, lev = V2_lev, star = V2_star, break_lev = V2_break_lev, skin_id = V2_skin_id, ext = V2_ext} <- V1_team_partner]))/binary, (length(V1_ext)):16, (list_to_binary([<<V2_extra_key:16, V2_extra_val:32>> || {V2_extra_key, V2_extra_val} <- V1_ext]))/binary, V1_face_update_time:32, (protocol:pack(string, V1_face_file))/binary>> || #arena_team_member{id = {V1_rid, V1_sid}, name = V1_name, lev = V1_lev, power = V1_power, pos = V1_pos, is_hide = V1_is_hide, face_id = V1_face_id, avatar_bid = V1_avatar_bid, team_partner = V1_team_partner, ext = V1_ext, face_update_time = V1_face_update_time, face_file = V1_face_file} <- V0_arena_team_member]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27229:16, D_a_t_a/binary>>};

pack(27240, cli, {}) ->
    {ok, <<2:32, 27240:16>>};

pack(27240, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27240:16, D_a_t_a/binary>>};

pack(27241, cli, {}) ->
    {ok, <<2:32, 27241:16>>};

pack(27241, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27241:16, D_a_t_a/binary>>};

pack(27242, cli, {V0_pos_info}) ->
    D_a_t_a = <<(length(V0_pos_info)):16, (list_to_binary([<<V1_rid:32, (protocol:pack(string, V1_sid))/binary, V1_pos:32, V1_is_hide:8>> || {V1_rid, V1_sid, V1_pos, V1_is_hide} <- V0_pos_info]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27242:16, D_a_t_a/binary>>};

pack(27242, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27242:16, D_a_t_a/binary>>};

pack(27243, cli, {}) ->
    {ok, <<2:32, 27243:16>>};

pack(27243, srv, {V0_arena_team_member}) ->
    D_a_t_a = <<(length(V0_arena_team_member)):16, (list_to_binary([<<V1_rid:32, (protocol:pack(string, V1_sid))/binary, (protocol:pack(string, V1_name))/binary, V1_lev:32, V1_power:32, V1_pos:32, V1_is_hide:8, V1_face_id:32, V1_avatar_bid:32, (length(V1_team_partner)):16, (list_to_binary([<<V2_pos:32, V2_bid:32, V2_lev:32, V2_star:16, V2_break_lev:16, V2_skin_id:32, (length(V2_ext)):16, (list_to_binary([<<V3_key:32, V3_val:32>> || {V3_key, V3_val} <- V2_ext]))/binary>> || #arena_team_partner{pos = V2_pos, bid = V2_bid, lev = V2_lev, star = V2_star, break_lev = V2_break_lev, skin_id = V2_skin_id, ext = V2_ext} <- V1_team_partner]))/binary, V1_formation_type:32, V1_hallows_id:32, V1_sprite_lev:16, (length(V1_sprites)):16, (list_to_binary([<<V2_pos:8, V2_item_bid:32>> || {V2_pos, V2_item_bid} <- V1_sprites]))/binary, (length(V1_ext)):16, (list_to_binary([<<V2_extra_key:16, V2_extra_val:32>> || {V2_extra_key, V2_extra_val} <- V1_ext]))/binary, V1_face_update_time:32, (protocol:pack(string, V1_face_file))/binary>> || #arena_team_member{id = {V1_rid, V1_sid}, name = V1_name, lev = V1_lev, power = V1_power, pos = V1_pos, is_hide = V1_is_hide, face_id = V1_face_id, avatar_bid = V1_avatar_bid, team_partner = V1_team_partner, formation_type = V1_formation_type, hallows_id = V1_hallows_id, sprite_lev = V1_sprite_lev, sprites = V1_sprites, ext = V1_ext, face_update_time = V1_face_update_time, face_file = V1_face_file} <- V0_arena_team_member]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27243:16, D_a_t_a/binary>>};

pack(27250, cli, {}) ->
    {ok, <<2:32, 27250:16>>};

pack(27250, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27250:16, D_a_t_a/binary>>};

pack(27251, cli, {}) ->
    {ok, <<2:32, 27251:16>>};

pack(27251, srv, {V0_rival_list}) ->
    D_a_t_a = <<(length(V0_rival_list)):16, (list_to_binary([<<V1_tid:32, (protocol:pack(string, V1_srv_id))/binary, V1_rid:32, (protocol:pack(string, V1_sid))/binary, (protocol:pack(string, V1_team_name))/binary, V1_team_power:32, V1_team_rank:32, V1_team_score:32, (length(V1_team_members)):16, (list_to_binary([<<V2_rid:32, (protocol:pack(string, V2_sid))/binary, (protocol:pack(string, V2_name))/binary, V2_lev:32, V2_power:32, V2_pos:32, V2_is_hide:8, V2_face_id:32, V2_avatar_bid:32, (length(V2_team_partner)):16, (list_to_binary([<<V3_pos:32, V3_bid:32, V3_lev:32, V3_star:16, V3_break_lev:16, V3_skin_id:32, (length(V3_ext)):16, (list_to_binary([<<V4_key:32, V4_val:32>> || {V4_key, V4_val} <- V3_ext]))/binary>> || #arena_team_partner{pos = V3_pos, bid = V3_bid, lev = V3_lev, star = V3_star, break_lev = V3_break_lev, skin_id = V3_skin_id, ext = V3_ext} <- V2_team_partner]))/binary, (length(V2_ext)):16, (list_to_binary([<<V3_extra_key:16, V3_extra_val:32>> || {V3_extra_key, V3_extra_val} <- V2_ext]))/binary, V2_face_update_time:32, (protocol:pack(string, V2_face_file))/binary>> || #arena_team_member{id = {V2_rid, V2_sid}, name = V2_name, lev = V2_lev, power = V2_power, pos = V2_pos, is_hide = V2_is_hide, face_id = V2_face_id, avatar_bid = V2_avatar_bid, team_partner = V2_team_partner, ext = V2_ext, face_update_time = V2_face_update_time, face_file = V2_face_file} <- V1_team_members]))/binary>> || #arena_team_rival{id = {V1_tid, V1_srv_id}, leader_id = {V1_rid, V1_sid}, team_name = V1_team_name, team_power = V1_team_power, team_rank = V1_team_rank, team_score = V1_team_score, team_members = V1_team_members} <- V0_rival_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27251:16, D_a_t_a/binary>>};

pack(27252, cli, {V0_tid, V0_srv_id, V0_is_auto}) ->
    D_a_t_a = <<V0_tid:32, (protocol:pack(string, V0_srv_id))/binary, V0_is_auto:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27252:16, D_a_t_a/binary>>};

pack(27252, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27252:16, D_a_t_a/binary>>};

pack(27253, cli, {}) ->
    {ok, <<2:32, 27253:16>>};

pack(27253, srv, {#arena_team_arge{result = V0_result, win_count = V0_win_count, lose_count = V0_lose_count, a_score = V0_a_score, a_new_score = V0_a_new_score, a_rank = V0_a_rank, a_new_rank = V0_a_new_rank, a_team_name = V0_a_team_name, a_team_members = V0_a_team_members, b_score = V0_b_score, b_new_score = V0_b_new_score, b_rank = V0_b_rank, b_new_rank = V0_b_new_rank, b_team_name = V0_b_team_name, b_team_members = V0_b_team_members, all_hurt_statistics = V0_all_hurt_statistics}}) ->
    D_a_t_a = <<V0_result:8, V0_win_count:32, V0_lose_count:32, V0_a_score:32/signed, V0_a_new_score:32/signed, V0_a_rank:32/signed, V0_a_new_rank:32/signed, (protocol:pack(string, V0_a_team_name))/binary, (length(V0_a_team_members)):16, (list_to_binary([<<V1_rid:32, (protocol:pack(string, V1_sid))/binary, (protocol:pack(string, V1_name))/binary, V1_lev:32, V1_power:32, V1_pos:32, V1_is_hide:8, V1_face_id:32, V1_avatar_bid:32, (length(V1_team_partner)):16, (list_to_binary([<<V2_pos:32, V2_bid:32, V2_lev:32, V2_star:16, V2_break_lev:16, V2_skin_id:32, (length(V2_ext)):16, (list_to_binary([<<V3_key:32, V3_val:32>> || {V3_key, V3_val} <- V2_ext]))/binary>> || #arena_team_partner{pos = V2_pos, bid = V2_bid, lev = V2_lev, star = V2_star, break_lev = V2_break_lev, skin_id = V2_skin_id, ext = V2_ext} <- V1_team_partner]))/binary, (length(V1_ext)):16, (list_to_binary([<<V2_extra_key:16, V2_extra_val:32>> || {V2_extra_key, V2_extra_val} <- V1_ext]))/binary, V1_face_update_time:32, (protocol:pack(string, V1_face_file))/binary>> || #arena_team_member{id = {V1_rid, V1_sid}, name = V1_name, lev = V1_lev, power = V1_power, pos = V1_pos, is_hide = V1_is_hide, face_id = V1_face_id, avatar_bid = V1_avatar_bid, team_partner = V1_team_partner, ext = V1_ext, face_update_time = V1_face_update_time, face_file = V1_face_file} <- V0_a_team_members]))/binary, V0_b_score:32/signed, V0_b_new_score:32/signed, V0_b_rank:32/signed, V0_b_new_rank:32/signed, (protocol:pack(string, V0_b_team_name))/binary, (length(V0_b_team_members)):16, (list_to_binary([<<V1_rid:32, (protocol:pack(string, V1_sid))/binary, (protocol:pack(string, V1_name))/binary, V1_lev:32, V1_power:32, V1_pos:32, V1_is_hide:8, V1_face_id:32, V1_avatar_bid:32, (length(V1_team_partner)):16, (list_to_binary([<<V2_pos:32, V2_bid:32, V2_lev:32, V2_star:16, V2_break_lev:16, V2_skin_id:32, (length(V2_ext)):16, (list_to_binary([<<V3_key:32, V3_val:32>> || {V3_key, V3_val} <- V2_ext]))/binary>> || #arena_team_partner{pos = V2_pos, bid = V2_bid, lev = V2_lev, star = V2_star, break_lev = V2_break_lev, skin_id = V2_skin_id, ext = V2_ext} <- V1_team_partner]))/binary, (length(V1_ext)):16, (list_to_binary([<<V2_extra_key:16, V2_extra_val:32>> || {V2_extra_key, V2_extra_val} <- V1_ext]))/binary, V1_face_update_time:32, (protocol:pack(string, V1_face_file))/binary>> || #arena_team_member{id = {V1_rid, V1_sid}, name = V1_name, lev = V1_lev, power = V1_power, pos = V1_pos, is_hide = V1_is_hide, face_id = V1_face_id, avatar_bid = V1_avatar_bid, team_partner = V1_team_partner, ext = V1_ext, face_update_time = V1_face_update_time, face_file = V1_face_file} <- V0_b_team_members]))/binary, (length(V0_all_hurt_statistics)):16, (list_to_binary([<<V1_type:8, V1_a_round:8, V1_b_round:8, (length(V1_hurt_statistics)):16, (list_to_binary([<<V2_type:8, (length(V2_partner_hurts)):16, (list_to_binary([<<V3_rid:32, (protocol:pack(string, V3_srvid))/binary, V3_id:32, V3_bid:32, V3_star:32, V3_lev:32, V3_camp_type:32, V3_dps:32, V3_cure:32, (length(V3_ext_data)):16, (list_to_binary([<<V4_key:32, V4_val:32>> || {V4_key, V4_val} <- V3_ext_data]))/binary, V3_be_hurt:32>> || #partner_hurt{master_id = {V3_rid, V3_srvid}, id = V3_id, bid = V3_bid, star = V3_star, lev = V3_lev, camp_type = V3_camp_type, dps = V3_dps, cure = V3_cure, ext_data = V3_ext_data, be_hurt = V3_be_hurt} <- V2_partner_hurts]))/binary>> || {V2_type, V2_partner_hurts} <- V1_hurt_statistics]))/binary>> || {V1_type, V1_a_round, V1_b_round, V1_hurt_statistics} <- V0_all_hurt_statistics]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27253:16, D_a_t_a/binary>>};

pack(27255, cli, {}) ->
    {ok, <<2:32, 27255:16>>};

pack(27255, srv, {V0_arena_team_log}) ->
    D_a_t_a = <<(length(V0_arena_team_log)):16, (list_to_binary([<<V1_id:32, V1_a_rid:32, (protocol:pack(string, V1_a_srv_id))/binary, (protocol:pack(string, V1_atk_name))/binary, V1_a_score:32, V1_a_new_score:32, V1_a_rank:32, V1_a_new_rank:32, V1_a_team_power:32, (length(V1_a_team_members)):16, (list_to_binary([<<V2_rid:32, (protocol:pack(string, V2_sid))/binary, (protocol:pack(string, V2_name))/binary, V2_lev:32, V2_power:32, V2_pos:32, V2_is_hide:8, V2_face_id:32, V2_avatar_bid:32, (length(V2_team_partner)):16, (list_to_binary([<<V3_pos:32, V3_bid:32, V3_lev:32, V3_star:16, V3_break_lev:16, V3_skin_id:32, (length(V3_ext)):16, (list_to_binary([<<V4_key:32, V4_val:32>> || {V4_key, V4_val} <- V3_ext]))/binary>> || #arena_team_partner{pos = V3_pos, bid = V3_bid, lev = V3_lev, star = V3_star, break_lev = V3_break_lev, skin_id = V3_skin_id, ext = V3_ext} <- V2_team_partner]))/binary, (length(V2_ext)):16, (list_to_binary([<<V3_extra_key:16, V3_extra_val:32>> || {V3_extra_key, V3_extra_val} <- V2_ext]))/binary, V2_face_update_time:32, (protocol:pack(string, V2_face_file))/binary>> || #arena_team_member{id = {V2_rid, V2_sid}, name = V2_name, lev = V2_lev, power = V2_power, pos = V2_pos, is_hide = V2_is_hide, face_id = V2_face_id, avatar_bid = V2_avatar_bid, team_partner = V2_team_partner, ext = V2_ext, face_update_time = V2_face_update_time, face_file = V2_face_file} <- V1_a_team_members]))/binary, V1_b_rid:32, (protocol:pack(string, V1_b_srv_id))/binary, V1_b_score:32/signed, V1_b_new_score:32/signed, V1_b_rank:32/signed, V1_b_new_rank:32/signed, (protocol:pack(string, V1_b_team_name))/binary, V1_b_team_power:32, (length(V1_b_team_members)):16, (list_to_binary([<<V2_rid:32, (protocol:pack(string, V2_sid))/binary, (protocol:pack(string, V2_name))/binary, V2_lev:32, V2_power:32, V2_pos:32, V2_is_hide:8, V2_face_id:32, V2_avatar_bid:32, (length(V2_team_partner)):16, (list_to_binary([<<V3_pos:32, V3_bid:32, V3_lev:32, V3_star:16, V3_break_lev:16, V3_skin_id:32, (length(V3_ext)):16, (list_to_binary([<<V4_key:32, V4_val:32>> || {V4_key, V4_val} <- V3_ext]))/binary>> || #arena_team_partner{pos = V3_pos, bid = V3_bid, lev = V3_lev, star = V3_star, break_lev = V3_break_lev, skin_id = V3_skin_id, ext = V3_ext} <- V2_team_partner]))/binary, (length(V2_ext)):16, (list_to_binary([<<V3_extra_key:16, V3_extra_val:32>> || {V3_extra_key, V3_extra_val} <- V2_ext]))/binary, V2_face_update_time:32, (protocol:pack(string, V2_face_file))/binary>> || #arena_team_member{id = {V2_rid, V2_sid}, name = V2_name, lev = V2_lev, power = V2_power, pos = V2_pos, is_hide = V2_is_hide, face_id = V2_face_id, avatar_bid = V2_avatar_bid, team_partner = V2_team_partner, ext = V2_ext, face_update_time = V2_face_update_time, face_file = V2_face_file} <- V1_b_team_members]))/binary, V1_ret:8, V1_win_count:8, V1_lose_count:8, V1_time:32>> || #arena_team_log{id = V1_id, atk_id = {V1_a_rid, V1_a_srv_id}, atk_name = V1_atk_name, a_score = V1_a_score, a_new_score = V1_a_new_score, a_rank = V1_a_rank, a_new_rank = V1_a_new_rank, a_team_power = V1_a_team_power, a_team_members = V1_a_team_members, b_team_id = {V1_b_rid, V1_b_srv_id}, b_score = V1_b_score, b_new_score = V1_b_new_score, b_rank = V1_b_rank, b_new_rank = V1_b_new_rank, b_team_name = V1_b_team_name, b_team_power = V1_b_team_power, b_team_members = V1_b_team_members, ret = V1_ret, win_count = V1_win_count, lose_count = V1_lose_count, time = V1_time} <- V0_arena_team_log]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27255:16, D_a_t_a/binary>>};

pack(27256, cli, {V0_id}) ->
    D_a_t_a = <<V0_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27256:16, D_a_t_a/binary>>};

pack(27256, srv, {V0_id, V0_arena_replay_infos}) ->
    D_a_t_a = <<V0_id:32, (length(V0_arena_replay_infos)):16, (list_to_binary([<<V1_order:8, V1_id:32, V1_round:8, V1_ret:8, V1_time:32, V1_rid:32, (protocol:pack(string, V1_srv_id))/binary, V1_a_power:32, V1_a_formation_type:32, V1_a_order:8, V1_a_end_hp:8, V1_b_rid:32, (protocol:pack(string, V1_b_srv_id))/binary, V1_b_power:32, V1_b_formation_type:32, V1_b_order:8, V1_b_end_hp:8, (length(V1_a_plist)):16, (list_to_binary([<<V2_pos:8, V2_bid:32, V2_lev:16, V2_star:8, V2_skin_id:32, (length(V2_ext)):16, (list_to_binary([<<V3_key:32, V3_val:32>> || {V3_key, V3_val} <- V2_ext]))/binary>> || #arena_team_replay_partner{pos = V2_pos, bid = V2_bid, lev = V2_lev, star = V2_star, skin_id = V2_skin_id, ext = V2_ext} <- V1_a_plist]))/binary, (length(V1_b_plist)):16, (list_to_binary([<<V2_pos:8, V2_bid:32, V2_lev:16, V2_star:8, V2_skin_id:32, (length(V2_ext)):16, (list_to_binary([<<V3_key:32, V3_val:32>> || {V3_key, V3_val} <- V2_ext]))/binary>> || #arena_team_replay_partner{pos = V2_pos, bid = V2_bid, lev = V2_lev, star = V2_star, skin_id = V2_skin_id, ext = V2_ext} <- V1_b_plist]))/binary, (length(V1_hurt_statistics)):16, (list_to_binary([<<V2_type:8, (length(V2_partner_hurts)):16, (list_to_binary([<<V3_rid:32, (protocol:pack(string, V3_srvid))/binary, V3_id:32, V3_bid:32, V3_star:32, V3_lev:32, V3_camp_type:32, V3_dps:32, V3_cure:32, (length(V3_ext_data)):16, (list_to_binary([<<V4_key:32, V4_val:32>> || {V4_key, V4_val} <- V3_ext_data]))/binary, V3_be_hurt:32>> || #partner_hurt{master_id = {V3_rid, V3_srvid}, id = V3_id, bid = V3_bid, star = V3_star, lev = V3_lev, camp_type = V3_camp_type, dps = V3_dps, cure = V3_cure, ext_data = V3_ext_data, be_hurt = V3_be_hurt} <- V2_partner_hurts]))/binary>> || {V2_type, V2_partner_hurts} <- V1_hurt_statistics]))/binary>> || {V1_order, #arena_team_replay_info{id = V1_id, round = V1_round, ret = V1_ret, time = V1_time, a_id = {V1_rid, V1_srv_id}, a_power = V1_a_power, a_formation_type = V1_a_formation_type, a_order = V1_a_order, a_end_hp = V1_a_end_hp, b_id = {V1_b_rid, V1_b_srv_id}, b_power = V1_b_power, b_formation_type = V1_b_formation_type, b_order = V1_b_order, b_end_hp = V1_b_end_hp, a_plist = V1_a_plist, b_plist = V1_b_plist}, V1_hurt_statistics} <- V0_arena_replay_infos]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27256:16, D_a_t_a/binary>>};

pack(Code, _Type, _Data) ->
    {error, {unknown_pack_command, Code}}.

%%----------------------------------------------------
%% @doc 解包命令
%%----------------------------------------------------
-spec unpack(srv | cli, non_neg_integer(), binary()) ->
    {ok, tuple()} | {error, {unknown_unpack_command, non_neg_integer()}}.

unpack(27200, srv, _B0) ->
    {ok, {}};

unpack(27200, cli, _B0) ->
    {V1_team_list, _B26} = protocol:array(_B0, fun(_B1) ->
        {V2_tid, _B2} = protocol:uint32(_B1),
        {V2_srv_id, _B3} = protocol:string(_B2),
        {V2_team_name, _B4} = protocol:string(_B3),
        {V2_team_power, _B5} = protocol:uint32(_B4),
        {V2_team_limit_power, _B6} = protocol:uint32(_B5),
        {V2_team_limit_lev, _B7} = protocol:uint32(_B6),
        {V2_team_is_check, _B8} = protocol:uint8(_B7),
        {V2_team_members, _B24} = protocol:array(_B8, fun(_B9) ->
            {V3_rid, _B10} = protocol:uint32(_B9),
            {V3_sid, _B11} = protocol:string(_B10),
            {V3_face_id, _B12} = protocol:uint32(_B11),
            {V3_avatar_bid, _B13} = protocol:uint32(_B12),
            {V3_lev, _B14} = protocol:uint32(_B13),
            {V3_pos, _B15} = protocol:uint16(_B14),
            {V3_ext, _B20} = protocol:array(_B15, fun(_B16) ->
                {V4_extra_key, _B17} = protocol:uint16(_B16),
                {V4_extra_val, _B18} = protocol:uint32(_B17),
                {{V4_extra_key, V4_extra_val}, _B18}
            end),
            {V3_face_update_time, _B21} = protocol:uint32(_B20),
            {V3_face_file, _B22} = protocol:string(_B21),
            {{V3_rid, V3_sid, V3_face_id, V3_avatar_bid, V3_lev, V3_pos, V3_ext, V3_face_update_time, V3_face_file}, _B22}
        end),
        {{V2_tid, V2_srv_id, V2_team_name, V2_team_power, V2_team_limit_power, V2_team_limit_lev, V2_team_is_check, V2_team_members}, _B24}
    end),
    {V1_do_join_list, _B31} = protocol:array(_B26, fun(_B27) ->
        {V2_tid, _B28} = protocol:uint32(_B27),
        {V2_srv_id, _B29} = protocol:string(_B28),
        {V2_tid, V2_srv_id, _B29}
    end),
    {ok, {V1_team_list, V1_do_join_list}};

unpack(27201, srv, _B0) ->
    {V1_name, _B1} = protocol:string(_B0),
    {V1_limit_lev, _B2} = protocol:uint16(_B1),
    {V1_limit_power, _B3} = protocol:uint32(_B2),
    {V1_is_check, _B4} = protocol:uint8(_B3),
    {ok, {V1_name, V1_limit_lev, V1_limit_power, V1_is_check}};

unpack(27201, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(27202, srv, _B0) ->
    {V1_tid, _B1} = protocol:uint32(_B0),
    {V1_srv_id, _B2} = protocol:string(_B1),
    {ok, {V1_tid, V1_srv_id}};

unpack(27202, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_tid, _B3} = protocol:uint32(_B2),
    {V1_srv_id, _B4} = protocol:string(_B3),
    {ok, {V1_code, V1_msg, V1_tid, V1_srv_id}};

unpack(27203, srv, _B0) ->
    {ok, {}};

unpack(27203, cli, _B0) ->
    {V1_arena_team_member, _B33} = protocol:array(_B0, fun(_B1) ->
        {V2_rid, _B2} = protocol:uint32(_B1),
        {V2_sid, _B3} = protocol:string(_B2),
        {V2_name, _B4} = protocol:string(_B3),
        {V2_lev, _B5} = protocol:uint32(_B4),
        {V2_power, _B6} = protocol:uint32(_B5),
        {V2_pos, _B7} = protocol:uint32(_B6),
        {V2_is_hide, _B8} = protocol:uint8(_B7),
        {V2_face_id, _B9} = protocol:uint32(_B8),
        {V2_avatar_bid, _B10} = protocol:uint32(_B9),
        {V2_team_partner, _B24} = protocol:array(_B10, fun(_B11) ->
            {V3_pos, _B12} = protocol:uint32(_B11),
            {V3_bid, _B13} = protocol:uint32(_B12),
            {V3_lev, _B14} = protocol:uint32(_B13),
            {V3_star, _B15} = protocol:uint16(_B14),
            {V3_break_lev, _B16} = protocol:uint16(_B15),
            {V3_skin_id, _B17} = protocol:uint32(_B16),
            {V3_ext, _B22} = protocol:array(_B17, fun(_B18) ->
                {V4_key, _B19} = protocol:uint32(_B18),
                {V4_val, _B20} = protocol:uint32(_B19),
                {{V4_key, V4_val}, _B20}
            end),
            {{V3_pos, V3_bid, V3_lev, V3_star, V3_break_lev, V3_skin_id, V3_ext}, _B22}
        end),
        {V2_ext, _B29} = protocol:array(_B24, fun(_B25) ->
            {V3_extra_key, _B26} = protocol:uint16(_B25),
            {V3_extra_val, _B27} = protocol:uint32(_B26),
            {{V3_extra_key, V3_extra_val}, _B27}
        end),
        {V2_face_update_time, _B30} = protocol:uint32(_B29),
        {V2_face_file, _B31} = protocol:string(_B30),
        {{V2_rid, V2_sid, V2_name, V2_lev, V2_power, V2_pos, V2_is_hide, V2_face_id, V2_avatar_bid, V2_team_partner, V2_ext, V2_face_update_time, V2_face_file}, _B31}
    end),
    {ok, {V1_arena_team_member}};

unpack(27204, srv, _B0) ->
    {V1_rid, _B1} = protocol:uint32(_B0),
    {V1_srv_id, _B2} = protocol:string(_B1),
    {V1_type, _B3} = protocol:uint8(_B2),
    {ok, {V1_rid, V1_srv_id, V1_type}};

unpack(27204, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_rid, _B3} = protocol:uint32(_B2),
    {V1_srv_id, _B4} = protocol:string(_B3),
    {ok, {V1_code, V1_msg, V1_rid, V1_srv_id}};

unpack(27205, srv, _B0) ->
    {V1_rid, _B1} = protocol:uint32(_B0),
    {V1_srv_id, _B2} = protocol:string(_B1),
    {ok, {V1_rid, V1_srv_id}};

unpack(27205, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_rid, _B3} = protocol:uint32(_B2),
    {V1_srv_id, _B4} = protocol:string(_B3),
    {ok, {V1_code, V1_msg, V1_rid, V1_srv_id}};

unpack(27206, srv, _B0) ->
    {ok, {}};

unpack(27206, cli, _B0) ->
    {V1_team_list, _B26} = protocol:array(_B0, fun(_B1) ->
        {V2_tid, _B2} = protocol:uint32(_B1),
        {V2_srv_id, _B3} = protocol:string(_B2),
        {V2_team_name, _B4} = protocol:string(_B3),
        {V2_team_power, _B5} = protocol:uint32(_B4),
        {V2_team_limit_power, _B6} = protocol:uint32(_B5),
        {V2_team_limit_lev, _B7} = protocol:uint32(_B6),
        {V2_team_is_check, _B8} = protocol:uint8(_B7),
        {V2_team_members, _B24} = protocol:array(_B8, fun(_B9) ->
            {V3_rid, _B10} = protocol:uint32(_B9),
            {V3_sid, _B11} = protocol:string(_B10),
            {V3_face_id, _B12} = protocol:uint32(_B11),
            {V3_avatar_bid, _B13} = protocol:uint32(_B12),
            {V3_lev, _B14} = protocol:uint32(_B13),
            {V3_pos, _B15} = protocol:uint16(_B14),
            {V3_ext, _B20} = protocol:array(_B15, fun(_B16) ->
                {V4_extra_key, _B17} = protocol:uint16(_B16),
                {V4_extra_val, _B18} = protocol:uint32(_B17),
                {{V4_extra_key, V4_extra_val}, _B18}
            end),
            {V3_face_update_time, _B21} = protocol:uint32(_B20),
            {V3_face_file, _B22} = protocol:string(_B21),
            {{V3_rid, V3_sid, V3_face_id, V3_avatar_bid, V3_lev, V3_pos, V3_ext, V3_face_update_time, V3_face_file}, _B22}
        end),
        {{V2_tid, V2_srv_id, V2_team_name, V2_team_power, V2_team_limit_power, V2_team_limit_lev, V2_team_is_check, V2_team_members}, _B24}
    end),
    {ok, {V1_team_list}};

unpack(27207, srv, _B0) ->
    {V1_tid, _B1} = protocol:uint32(_B0),
    {V1_srv_id, _B2} = protocol:string(_B1),
    {V1_type, _B3} = protocol:uint8(_B2),
    {ok, {V1_tid, V1_srv_id, V1_type}};

unpack(27207, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(27208, srv, _B0) ->
    {ok, {}};

unpack(27208, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(27210, srv, _B0) ->
    {V1_name, _B1} = protocol:string(_B0),
    {ok, {V1_name}};

unpack(27210, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_team_list, _B28} = protocol:array(_B2, fun(_B3) ->
        {V2_tid, _B4} = protocol:uint32(_B3),
        {V2_srv_id, _B5} = protocol:string(_B4),
        {V2_team_name, _B6} = protocol:string(_B5),
        {V2_team_power, _B7} = protocol:uint32(_B6),
        {V2_team_limit_power, _B8} = protocol:uint32(_B7),
        {V2_team_limit_lev, _B9} = protocol:uint32(_B8),
        {V2_team_is_check, _B10} = protocol:uint8(_B9),
        {V2_team_members, _B26} = protocol:array(_B10, fun(_B11) ->
            {V3_rid, _B12} = protocol:uint32(_B11),
            {V3_sid, _B13} = protocol:string(_B12),
            {V3_face_id, _B14} = protocol:uint32(_B13),
            {V3_avatar_bid, _B15} = protocol:uint32(_B14),
            {V3_lev, _B16} = protocol:uint32(_B15),
            {V3_pos, _B17} = protocol:uint16(_B16),
            {V3_ext, _B22} = protocol:array(_B17, fun(_B18) ->
                {V4_extra_key, _B19} = protocol:uint16(_B18),
                {V4_extra_val, _B20} = protocol:uint32(_B19),
                {{V4_extra_key, V4_extra_val}, _B20}
            end),
            {V3_face_update_time, _B23} = protocol:uint32(_B22),
            {V3_face_file, _B24} = protocol:string(_B23),
            {{V3_rid, V3_sid, V3_face_id, V3_avatar_bid, V3_lev, V3_pos, V3_ext, V3_face_update_time, V3_face_file}, _B24}
        end),
        {{V2_tid, V2_srv_id, V2_team_name, V2_team_power, V2_team_limit_power, V2_team_limit_lev, V2_team_is_check, V2_team_members}, _B26}
    end),
    {ok, {V1_code, V1_msg, V1_team_list}};

unpack(27211, srv, _B0) ->
    {ok, {}};

unpack(27211, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(27212, srv, _B0) ->
    {V1_rid, _B1} = protocol:uint32(_B0),
    {V1_srv_id, _B2} = protocol:string(_B1),
    {ok, {V1_rid, V1_srv_id}};

unpack(27212, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(27213, srv, _B0) ->
    {V1_rid, _B1} = protocol:uint32(_B0),
    {V1_srv_id, _B2} = protocol:string(_B1),
    {ok, {V1_rid, V1_srv_id}};

unpack(27213, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(27215, srv, _B0) ->
    {ok, {}};

unpack(27215, cli, _B0) ->
    {V1_point, _B5} = protocol:array(_B0, fun(_B1) ->
        {V2_type, _B2} = protocol:uint8(_B1),
        {V2_state, _B3} = protocol:uint8(_B2),
        {{V2_type, V2_state}, _B3}
    end),
    {ok, {V1_point}};

unpack(27216, srv, _B0) ->
    {V1_do_join_list, _B6} = protocol:array(_B0, fun(_B1) ->
        {V2_tid, _B2} = protocol:uint32(_B1),
        {V2_srv_id, _B3} = protocol:string(_B2),
        {V2_order, _B4} = protocol:uint16(_B3),
        {{V2_tid, V2_srv_id, V2_order}, _B4}
    end),
    {ok, {V1_do_join_list}};

unpack(27216, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_do_join_list, _B7} = protocol:array(_B2, fun(_B3) ->
        {V2_tid, _B4} = protocol:uint32(_B3),
        {V2_srv_id, _B5} = protocol:string(_B4),
        {V2_tid, V2_srv_id, _B5}
    end),
    {ok, {V1_code, V1_msg, V1_do_join_list}};

unpack(27220, srv, _B0) ->
    {ok, {}};

unpack(27220, cli, _B0) ->
    {V1_tid, _B1} = protocol:uint32(_B0),
    {V1_srv_id, _B2} = protocol:string(_B1),
    {V1_team_name, _B3} = protocol:string(_B2),
    {V1_team_power, _B4} = protocol:uint32(_B3),
    {V1_score, _B5} = protocol:uint32(_B4),
    {V1_team_members, _B21} = protocol:array(_B5, fun(_B6) ->
        {V2_rid, _B7} = protocol:uint32(_B6),
        {V2_sid, _B8} = protocol:string(_B7),
        {V2_face_id, _B9} = protocol:uint32(_B8),
        {V2_avatar_bid, _B10} = protocol:uint32(_B9),
        {V2_lev, _B11} = protocol:uint32(_B10),
        {V2_pos, _B12} = protocol:uint16(_B11),
        {V2_ext, _B17} = protocol:array(_B12, fun(_B13) ->
            {V3_extra_key, _B14} = protocol:uint16(_B13),
            {V3_extra_val, _B15} = protocol:uint32(_B14),
            {{V3_extra_key, V3_extra_val}, _B15}
        end),
        {V2_face_update_time, _B18} = protocol:uint32(_B17),
        {V2_face_file, _B19} = protocol:string(_B18),
        {{V2_rid, V2_sid, V2_face_id, V2_avatar_bid, V2_lev, V2_pos, V2_ext, V2_face_update_time, V2_face_file}, _B19}
    end),
    {V1_state, _B22} = protocol:uint8(_B21),
    {V1_end_time, _B23} = protocol:uint32(_B22),
    {V1_rank, _B24} = protocol:uint32(_B23),
    {V1_count, _B25} = protocol:uint32(_B24),
    {V1_do_count, _B26} = protocol:uint32(_B25),
    {V1_add_time, _B27} = protocol:uint32(_B26),
    {V1_award_list, _B32} = protocol:array(_B27, fun(_B28) ->
        {V2_award_id, _B29} = protocol:uint32(_B28),
        {V2_status, _B30} = protocol:uint8(_B29),
        {{V2_award_id, V2_status}, _B30}
    end),
    {V1_is_sign, _B33} = protocol:uint8(_B32),
    {ok, {V1_tid, V1_srv_id, V1_team_name, V1_team_power, V1_score, V1_team_members, V1_state, V1_end_time, V1_rank, V1_count, V1_do_count, V1_add_time, V1_award_list, V1_is_sign}};

unpack(27221, srv, _B0) ->
    {ok, {}};

unpack(27221, cli, _B0) ->
    {V1_tid, _B1} = protocol:uint32(_B0),
    {V1_srv_id, _B2} = protocol:string(_B1),
    {V1_rid, _B3} = protocol:uint32(_B2),
    {V1_sid, _B4} = protocol:string(_B3),
    {V1_team_name, _B5} = protocol:string(_B4),
    {V1_team_power, _B6} = protocol:uint32(_B5),
    {V1_team_limit_power, _B7} = protocol:uint32(_B6),
    {V1_team_limit_lev, _B8} = protocol:uint32(_B7),
    {V1_team_is_check, _B9} = protocol:uint8(_B8),
    {V1_arena_team_member, _B42} = protocol:array(_B9, fun(_B10) ->
        {V2_rid, _B11} = protocol:uint32(_B10),
        {V2_sid, _B12} = protocol:string(_B11),
        {V2_name, _B13} = protocol:string(_B12),
        {V2_lev, _B14} = protocol:uint32(_B13),
        {V2_power, _B15} = protocol:uint32(_B14),
        {V2_pos, _B16} = protocol:uint32(_B15),
        {V2_is_hide, _B17} = protocol:uint8(_B16),
        {V2_face_id, _B18} = protocol:uint32(_B17),
        {V2_avatar_bid, _B19} = protocol:uint32(_B18),
        {V2_team_partner, _B33} = protocol:array(_B19, fun(_B20) ->
            {V3_pos, _B21} = protocol:uint32(_B20),
            {V3_bid, _B22} = protocol:uint32(_B21),
            {V3_lev, _B23} = protocol:uint32(_B22),
            {V3_star, _B24} = protocol:uint16(_B23),
            {V3_break_lev, _B25} = protocol:uint16(_B24),
            {V3_skin_id, _B26} = protocol:uint32(_B25),
            {V3_ext, _B31} = protocol:array(_B26, fun(_B27) ->
                {V4_key, _B28} = protocol:uint32(_B27),
                {V4_val, _B29} = protocol:uint32(_B28),
                {{V4_key, V4_val}, _B29}
            end),
            {{V3_pos, V3_bid, V3_lev, V3_star, V3_break_lev, V3_skin_id, V3_ext}, _B31}
        end),
        {V2_ext, _B38} = protocol:array(_B33, fun(_B34) ->
            {V3_extra_key, _B35} = protocol:uint16(_B34),
            {V3_extra_val, _B36} = protocol:uint32(_B35),
            {{V3_extra_key, V3_extra_val}, _B36}
        end),
        {V2_face_update_time, _B39} = protocol:uint32(_B38),
        {V2_face_file, _B40} = protocol:string(_B39),
        {{V2_rid, V2_sid, V2_name, V2_lev, V2_power, V2_pos, V2_is_hide, V2_face_id, V2_avatar_bid, V2_team_partner, V2_ext, V2_face_update_time, V2_face_file}, _B40}
    end),
    {V1_is_sign, _B43} = protocol:uint8(_B42),
    {ok, {V1_tid, V1_srv_id, V1_rid, V1_sid, V1_team_name, V1_team_power, V1_team_limit_power, V1_team_limit_lev, V1_team_is_check, V1_arena_team_member, V1_is_sign}};

unpack(27222, srv, _B0) ->
    {ok, {}};

unpack(27222, cli, _B0) ->
    {V1_type, _B1} = protocol:uint16(_B0),
    {ok, {V1_type}};

unpack(27223, srv, _B0) ->
    {V1_start_rank, _B1} = protocol:uint16(_B0),
    {V1_end_rank, _B2} = protocol:uint16(_B1),
    {ok, {V1_start_rank, V1_end_rank}};

unpack(27223, cli, _B0) ->
    {V1_my_score, _B1} = protocol:uint32(_B0),
    {V1_my_rank, _B2} = protocol:uint32(_B1),
    {V1_ranks, _B26} = protocol:array(_B2, fun(_B3) ->
        {V2_team_name, _B4} = protocol:string(_B3),
        {V2_team_power, _B5} = protocol:uint32(_B4),
        {V2_score, _B6} = protocol:uint32(_B5),
        {V2_rank, _B7} = protocol:uint32(_B6),
        {V2_team_members, _B24} = protocol:array(_B7, fun(_B8) ->
            {V3_rid, _B9} = protocol:uint32(_B8),
            {V3_sid, _B10} = protocol:string(_B9),
            {V3_name, _B11} = protocol:string(_B10),
            {V3_face_id, _B12} = protocol:uint32(_B11),
            {V3_avatar_bid, _B13} = protocol:uint32(_B12),
            {V3_lev, _B14} = protocol:uint32(_B13),
            {V3_pos, _B15} = protocol:uint16(_B14),
            {V3_ext, _B20} = protocol:array(_B15, fun(_B16) ->
                {V4_extra_key, _B17} = protocol:uint16(_B16),
                {V4_extra_val, _B18} = protocol:uint32(_B17),
                {{V4_extra_key, V4_extra_val}, _B18}
            end),
            {V3_face_update_time, _B21} = protocol:uint32(_B20),
            {V3_face_file, _B22} = protocol:string(_B21),
            {{V3_rid, V3_sid, V3_name, V3_face_id, V3_avatar_bid, V3_lev, V3_pos, V3_ext, V3_face_update_time, V3_face_file}, _B22}
        end),
        {{V2_team_name, V2_team_power, V2_score, V2_rank, V2_team_members}, _B24}
    end),
    {ok, {V1_my_score, V1_my_rank, V1_ranks}};

unpack(27224, srv, _B0) ->
    {V1_id, _B1} = protocol:uint32(_B0),
    {ok, {V1_id}};

unpack(27224, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_id, _B3} = protocol:uint32(_B2),
    {ok, {V1_code, V1_msg, V1_id}};

unpack(27225, srv, _B0) ->
    {V1_limit_lev, _B1} = protocol:uint16(_B0),
    {V1_limit_power, _B2} = protocol:uint32(_B1),
    {V1_is_check, _B3} = protocol:uint8(_B2),
    {ok, {V1_limit_lev, V1_limit_power, V1_is_check}};

unpack(27225, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(27226, srv, _B0) ->
    {V1_name, _B1} = protocol:string(_B0),
    {ok, {V1_name}};

unpack(27226, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(27227, srv, _B0) ->
    {ok, {}};

unpack(27227, cli, _B0) ->
    {V1_rid, _B1} = protocol:uint32(_B0),
    {V1_sid, _B2} = protocol:string(_B1),
    {V1_is_online, _B3} = protocol:uint8(_B2),
    {ok, {V1_rid, V1_sid, V1_is_online}};

unpack(27228, srv, _B0) ->
    {ok, {}};

unpack(27228, cli, _B0) ->
    {V1_arena_team_member, _B33} = protocol:array(_B0, fun(_B1) ->
        {V2_rid, _B2} = protocol:uint32(_B1),
        {V2_sid, _B3} = protocol:string(_B2),
        {V2_name, _B4} = protocol:string(_B3),
        {V2_lev, _B5} = protocol:uint32(_B4),
        {V2_power, _B6} = protocol:uint32(_B5),
        {V2_pos, _B7} = protocol:uint32(_B6),
        {V2_is_hide, _B8} = protocol:uint8(_B7),
        {V2_face_id, _B9} = protocol:uint32(_B8),
        {V2_avatar_bid, _B10} = protocol:uint32(_B9),
        {V2_team_partner, _B24} = protocol:array(_B10, fun(_B11) ->
            {V3_pos, _B12} = protocol:uint32(_B11),
            {V3_bid, _B13} = protocol:uint32(_B12),
            {V3_lev, _B14} = protocol:uint32(_B13),
            {V3_star, _B15} = protocol:uint16(_B14),
            {V3_break_lev, _B16} = protocol:uint16(_B15),
            {V3_skin_id, _B17} = protocol:uint32(_B16),
            {V3_ext, _B22} = protocol:array(_B17, fun(_B18) ->
                {V4_key, _B19} = protocol:uint32(_B18),
                {V4_val, _B20} = protocol:uint32(_B19),
                {{V4_key, V4_val}, _B20}
            end),
            {{V3_pos, V3_bid, V3_lev, V3_star, V3_break_lev, V3_skin_id, V3_ext}, _B22}
        end),
        {V2_ext, _B29} = protocol:array(_B24, fun(_B25) ->
            {V3_extra_key, _B26} = protocol:uint16(_B25),
            {V3_extra_val, _B27} = protocol:uint32(_B26),
            {{V3_extra_key, V3_extra_val}, _B27}
        end),
        {V2_face_update_time, _B30} = protocol:uint32(_B29),
        {V2_face_file, _B31} = protocol:string(_B30),
        {{V2_rid, V2_sid, V2_name, V2_lev, V2_power, V2_pos, V2_is_hide, V2_face_id, V2_avatar_bid, V2_team_partner, V2_ext, V2_face_update_time, V2_face_file}, _B31}
    end),
    {ok, {V1_arena_team_member}};

unpack(27229, srv, _B0) ->
    {V1_name, _B1} = protocol:string(_B0),
    {ok, {V1_name}};

unpack(27229, cli, _B0) ->
    {V1_arena_team_member, _B33} = protocol:array(_B0, fun(_B1) ->
        {V2_rid, _B2} = protocol:uint32(_B1),
        {V2_sid, _B3} = protocol:string(_B2),
        {V2_name, _B4} = protocol:string(_B3),
        {V2_lev, _B5} = protocol:uint32(_B4),
        {V2_power, _B6} = protocol:uint32(_B5),
        {V2_pos, _B7} = protocol:uint32(_B6),
        {V2_is_hide, _B8} = protocol:uint8(_B7),
        {V2_face_id, _B9} = protocol:uint32(_B8),
        {V2_avatar_bid, _B10} = protocol:uint32(_B9),
        {V2_team_partner, _B24} = protocol:array(_B10, fun(_B11) ->
            {V3_pos, _B12} = protocol:uint32(_B11),
            {V3_bid, _B13} = protocol:uint32(_B12),
            {V3_lev, _B14} = protocol:uint32(_B13),
            {V3_star, _B15} = protocol:uint16(_B14),
            {V3_break_lev, _B16} = protocol:uint16(_B15),
            {V3_skin_id, _B17} = protocol:uint32(_B16),
            {V3_ext, _B22} = protocol:array(_B17, fun(_B18) ->
                {V4_key, _B19} = protocol:uint32(_B18),
                {V4_val, _B20} = protocol:uint32(_B19),
                {{V4_key, V4_val}, _B20}
            end),
            {{V3_pos, V3_bid, V3_lev, V3_star, V3_break_lev, V3_skin_id, V3_ext}, _B22}
        end),
        {V2_ext, _B29} = protocol:array(_B24, fun(_B25) ->
            {V3_extra_key, _B26} = protocol:uint16(_B25),
            {V3_extra_val, _B27} = protocol:uint32(_B26),
            {{V3_extra_key, V3_extra_val}, _B27}
        end),
        {V2_face_update_time, _B30} = protocol:uint32(_B29),
        {V2_face_file, _B31} = protocol:string(_B30),
        {{V2_rid, V2_sid, V2_name, V2_lev, V2_power, V2_pos, V2_is_hide, V2_face_id, V2_avatar_bid, V2_team_partner, V2_ext, V2_face_update_time, V2_face_file}, _B31}
    end),
    {ok, {V1_arena_team_member}};

unpack(27240, srv, _B0) ->
    {ok, {}};

unpack(27240, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(27241, srv, _B0) ->
    {ok, {}};

unpack(27241, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(27242, srv, _B0) ->
    {V1_pos_info, _B7} = protocol:array(_B0, fun(_B1) ->
        {V2_rid, _B2} = protocol:uint32(_B1),
        {V2_sid, _B3} = protocol:string(_B2),
        {V2_pos, _B4} = protocol:uint32(_B3),
        {V2_is_hide, _B5} = protocol:uint8(_B4),
        {{V2_rid, V2_sid, V2_pos, V2_is_hide}, _B5}
    end),
    {ok, {V1_pos_info}};

unpack(27242, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(27243, srv, _B0) ->
    {ok, {}};

unpack(27243, cli, _B0) ->
    {V1_arena_team_member, _B41} = protocol:array(_B0, fun(_B1) ->
        {V2_rid, _B2} = protocol:uint32(_B1),
        {V2_sid, _B3} = protocol:string(_B2),
        {V2_name, _B4} = protocol:string(_B3),
        {V2_lev, _B5} = protocol:uint32(_B4),
        {V2_power, _B6} = protocol:uint32(_B5),
        {V2_pos, _B7} = protocol:uint32(_B6),
        {V2_is_hide, _B8} = protocol:uint8(_B7),
        {V2_face_id, _B9} = protocol:uint32(_B8),
        {V2_avatar_bid, _B10} = protocol:uint32(_B9),
        {V2_team_partner, _B24} = protocol:array(_B10, fun(_B11) ->
            {V3_pos, _B12} = protocol:uint32(_B11),
            {V3_bid, _B13} = protocol:uint32(_B12),
            {V3_lev, _B14} = protocol:uint32(_B13),
            {V3_star, _B15} = protocol:uint16(_B14),
            {V3_break_lev, _B16} = protocol:uint16(_B15),
            {V3_skin_id, _B17} = protocol:uint32(_B16),
            {V3_ext, _B22} = protocol:array(_B17, fun(_B18) ->
                {V4_key, _B19} = protocol:uint32(_B18),
                {V4_val, _B20} = protocol:uint32(_B19),
                {{V4_key, V4_val}, _B20}
            end),
            {{V3_pos, V3_bid, V3_lev, V3_star, V3_break_lev, V3_skin_id, V3_ext}, _B22}
        end),
        {V2_formation_type, _B25} = protocol:uint32(_B24),
        {V2_hallows_id, _B26} = protocol:uint32(_B25),
        {V2_sprite_lev, _B27} = protocol:uint16(_B26),
        {V2_sprites, _B32} = protocol:array(_B27, fun(_B28) ->
            {V3_pos, _B29} = protocol:uint8(_B28),
            {V3_item_bid, _B30} = protocol:uint32(_B29),
            {{V3_pos, V3_item_bid}, _B30}
        end),
        {V2_ext, _B37} = protocol:array(_B32, fun(_B33) ->
            {V3_extra_key, _B34} = protocol:uint16(_B33),
            {V3_extra_val, _B35} = protocol:uint32(_B34),
            {{V3_extra_key, V3_extra_val}, _B35}
        end),
        {V2_face_update_time, _B38} = protocol:uint32(_B37),
        {V2_face_file, _B39} = protocol:string(_B38),
        {{V2_rid, V2_sid, V2_name, V2_lev, V2_power, V2_pos, V2_is_hide, V2_face_id, V2_avatar_bid, V2_team_partner, V2_formation_type, V2_hallows_id, V2_sprite_lev, V2_sprites, V2_ext, V2_face_update_time, V2_face_file}, _B39}
    end),
    {ok, {V1_arena_team_member}};

unpack(27250, srv, _B0) ->
    {ok, {}};

unpack(27250, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(27251, srv, _B0) ->
    {ok, {}};

unpack(27251, cli, _B0) ->
    {V1_rival_list, _B44} = protocol:array(_B0, fun(_B1) ->
        {V2_tid, _B2} = protocol:uint32(_B1),
        {V2_srv_id, _B3} = protocol:string(_B2),
        {V2_rid, _B4} = protocol:uint32(_B3),
        {V2_sid, _B5} = protocol:string(_B4),
        {V2_team_name, _B6} = protocol:string(_B5),
        {V2_team_power, _B7} = protocol:uint32(_B6),
        {V2_team_rank, _B8} = protocol:uint32(_B7),
        {V2_team_score, _B9} = protocol:uint32(_B8),
        {V2_team_members, _B42} = protocol:array(_B9, fun(_B10) ->
            {V3_rid, _B11} = protocol:uint32(_B10),
            {V3_sid, _B12} = protocol:string(_B11),
            {V3_name, _B13} = protocol:string(_B12),
            {V3_lev, _B14} = protocol:uint32(_B13),
            {V3_power, _B15} = protocol:uint32(_B14),
            {V3_pos, _B16} = protocol:uint32(_B15),
            {V3_is_hide, _B17} = protocol:uint8(_B16),
            {V3_face_id, _B18} = protocol:uint32(_B17),
            {V3_avatar_bid, _B19} = protocol:uint32(_B18),
            {V3_team_partner, _B33} = protocol:array(_B19, fun(_B20) ->
                {V4_pos, _B21} = protocol:uint32(_B20),
                {V4_bid, _B22} = protocol:uint32(_B21),
                {V4_lev, _B23} = protocol:uint32(_B22),
                {V4_star, _B24} = protocol:uint16(_B23),
                {V4_break_lev, _B25} = protocol:uint16(_B24),
                {V4_skin_id, _B26} = protocol:uint32(_B25),
                {V4_ext, _B31} = protocol:array(_B26, fun(_B27) ->
                    {V5_key, _B28} = protocol:uint32(_B27),
                    {V5_val, _B29} = protocol:uint32(_B28),
                    {{V5_key, V5_val}, _B29}
                end),
                {{V4_pos, V4_bid, V4_lev, V4_star, V4_break_lev, V4_skin_id, V4_ext}, _B31}
            end),
            {V3_ext, _B38} = protocol:array(_B33, fun(_B34) ->
                {V4_extra_key, _B35} = protocol:uint16(_B34),
                {V4_extra_val, _B36} = protocol:uint32(_B35),
                {{V4_extra_key, V4_extra_val}, _B36}
            end),
            {V3_face_update_time, _B39} = protocol:uint32(_B38),
            {V3_face_file, _B40} = protocol:string(_B39),
            {{V3_rid, V3_sid, V3_name, V3_lev, V3_power, V3_pos, V3_is_hide, V3_face_id, V3_avatar_bid, V3_team_partner, V3_ext, V3_face_update_time, V3_face_file}, _B40}
        end),
        {{V2_tid, V2_srv_id, V2_rid, V2_sid, V2_team_name, V2_team_power, V2_team_rank, V2_team_score, V2_team_members}, _B42}
    end),
    {ok, {V1_rival_list}};

unpack(27252, srv, _B0) ->
    {V1_tid, _B1} = protocol:uint32(_B0),
    {V1_srv_id, _B2} = protocol:string(_B1),
    {V1_is_auto, _B3} = protocol:uint8(_B2),
    {ok, {V1_tid, V1_srv_id, V1_is_auto}};

unpack(27252, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(27253, srv, _B0) ->
    {ok, {}};

unpack(27253, cli, _B0) ->
    {V1_result, _B1} = protocol:uint8(_B0),
    {V1_win_count, _B2} = protocol:uint32(_B1),
    {V1_lose_count, _B3} = protocol:uint32(_B2),
    {V1_a_score, _B4} = protocol:int32(_B3),
    {V1_a_new_score, _B5} = protocol:int32(_B4),
    {V1_a_rank, _B6} = protocol:int32(_B5),
    {V1_a_new_rank, _B7} = protocol:int32(_B6),
    {V1_a_team_name, _B8} = protocol:string(_B7),
    {V1_a_team_members, _B41} = protocol:array(_B8, fun(_B9) ->
        {V2_rid, _B10} = protocol:uint32(_B9),
        {V2_sid, _B11} = protocol:string(_B10),
        {V2_name, _B12} = protocol:string(_B11),
        {V2_lev, _B13} = protocol:uint32(_B12),
        {V2_power, _B14} = protocol:uint32(_B13),
        {V2_pos, _B15} = protocol:uint32(_B14),
        {V2_is_hide, _B16} = protocol:uint8(_B15),
        {V2_face_id, _B17} = protocol:uint32(_B16),
        {V2_avatar_bid, _B18} = protocol:uint32(_B17),
        {V2_team_partner, _B32} = protocol:array(_B18, fun(_B19) ->
            {V3_pos, _B20} = protocol:uint32(_B19),
            {V3_bid, _B21} = protocol:uint32(_B20),
            {V3_lev, _B22} = protocol:uint32(_B21),
            {V3_star, _B23} = protocol:uint16(_B22),
            {V3_break_lev, _B24} = protocol:uint16(_B23),
            {V3_skin_id, _B25} = protocol:uint32(_B24),
            {V3_ext, _B30} = protocol:array(_B25, fun(_B26) ->
                {V4_key, _B27} = protocol:uint32(_B26),
                {V4_val, _B28} = protocol:uint32(_B27),
                {{V4_key, V4_val}, _B28}
            end),
            {{V3_pos, V3_bid, V3_lev, V3_star, V3_break_lev, V3_skin_id, V3_ext}, _B30}
        end),
        {V2_ext, _B37} = protocol:array(_B32, fun(_B33) ->
            {V3_extra_key, _B34} = protocol:uint16(_B33),
            {V3_extra_val, _B35} = protocol:uint32(_B34),
            {{V3_extra_key, V3_extra_val}, _B35}
        end),
        {V2_face_update_time, _B38} = protocol:uint32(_B37),
        {V2_face_file, _B39} = protocol:string(_B38),
        {{V2_rid, V2_sid, V2_name, V2_lev, V2_power, V2_pos, V2_is_hide, V2_face_id, V2_avatar_bid, V2_team_partner, V2_ext, V2_face_update_time, V2_face_file}, _B39}
    end),
    {V1_b_score, _B42} = protocol:int32(_B41),
    {V1_b_new_score, _B43} = protocol:int32(_B42),
    {V1_b_rank, _B44} = protocol:int32(_B43),
    {V1_b_new_rank, _B45} = protocol:int32(_B44),
    {V1_b_team_name, _B46} = protocol:string(_B45),
    {V1_b_team_members, _B79} = protocol:array(_B46, fun(_B47) ->
        {V2_rid, _B48} = protocol:uint32(_B47),
        {V2_sid, _B49} = protocol:string(_B48),
        {V2_name, _B50} = protocol:string(_B49),
        {V2_lev, _B51} = protocol:uint32(_B50),
        {V2_power, _B52} = protocol:uint32(_B51),
        {V2_pos, _B53} = protocol:uint32(_B52),
        {V2_is_hide, _B54} = protocol:uint8(_B53),
        {V2_face_id, _B55} = protocol:uint32(_B54),
        {V2_avatar_bid, _B56} = protocol:uint32(_B55),
        {V2_team_partner, _B70} = protocol:array(_B56, fun(_B57) ->
            {V3_pos, _B58} = protocol:uint32(_B57),
            {V3_bid, _B59} = protocol:uint32(_B58),
            {V3_lev, _B60} = protocol:uint32(_B59),
            {V3_star, _B61} = protocol:uint16(_B60),
            {V3_break_lev, _B62} = protocol:uint16(_B61),
            {V3_skin_id, _B63} = protocol:uint32(_B62),
            {V3_ext, _B68} = protocol:array(_B63, fun(_B64) ->
                {V4_key, _B65} = protocol:uint32(_B64),
                {V4_val, _B66} = protocol:uint32(_B65),
                {{V4_key, V4_val}, _B66}
            end),
            {{V3_pos, V3_bid, V3_lev, V3_star, V3_break_lev, V3_skin_id, V3_ext}, _B68}
        end),
        {V2_ext, _B75} = protocol:array(_B70, fun(_B71) ->
            {V3_extra_key, _B72} = protocol:uint16(_B71),
            {V3_extra_val, _B73} = protocol:uint32(_B72),
            {{V3_extra_key, V3_extra_val}, _B73}
        end),
        {V2_face_update_time, _B76} = protocol:uint32(_B75),
        {V2_face_file, _B77} = protocol:string(_B76),
        {{V2_rid, V2_sid, V2_name, V2_lev, V2_power, V2_pos, V2_is_hide, V2_face_id, V2_avatar_bid, V2_team_partner, V2_ext, V2_face_update_time, V2_face_file}, _B77}
    end),
    {V1_all_hurt_statistics, _B107} = protocol:array(_B79, fun(_B80) ->
        {V2_type, _B81} = protocol:uint8(_B80),
        {V2_a_round, _B82} = protocol:uint8(_B81),
        {V2_b_round, _B83} = protocol:uint8(_B82),
        {V2_hurt_statistics, _B105} = protocol:array(_B83, fun(_B84) ->
            {V3_type, _B85} = protocol:uint8(_B84),
            {V3_partner_hurts, _B103} = protocol:array(_B85, fun(_B86) ->
                {V4_rid, _B87} = protocol:uint32(_B86),
                {V4_srvid, _B88} = protocol:string(_B87),
                {V4_id, _B89} = protocol:uint32(_B88),
                {V4_bid, _B90} = protocol:uint32(_B89),
                {V4_star, _B91} = protocol:uint32(_B90),
                {V4_lev, _B92} = protocol:uint32(_B91),
                {V4_camp_type, _B93} = protocol:uint32(_B92),
                {V4_dps, _B94} = protocol:uint32(_B93),
                {V4_cure, _B95} = protocol:uint32(_B94),
                {V4_ext_data, _B100} = protocol:array(_B95, fun(_B96) ->
                    {V5_key, _B97} = protocol:uint32(_B96),
                    {V5_val, _B98} = protocol:uint32(_B97),
                    {{V5_key, V5_val}, _B98}
                end),
                {V4_be_hurt, _B101} = protocol:uint32(_B100),
                {{V4_rid, V4_srvid, V4_id, V4_bid, V4_star, V4_lev, V4_camp_type, V4_dps, V4_cure, V4_ext_data, V4_be_hurt}, _B101}
            end),
            {{V3_type, V3_partner_hurts}, _B103}
        end),
        {{V2_type, V2_a_round, V2_b_round, V2_hurt_statistics}, _B105}
    end),
    {ok, {V1_result, V1_win_count, V1_lose_count, V1_a_score, V1_a_new_score, V1_a_rank, V1_a_new_rank, V1_a_team_name, V1_a_team_members, V1_b_score, V1_b_new_score, V1_b_rank, V1_b_new_rank, V1_b_team_name, V1_b_team_members, V1_all_hurt_statistics}};

unpack(27255, srv, _B0) ->
    {ok, {}};

unpack(27255, cli, _B0) ->
    {V1_arena_team_log, _B90} = protocol:array(_B0, fun(_B1) ->
        {V2_id, _B2} = protocol:uint32(_B1),
        {V2_a_rid, _B3} = protocol:uint32(_B2),
        {V2_a_srv_id, _B4} = protocol:string(_B3),
        {V2_atk_name, _B5} = protocol:string(_B4),
        {V2_a_score, _B6} = protocol:uint32(_B5),
        {V2_a_new_score, _B7} = protocol:uint32(_B6),
        {V2_a_rank, _B8} = protocol:uint32(_B7),
        {V2_a_new_rank, _B9} = protocol:uint32(_B8),
        {V2_a_team_power, _B10} = protocol:uint32(_B9),
        {V2_a_team_members, _B43} = protocol:array(_B10, fun(_B11) ->
            {V3_rid, _B12} = protocol:uint32(_B11),
            {V3_sid, _B13} = protocol:string(_B12),
            {V3_name, _B14} = protocol:string(_B13),
            {V3_lev, _B15} = protocol:uint32(_B14),
            {V3_power, _B16} = protocol:uint32(_B15),
            {V3_pos, _B17} = protocol:uint32(_B16),
            {V3_is_hide, _B18} = protocol:uint8(_B17),
            {V3_face_id, _B19} = protocol:uint32(_B18),
            {V3_avatar_bid, _B20} = protocol:uint32(_B19),
            {V3_team_partner, _B34} = protocol:array(_B20, fun(_B21) ->
                {V4_pos, _B22} = protocol:uint32(_B21),
                {V4_bid, _B23} = protocol:uint32(_B22),
                {V4_lev, _B24} = protocol:uint32(_B23),
                {V4_star, _B25} = protocol:uint16(_B24),
                {V4_break_lev, _B26} = protocol:uint16(_B25),
                {V4_skin_id, _B27} = protocol:uint32(_B26),
                {V4_ext, _B32} = protocol:array(_B27, fun(_B28) ->
                    {V5_key, _B29} = protocol:uint32(_B28),
                    {V5_val, _B30} = protocol:uint32(_B29),
                    {{V5_key, V5_val}, _B30}
                end),
                {{V4_pos, V4_bid, V4_lev, V4_star, V4_break_lev, V4_skin_id, V4_ext}, _B32}
            end),
            {V3_ext, _B39} = protocol:array(_B34, fun(_B35) ->
                {V4_extra_key, _B36} = protocol:uint16(_B35),
                {V4_extra_val, _B37} = protocol:uint32(_B36),
                {{V4_extra_key, V4_extra_val}, _B37}
            end),
            {V3_face_update_time, _B40} = protocol:uint32(_B39),
            {V3_face_file, _B41} = protocol:string(_B40),
            {{V3_rid, V3_sid, V3_name, V3_lev, V3_power, V3_pos, V3_is_hide, V3_face_id, V3_avatar_bid, V3_team_partner, V3_ext, V3_face_update_time, V3_face_file}, _B41}
        end),
        {V2_b_rid, _B44} = protocol:uint32(_B43),
        {V2_b_srv_id, _B45} = protocol:string(_B44),
        {V2_b_score, _B46} = protocol:int32(_B45),
        {V2_b_new_score, _B47} = protocol:int32(_B46),
        {V2_b_rank, _B48} = protocol:int32(_B47),
        {V2_b_new_rank, _B49} = protocol:int32(_B48),
        {V2_b_team_name, _B50} = protocol:string(_B49),
        {V2_b_team_power, _B51} = protocol:uint32(_B50),
        {V2_b_team_members, _B84} = protocol:array(_B51, fun(_B52) ->
            {V3_rid, _B53} = protocol:uint32(_B52),
            {V3_sid, _B54} = protocol:string(_B53),
            {V3_name, _B55} = protocol:string(_B54),
            {V3_lev, _B56} = protocol:uint32(_B55),
            {V3_power, _B57} = protocol:uint32(_B56),
            {V3_pos, _B58} = protocol:uint32(_B57),
            {V3_is_hide, _B59} = protocol:uint8(_B58),
            {V3_face_id, _B60} = protocol:uint32(_B59),
            {V3_avatar_bid, _B61} = protocol:uint32(_B60),
            {V3_team_partner, _B75} = protocol:array(_B61, fun(_B62) ->
                {V4_pos, _B63} = protocol:uint32(_B62),
                {V4_bid, _B64} = protocol:uint32(_B63),
                {V4_lev, _B65} = protocol:uint32(_B64),
                {V4_star, _B66} = protocol:uint16(_B65),
                {V4_break_lev, _B67} = protocol:uint16(_B66),
                {V4_skin_id, _B68} = protocol:uint32(_B67),
                {V4_ext, _B73} = protocol:array(_B68, fun(_B69) ->
                    {V5_key, _B70} = protocol:uint32(_B69),
                    {V5_val, _B71} = protocol:uint32(_B70),
                    {{V5_key, V5_val}, _B71}
                end),
                {{V4_pos, V4_bid, V4_lev, V4_star, V4_break_lev, V4_skin_id, V4_ext}, _B73}
            end),
            {V3_ext, _B80} = protocol:array(_B75, fun(_B76) ->
                {V4_extra_key, _B77} = protocol:uint16(_B76),
                {V4_extra_val, _B78} = protocol:uint32(_B77),
                {{V4_extra_key, V4_extra_val}, _B78}
            end),
            {V3_face_update_time, _B81} = protocol:uint32(_B80),
            {V3_face_file, _B82} = protocol:string(_B81),
            {{V3_rid, V3_sid, V3_name, V3_lev, V3_power, V3_pos, V3_is_hide, V3_face_id, V3_avatar_bid, V3_team_partner, V3_ext, V3_face_update_time, V3_face_file}, _B82}
        end),
        {V2_ret, _B85} = protocol:uint8(_B84),
        {V2_win_count, _B86} = protocol:uint8(_B85),
        {V2_lose_count, _B87} = protocol:uint8(_B86),
        {V2_time, _B88} = protocol:uint32(_B87),
        {{V2_id, V2_a_rid, V2_a_srv_id, V2_atk_name, V2_a_score, V2_a_new_score, V2_a_rank, V2_a_new_rank, V2_a_team_power, V2_a_team_members, V2_b_rid, V2_b_srv_id, V2_b_score, V2_b_new_score, V2_b_rank, V2_b_new_rank, V2_b_team_name, V2_b_team_power, V2_b_team_members, V2_ret, V2_win_count, V2_lose_count, V2_time}, _B88}
    end),
    {ok, {V1_arena_team_log}};

unpack(27256, srv, _B0) ->
    {V1_id, _B1} = protocol:uint32(_B0),
    {ok, {V1_id}};

unpack(27256, cli, _B0) ->
    {V1_id, _B1} = protocol:uint32(_B0),
    {V1_arena_replay_infos, _B69} = protocol:array(_B1, fun(_B2) ->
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
        {V2_b_rid, _B14} = protocol:uint32(_B13),
        {V2_b_srv_id, _B15} = protocol:string(_B14),
        {V2_b_power, _B16} = protocol:uint32(_B15),
        {V2_b_formation_type, _B17} = protocol:uint32(_B16),
        {V2_b_order, _B18} = protocol:uint8(_B17),
        {V2_b_end_hp, _B19} = protocol:uint8(_B18),
        {V2_a_plist, _B32} = protocol:array(_B19, fun(_B20) ->
            {V3_pos, _B21} = protocol:uint8(_B20),
            {V3_bid, _B22} = protocol:uint32(_B21),
            {V3_lev, _B23} = protocol:uint16(_B22),
            {V3_star, _B24} = protocol:uint8(_B23),
            {V3_skin_id, _B25} = protocol:uint32(_B24),
            {V3_ext, _B30} = protocol:array(_B25, fun(_B26) ->
                {V4_key, _B27} = protocol:uint32(_B26),
                {V4_val, _B28} = protocol:uint32(_B27),
                {{V4_key, V4_val}, _B28}
            end),
            {{V3_pos, V3_bid, V3_lev, V3_star, V3_skin_id, V3_ext}, _B30}
        end),
        {V2_b_plist, _B45} = protocol:array(_B32, fun(_B33) ->
            {V3_pos, _B34} = protocol:uint8(_B33),
            {V3_bid, _B35} = protocol:uint32(_B34),
            {V3_lev, _B36} = protocol:uint16(_B35),
            {V3_star, _B37} = protocol:uint8(_B36),
            {V3_skin_id, _B38} = protocol:uint32(_B37),
            {V3_ext, _B43} = protocol:array(_B38, fun(_B39) ->
                {V4_key, _B40} = protocol:uint32(_B39),
                {V4_val, _B41} = protocol:uint32(_B40),
                {{V4_key, V4_val}, _B41}
            end),
            {{V3_pos, V3_bid, V3_lev, V3_star, V3_skin_id, V3_ext}, _B43}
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
        {{V2_order, V2_id, V2_round, V2_ret, V2_time, V2_rid, V2_srv_id, V2_a_power, V2_a_formation_type, V2_a_order, V2_a_end_hp, V2_b_rid, V2_b_srv_id, V2_b_power, V2_b_formation_type, V2_b_order, V2_b_end_hp, V2_a_plist, V2_b_plist, V2_hurt_statistics}, _B67}
    end),
    {ok, {V1_id, V1_arena_replay_infos}};

unpack(Code, _Type, _Data) ->
    {error, {unknown_unpack_command, Code}}.

%% 协议打包解释

pack_mate(_Code) -> <<0>>.

%% 数据版本转换处理

convert_data(_Code, Data) -> Data.
