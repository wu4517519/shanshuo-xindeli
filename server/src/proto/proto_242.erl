%%----------------------------------------------------
%% 联盟战 
%% 该文件由程序生成，不要手动修改
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(proto_242).
-export([
        pack/3
        ,unpack/3
        ,pack_mate/1
        ,convert_data/2
    ]
).
-include("combat.hrl").
-include("guild_war.hrl").
-include("guild.hrl").
-include("partner.hrl").
-define(pcd(D, P, T), proto_lib:convert_data(D, P, T)).

%%----------------------------------------------------
%% @doc 打包命令
%%----------------------------------------------------
-spec pack(srv | cli, non_neg_integer(), tuple()) ->
    {ok, binary()} | {error, {unknown_pack_command, non_neg_integer()}}.

pack(24200, cli, {}) ->
    {ok, <<2:32, 24200:16>>};

pack(24200, srv, {V0_count, V0_result, V0_ranks, #guild_war_sign{gname = V0_gname1, hp = V0_hp1, buff_lev = V0_buff_lev1}, #guild_war_sign{gname = V0_gname2, gid = {V0_g_id, V0_g_sid}, hp = V0_hp2, defense = V0_defense}}) ->
    D_a_t_a = <<V0_count:32, V0_result:8, (length(V0_ranks)):16, (list_to_binary([<<V1_rank:32, (protocol:pack(string, V1_name))/binary>> || {V1_rank, V1_name} <- V0_ranks]))/binary, (protocol:pack(string, V0_gname1))/binary, V0_hp1:16, V0_buff_lev1:16, (protocol:pack(string, V0_gname2))/binary, V0_g_id:32, (protocol:pack(string, V0_g_sid))/binary, V0_hp2:16, (length(V0_defense)):16, (list_to_binary([<<V1_pos:8, V1_rid:32, (protocol:pack(string, V1_srv_id))/binary, (protocol:pack(string, V1_name))/binary, V1_lev:16, V1_face:32, V1_power:32, V1_hp:16, V1_hp_max:16, V1_relic_def_count:16, V1_status:8, V1_face_update_time:32, (protocol:pack(string, V1_face_file))/binary>> || #guild_war_role{pos = V1_pos, id = {V1_rid, V1_srv_id}, name = V1_name, lev = V1_lev, face = V1_face, power = V1_power, hp = V1_hp, hp_max = V1_hp_max, relic_def_count = V1_relic_def_count, status = V1_status, face_update_time = V1_face_update_time, face_file = V1_face_file} <- V0_defense]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24200:16, D_a_t_a/binary>>};

pack(24201, cli, {V0_pos}) ->
    D_a_t_a = <<V0_pos:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24201:16, D_a_t_a/binary>>};

pack(24201, srv, {#guild_war_role{pos = V0_pos, id = {V0_rid, V0_srv_id}, name = V0_name, lev = V0_lev, face = V0_face, power = V0_power, formation_type = V0_formation_type, formation_lev = V0_formation_lev, hp = V0_hp, hp_max = V0_hp_max, def_count = V0_def_count, relic_def_count = V0_relic_def_count, defense = V0_defense, face_update_time = V0_face_update_time, face_file = V0_face_file}}) ->
    D_a_t_a = <<V0_pos:32, V0_rid:32, (protocol:pack(string, V0_srv_id))/binary, (protocol:pack(string, V0_name))/binary, V0_lev:16, V0_face:32, V0_power:32, V0_formation_type:16, V0_formation_lev:16, V0_hp:16, V0_hp_max:16, V0_def_count:16, V0_relic_def_count:16, (length(V0_defense)):16, (list_to_binary([<<V1_pos:8, V1_bid:32, V1_lev:16, V1_star:8, (length(V1_ext_data)):16, (list_to_binary([<<V2_key:32, V2_val:32>> || {V2_key, V2_val} <- V1_ext_data]))/binary>> || {V1_pos, #guild_war_partner{bid = V1_bid, lev = V1_lev, star = V1_star, ext_data = V1_ext_data}} <- V0_defense]))/binary, V0_face_update_time:32, (protocol:pack(string, V0_face_file))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24201:16, D_a_t_a/binary>>};

pack(24202, cli, {V0_pos, V0_hp, V0_flag}) ->
    D_a_t_a = <<V0_pos:8, V0_hp:16, V0_flag:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24202:16, D_a_t_a/binary>>};

pack(24202, srv, {V0_code, V0_msg, V0_count}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_count:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24202:16, D_a_t_a/binary>>};

pack(24203, srv, {V0_result, V0_timer, V0_item_rewards, V0_all_dps, V0_best_partner, V0_bid, V0_lev, V0_star, V0_use_skin, V0_target_role_name, V0_hurt_statistics, V0_replay_id}) ->
    D_a_t_a = <<V0_result:8, V0_timer:32, (length(V0_item_rewards)):16, (list_to_binary([<<V1_bid:32, V1_num:32>> || {V1_bid, V1_num} <- V0_item_rewards]))/binary, V0_all_dps:32, V0_best_partner:32, V0_bid:32, V0_lev:16, V0_star:8, V0_use_skin:32, (protocol:pack(string, V0_target_role_name))/binary, (length(V0_hurt_statistics)):16, (list_to_binary([<<V1_type:8, (length(V1_partner_hurts)):16, (list_to_binary([<<V2_rid:32, (protocol:pack(string, V2_srvid))/binary, V2_id:32, V2_bid:32, V2_star:32, V2_lev:32, V2_camp_type:32, V2_dps:32, V2_cure:32, (length(V2_ext_data)):16, (list_to_binary([<<V3_key:32, V3_val:32>> || {V3_key, V3_val} <- V2_ext_data]))/binary, V2_be_hurt:32>> || #partner_hurt{master_id = {V2_rid, V2_srvid}, id = V2_id, bid = V2_bid, star = V2_star, lev = V2_lev, camp_type = V2_camp_type, dps = V2_dps, cure = V2_cure, ext_data = V2_ext_data, be_hurt = V2_be_hurt} <- V1_partner_hurts]))/binary>> || {V1_type, V1_partner_hurts} <- V0_hurt_statistics]))/binary, V0_replay_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24203:16, D_a_t_a/binary>>};

pack(24204, cli, {}) ->
    {ok, <<2:32, 24204:16>>};

pack(24204, srv, {V0_status, V0_flag, V0_start_time, V0_end_time}) ->
    D_a_t_a = <<V0_status:8, V0_flag:8, V0_start_time:32, V0_end_time:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24204:16, D_a_t_a/binary>>};

pack(24205, cli, {}) ->
    {ok, <<2:32, 24205:16>>};

pack(24205, srv, {V0_match_info}) ->
    D_a_t_a = <<(length(V0_match_info)):16, (list_to_binary([<<V1_g_id1:32, (protocol:pack(string, V1_g_sid1))/binary, (protocol:pack(string, V1_srv_name1))/binary, (protocol:pack(string, V1_guild_name1))/binary, V1_rank1:32, V1_g_id2:32, (protocol:pack(string, V1_g_sid2))/binary, (protocol:pack(string, V1_srv_name2))/binary, (protocol:pack(string, V1_guild_name2))/binary, V1_rank2:32, V1_status:8, V1_g_id:32, (protocol:pack(string, V1_g_sid))/binary>> || {{V1_g_id1, V1_g_sid1}, V1_srv_name1, V1_guild_name1, V1_rank1, {V1_g_id2, V1_g_sid2}, V1_srv_name2, V1_guild_name2, V1_rank2, V1_status, {V1_g_id, V1_g_sid}} <- V0_match_info]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24205:16, D_a_t_a/binary>>};

pack(24206, cli, {}) ->
    {ok, <<2:32, 24206:16>>};

pack(24206, srv, {V0_flag, V0_defense}) ->
    D_a_t_a = <<V0_flag:8, (length(V0_defense)):16, (list_to_binary([<<V1_pos:8, V1_rid:32, (protocol:pack(string, V1_srv_id))/binary, (protocol:pack(string, V1_name))/binary, V1_lev:16, V1_face:32, V1_power:32, V1_hp:16, V1_hp_max:16, V1_relic_def_count:16, V1_status:8, V1_face_update_time:32, (protocol:pack(string, V1_face_file))/binary>> || #guild_war_role{pos = V1_pos, id = {V1_rid, V1_srv_id}, name = V1_name, lev = V1_lev, face = V1_face, power = V1_power, hp = V1_hp, hp_max = V1_hp_max, relic_def_count = V1_relic_def_count, status = V1_status, face_update_time = V1_face_update_time, face_file = V1_face_file} <- V0_defense]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24206:16, D_a_t_a/binary>>};

pack(24207, cli, {}) ->
    {ok, <<2:32, 24207:16>>};

pack(24207, srv, {V0_ranks, #guild_war_sign{hp = V0_hp, buff_lev = V0_buff_lev}, V0_hp2}) ->
    D_a_t_a = <<(length(V0_ranks)):16, (list_to_binary([<<V1_rank:32, (protocol:pack(string, V1_name))/binary>> || {V1_rank, V1_name} <- V0_ranks]))/binary, V0_hp:16, V0_buff_lev:16, V0_hp2:16>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24207:16, D_a_t_a/binary>>};

pack(24208, cli, {}) ->
    {ok, <<2:32, 24208:16>>};

pack(24208, srv, {#guild_war_sign{hp = V0_hp, defense = V0_defense, avg_power = V0_avg_power}}) ->
    D_a_t_a = <<V0_hp:16, (length(V0_defense)):16, (list_to_binary([<<V1_pos:8, V1_rid:32, (protocol:pack(string, V1_srv_id))/binary, (protocol:pack(string, V1_name))/binary, V1_lev:16, V1_face:32, V1_power:32, V1_hp:16, V1_hp_max:16, V1_relic_def_count:16, V1_status:8, V1_face_update_time:32, (protocol:pack(string, V1_face_file))/binary>> || #guild_war_role{pos = V1_pos, id = {V1_rid, V1_srv_id}, name = V1_name, lev = V1_lev, face = V1_face, power = V1_power, hp = V1_hp, hp_max = V1_hp_max, relic_def_count = V1_relic_def_count, status = V1_status, face_update_time = V1_face_update_time, face_file = V1_face_file} <- V0_defense]))/binary, V0_avg_power:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24208:16, D_a_t_a/binary>>};

pack(24209, cli, {{V0_g_id1, V0_g_sid1}, V0_pos}) ->
    D_a_t_a = <<V0_g_id1:32, (protocol:pack(string, V0_g_sid1))/binary, V0_pos:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24209:16, D_a_t_a/binary>>};

pack(24209, srv, {V0_power, V0_formation_type, V0_formation_lev, V0_defense, V0_guild_war_role_log}) ->
    D_a_t_a = <<V0_power:32, V0_formation_type:32, V0_formation_lev:32, (length(V0_defense)):16, (list_to_binary([<<V1_pos:8, V1_bid:32, V1_lev:16, V1_star:8, V1_use_skin:32, V1_end_time:8, V1_resonate_lev:32>> || {V1_pos, V1_bid, V1_lev, V1_star, V1_use_skin, V1_end_time, V1_resonate_lev} <- V0_defense]))/binary, (length(V0_guild_war_role_log)):16, (list_to_binary([<<V1_rid:32, (protocol:pack(string, V1_srv_id))/binary, (protocol:pack(string, V1_name))/binary, V1_lev:16, V1_face:32, V1_power:32, V1_time:32, V1_repaly_id:32, V1_hp:16, V1_result:8, V1_formation_type:32, V1_formation_lev:32, (length(V1_defense)):16, (list_to_binary([<<V2_pos:8, V2_bid:32, V2_lev:16, V2_star:8, V2_use_skin:32, V2_end_time:8, V2_resonate_lev:32>> || {V2_pos, V2_bid, V2_lev, V2_star, V2_use_skin, V2_end_time, V2_resonate_lev} <- V1_defense]))/binary, V1_face_update_time:32, (protocol:pack(string, V1_face_file))/binary>> || #guild_war_role_log{id = {V1_rid, V1_srv_id}, name = V1_name, lev = V1_lev, face = V1_face, power = V1_power, time = V1_time, repaly_id = V1_repaly_id, hp = V1_hp, result = V1_result, formation_type = V1_formation_type, formation_lev = V1_formation_lev, defense = V1_defense, face_update_time = V1_face_update_time, face_file = V1_face_file} <- V0_guild_war_role_log]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24209:16, D_a_t_a/binary>>};

pack(24210, cli, {}) ->
    {ok, <<2:32, 24210:16>>};

pack(24210, srv, {}) ->
    {ok, <<2:32, 24210:16>>};

pack(24212, cli, {}) ->
    {ok, <<2:32, 24212:16>>};

pack(24212, srv, {V0_guild_war_log}) ->
    D_a_t_a = <<(length(V0_guild_war_log)):16, (list_to_binary([<<V1_flag1:8, V1_flag2:8, V1_time:32, V1_rid1:32, (protocol:pack(string, V1_srv_id1))/binary, (protocol:pack(string, V1_name1))/binary, V1_rid2:32, (protocol:pack(string, V1_srv_id2))/binary, (protocol:pack(string, V1_name2))/binary, V1_rid:32, (protocol:pack(string, V1_srv_id))/binary, (protocol:pack(string, V1_gname))/binary, (length(V1_int_args)):16, (list_to_binary([<<V2_key:32, V2_val:32>> || {V2_key, V2_val} <- V1_int_args]))/binary, (length(V1_str_args)):16, (list_to_binary([<<V2_key:32, (protocol:pack(string, V2_val))/binary>> || {V2_key, V2_val} <- V1_str_args]))/binary>> || #guild_war_log{flag1 = V1_flag1, flag2 = V1_flag2, time = V1_time, id1 = {V1_rid1, V1_srv_id1}, name1 = V1_name1, id2 = {V1_rid2, V1_srv_id2}, name2 = V1_name2, gid = {V1_rid, V1_srv_id}, gname = V1_gname, int_args = V1_int_args, str_args = V1_str_args} <- V0_guild_war_log]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24212:16, D_a_t_a/binary>>};

pack(24213, cli, {}) ->
    {ok, <<2:32, 24213:16>>};

pack(24213, srv, {V0_ranks}) ->
    D_a_t_a = <<(length(V0_ranks)):16, (list_to_binary([<<V1_rank:32, V1_rid:32, (protocol:pack(string, V1_srv_id))/binary, V1_face:32, V1_lev:32, (protocol:pack(string, V1_name))/binary, V1_star:32, V1_war_score:32, V1_look_id:32, V1_face_update_time:32, (protocol:pack(string, V1_face_file))/binary>> || {V1_rank, {V1_rid, V1_srv_id}, V1_face, V1_lev, V1_name, V1_star, V1_war_score, V1_look_id, V1_face_update_time, V1_face_file} <- V0_ranks]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24213:16, D_a_t_a/binary>>};

pack(24214, cli, {}) ->
    {ok, <<2:32, 24214:16>>};

pack(24214, srv, {V0_result}) ->
    D_a_t_a = <<V0_result:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24214:16, D_a_t_a/binary>>};

pack(24220, cli, {}) ->
    {ok, <<2:32, 24220:16>>};

pack(24220, srv, {V0_result, V0_end_time, V0_status, V0_guild_war_box}) ->
    D_a_t_a = <<V0_result:8, V0_end_time:32, V0_status:8, (length(V0_guild_war_box)):16, (list_to_binary([<<V1_order:16, V1_rid:32, (protocol:pack(string, V1_sid))/binary, (protocol:pack(string, V1_name))/binary, V1_item_id:32, V1_item_num:32>> || #guild_war_box{order = V1_order, rid = V1_rid, sid = V1_sid, name = V1_name, item_id = V1_item_id, item_num = V1_item_num} <- V0_guild_war_box]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24220:16, D_a_t_a/binary>>};

pack(24221, cli, {V0_order}) ->
    D_a_t_a = <<V0_order:16>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24221:16, D_a_t_a/binary>>};

pack(24221, srv, {V0_result, V0_msg}) ->
    D_a_t_a = <<V0_result:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24221:16, D_a_t_a/binary>>};

pack(24223, cli, {}) ->
    {ok, <<2:32, 24223:16>>};

pack(24223, srv, {#guild_war_box{order = V0_order, rid = V0_rid, sid = V0_sid, name = V0_name, item_id = V0_item_id, item_num = V0_item_num}}) ->
    D_a_t_a = <<V0_order:16, V0_rid:32, (protocol:pack(string, V0_sid))/binary, (protocol:pack(string, V0_name))/binary, V0_item_id:32, V0_item_num:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24223:16, D_a_t_a/binary>>};

pack(Code, _Type, _Data) ->
    {error, {unknown_pack_command, Code}}.

%%----------------------------------------------------
%% @doc 解包命令
%%----------------------------------------------------
-spec unpack(srv | cli, non_neg_integer(), binary()) ->
    {ok, tuple()} | {error, {unknown_unpack_command, non_neg_integer()}}.

unpack(24200, srv, _B0) ->
    {ok, {}};

unpack(24200, cli, _B0) ->
    {V1_count, _B1} = protocol:uint32(_B0),
    {V1_result, _B2} = protocol:uint8(_B1),
    {V1_ranks, _B7} = protocol:array(_B2, fun(_B3) ->
        {V2_rank, _B4} = protocol:uint32(_B3),
        {V2_name, _B5} = protocol:string(_B4),
        {{V2_rank, V2_name}, _B5}
    end),
    {V1_gname1, _B8} = protocol:string(_B7),
    {V1_hp1, _B9} = protocol:uint16(_B8),
    {V1_buff_lev1, _B10} = protocol:uint16(_B9),
    {V1_gname2, _B11} = protocol:string(_B10),
    {V1_g_id, _B12} = protocol:uint32(_B11),
    {V1_g_sid, _B13} = protocol:string(_B12),
    {V1_hp2, _B14} = protocol:uint16(_B13),
    {V1_defense, _B30} = protocol:array(_B14, fun(_B15) ->
        {V2_pos, _B16} = protocol:uint8(_B15),
        {V2_rid, _B17} = protocol:uint32(_B16),
        {V2_srv_id, _B18} = protocol:string(_B17),
        {V2_name, _B19} = protocol:string(_B18),
        {V2_lev, _B20} = protocol:uint16(_B19),
        {V2_face, _B21} = protocol:uint32(_B20),
        {V2_power, _B22} = protocol:uint32(_B21),
        {V2_hp, _B23} = protocol:uint16(_B22),
        {V2_hp_max, _B24} = protocol:uint16(_B23),
        {V2_relic_def_count, _B25} = protocol:uint16(_B24),
        {V2_status, _B26} = protocol:uint8(_B25),
        {V2_face_update_time, _B27} = protocol:uint32(_B26),
        {V2_face_file, _B28} = protocol:string(_B27),
        {{V2_pos, V2_rid, V2_srv_id, V2_name, V2_lev, V2_face, V2_power, V2_hp, V2_hp_max, V2_relic_def_count, V2_status, V2_face_update_time, V2_face_file}, _B28}
    end),
    {ok, {V1_count, V1_result, V1_ranks, V1_gname1, V1_hp1, V1_buff_lev1, V1_gname2, V1_g_id, V1_g_sid, V1_hp2, V1_defense}};

unpack(24201, srv, _B0) ->
    {V1_pos, _B1} = protocol:uint32(_B0),
    {ok, {V1_pos}};

unpack(24201, cli, _B0) ->
    {V1_pos, _B1} = protocol:uint32(_B0),
    {V1_rid, _B2} = protocol:uint32(_B1),
    {V1_srv_id, _B3} = protocol:string(_B2),
    {V1_name, _B4} = protocol:string(_B3),
    {V1_lev, _B5} = protocol:uint16(_B4),
    {V1_face, _B6} = protocol:uint32(_B5),
    {V1_power, _B7} = protocol:uint32(_B6),
    {V1_formation_type, _B8} = protocol:uint16(_B7),
    {V1_formation_lev, _B9} = protocol:uint16(_B8),
    {V1_hp, _B10} = protocol:uint16(_B9),
    {V1_hp_max, _B11} = protocol:uint16(_B10),
    {V1_def_count, _B12} = protocol:uint16(_B11),
    {V1_relic_def_count, _B13} = protocol:uint16(_B12),
    {V1_defense, _B25} = protocol:array(_B13, fun(_B14) ->
        {V2_pos, _B15} = protocol:uint8(_B14),
        {V2_bid, _B16} = protocol:uint32(_B15),
        {V2_lev, _B17} = protocol:uint16(_B16),
        {V2_star, _B18} = protocol:uint8(_B17),
        {V2_ext_data, _B23} = protocol:array(_B18, fun(_B19) ->
            {V3_key, _B20} = protocol:uint32(_B19),
            {V3_val, _B21} = protocol:uint32(_B20),
            {{V3_key, V3_val}, _B21}
        end),
        {{V2_pos, V2_bid, V2_lev, V2_star, V2_ext_data}, _B23}
    end),
    {V1_face_update_time, _B26} = protocol:uint32(_B25),
    {V1_face_file, _B27} = protocol:string(_B26),
    {ok, {V1_pos, V1_rid, V1_srv_id, V1_name, V1_lev, V1_face, V1_power, V1_formation_type, V1_formation_lev, V1_hp, V1_hp_max, V1_def_count, V1_relic_def_count, V1_defense, V1_face_update_time, V1_face_file}};

unpack(24202, srv, _B0) ->
    {V1_pos, _B1} = protocol:uint8(_B0),
    {V1_hp, _B2} = protocol:uint16(_B1),
    {V1_flag, _B3} = protocol:uint8(_B2),
    {ok, {V1_pos, V1_hp, V1_flag}};

unpack(24202, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_count, _B3} = protocol:uint32(_B2),
    {ok, {V1_code, V1_msg, V1_count}};

unpack(24203, cli, _B0) ->
    {V1_result, _B1} = protocol:uint8(_B0),
    {V1_timer, _B2} = protocol:uint32(_B1),
    {V1_item_rewards, _B7} = protocol:array(_B2, fun(_B3) ->
        {V2_bid, _B4} = protocol:uint32(_B3),
        {V2_num, _B5} = protocol:uint32(_B4),
        {{V2_bid, V2_num}, _B5}
    end),
    {V1_all_dps, _B8} = protocol:uint32(_B7),
    {V1_best_partner, _B9} = protocol:uint32(_B8),
    {V1_bid, _B10} = protocol:uint32(_B9),
    {V1_lev, _B11} = protocol:uint16(_B10),
    {V1_star, _B12} = protocol:uint8(_B11),
    {V1_use_skin, _B13} = protocol:uint32(_B12),
    {V1_target_role_name, _B14} = protocol:string(_B13),
    {V1_hurt_statistics, _B36} = protocol:array(_B14, fun(_B15) ->
        {V2_type, _B16} = protocol:uint8(_B15),
        {V2_partner_hurts, _B34} = protocol:array(_B16, fun(_B17) ->
            {V3_rid, _B18} = protocol:uint32(_B17),
            {V3_srvid, _B19} = protocol:string(_B18),
            {V3_id, _B20} = protocol:uint32(_B19),
            {V3_bid, _B21} = protocol:uint32(_B20),
            {V3_star, _B22} = protocol:uint32(_B21),
            {V3_lev, _B23} = protocol:uint32(_B22),
            {V3_camp_type, _B24} = protocol:uint32(_B23),
            {V3_dps, _B25} = protocol:uint32(_B24),
            {V3_cure, _B26} = protocol:uint32(_B25),
            {V3_ext_data, _B31} = protocol:array(_B26, fun(_B27) ->
                {V4_key, _B28} = protocol:uint32(_B27),
                {V4_val, _B29} = protocol:uint32(_B28),
                {{V4_key, V4_val}, _B29}
            end),
            {V3_be_hurt, _B32} = protocol:uint32(_B31),
            {{V3_rid, V3_srvid, V3_id, V3_bid, V3_star, V3_lev, V3_camp_type, V3_dps, V3_cure, V3_ext_data, V3_be_hurt}, _B32}
        end),
        {{V2_type, V2_partner_hurts}, _B34}
    end),
    {V1_replay_id, _B37} = protocol:uint32(_B36),
    {ok, {V1_result, V1_timer, V1_item_rewards, V1_all_dps, V1_best_partner, V1_bid, V1_lev, V1_star, V1_use_skin, V1_target_role_name, V1_hurt_statistics, V1_replay_id}};

unpack(24204, srv, _B0) ->
    {ok, {}};

unpack(24204, cli, _B0) ->
    {V1_status, _B1} = protocol:uint8(_B0),
    {V1_flag, _B2} = protocol:uint8(_B1),
    {V1_start_time, _B3} = protocol:uint32(_B2),
    {V1_end_time, _B4} = protocol:uint32(_B3),
    {ok, {V1_status, V1_flag, V1_start_time, V1_end_time}};

unpack(24205, srv, _B0) ->
    {ok, {}};

unpack(24205, cli, _B0) ->
    {V1_match_info, _B16} = protocol:array(_B0, fun(_B1) ->
        {V2_g_id1, _B2} = protocol:uint32(_B1),
        {V2_g_sid1, _B3} = protocol:string(_B2),
        {V2_srv_name1, _B4} = protocol:string(_B3),
        {V2_guild_name1, _B5} = protocol:string(_B4),
        {V2_rank1, _B6} = protocol:uint32(_B5),
        {V2_g_id2, _B7} = protocol:uint32(_B6),
        {V2_g_sid2, _B8} = protocol:string(_B7),
        {V2_srv_name2, _B9} = protocol:string(_B8),
        {V2_guild_name2, _B10} = protocol:string(_B9),
        {V2_rank2, _B11} = protocol:uint32(_B10),
        {V2_status, _B12} = protocol:uint8(_B11),
        {V2_g_id, _B13} = protocol:uint32(_B12),
        {V2_g_sid, _B14} = protocol:string(_B13),
        {{V2_g_id1, V2_g_sid1, V2_srv_name1, V2_guild_name1, V2_rank1, V2_g_id2, V2_g_sid2, V2_srv_name2, V2_guild_name2, V2_rank2, V2_status, V2_g_id, V2_g_sid}, _B14}
    end),
    {ok, {V1_match_info}};

unpack(24206, srv, _B0) ->
    {ok, {}};

unpack(24206, cli, _B0) ->
    {V1_flag, _B1} = protocol:uint8(_B0),
    {V1_defense, _B17} = protocol:array(_B1, fun(_B2) ->
        {V2_pos, _B3} = protocol:uint8(_B2),
        {V2_rid, _B4} = protocol:uint32(_B3),
        {V2_srv_id, _B5} = protocol:string(_B4),
        {V2_name, _B6} = protocol:string(_B5),
        {V2_lev, _B7} = protocol:uint16(_B6),
        {V2_face, _B8} = protocol:uint32(_B7),
        {V2_power, _B9} = protocol:uint32(_B8),
        {V2_hp, _B10} = protocol:uint16(_B9),
        {V2_hp_max, _B11} = protocol:uint16(_B10),
        {V2_relic_def_count, _B12} = protocol:uint16(_B11),
        {V2_status, _B13} = protocol:uint8(_B12),
        {V2_face_update_time, _B14} = protocol:uint32(_B13),
        {V2_face_file, _B15} = protocol:string(_B14),
        {{V2_pos, V2_rid, V2_srv_id, V2_name, V2_lev, V2_face, V2_power, V2_hp, V2_hp_max, V2_relic_def_count, V2_status, V2_face_update_time, V2_face_file}, _B15}
    end),
    {ok, {V1_flag, V1_defense}};

unpack(24207, srv, _B0) ->
    {ok, {}};

unpack(24207, cli, _B0) ->
    {V1_ranks, _B5} = protocol:array(_B0, fun(_B1) ->
        {V2_rank, _B2} = protocol:uint32(_B1),
        {V2_name, _B3} = protocol:string(_B2),
        {{V2_rank, V2_name}, _B3}
    end),
    {V1_hp, _B6} = protocol:uint16(_B5),
    {V1_buff_lev, _B7} = protocol:uint16(_B6),
    {V1_hp2, _B8} = protocol:uint16(_B7),
    {ok, {V1_ranks, V1_hp, V1_buff_lev, V1_hp2}};

unpack(24208, srv, _B0) ->
    {ok, {}};

unpack(24208, cli, _B0) ->
    {V1_hp, _B1} = protocol:uint16(_B0),
    {V1_defense, _B17} = protocol:array(_B1, fun(_B2) ->
        {V2_pos, _B3} = protocol:uint8(_B2),
        {V2_rid, _B4} = protocol:uint32(_B3),
        {V2_srv_id, _B5} = protocol:string(_B4),
        {V2_name, _B6} = protocol:string(_B5),
        {V2_lev, _B7} = protocol:uint16(_B6),
        {V2_face, _B8} = protocol:uint32(_B7),
        {V2_power, _B9} = protocol:uint32(_B8),
        {V2_hp, _B10} = protocol:uint16(_B9),
        {V2_hp_max, _B11} = protocol:uint16(_B10),
        {V2_relic_def_count, _B12} = protocol:uint16(_B11),
        {V2_status, _B13} = protocol:uint8(_B12),
        {V2_face_update_time, _B14} = protocol:uint32(_B13),
        {V2_face_file, _B15} = protocol:string(_B14),
        {{V2_pos, V2_rid, V2_srv_id, V2_name, V2_lev, V2_face, V2_power, V2_hp, V2_hp_max, V2_relic_def_count, V2_status, V2_face_update_time, V2_face_file}, _B15}
    end),
    {V1_avg_power, _B18} = protocol:uint32(_B17),
    {ok, {V1_hp, V1_defense, V1_avg_power}};

unpack(24209, srv, _B0) ->
    {V1_g_id1, _B1} = protocol:uint32(_B0),
    {V1_g_sid1, _B2} = protocol:string(_B1),
    {V1_pos, _B3} = protocol:uint32(_B2),
    {ok, {V1_g_id1, V1_g_sid1, V1_pos}};

unpack(24209, cli, _B0) ->
    {V1_power, _B1} = protocol:uint32(_B0),
    {V1_formation_type, _B2} = protocol:uint32(_B1),
    {V1_formation_lev, _B3} = protocol:uint32(_B2),
    {V1_defense, _B13} = protocol:array(_B3, fun(_B4) ->
        {V2_pos, _B5} = protocol:uint8(_B4),
        {V2_bid, _B6} = protocol:uint32(_B5),
        {V2_lev, _B7} = protocol:uint16(_B6),
        {V2_star, _B8} = protocol:uint8(_B7),
        {V2_use_skin, _B9} = protocol:uint32(_B8),
        {V2_end_time, _B10} = protocol:uint8(_B9),
        {V2_resonate_lev, _B11} = protocol:uint32(_B10),
        {{V2_pos, V2_bid, V2_lev, V2_star, V2_use_skin, V2_end_time, V2_resonate_lev}, _B11}
    end),
    {V1_guild_war_role_log, _B40} = protocol:array(_B13, fun(_B14) ->
        {V2_rid, _B15} = protocol:uint32(_B14),
        {V2_srv_id, _B16} = protocol:string(_B15),
        {V2_name, _B17} = protocol:string(_B16),
        {V2_lev, _B18} = protocol:uint16(_B17),
        {V2_face, _B19} = protocol:uint32(_B18),
        {V2_power, _B20} = protocol:uint32(_B19),
        {V2_time, _B21} = protocol:uint32(_B20),
        {V2_repaly_id, _B22} = protocol:uint32(_B21),
        {V2_hp, _B23} = protocol:uint16(_B22),
        {V2_result, _B24} = protocol:uint8(_B23),
        {V2_formation_type, _B25} = protocol:uint32(_B24),
        {V2_formation_lev, _B26} = protocol:uint32(_B25),
        {V2_defense, _B36} = protocol:array(_B26, fun(_B27) ->
            {V3_pos, _B28} = protocol:uint8(_B27),
            {V3_bid, _B29} = protocol:uint32(_B28),
            {V3_lev, _B30} = protocol:uint16(_B29),
            {V3_star, _B31} = protocol:uint8(_B30),
            {V3_use_skin, _B32} = protocol:uint32(_B31),
            {V3_end_time, _B33} = protocol:uint8(_B32),
            {V3_resonate_lev, _B34} = protocol:uint32(_B33),
            {{V3_pos, V3_bid, V3_lev, V3_star, V3_use_skin, V3_end_time, V3_resonate_lev}, _B34}
        end),
        {V2_face_update_time, _B37} = protocol:uint32(_B36),
        {V2_face_file, _B38} = protocol:string(_B37),
        {{V2_rid, V2_srv_id, V2_name, V2_lev, V2_face, V2_power, V2_time, V2_repaly_id, V2_hp, V2_result, V2_formation_type, V2_formation_lev, V2_defense, V2_face_update_time, V2_face_file}, _B38}
    end),
    {ok, {V1_power, V1_formation_type, V1_formation_lev, V1_defense, V1_guild_war_role_log}};

unpack(24210, srv, _B0) ->
    {ok, {}};

unpack(24210, cli, _B0) ->
    {ok, {}};

unpack(24212, srv, _B0) ->
    {ok, {}};

unpack(24212, cli, _B0) ->
    {V1_guild_war_log, _B25} = protocol:array(_B0, fun(_B1) ->
        {V2_flag1, _B2} = protocol:uint8(_B1),
        {V2_flag2, _B3} = protocol:uint8(_B2),
        {V2_time, _B4} = protocol:uint32(_B3),
        {V2_rid1, _B5} = protocol:uint32(_B4),
        {V2_srv_id1, _B6} = protocol:string(_B5),
        {V2_name1, _B7} = protocol:string(_B6),
        {V2_rid2, _B8} = protocol:uint32(_B7),
        {V2_srv_id2, _B9} = protocol:string(_B8),
        {V2_name2, _B10} = protocol:string(_B9),
        {V2_rid, _B11} = protocol:uint32(_B10),
        {V2_srv_id, _B12} = protocol:string(_B11),
        {V2_gname, _B13} = protocol:string(_B12),
        {V2_int_args, _B18} = protocol:array(_B13, fun(_B14) ->
            {V3_key, _B15} = protocol:uint32(_B14),
            {V3_val, _B16} = protocol:uint32(_B15),
            {{V3_key, V3_val}, _B16}
        end),
        {V2_str_args, _B23} = protocol:array(_B18, fun(_B19) ->
            {V3_key, _B20} = protocol:uint32(_B19),
            {V3_val, _B21} = protocol:string(_B20),
            {{V3_key, V3_val}, _B21}
        end),
        {{V2_flag1, V2_flag2, V2_time, V2_rid1, V2_srv_id1, V2_name1, V2_rid2, V2_srv_id2, V2_name2, V2_rid, V2_srv_id, V2_gname, V2_int_args, V2_str_args}, _B23}
    end),
    {ok, {V1_guild_war_log}};

unpack(24213, srv, _B0) ->
    {ok, {}};

unpack(24213, cli, _B0) ->
    {V1_ranks, _B14} = protocol:array(_B0, fun(_B1) ->
        {V2_rank, _B2} = protocol:uint32(_B1),
        {V2_rid, _B3} = protocol:uint32(_B2),
        {V2_srv_id, _B4} = protocol:string(_B3),
        {V2_face, _B5} = protocol:uint32(_B4),
        {V2_lev, _B6} = protocol:uint32(_B5),
        {V2_name, _B7} = protocol:string(_B6),
        {V2_star, _B8} = protocol:uint32(_B7),
        {V2_war_score, _B9} = protocol:uint32(_B8),
        {V2_look_id, _B10} = protocol:uint32(_B9),
        {V2_face_update_time, _B11} = protocol:uint32(_B10),
        {V2_face_file, _B12} = protocol:string(_B11),
        {{V2_rank, V2_rid, V2_srv_id, V2_face, V2_lev, V2_name, V2_star, V2_war_score, V2_look_id, V2_face_update_time, V2_face_file}, _B12}
    end),
    {ok, {V1_ranks}};

unpack(24214, srv, _B0) ->
    {ok, {}};

unpack(24214, cli, _B0) ->
    {V1_result, _B1} = protocol:uint8(_B0),
    {ok, {V1_result}};

unpack(24220, srv, _B0) ->
    {ok, {}};

unpack(24220, cli, _B0) ->
    {V1_result, _B1} = protocol:uint8(_B0),
    {V1_end_time, _B2} = protocol:uint32(_B1),
    {V1_status, _B3} = protocol:uint8(_B2),
    {V1_guild_war_box, _B12} = protocol:array(_B3, fun(_B4) ->
        {V2_order, _B5} = protocol:uint16(_B4),
        {V2_rid, _B6} = protocol:uint32(_B5),
        {V2_sid, _B7} = protocol:string(_B6),
        {V2_name, _B8} = protocol:string(_B7),
        {V2_item_id, _B9} = protocol:uint32(_B8),
        {V2_item_num, _B10} = protocol:uint32(_B9),
        {{V2_order, V2_rid, V2_sid, V2_name, V2_item_id, V2_item_num}, _B10}
    end),
    {ok, {V1_result, V1_end_time, V1_status, V1_guild_war_box}};

unpack(24221, srv, _B0) ->
    {V1_order, _B1} = protocol:uint16(_B0),
    {ok, {V1_order}};

unpack(24221, cli, _B0) ->
    {V1_result, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_result, V1_msg}};

unpack(24223, srv, _B0) ->
    {ok, {}};

unpack(24223, cli, _B0) ->
    {V1_order, _B1} = protocol:uint16(_B0),
    {V1_rid, _B2} = protocol:uint32(_B1),
    {V1_sid, _B3} = protocol:string(_B2),
    {V1_name, _B4} = protocol:string(_B3),
    {V1_item_id, _B5} = protocol:uint32(_B4),
    {V1_item_num, _B6} = protocol:uint32(_B5),
    {ok, {V1_order, V1_rid, V1_sid, V1_name, V1_item_id, V1_item_num}};

unpack(Code, _Type, _Data) ->
    {error, {unknown_unpack_command, Code}}.

%% 协议打包解释

pack_mate(_Code) -> <<0>>.

%% 数据版本转换处理

convert_data(_Code, Data) -> Data.
