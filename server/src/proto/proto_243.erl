%%----------------------------------------------------
%% 跨服天梯 
%% 该文件由程序生成，不要手动修改
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(proto_243).
-export([
        pack/3
        ,unpack/3
        ,pack_mate/1
        ,convert_data/2
    ]
).
-include("common.hrl").
-include("sky_ladder.hrl").
-include("combat.hrl").
-define(pcd(D, P, T), proto_lib:convert_data(D, P, T)).

%%----------------------------------------------------
%% @doc 打包命令
%%----------------------------------------------------
-spec pack(srv | cli, non_neg_integer(), tuple()) ->
    {ok, binary()} | {error, {unknown_pack_command, non_neg_integer()}}.

pack(24300, cli, {}) ->
    {ok, <<2:32, 24300:16>>};

pack(24300, srv, {V0_rank, V0_best_rank, V0_can_combat_num, V0_buy_combat_num, V0_ref_time, V0_combat_time}) ->
    D_a_t_a = <<V0_rank:16, V0_best_rank:16, V0_can_combat_num:8, V0_buy_combat_num:8, V0_ref_time:32/signed, V0_combat_time:32/signed>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24300:16, D_a_t_a/binary>>};

pack(24301, cli, {}) ->
    {ok, <<2:32, 24301:16>>};

pack(24301, srv, {V0_f_list, V0_type}) ->
    D_a_t_a = <<(length(V0_f_list)):16, (list_to_binary([<<V1_rid:32, (protocol:pack(string, V1_srv_id))/binary, V1_idx:8, (protocol:pack(string, V1_name))/binary, V1_lev:16, V1_sex:8, V1_face:32, V1_power:32, V1_rank:32, V1_look:32, V1_face_update_time:32, (protocol:pack(string, V1_face_file))/binary>> || #sky_ladder_f{id = {V1_rid, V1_srv_id}, idx = V1_idx, name = V1_name, lev = V1_lev, sex = V1_sex, face = V1_face, power = V1_power, rank = V1_rank, look = V1_look, face_update_time = V1_face_update_time, face_file = V1_face_file} <- V0_f_list]))/binary, V0_type:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24301:16, D_a_t_a/binary>>};

pack(24302, cli, {V0_rid, V0_srv_id}) ->
    D_a_t_a = <<V0_rid:32, (protocol:pack(string, V0_srv_id))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24302:16, D_a_t_a/binary>>};

pack(24302, srv, {V0_rid, V0_srv_id, V0_name, V0_lev, V0_vip_lev, V0_face, V0_sex, V0_power, V0_rank, V0_gname, V0_avatar_id, V0_formation_type, V0_formation_lev, V0_p_list, V0_face_update_time, V0_face_file}) ->
    D_a_t_a = <<V0_rid:32, (protocol:pack(string, V0_srv_id))/binary, (protocol:pack(string, V0_name))/binary, V0_lev:16, V0_vip_lev:8, V0_face:32, V0_sex:8, V0_power:32, V0_rank:32, (protocol:pack(string, V0_gname))/binary, V0_avatar_id:32, V0_formation_type:8, V0_formation_lev:8, (length(V0_p_list)):16, (list_to_binary([<<V1_pos:8, V1_id:32, V1_bid:32, V1_lev:16, V1_quality:8, V1_star:8, V1_is_robot:8>> || {V1_pos, V1_id, V1_bid, V1_lev, V1_quality, V1_star, V1_is_robot} <- V0_p_list]))/binary, V0_face_update_time:32, (protocol:pack(string, V0_face_file))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24302:16, D_a_t_a/binary>>};

pack(24303, cli, {V0_rid, V0_srv_id}) ->
    D_a_t_a = <<V0_rid:32, (protocol:pack(string, V0_srv_id))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24303:16, D_a_t_a/binary>>};

pack(24303, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24303:16, D_a_t_a/binary>>};

pack(24304, cli, {}) ->
    {ok, <<2:32, 24304:16>>};

pack(24304, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24304:16, D_a_t_a/binary>>};

pack(24305, cli, {}) ->
    {ok, <<2:32, 24305:16>>};

pack(24305, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24305:16, D_a_t_a/binary>>};

pack(24306, cli, {}) ->
    {ok, <<2:32, 24306:16>>};

pack(24306, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24306:16, D_a_t_a/binary>>};

pack(24307, srv, {#sky_ladder_result{result = V0_result, id = {V0_rid, V0_srv_id}, def_name = V0_def_name, def_lev = V0_def_lev, def_face = V0_def_face, def_face_update_time = V0_def_face_update_time, def_face_file = V0_def_face_file, def_change_rank = V0_def_change_rank, def_rank = V0_def_rank, is_change_best_rank = V0_is_change_best_rank, atk_change_rank = V0_atk_change_rank, atk_rank = V0_atk_rank, reward = V0_reward}, V0_target_role_name, V0_hurt_statistics, V0_replay_id}) ->
    D_a_t_a = <<V0_result:8, V0_rid:32, (protocol:pack(string, V0_srv_id))/binary, (protocol:pack(string, V0_def_name))/binary, V0_def_lev:32, V0_def_face:32, V0_def_face_update_time:32, (protocol:pack(string, V0_def_face_file))/binary, V0_def_change_rank:32/signed, V0_def_rank:32, V0_is_change_best_rank:32, V0_atk_change_rank:32/signed, V0_atk_rank:32, (length(V0_reward)):16, (list_to_binary([<<V1_bid:32, V1_num:32>> || {V1_bid, V1_num} <- V0_reward]))/binary, (protocol:pack(string, V0_target_role_name))/binary, (length(V0_hurt_statistics)):16, (list_to_binary([<<V1_type:8, (length(V1_partner_hurts)):16, (list_to_binary([<<V2_rid:32, (protocol:pack(string, V2_srvid))/binary, V2_id:32, V2_bid:32, V2_star:32, V2_lev:32, V2_camp_type:32, V2_dps:32, V2_cure:32, (length(V2_ext_data)):16, (list_to_binary([<<V3_key:32, V3_val:32>> || {V3_key, V3_val} <- V2_ext_data]))/binary, V2_be_hurt:32>> || #partner_hurt{master_id = {V2_rid, V2_srvid}, id = V2_id, bid = V2_bid, star = V2_star, lev = V2_lev, camp_type = V2_camp_type, dps = V2_dps, cure = V2_cure, ext_data = V2_ext_data, be_hurt = V2_be_hurt} <- V1_partner_hurts]))/binary>> || {V1_type, V1_partner_hurts} <- V0_hurt_statistics]))/binary, V0_replay_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24307:16, D_a_t_a/binary>>};

pack(24308, cli, {}) ->
    {ok, <<2:32, 24308:16>>};

pack(24308, srv, {V0_rank_list}) ->
    D_a_t_a = <<(length(V0_rank_list)):16, (list_to_binary([<<V1_rid:32, (protocol:pack(string, V1_srv_id))/binary, (protocol:pack(string, V1_name))/binary, (protocol:pack(string, V1_gname))/binary, V1_rank:32, V1_lookid:32, V1_worship:32, V1_worship_status:8>> || {#sky_ladder_role{id = {V1_rid, V1_srv_id}, name = V1_name, gname = V1_gname, rank = V1_rank, lookid = V1_lookid}, V1_worship, V1_worship_status} <- V0_rank_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24308:16, D_a_t_a/binary>>};

pack(24309, cli, {}) ->
    {ok, <<2:32, 24309:16>>};

pack(24309, srv, {V0_rank, V0_best_rank, V0_rank_list}) ->
    D_a_t_a = <<V0_rank:16, V0_best_rank:16, (length(V0_rank_list)):16, (list_to_binary([<<V1_rid:32, (protocol:pack(string, V1_srv_id))/binary, (protocol:pack(string, V1_name))/binary, (protocol:pack(string, V1_gname))/binary, V1_lev:16, V1_face:32, V1_sex:8, V1_rank:16, V1_power:32, V1_avatar_id:32, V1_face_update_time:32, (protocol:pack(string, V1_face_file))/binary>> || #sky_ladder_role{id = {V1_rid, V1_srv_id}, name = V1_name, gname = V1_gname, lev = V1_lev, face = V1_face, sex = V1_sex, rank = V1_rank, power = V1_power, avatar_id = V1_avatar_id, face_update_time = V1_face_update_time, face_file = V1_face_file} <- V0_rank_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24309:16, D_a_t_a/binary>>};

pack(24310, cli, {}) ->
    {ok, <<2:32, 24310:16>>};

pack(24310, srv, {V0_replay_srv_id, V0_log_list}) ->
    D_a_t_a = <<(protocol:pack(string, V0_replay_srv_id))/binary, (length(V0_log_list)):16, (list_to_binary([<<V1_rid:32, (protocol:pack(string, V1_srv_id))/binary, (protocol:pack(string, V1_name))/binary, V1_lev:16, V1_sex:8, V1_face:32, V1_avatar_id:32, V1_power:32, V1_type:8, V1_ret:8, V1_rank_type:8, V1_rank:32, V1_replay_id:32, V1_time:32, V1_face_update_time:32, (protocol:pack(string, V1_face_file))/binary>> || #sky_ladder_pk_log{rid = {V1_rid, V1_srv_id}, name = V1_name, lev = V1_lev, sex = V1_sex, face = V1_face, avatar_id = V1_avatar_id, power = V1_power, type = V1_type, ret = V1_ret, rank_type = V1_rank_type, rank = V1_rank, replay_id = V1_replay_id, time = V1_time, face_update_time = V1_face_update_time, face_file = V1_face_file} <- V0_log_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24310:16, D_a_t_a/binary>>};

pack(24311, cli, {}) ->
    {ok, <<2:32, 24311:16>>};

pack(24311, srv, {V0_replay_srv_id, V0_log_list}) ->
    D_a_t_a = <<(protocol:pack(string, V0_replay_srv_id))/binary, (length(V0_log_list)):16, (list_to_binary([<<V1_atk_rid:32, (protocol:pack(string, V1_atk_srv_id))/binary, (protocol:pack(string, V1_atk_name))/binary, V1_atk_face:32, V1_atk_rank:32, V1_def_rid:32, (protocol:pack(string, V1_def_srv_id))/binary, (protocol:pack(string, V1_def_name))/binary, V1_def_face:32, V1_def_rank:32, V1_ret:8, V1_replay_id:32, V1_time:32, V1_atk_face_update_time:32, (protocol:pack(string, V1_atk_face_file))/binary, V1_def_face_update_time:32, (protocol:pack(string, V1_def_face_file))/binary>> || #sky_ladder_highlight{atk_id = {V1_atk_rid, V1_atk_srv_id}, atk_name = V1_atk_name, atk_face = V1_atk_face, atk_rank = V1_atk_rank, def_id = {V1_def_rid, V1_def_srv_id}, def_name = V1_def_name, def_face = V1_def_face, def_rank = V1_def_rank, ret = V1_ret, replay_id = V1_replay_id, time = V1_time, atk_face_update_time = V1_atk_face_update_time, atk_face_file = V1_atk_face_file, def_face_update_time = V1_def_face_update_time, def_face_file = V1_def_face_file} <- V0_log_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24311:16, D_a_t_a/binary>>};

pack(24312, cli, {}) ->
    {ok, <<2:32, 24312:16>>};

pack(24312, srv, {V0_code}) ->
    D_a_t_a = <<V0_code:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24312:16, D_a_t_a/binary>>};

pack(24313, cli, {}) ->
    {ok, <<2:32, 24313:16>>};

pack(24313, srv, {V0_code}) ->
    D_a_t_a = <<V0_code:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24313:16, D_a_t_a/binary>>};

pack(24314, cli, {}) ->
    {ok, <<2:32, 24314:16>>};

pack(24314, srv, {V0_code}) ->
    D_a_t_a = <<V0_code:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24314:16, D_a_t_a/binary>>};

pack(24315, cli, {}) ->
    {ok, <<2:32, 24315:16>>};

pack(24315, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24315:16, D_a_t_a/binary>>};

pack(24316, cli, {V0_rid, V0_srv_id, V0_pos}) ->
    D_a_t_a = <<V0_rid:32, (protocol:pack(string, V0_srv_id))/binary, V0_pos:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24316:16, D_a_t_a/binary>>};

pack(24316, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24316:16, D_a_t_a/binary>>};

pack(24317, cli, {}) ->
    {ok, <<2:32, 24317:16>>};

pack(24317, srv, {V0_code}) ->
    D_a_t_a = <<V0_code:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24317:16, D_a_t_a/binary>>};

pack(24318, cli, {V0_replay_id, V0_srv_id, V0_channel, V0_target_name}) ->
    D_a_t_a = <<V0_replay_id:32, (protocol:pack(string, V0_srv_id))/binary, V0_channel:16, (protocol:pack(string, V0_target_name))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24318:16, D_a_t_a/binary>>};

pack(24318, srv, {V0_result, V0_msg}) ->
    D_a_t_a = <<V0_result:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 24318:16, D_a_t_a/binary>>};

pack(Code, _Type, _Data) ->
    {error, {unknown_pack_command, Code}}.

%%----------------------------------------------------
%% @doc 解包命令
%%----------------------------------------------------
-spec unpack(srv | cli, non_neg_integer(), binary()) ->
    {ok, tuple()} | {error, {unknown_unpack_command, non_neg_integer()}}.

unpack(24300, srv, _B0) ->
    {ok, {}};

unpack(24300, cli, _B0) ->
    {V1_rank, _B1} = protocol:uint16(_B0),
    {V1_best_rank, _B2} = protocol:uint16(_B1),
    {V1_can_combat_num, _B3} = protocol:uint8(_B2),
    {V1_buy_combat_num, _B4} = protocol:uint8(_B3),
    {V1_ref_time, _B5} = protocol:int32(_B4),
    {V1_combat_time, _B6} = protocol:int32(_B5),
    {ok, {V1_rank, V1_best_rank, V1_can_combat_num, V1_buy_combat_num, V1_ref_time, V1_combat_time}};

unpack(24301, srv, _B0) ->
    {ok, {}};

unpack(24301, cli, _B0) ->
    {V1_f_list, _B15} = protocol:array(_B0, fun(_B1) ->
        {V2_rid, _B2} = protocol:uint32(_B1),
        {V2_srv_id, _B3} = protocol:string(_B2),
        {V2_idx, _B4} = protocol:uint8(_B3),
        {V2_name, _B5} = protocol:string(_B4),
        {V2_lev, _B6} = protocol:uint16(_B5),
        {V2_sex, _B7} = protocol:uint8(_B6),
        {V2_face, _B8} = protocol:uint32(_B7),
        {V2_power, _B9} = protocol:uint32(_B8),
        {V2_rank, _B10} = protocol:uint32(_B9),
        {V2_look, _B11} = protocol:uint32(_B10),
        {V2_face_update_time, _B12} = protocol:uint32(_B11),
        {V2_face_file, _B13} = protocol:string(_B12),
        {{V2_rid, V2_srv_id, V2_idx, V2_name, V2_lev, V2_sex, V2_face, V2_power, V2_rank, V2_look, V2_face_update_time, V2_face_file}, _B13}
    end),
    {V1_type, _B16} = protocol:uint8(_B15),
    {ok, {V1_f_list, V1_type}};

unpack(24302, srv, _B0) ->
    {V1_rid, _B1} = protocol:uint32(_B0),
    {V1_srv_id, _B2} = protocol:string(_B1),
    {ok, {V1_rid, V1_srv_id}};

unpack(24302, cli, _B0) ->
    {V1_rid, _B1} = protocol:uint32(_B0),
    {V1_srv_id, _B2} = protocol:string(_B1),
    {V1_name, _B3} = protocol:string(_B2),
    {V1_lev, _B4} = protocol:uint16(_B3),
    {V1_vip_lev, _B5} = protocol:uint8(_B4),
    {V1_face, _B6} = protocol:uint32(_B5),
    {V1_sex, _B7} = protocol:uint8(_B6),
    {V1_power, _B8} = protocol:uint32(_B7),
    {V1_rank, _B9} = protocol:uint32(_B8),
    {V1_gname, _B10} = protocol:string(_B9),
    {V1_avatar_id, _B11} = protocol:uint32(_B10),
    {V1_formation_type, _B12} = protocol:uint8(_B11),
    {V1_formation_lev, _B13} = protocol:uint8(_B12),
    {V1_p_list, _B23} = protocol:array(_B13, fun(_B14) ->
        {V2_pos, _B15} = protocol:uint8(_B14),
        {V2_id, _B16} = protocol:uint32(_B15),
        {V2_bid, _B17} = protocol:uint32(_B16),
        {V2_lev, _B18} = protocol:uint16(_B17),
        {V2_quality, _B19} = protocol:uint8(_B18),
        {V2_star, _B20} = protocol:uint8(_B19),
        {V2_is_robot, _B21} = protocol:uint8(_B20),
        {{V2_pos, V2_id, V2_bid, V2_lev, V2_quality, V2_star, V2_is_robot}, _B21}
    end),
    {V1_face_update_time, _B24} = protocol:uint32(_B23),
    {V1_face_file, _B25} = protocol:string(_B24),
    {ok, {V1_rid, V1_srv_id, V1_name, V1_lev, V1_vip_lev, V1_face, V1_sex, V1_power, V1_rank, V1_gname, V1_avatar_id, V1_formation_type, V1_formation_lev, V1_p_list, V1_face_update_time, V1_face_file}};

unpack(24303, srv, _B0) ->
    {V1_rid, _B1} = protocol:uint32(_B0),
    {V1_srv_id, _B2} = protocol:string(_B1),
    {ok, {V1_rid, V1_srv_id}};

unpack(24303, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(24304, srv, _B0) ->
    {ok, {}};

unpack(24304, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(24305, srv, _B0) ->
    {ok, {}};

unpack(24305, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(24306, srv, _B0) ->
    {ok, {}};

unpack(24306, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(24307, cli, _B0) ->
    {V1_result, _B1} = protocol:uint8(_B0),
    {V1_rid, _B2} = protocol:uint32(_B1),
    {V1_srv_id, _B3} = protocol:string(_B2),
    {V1_def_name, _B4} = protocol:string(_B3),
    {V1_def_lev, _B5} = protocol:uint32(_B4),
    {V1_def_face, _B6} = protocol:uint32(_B5),
    {V1_def_face_update_time, _B7} = protocol:uint32(_B6),
    {V1_def_face_file, _B8} = protocol:string(_B7),
    {V1_def_change_rank, _B9} = protocol:int32(_B8),
    {V1_def_rank, _B10} = protocol:uint32(_B9),
    {V1_is_change_best_rank, _B11} = protocol:uint32(_B10),
    {V1_atk_change_rank, _B12} = protocol:int32(_B11),
    {V1_atk_rank, _B13} = protocol:uint32(_B12),
    {V1_reward, _B18} = protocol:array(_B13, fun(_B14) ->
        {V2_bid, _B15} = protocol:uint32(_B14),
        {V2_num, _B16} = protocol:uint32(_B15),
        {{V2_bid, V2_num}, _B16}
    end),
    {V1_target_role_name, _B19} = protocol:string(_B18),
    {V1_hurt_statistics, _B41} = protocol:array(_B19, fun(_B20) ->
        {V2_type, _B21} = protocol:uint8(_B20),
        {V2_partner_hurts, _B39} = protocol:array(_B21, fun(_B22) ->
            {V3_rid, _B23} = protocol:uint32(_B22),
            {V3_srvid, _B24} = protocol:string(_B23),
            {V3_id, _B25} = protocol:uint32(_B24),
            {V3_bid, _B26} = protocol:uint32(_B25),
            {V3_star, _B27} = protocol:uint32(_B26),
            {V3_lev, _B28} = protocol:uint32(_B27),
            {V3_camp_type, _B29} = protocol:uint32(_B28),
            {V3_dps, _B30} = protocol:uint32(_B29),
            {V3_cure, _B31} = protocol:uint32(_B30),
            {V3_ext_data, _B36} = protocol:array(_B31, fun(_B32) ->
                {V4_key, _B33} = protocol:uint32(_B32),
                {V4_val, _B34} = protocol:uint32(_B33),
                {{V4_key, V4_val}, _B34}
            end),
            {V3_be_hurt, _B37} = protocol:uint32(_B36),
            {{V3_rid, V3_srvid, V3_id, V3_bid, V3_star, V3_lev, V3_camp_type, V3_dps, V3_cure, V3_ext_data, V3_be_hurt}, _B37}
        end),
        {{V2_type, V2_partner_hurts}, _B39}
    end),
    {V1_replay_id, _B42} = protocol:uint32(_B41),
    {ok, {V1_result, V1_rid, V1_srv_id, V1_def_name, V1_def_lev, V1_def_face, V1_def_face_update_time, V1_def_face_file, V1_def_change_rank, V1_def_rank, V1_is_change_best_rank, V1_atk_change_rank, V1_atk_rank, V1_reward, V1_target_role_name, V1_hurt_statistics, V1_replay_id}};

unpack(24308, srv, _B0) ->
    {ok, {}};

unpack(24308, cli, _B0) ->
    {V1_rank_list, _B11} = protocol:array(_B0, fun(_B1) ->
        {V2_rid, _B2} = protocol:uint32(_B1),
        {V2_srv_id, _B3} = protocol:string(_B2),
        {V2_name, _B4} = protocol:string(_B3),
        {V2_gname, _B5} = protocol:string(_B4),
        {V2_rank, _B6} = protocol:uint32(_B5),
        {V2_lookid, _B7} = protocol:uint32(_B6),
        {V2_worship, _B8} = protocol:uint32(_B7),
        {V2_worship_status, _B9} = protocol:uint8(_B8),
        {{V2_rid, V2_srv_id, V2_name, V2_gname, V2_rank, V2_lookid, V2_worship, V2_worship_status}, _B9}
    end),
    {ok, {V1_rank_list}};

unpack(24309, srv, _B0) ->
    {ok, {}};

unpack(24309, cli, _B0) ->
    {V1_rank, _B1} = protocol:uint16(_B0),
    {V1_best_rank, _B2} = protocol:uint16(_B1),
    {V1_rank_list, _B17} = protocol:array(_B2, fun(_B3) ->
        {V2_rid, _B4} = protocol:uint32(_B3),
        {V2_srv_id, _B5} = protocol:string(_B4),
        {V2_name, _B6} = protocol:string(_B5),
        {V2_gname, _B7} = protocol:string(_B6),
        {V2_lev, _B8} = protocol:uint16(_B7),
        {V2_face, _B9} = protocol:uint32(_B8),
        {V2_sex, _B10} = protocol:uint8(_B9),
        {V2_rank, _B11} = protocol:uint16(_B10),
        {V2_power, _B12} = protocol:uint32(_B11),
        {V2_avatar_id, _B13} = protocol:uint32(_B12),
        {V2_face_update_time, _B14} = protocol:uint32(_B13),
        {V2_face_file, _B15} = protocol:string(_B14),
        {{V2_rid, V2_srv_id, V2_name, V2_gname, V2_lev, V2_face, V2_sex, V2_rank, V2_power, V2_avatar_id, V2_face_update_time, V2_face_file}, _B15}
    end),
    {ok, {V1_rank, V1_best_rank, V1_rank_list}};

unpack(24310, srv, _B0) ->
    {ok, {}};

unpack(24310, cli, _B0) ->
    {V1_replay_srv_id, _B1} = protocol:string(_B0),
    {V1_log_list, _B20} = protocol:array(_B1, fun(_B2) ->
        {V2_rid, _B3} = protocol:uint32(_B2),
        {V2_srv_id, _B4} = protocol:string(_B3),
        {V2_name, _B5} = protocol:string(_B4),
        {V2_lev, _B6} = protocol:uint16(_B5),
        {V2_sex, _B7} = protocol:uint8(_B6),
        {V2_face, _B8} = protocol:uint32(_B7),
        {V2_avatar_id, _B9} = protocol:uint32(_B8),
        {V2_power, _B10} = protocol:uint32(_B9),
        {V2_type, _B11} = protocol:uint8(_B10),
        {V2_ret, _B12} = protocol:uint8(_B11),
        {V2_rank_type, _B13} = protocol:uint8(_B12),
        {V2_rank, _B14} = protocol:uint32(_B13),
        {V2_replay_id, _B15} = protocol:uint32(_B14),
        {V2_time, _B16} = protocol:uint32(_B15),
        {V2_face_update_time, _B17} = protocol:uint32(_B16),
        {V2_face_file, _B18} = protocol:string(_B17),
        {{V2_rid, V2_srv_id, V2_name, V2_lev, V2_sex, V2_face, V2_avatar_id, V2_power, V2_type, V2_ret, V2_rank_type, V2_rank, V2_replay_id, V2_time, V2_face_update_time, V2_face_file}, _B18}
    end),
    {ok, {V1_replay_srv_id, V1_log_list}};

unpack(24311, srv, _B0) ->
    {ok, {}};

unpack(24311, cli, _B0) ->
    {V1_replay_srv_id, _B1} = protocol:string(_B0),
    {V1_log_list, _B21} = protocol:array(_B1, fun(_B2) ->
        {V2_atk_rid, _B3} = protocol:uint32(_B2),
        {V2_atk_srv_id, _B4} = protocol:string(_B3),
        {V2_atk_name, _B5} = protocol:string(_B4),
        {V2_atk_face, _B6} = protocol:uint32(_B5),
        {V2_atk_rank, _B7} = protocol:uint32(_B6),
        {V2_def_rid, _B8} = protocol:uint32(_B7),
        {V2_def_srv_id, _B9} = protocol:string(_B8),
        {V2_def_name, _B10} = protocol:string(_B9),
        {V2_def_face, _B11} = protocol:uint32(_B10),
        {V2_def_rank, _B12} = protocol:uint32(_B11),
        {V2_ret, _B13} = protocol:uint8(_B12),
        {V2_replay_id, _B14} = protocol:uint32(_B13),
        {V2_time, _B15} = protocol:uint32(_B14),
        {V2_atk_face_update_time, _B16} = protocol:uint32(_B15),
        {V2_atk_face_file, _B17} = protocol:string(_B16),
        {V2_def_face_update_time, _B18} = protocol:uint32(_B17),
        {V2_def_face_file, _B19} = protocol:string(_B18),
        {{V2_atk_rid, V2_atk_srv_id, V2_atk_name, V2_atk_face, V2_atk_rank, V2_def_rid, V2_def_srv_id, V2_def_name, V2_def_face, V2_def_rank, V2_ret, V2_replay_id, V2_time, V2_atk_face_update_time, V2_atk_face_file, V2_def_face_update_time, V2_def_face_file}, _B19}
    end),
    {ok, {V1_replay_srv_id, V1_log_list}};

unpack(24312, srv, _B0) ->
    {ok, {}};

unpack(24312, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {ok, {V1_code}};

unpack(24313, srv, _B0) ->
    {ok, {}};

unpack(24313, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {ok, {V1_code}};

unpack(24314, srv, _B0) ->
    {ok, {}};

unpack(24314, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {ok, {V1_code}};

unpack(24315, srv, _B0) ->
    {ok, {}};

unpack(24315, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(24316, srv, _B0) ->
    {V1_rid, _B1} = protocol:uint32(_B0),
    {V1_srv_id, _B2} = protocol:string(_B1),
    {V1_pos, _B3} = protocol:uint8(_B2),
    {ok, {V1_rid, V1_srv_id, V1_pos}};

unpack(24316, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(24317, srv, _B0) ->
    {ok, {}};

unpack(24317, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {ok, {V1_code}};

unpack(24318, srv, _B0) ->
    {V1_replay_id, _B1} = protocol:uint32(_B0),
    {V1_srv_id, _B2} = protocol:string(_B1),
    {V1_channel, _B3} = protocol:uint16(_B2),
    {V1_target_name, _B4} = protocol:string(_B3),
    {ok, {V1_replay_id, V1_srv_id, V1_channel, V1_target_name}};

unpack(24318, cli, _B0) ->
    {V1_result, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_result, V1_msg}};

unpack(Code, _Type, _Data) ->
    {error, {unknown_unpack_command, Code}}.

%% 协议打包解释

pack_mate(_Code) -> <<0>>.

%% 数据版本转换处理

convert_data(_Code, Data) -> Data.
