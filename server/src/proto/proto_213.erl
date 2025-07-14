%%----------------------------------------------------
%% 联盟副本协议 
%% 该文件由程序生成，不要手动修改
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(proto_213).
-export([
        pack/3
        ,unpack/3
        ,pack_mate/1
        ,convert_data/2
    ]
).
-include("common.hrl").
-include("formation.hrl").
-include("guild_dun.hrl").
-include("combat.hrl").
-define(pcd(D, P, T), proto_lib:convert_data(D, P, T)).

%%----------------------------------------------------
%% @doc 打包命令
%%----------------------------------------------------
-spec pack(srv | cli, non_neg_integer(), tuple()) ->
    {ok, binary()} | {error, {unknown_pack_command, non_neg_integer()}}.

pack(21300, cli, {}) ->
    {ok, <<2:32, 21300:16>>};

pack(21300, srv, {V0_fid, V0_max_id, V0_count, V0_buy_count, V0_info, V0_combat_info, V0_buff_lev, V0_buff_end_time, V0_ref_time, V0_worship, V0_coldtime}) ->
    D_a_t_a = <<V0_fid:32, V0_max_id:32, V0_count:32, V0_buy_count:16, (length(V0_info)):16, (list_to_binary([<<V1_boss_id:32, V1_hp:32>> || {V1_boss_id, V1_hp} <- V0_info]))/binary, (length(V0_combat_info)):16, (list_to_binary([<<V1_boss_id:32, V1_dps:32>> || {V1_boss_id, V1_dps} <- V0_combat_info]))/binary, V0_buff_lev:16, V0_buff_end_time:32, V0_ref_time:32, V0_worship:32, V0_coldtime:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 21300:16, D_a_t_a/binary>>};

pack(21303, cli, {}) ->
    {ok, <<2:32, 21303:16>>};

pack(21303, srv, {V0_box_list}) ->
    D_a_t_a = <<(length(V0_box_list)):16, (list_to_binary([<<V1_fid:32, V1_num:32>> || {V1_fid, V1_num} <- V0_box_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 21303:16, D_a_t_a/binary>>};

pack(21304, cli, {V0_fid}) ->
    D_a_t_a = <<V0_fid:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 21304:16, D_a_t_a/binary>>};

pack(21304, srv, {V0_code, V0_msg, V0_fid, V0_num}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_fid:32, V0_num:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 21304:16, D_a_t_a/binary>>};

pack(21305, cli, {}) ->
    {ok, <<2:32, 21305:16>>};

pack(21305, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 21305:16, D_a_t_a/binary>>};

pack(21308, cli, {V0_boss_id, V0_formation_type, V0_pos_info, V0_hallows_id}) ->
    D_a_t_a = <<V0_boss_id:32, V0_formation_type:16, (length(V0_pos_info)):16, (list_to_binary([<<V1_pos:8, V1_id:32>> || #formation_pos{pos = V1_pos, id = V1_id} <- V0_pos_info]))/binary, V0_hallows_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 21308:16, D_a_t_a/binary>>};

pack(21308, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 21308:16, D_a_t_a/binary>>};

pack(21309, srv, {V0_bossid, V0_all_dps, V0_best_partner, V0_award_list, V0_target_role_name, V0_hurt_statistics}) ->
    D_a_t_a = <<V0_bossid:32, V0_all_dps:32, V0_best_partner:32, (length(V0_award_list)):16, (list_to_binary([<<V1_bid:32, V1_num:32>> || {V1_bid, V1_num} <- V0_award_list]))/binary, (protocol:pack(string, V0_target_role_name))/binary, (length(V0_hurt_statistics)):16, (list_to_binary([<<V1_type:8, (length(V1_partner_hurts)):16, (list_to_binary([<<V2_rid:32, (protocol:pack(string, V2_srvid))/binary, V2_id:32, V2_bid:32, V2_star:32, V2_lev:32, V2_camp_type:32, V2_dps:32, V2_cure:32, (length(V2_ext_data)):16, (list_to_binary([<<V3_key:32, V3_val:32>> || {V3_key, V3_val} <- V2_ext_data]))/binary, V2_be_hurt:32>> || #partner_hurt{master_id = {V2_rid, V2_srvid}, id = V2_id, bid = V2_bid, star = V2_star, lev = V2_lev, camp_type = V2_camp_type, dps = V2_dps, cure = V2_cure, ext_data = V2_ext_data, be_hurt = V2_be_hurt} <- V1_partner_hurts]))/binary>> || {V1_type, V1_partner_hurts} <- V0_hurt_statistics]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 21309:16, D_a_t_a/binary>>};

pack(21312, cli, {V0_type}) ->
    D_a_t_a = <<V0_type:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 21312:16, D_a_t_a/binary>>};

pack(21312, srv, {V0_code, V0_msg, V0_count, V0_buy_count, V0_type}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_count:16, V0_buy_count:16, V0_type:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 21312:16, D_a_t_a/binary>>};

pack(21317, cli, {V0_boss_id}) ->
    D_a_t_a = <<V0_boss_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 21317:16, D_a_t_a/binary>>};

pack(21317, srv, {V0_code, V0_msg, V0_do_count, V0_all_dps, V0_best_partner, V0_award_list, V0_target_role_name, V0_hurt_statistics}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_do_count:32, V0_all_dps:32, V0_best_partner:32, (length(V0_award_list)):16, (list_to_binary([<<V1_bid:32, V1_num:32>> || {V1_bid, V1_num} <- V0_award_list]))/binary, (protocol:pack(string, V0_target_role_name))/binary, (length(V0_hurt_statistics)):16, (list_to_binary([<<V1_type:8, (length(V1_partner_hurts)):16, (list_to_binary([<<V2_rid:32, (protocol:pack(string, V2_srvid))/binary, V2_id:32, V2_bid:32, V2_star:32, V2_lev:32, V2_camp_type:32, V2_dps:32, V2_cure:32, (length(V2_ext_data)):16, (list_to_binary([<<V3_key:32, V3_val:32>> || {V3_key, V3_val} <- V2_ext_data]))/binary, V2_be_hurt:32>> || #partner_hurt{master_id = {V2_rid, V2_srvid}, id = V2_id, bid = V2_bid, star = V2_star, lev = V2_lev, camp_type = V2_camp_type, dps = V2_dps, cure = V2_cure, ext_data = V2_ext_data, be_hurt = V2_be_hurt} <- V1_partner_hurts]))/binary>> || {V1_type, V1_partner_hurts} <- V0_hurt_statistics]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 21317:16, D_a_t_a/binary>>};

pack(21318, cli, {}) ->
    {ok, <<2:32, 21318:16>>};

pack(21318, srv, {V0_my_name, V0_my_rank, V0_my_max_id, V0_my_dps, {V0_r_rid, V0_r_srvid}, V0_r_name, V0_face_id, V0_lev, V0_power, V0_avatar_bid, V0_rank_guild}) ->
    D_a_t_a = <<(protocol:pack(string, V0_my_name))/binary, V0_my_rank:32, V0_my_max_id:8, V0_my_dps:32, V0_r_rid:32, (protocol:pack(string, V0_r_srvid))/binary, (protocol:pack(string, V0_r_name))/binary, V0_face_id:32, V0_lev:32, V0_power:32, V0_avatar_bid:32, (length(V0_rank_guild)):16, (list_to_binary([<<(protocol:pack(string, V1_name))/binary, V1_rank:8, (protocol:pack(string, V1_r_name))/binary, V1_max_id:32, V1_day_dps:32>> || #guild_dun_rank_guild{name = V1_name, rank = V1_rank, r_name = V1_r_name, max_id = V1_max_id, day_dps = V1_day_dps} <- V0_rank_guild]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 21318:16, D_a_t_a/binary>>};

pack(21319, cli, {V0_boss_id, V0_start_num, V0_end_num}) ->
    D_a_t_a = <<V0_boss_id:32, V0_start_num:32, V0_end_num:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 21319:16, D_a_t_a/binary>>};

pack(21319, srv, {V0_rank, V0_mydps, V0_worship, V0_day_worship, V0_rank_list}) ->
    D_a_t_a = <<V0_rank:32, V0_mydps:32, V0_worship:32, V0_day_worship:32, (length(V0_rank_list)):16, (list_to_binary([<<V1_rank:32, V1_r_rid:32, (protocol:pack(string, V1_r_srvid))/binary, (protocol:pack(string, V1_name))/binary, (protocol:pack(string, V1_family_name))/binary, V1_all_dps:32, V1_face_id:32, V1_lev:32, V1_power:32, V1_avatar_bid:32, V1_look_id:32, V1_face_update_time:32, (protocol:pack(string, V1_face_file))/binary, V1_worship:32, V1_worship_status:8>> || {#guild_dun_rank_role{rank = V1_rank, r_id = {V1_r_rid, V1_r_srvid}, name = V1_name, family_name = V1_family_name, all_dps = V1_all_dps, face_id = V1_face_id, lev = V1_lev, power = V1_power, avatar_bid = V1_avatar_bid, look_id = V1_look_id, face_update_time = V1_face_update_time, face_file = V1_face_file}, V1_worship, V1_worship_status} <- V0_rank_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 21319:16, D_a_t_a/binary>>};

pack(21320, cli, {}) ->
    {ok, <<2:32, 21320:16>>};

pack(21320, srv, {V0_award_list}) ->
    D_a_t_a = <<(length(V0_award_list)):16, (list_to_binary([<<V1_fid:32, V1_status:8>> || {V1_fid, V1_status} <- V0_award_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 21320:16, D_a_t_a/binary>>};

pack(21321, cli, {V0_fid}) ->
    D_a_t_a = <<V0_fid:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 21321:16, D_a_t_a/binary>>};

pack(21321, srv, {V0_fid, V0_code, V0_msg}) ->
    D_a_t_a = <<V0_fid:32, V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 21321:16, D_a_t_a/binary>>};

pack(21322, cli, {}) ->
    {ok, <<2:32, 21322:16>>};

pack(21322, srv, {V0_code}) ->
    D_a_t_a = <<V0_code:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 21322:16, D_a_t_a/binary>>};

pack(21323, cli, {}) ->
    {ok, <<2:32, 21323:16>>};

pack(21323, srv, {V0_code, V0_msg, V0_coldtime}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_coldtime:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 21323:16, D_a_t_a/binary>>};

pack(Code, _Type, _Data) ->
    {error, {unknown_pack_command, Code}}.

%%----------------------------------------------------
%% @doc 解包命令
%%----------------------------------------------------
-spec unpack(srv | cli, non_neg_integer(), binary()) ->
    {ok, tuple()} | {error, {unknown_unpack_command, non_neg_integer()}}.

unpack(21300, srv, _B0) ->
    {ok, {}};

unpack(21300, cli, _B0) ->
    {V1_fid, _B1} = protocol:uint32(_B0),
    {V1_max_id, _B2} = protocol:uint32(_B1),
    {V1_count, _B3} = protocol:uint32(_B2),
    {V1_buy_count, _B4} = protocol:uint16(_B3),
    {V1_info, _B9} = protocol:array(_B4, fun(_B5) ->
        {V2_boss_id, _B6} = protocol:uint32(_B5),
        {V2_hp, _B7} = protocol:uint32(_B6),
        {{V2_boss_id, V2_hp}, _B7}
    end),
    {V1_combat_info, _B14} = protocol:array(_B9, fun(_B10) ->
        {V2_boss_id, _B11} = protocol:uint32(_B10),
        {V2_dps, _B12} = protocol:uint32(_B11),
        {{V2_boss_id, V2_dps}, _B12}
    end),
    {V1_buff_lev, _B15} = protocol:uint16(_B14),
    {V1_buff_end_time, _B16} = protocol:uint32(_B15),
    {V1_ref_time, _B17} = protocol:uint32(_B16),
    {V1_worship, _B18} = protocol:uint32(_B17),
    {V1_coldtime, _B19} = protocol:uint32(_B18),
    {ok, {V1_fid, V1_max_id, V1_count, V1_buy_count, V1_info, V1_combat_info, V1_buff_lev, V1_buff_end_time, V1_ref_time, V1_worship, V1_coldtime}};

unpack(21303, srv, _B0) ->
    {ok, {}};

unpack(21303, cli, _B0) ->
    {V1_box_list, _B5} = protocol:array(_B0, fun(_B1) ->
        {V2_fid, _B2} = protocol:uint32(_B1),
        {V2_num, _B3} = protocol:uint32(_B2),
        {{V2_fid, V2_num}, _B3}
    end),
    {ok, {V1_box_list}};

unpack(21304, srv, _B0) ->
    {V1_fid, _B1} = protocol:uint32(_B0),
    {ok, {V1_fid}};

unpack(21304, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_fid, _B3} = protocol:uint32(_B2),
    {V1_num, _B4} = protocol:uint32(_B3),
    {ok, {V1_code, V1_msg, V1_fid, V1_num}};

unpack(21305, srv, _B0) ->
    {ok, {}};

unpack(21305, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(21308, srv, _B0) ->
    {V1_boss_id, _B1} = protocol:uint32(_B0),
    {V1_formation_type, _B2} = protocol:uint16(_B1),
    {V1_pos_info, _B7} = protocol:array(_B2, fun(_B3) ->
        {V2_pos, _B4} = protocol:uint8(_B3),
        {V2_id, _B5} = protocol:uint32(_B4),
        {{V2_pos, V2_id}, _B5}
    end),
    {V1_hallows_id, _B8} = protocol:uint32(_B7),
    {ok, {V1_boss_id, V1_formation_type, V1_pos_info, V1_hallows_id}};

unpack(21308, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(21309, cli, _B0) ->
    {V1_bossid, _B1} = protocol:uint32(_B0),
    {V1_all_dps, _B2} = protocol:uint32(_B1),
    {V1_best_partner, _B3} = protocol:uint32(_B2),
    {V1_award_list, _B8} = protocol:array(_B3, fun(_B4) ->
        {V2_bid, _B5} = protocol:uint32(_B4),
        {V2_num, _B6} = protocol:uint32(_B5),
        {{V2_bid, V2_num}, _B6}
    end),
    {V1_target_role_name, _B9} = protocol:string(_B8),
    {V1_hurt_statistics, _B31} = protocol:array(_B9, fun(_B10) ->
        {V2_type, _B11} = protocol:uint8(_B10),
        {V2_partner_hurts, _B29} = protocol:array(_B11, fun(_B12) ->
            {V3_rid, _B13} = protocol:uint32(_B12),
            {V3_srvid, _B14} = protocol:string(_B13),
            {V3_id, _B15} = protocol:uint32(_B14),
            {V3_bid, _B16} = protocol:uint32(_B15),
            {V3_star, _B17} = protocol:uint32(_B16),
            {V3_lev, _B18} = protocol:uint32(_B17),
            {V3_camp_type, _B19} = protocol:uint32(_B18),
            {V3_dps, _B20} = protocol:uint32(_B19),
            {V3_cure, _B21} = protocol:uint32(_B20),
            {V3_ext_data, _B26} = protocol:array(_B21, fun(_B22) ->
                {V4_key, _B23} = protocol:uint32(_B22),
                {V4_val, _B24} = protocol:uint32(_B23),
                {{V4_key, V4_val}, _B24}
            end),
            {V3_be_hurt, _B27} = protocol:uint32(_B26),
            {{V3_rid, V3_srvid, V3_id, V3_bid, V3_star, V3_lev, V3_camp_type, V3_dps, V3_cure, V3_ext_data, V3_be_hurt}, _B27}
        end),
        {{V2_type, V2_partner_hurts}, _B29}
    end),
    {ok, {V1_bossid, V1_all_dps, V1_best_partner, V1_award_list, V1_target_role_name, V1_hurt_statistics}};

unpack(21312, srv, _B0) ->
    {V1_type, _B1} = protocol:uint8(_B0),
    {ok, {V1_type}};

unpack(21312, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_count, _B3} = protocol:uint16(_B2),
    {V1_buy_count, _B4} = protocol:uint16(_B3),
    {V1_type, _B5} = protocol:uint8(_B4),
    {ok, {V1_code, V1_msg, V1_count, V1_buy_count, V1_type}};

unpack(21317, srv, _B0) ->
    {V1_boss_id, _B1} = protocol:uint32(_B0),
    {ok, {V1_boss_id}};

unpack(21317, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_do_count, _B3} = protocol:uint32(_B2),
    {V1_all_dps, _B4} = protocol:uint32(_B3),
    {V1_best_partner, _B5} = protocol:uint32(_B4),
    {V1_award_list, _B10} = protocol:array(_B5, fun(_B6) ->
        {V2_bid, _B7} = protocol:uint32(_B6),
        {V2_num, _B8} = protocol:uint32(_B7),
        {{V2_bid, V2_num}, _B8}
    end),
    {V1_target_role_name, _B11} = protocol:string(_B10),
    {V1_hurt_statistics, _B33} = protocol:array(_B11, fun(_B12) ->
        {V2_type, _B13} = protocol:uint8(_B12),
        {V2_partner_hurts, _B31} = protocol:array(_B13, fun(_B14) ->
            {V3_rid, _B15} = protocol:uint32(_B14),
            {V3_srvid, _B16} = protocol:string(_B15),
            {V3_id, _B17} = protocol:uint32(_B16),
            {V3_bid, _B18} = protocol:uint32(_B17),
            {V3_star, _B19} = protocol:uint32(_B18),
            {V3_lev, _B20} = protocol:uint32(_B19),
            {V3_camp_type, _B21} = protocol:uint32(_B20),
            {V3_dps, _B22} = protocol:uint32(_B21),
            {V3_cure, _B23} = protocol:uint32(_B22),
            {V3_ext_data, _B28} = protocol:array(_B23, fun(_B24) ->
                {V4_key, _B25} = protocol:uint32(_B24),
                {V4_val, _B26} = protocol:uint32(_B25),
                {{V4_key, V4_val}, _B26}
            end),
            {V3_be_hurt, _B29} = protocol:uint32(_B28),
            {{V3_rid, V3_srvid, V3_id, V3_bid, V3_star, V3_lev, V3_camp_type, V3_dps, V3_cure, V3_ext_data, V3_be_hurt}, _B29}
        end),
        {{V2_type, V2_partner_hurts}, _B31}
    end),
    {ok, {V1_code, V1_msg, V1_do_count, V1_all_dps, V1_best_partner, V1_award_list, V1_target_role_name, V1_hurt_statistics}};

unpack(21318, srv, _B0) ->
    {ok, {}};

unpack(21318, cli, _B0) ->
    {V1_my_name, _B1} = protocol:string(_B0),
    {V1_my_rank, _B2} = protocol:uint32(_B1),
    {V1_my_max_id, _B3} = protocol:uint8(_B2),
    {V1_my_dps, _B4} = protocol:uint32(_B3),
    {V1_r_rid, _B5} = protocol:uint32(_B4),
    {V1_r_srvid, _B6} = protocol:string(_B5),
    {V1_r_name, _B7} = protocol:string(_B6),
    {V1_face_id, _B8} = protocol:uint32(_B7),
    {V1_lev, _B9} = protocol:uint32(_B8),
    {V1_power, _B10} = protocol:uint32(_B9),
    {V1_avatar_bid, _B11} = protocol:uint32(_B10),
    {V1_rank_guild, _B19} = protocol:array(_B11, fun(_B12) ->
        {V2_name, _B13} = protocol:string(_B12),
        {V2_rank, _B14} = protocol:uint8(_B13),
        {V2_r_name, _B15} = protocol:string(_B14),
        {V2_max_id, _B16} = protocol:uint32(_B15),
        {V2_day_dps, _B17} = protocol:uint32(_B16),
        {{V2_name, V2_rank, V2_r_name, V2_max_id, V2_day_dps}, _B17}
    end),
    {ok, {V1_my_name, V1_my_rank, V1_my_max_id, V1_my_dps, V1_r_rid, V1_r_srvid, V1_r_name, V1_face_id, V1_lev, V1_power, V1_avatar_bid, V1_rank_guild}};

unpack(21319, srv, _B0) ->
    {V1_boss_id, _B1} = protocol:uint32(_B0),
    {V1_start_num, _B2} = protocol:uint32(_B1),
    {V1_end_num, _B3} = protocol:uint32(_B2),
    {ok, {V1_boss_id, V1_start_num, V1_end_num}};

unpack(21319, cli, _B0) ->
    {V1_rank, _B1} = protocol:uint32(_B0),
    {V1_mydps, _B2} = protocol:uint32(_B1),
    {V1_worship, _B3} = protocol:uint32(_B2),
    {V1_day_worship, _B4} = protocol:uint32(_B3),
    {V1_rank_list, _B22} = protocol:array(_B4, fun(_B5) ->
        {V2_rank, _B6} = protocol:uint32(_B5),
        {V2_r_rid, _B7} = protocol:uint32(_B6),
        {V2_r_srvid, _B8} = protocol:string(_B7),
        {V2_name, _B9} = protocol:string(_B8),
        {V2_family_name, _B10} = protocol:string(_B9),
        {V2_all_dps, _B11} = protocol:uint32(_B10),
        {V2_face_id, _B12} = protocol:uint32(_B11),
        {V2_lev, _B13} = protocol:uint32(_B12),
        {V2_power, _B14} = protocol:uint32(_B13),
        {V2_avatar_bid, _B15} = protocol:uint32(_B14),
        {V2_look_id, _B16} = protocol:uint32(_B15),
        {V2_face_update_time, _B17} = protocol:uint32(_B16),
        {V2_face_file, _B18} = protocol:string(_B17),
        {V2_worship, _B19} = protocol:uint32(_B18),
        {V2_worship_status, _B20} = protocol:uint8(_B19),
        {{V2_rank, V2_r_rid, V2_r_srvid, V2_name, V2_family_name, V2_all_dps, V2_face_id, V2_lev, V2_power, V2_avatar_bid, V2_look_id, V2_face_update_time, V2_face_file, V2_worship, V2_worship_status}, _B20}
    end),
    {ok, {V1_rank, V1_mydps, V1_worship, V1_day_worship, V1_rank_list}};

unpack(21320, srv, _B0) ->
    {ok, {}};

unpack(21320, cli, _B0) ->
    {V1_award_list, _B5} = protocol:array(_B0, fun(_B1) ->
        {V2_fid, _B2} = protocol:uint32(_B1),
        {V2_status, _B3} = protocol:uint8(_B2),
        {{V2_fid, V2_status}, _B3}
    end),
    {ok, {V1_award_list}};

unpack(21321, srv, _B0) ->
    {V1_fid, _B1} = protocol:uint32(_B0),
    {ok, {V1_fid}};

unpack(21321, cli, _B0) ->
    {V1_fid, _B1} = protocol:uint32(_B0),
    {V1_code, _B2} = protocol:uint8(_B1),
    {V1_msg, _B3} = protocol:string(_B2),
    {ok, {V1_fid, V1_code, V1_msg}};

unpack(21322, srv, _B0) ->
    {ok, {}};

unpack(21322, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {ok, {V1_code}};

unpack(21323, srv, _B0) ->
    {ok, {}};

unpack(21323, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_coldtime, _B3} = protocol:uint32(_B2),
    {ok, {V1_code, V1_msg, V1_coldtime}};

unpack(Code, _Type, _Data) ->
    {error, {unknown_unpack_command, Code}}.

%% 协议打包解释

pack_mate(_Code) -> <<0>>.

%% 数据版本转换处理

convert_data(_Code, Data) -> Data.
