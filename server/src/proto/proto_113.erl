%%----------------------------------------------------
%%  
%% 该文件由程序生成，不要手动修改
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(proto_113).
-export([
        pack/3
        ,unpack/3
        ,pack_mate/1
        ,convert_data/2
    ]
).
-include("formation.hrl").
-include("star.hrl").
-include("item.hrl").
-include("combat.hrl").
-define(pcd(D, P, T), proto_lib:convert_data(D, P, T)).

%%----------------------------------------------------
%% @doc 打包命令
%%----------------------------------------------------
-spec pack(srv | cli, non_neg_integer(), tuple()) ->
    {ok, binary()} | {error, {unknown_pack_command, non_neg_integer()}}.

pack(11300, cli, {}) ->
    {ok, <<2:32, 11300:16>>};

pack(11300, srv, {V0_star, V0_fetters}) ->
    D_a_t_a = <<(length(V0_star)):16, (list_to_binary([<<V1_set_id:32, (length(V1_add_attr)):16, (list_to_binary([<<V2_attr_id:32, V2_attr_val:32>> || {V2_attr_id, V2_attr_val} <- V1_add_attr]))/binary, V1_set_skill_id:32, V1_power:32, (length(V1_natals)):16, (list_to_binary([<<V2_id:32, V2_base_id:32, V2_type:32, V2_enchant:32, V2_break_count:32, V2_star_lev:32, V2_score:32, V2_all_score:32>> || #item{id = V2_id, base_id = V2_base_id, type = V2_type, enchant = V2_enchant, break_count = V2_break_count, star_lev = V2_star_lev, score = V2_score, all_score = V2_all_score} <- V1_natals]))/binary>> || #star{set_id = V1_set_id, add_attr = V1_add_attr, set_skill_id = V1_set_skill_id, power = V1_power, natals = V1_natals} <- V0_star]))/binary, (length(V0_fetters)):16, (list_to_binary([<<V1_set_id:32, V1_pos_id:32, V1_partner_id:32>> || {V1_set_id, V1_pos_id, V1_partner_id} <- V0_fetters]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11300:16, D_a_t_a/binary>>};

pack(11301, cli, {}) ->
    {ok, <<2:32, 11301:16>>};

pack(11301, srv, {#star{set_id = V0_set_id, add_attr = V0_add_attr, set_skill_id = V0_set_skill_id, power = V0_power, natals = V0_natals}}) ->
    D_a_t_a = <<V0_set_id:32, (length(V0_add_attr)):16, (list_to_binary([<<V1_attr_id:32, V1_attr_val:32>> || {V1_attr_id, V1_attr_val} <- V0_add_attr]))/binary, V0_set_skill_id:32, V0_power:32, (length(V0_natals)):16, (list_to_binary([<<V1_id:32, V1_base_id:32, V1_type:32, V1_enchant:32, V1_break_count:32, V1_star_lev:32, V1_score:32, V1_all_score:32>> || #item{id = V1_id, base_id = V1_base_id, type = V1_type, enchant = V1_enchant, break_count = V1_break_count, star_lev = V1_star_lev, score = V1_score, all_score = V1_all_score} <- V0_natals]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11301:16, D_a_t_a/binary>>};

pack(11302, cli, {V0_set_id, V0_pos_id, V0_partner_id}) ->
    D_a_t_a = <<V0_set_id:32, V0_pos_id:32, V0_partner_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11302:16, D_a_t_a/binary>>};

pack(11302, srv, {V0_result, V0_msg, V0_old_set_id, V0_fetter}) ->
    D_a_t_a = <<V0_result:8, (protocol:pack(string, V0_msg))/binary, V0_old_set_id:32, (length(V0_fetter)):16, (list_to_binary([<<V1_set_id:32, V1_pos_id:32, V1_partner_id:32>> || {V1_set_id, V1_pos_id, V1_partner_id} <- V0_fetter]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11302:16, D_a_t_a/binary>>};

pack(11303, cli, {V0_set_id, V0_pos_id, V0_partner_id}) ->
    D_a_t_a = <<V0_set_id:32, V0_pos_id:32, V0_partner_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11303:16, D_a_t_a/binary>>};

pack(11303, srv, {V0_result, V0_msg, V0_old_set_id, V0_fetter}) ->
    D_a_t_a = <<V0_result:8, (protocol:pack(string, V0_msg))/binary, V0_old_set_id:32, (length(V0_fetter)):16, (list_to_binary([<<V1_set_id:32, V1_pos_id:32, V1_partner_id:32>> || {V1_set_id, V1_pos_id, V1_partner_id} <- V0_fetter]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11303:16, D_a_t_a/binary>>};

pack(11304, cli, {V0_set_id, V0_id}) ->
    D_a_t_a = <<V0_set_id:32, V0_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11304:16, D_a_t_a/binary>>};

pack(11304, srv, {V0_result, V0_msg}) ->
    D_a_t_a = <<V0_result:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11304:16, D_a_t_a/binary>>};

pack(11305, cli, {V0_set_id, V0_id}) ->
    D_a_t_a = <<V0_set_id:32, V0_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11305:16, D_a_t_a/binary>>};

pack(11305, srv, {V0_result, V0_msg}) ->
    D_a_t_a = <<V0_result:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11305:16, D_a_t_a/binary>>};

pack(11306, cli, {V0_id, V0_set_id}) ->
    D_a_t_a = <<V0_id:32, V0_set_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11306:16, D_a_t_a/binary>>};

pack(11306, srv, {V0_result, V0_msg, V0_id}) ->
    D_a_t_a = <<V0_result:8, (protocol:pack(string, V0_msg))/binary, V0_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11306:16, D_a_t_a/binary>>};

pack(11307, cli, {V0_set_id}) ->
    D_a_t_a = <<V0_set_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11307:16, D_a_t_a/binary>>};

pack(11307, srv, {V0_result, V0_msg, V0_fetter}) ->
    D_a_t_a = <<V0_result:8, (protocol:pack(string, V0_msg))/binary, (length(V0_fetter)):16, (list_to_binary([<<V1_set_id:32, V1_pos_id:32, V1_partner_id:32>> || {V1_set_id, V1_pos_id, V1_partner_id} <- V0_fetter]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11307:16, D_a_t_a/binary>>};

pack(11308, cli, {}) ->
    {ok, <<2:32, 11308:16>>};

pack(11308, srv, {V0_star, V0_fetters}) ->
    D_a_t_a = <<(length(V0_star)):16, (list_to_binary([<<V1_set_id:32, (length(V1_add_attr)):16, (list_to_binary([<<V2_attr_id:32, V2_attr_val:32>> || {V2_attr_id, V2_attr_val} <- V1_add_attr]))/binary, V1_set_skill_id:32, V1_power:32, (length(V1_natals)):16, (list_to_binary([<<V2_id:32, V2_base_id:32, V2_type:32, V2_enchant:32, V2_break_count:32, V2_star_lev:32, V2_score:32, V2_all_score:32>> || #item{id = V2_id, base_id = V2_base_id, type = V2_type, enchant = V2_enchant, break_count = V2_break_count, star_lev = V2_star_lev, score = V2_score, all_score = V2_all_score} <- V1_natals]))/binary>> || #star{set_id = V1_set_id, add_attr = V1_add_attr, set_skill_id = V1_set_skill_id, power = V1_power, natals = V1_natals} <- V0_star]))/binary, (length(V0_fetters)):16, (list_to_binary([<<V1_set_id:32, V1_pos_id:32, V1_partner_id:32>> || {V1_set_id, V1_pos_id, V1_partner_id} <- V0_fetters]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11308:16, D_a_t_a/binary>>};

pack(11310, cli, {V0_set_id, V0_id}) ->
    D_a_t_a = <<V0_set_id:32, V0_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11310:16, D_a_t_a/binary>>};

pack(11310, srv, {V0_result, V0_msg, V0_set_id, V0_id, V0_lev}) ->
    D_a_t_a = <<V0_result:8, (protocol:pack(string, V0_msg))/binary, V0_set_id:32, V0_id:32, V0_lev:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11310:16, D_a_t_a/binary>>};

pack(11311, cli, {V0_set_id, V0_id}) ->
    D_a_t_a = <<V0_set_id:32, V0_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11311:16, D_a_t_a/binary>>};

pack(11311, srv, {V0_result, V0_msg, V0_set_id, V0_id}) ->
    D_a_t_a = <<V0_result:8, (protocol:pack(string, V0_msg))/binary, V0_set_id:32, V0_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11311:16, D_a_t_a/binary>>};

pack(11320, cli, {}) ->
    {ok, <<2:32, 11320:16>>};

pack(11320, srv, {V0_result, V0_msg, V0_max_tower, V0_count, V0_buy_count, V0_award_list}) ->
    D_a_t_a = <<V0_result:8, (protocol:pack(string, V0_msg))/binary, V0_max_tower:32, V0_count:32, V0_buy_count:32, (length(V0_award_list)):16, (list_to_binary([<<V1_id:32, V1_status:8>> || {V1_id, V1_status} <- V0_award_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11320:16, D_a_t_a/binary>>};

pack(11321, cli, {}) ->
    {ok, <<2:32, 11321:16>>};

pack(11321, srv, {V0_result, V0_msg, V0_count, V0_buy_count}) ->
    D_a_t_a = <<V0_result:8, (protocol:pack(string, V0_msg))/binary, V0_count:32, V0_buy_count:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11321:16, D_a_t_a/binary>>};

pack(11322, cli, {V0_tower}) ->
    D_a_t_a = <<V0_tower:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11322:16, D_a_t_a/binary>>};

pack(11322, srv, {V0_result, V0_msg}) ->
    D_a_t_a = <<V0_result:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11322:16, D_a_t_a/binary>>};

pack(11323, cli, {}) ->
    {ok, <<2:32, 11323:16>>};

pack(11323, srv, {V0_result, V0_max_tower, V0_tower, V0_timer, V0_count, V0_first_award, V0_award, V0_target_role_name, V0_hurt_statistics, V0_replay_id, V0_is_skip}) ->
    D_a_t_a = <<V0_result:8, V0_max_tower:32, V0_tower:32, V0_timer:32, V0_count:32, (length(V0_first_award)):16, (list_to_binary([<<V1_item_id:32, V1_num:32>> || {V1_item_id, V1_num} <- V0_first_award]))/binary, (length(V0_award)):16, (list_to_binary([<<V1_item_id:32, V1_num:32>> || {V1_item_id, V1_num} <- V0_award]))/binary, (protocol:pack(string, V0_target_role_name))/binary, (length(V0_hurt_statistics)):16, (list_to_binary([<<V1_type:8, (length(V1_partner_hurts)):16, (list_to_binary([<<V2_rid:32, (protocol:pack(string, V2_srvid))/binary, V2_id:32, V2_bid:32, V2_star:32, V2_lev:32, V2_camp_type:32, V2_dps:32, V2_cure:32, (length(V2_ext_data)):16, (list_to_binary([<<V3_key:32, V3_val:32>> || {V3_key, V3_val} <- V2_ext_data]))/binary, V2_be_hurt:32>> || #partner_hurt{master_id = {V2_rid, V2_srvid}, id = V2_id, bid = V2_bid, star = V2_star, lev = V2_lev, camp_type = V2_camp_type, dps = V2_dps, cure = V2_cure, ext_data = V2_ext_data, be_hurt = V2_be_hurt} <- V1_partner_hurts]))/binary>> || {V1_type, V1_partner_hurts} <- V0_hurt_statistics]))/binary, V0_replay_id:32, V0_is_skip:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11323:16, D_a_t_a/binary>>};

pack(11324, cli, {V0_tower}) ->
    D_a_t_a = <<V0_tower:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11324:16, D_a_t_a/binary>>};

pack(11324, srv, {V0_result, V0_msg, V0_count, V0_buy_count}) ->
    D_a_t_a = <<V0_result:8, (protocol:pack(string, V0_msg))/binary, V0_count:32, V0_buy_count:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11324:16, D_a_t_a/binary>>};

pack(11325, cli, {V0_tower}) ->
    D_a_t_a = <<V0_tower:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11325:16, D_a_t_a/binary>>};

pack(11325, srv, {V0_tower_replay_data, V0_m_replay_id, V0_my_time}) ->
    D_a_t_a = <<(length(V0_tower_replay_data)):16, (list_to_binary([<<V1_type:8, V1_rid:32, (protocol:pack(string, V1_sid))/binary, (protocol:pack(string, V1_name))/binary, V1_face_id:32, V1_power:32, V1_time:32, V1_replay_id:32, V1_face_update_time:32, (protocol:pack(string, V1_face_file))/binary>> || #tower_replay_data{type = V1_type, rid = V1_rid, sid = V1_sid, name = V1_name, face_id = V1_face_id, power = V1_power, time = V1_time, repaly_id = V1_replay_id, face_update_time = V1_face_update_time, face_file = V1_face_file} <- V0_tower_replay_data]))/binary, V0_m_replay_id:32, V0_my_time:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11325:16, D_a_t_a/binary>>};

pack(11326, cli, {}) ->
    {ok, <<2:32, 11326:16>>};

pack(11326, srv, {V0_tower}) ->
    D_a_t_a = <<V0_tower:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11326:16, D_a_t_a/binary>>};

pack(11327, cli, {}) ->
    {ok, <<2:32, 11327:16>>};

pack(11327, srv, {V0_rank_lists}) ->
    D_a_t_a = <<(length(V0_rank_lists)):16, (list_to_binary([<<V1_rid:32, (protocol:pack(string, V1_srv_id))/binary, (protocol:pack(string, V1_name))/binary, V1_rank:32, V1_tower:32>> || {V1_rid, V1_srv_id, V1_name, V1_rank, V1_tower} <- V0_rank_lists]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11327:16, D_a_t_a/binary>>};

pack(11328, cli, {V0_id}) ->
    D_a_t_a = <<V0_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11328:16, D_a_t_a/binary>>};

pack(11328, srv, {V0_result, V0_msg}) ->
    D_a_t_a = <<V0_result:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11328:16, D_a_t_a/binary>>};

pack(11329, cli, {}) ->
    {ok, <<2:32, 11329:16>>};

pack(11329, srv, {V0_award_list}) ->
    D_a_t_a = <<(length(V0_award_list)):16, (list_to_binary([<<V1_id:32, V1_status:8>> || {V1_id, V1_status} <- V0_award_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11329:16, D_a_t_a/binary>>};

pack(11330, cli, {}) ->
    {ok, <<2:32, 11330:16>>};

pack(11330, srv, {V0_quality, V0_luck, V0_end_count, V0_ref_count, V0_day_gold_count, V0_flag}) ->
    D_a_t_a = <<V0_quality:32, V0_luck:32, V0_end_count:32, V0_ref_count:32, V0_day_gold_count:32, V0_flag:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11330:16, D_a_t_a/binary>>};

pack(11331, cli, {V0_type, V0_count}) ->
    D_a_t_a = <<V0_type:8, V0_count:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11331:16, D_a_t_a/binary>>};

pack(11331, srv, {V0_result, V0_msg, V0_end_count, V0_quality, V0_day_gold_count, V0_flag, V0_award, V0_award2}) ->
    D_a_t_a = <<V0_result:8, (protocol:pack(string, V0_msg))/binary, V0_end_count:32, V0_quality:32, V0_day_gold_count:32, V0_flag:8, (length(V0_award)):16, (list_to_binary([<<V1_item_id:32, V1_num:32>> || {V1_item_id, V1_num} <- V0_award]))/binary, (length(V0_award2)):16, (list_to_binary([<<V1_item_id:32, V1_num:32>> || {V1_item_id, V1_num} <- V0_award2]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11331:16, D_a_t_a/binary>>};

pack(11332, cli, {}) ->
    {ok, <<2:32, 11332:16>>};

pack(11332, srv, {V0_result, V0_msg, V0_luck, V0_ref_count}) ->
    D_a_t_a = <<V0_result:8, (protocol:pack(string, V0_msg))/binary, V0_luck:32, V0_ref_count:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11332:16, D_a_t_a/binary>>};

pack(11333, cli, {V0_replay_id, V0_channel, V0_tower}) ->
    D_a_t_a = <<V0_replay_id:32, V0_channel:16, V0_tower:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11333:16, D_a_t_a/binary>>};

pack(11333, srv, {V0_result, V0_msg}) ->
    D_a_t_a = <<V0_result:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 11333:16, D_a_t_a/binary>>};

pack(Code, _Type, _Data) ->
    {error, {unknown_pack_command, Code}}.

%%----------------------------------------------------
%% @doc 解包命令
%%----------------------------------------------------
-spec unpack(srv | cli, non_neg_integer(), binary()) ->
    {ok, tuple()} | {error, {unknown_unpack_command, non_neg_integer()}}.

unpack(11300, srv, _B0) ->
    {ok, {}};

unpack(11300, cli, _B0) ->
    {V1_star, _B22} = protocol:array(_B0, fun(_B1) ->
        {V2_set_id, _B2} = protocol:uint32(_B1),
        {V2_add_attr, _B7} = protocol:array(_B2, fun(_B3) ->
            {V3_attr_id, _B4} = protocol:uint32(_B3),
            {V3_attr_val, _B5} = protocol:uint32(_B4),
            {{V3_attr_id, V3_attr_val}, _B5}
        end),
        {V2_set_skill_id, _B8} = protocol:uint32(_B7),
        {V2_power, _B9} = protocol:uint32(_B8),
        {V2_natals, _B20} = protocol:array(_B9, fun(_B10) ->
            {V3_id, _B11} = protocol:uint32(_B10),
            {V3_base_id, _B12} = protocol:uint32(_B11),
            {V3_type, _B13} = protocol:uint32(_B12),
            {V3_enchant, _B14} = protocol:uint32(_B13),
            {V3_break_count, _B15} = protocol:uint32(_B14),
            {V3_star_lev, _B16} = protocol:uint32(_B15),
            {V3_score, _B17} = protocol:uint32(_B16),
            {V3_all_score, _B18} = protocol:uint32(_B17),
            {{V3_id, V3_base_id, V3_type, V3_enchant, V3_break_count, V3_star_lev, V3_score, V3_all_score}, _B18}
        end),
        {{V2_set_id, V2_add_attr, V2_set_skill_id, V2_power, V2_natals}, _B20}
    end),
    {V1_fetters, _B28} = protocol:array(_B22, fun(_B23) ->
        {V2_set_id, _B24} = protocol:uint32(_B23),
        {V2_pos_id, _B25} = protocol:uint32(_B24),
        {V2_partner_id, _B26} = protocol:uint32(_B25),
        {{V2_set_id, V2_pos_id, V2_partner_id}, _B26}
    end),
    {ok, {V1_star, V1_fetters}};

unpack(11301, srv, _B0) ->
    {ok, {}};

unpack(11301, cli, _B0) ->
    {V1_set_id, _B1} = protocol:uint32(_B0),
    {V1_add_attr, _B6} = protocol:array(_B1, fun(_B2) ->
        {V2_attr_id, _B3} = protocol:uint32(_B2),
        {V2_attr_val, _B4} = protocol:uint32(_B3),
        {{V2_attr_id, V2_attr_val}, _B4}
    end),
    {V1_set_skill_id, _B7} = protocol:uint32(_B6),
    {V1_power, _B8} = protocol:uint32(_B7),
    {V1_natals, _B19} = protocol:array(_B8, fun(_B9) ->
        {V2_id, _B10} = protocol:uint32(_B9),
        {V2_base_id, _B11} = protocol:uint32(_B10),
        {V2_type, _B12} = protocol:uint32(_B11),
        {V2_enchant, _B13} = protocol:uint32(_B12),
        {V2_break_count, _B14} = protocol:uint32(_B13),
        {V2_star_lev, _B15} = protocol:uint32(_B14),
        {V2_score, _B16} = protocol:uint32(_B15),
        {V2_all_score, _B17} = protocol:uint32(_B16),
        {{V2_id, V2_base_id, V2_type, V2_enchant, V2_break_count, V2_star_lev, V2_score, V2_all_score}, _B17}
    end),
    {ok, {V1_set_id, V1_add_attr, V1_set_skill_id, V1_power, V1_natals}};

unpack(11302, srv, _B0) ->
    {V1_set_id, _B1} = protocol:uint32(_B0),
    {V1_pos_id, _B2} = protocol:uint32(_B1),
    {V1_partner_id, _B3} = protocol:uint32(_B2),
    {ok, {V1_set_id, V1_pos_id, V1_partner_id}};

unpack(11302, cli, _B0) ->
    {V1_result, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_old_set_id, _B3} = protocol:uint32(_B2),
    {V1_fetter, _B9} = protocol:array(_B3, fun(_B4) ->
        {V2_set_id, _B5} = protocol:uint32(_B4),
        {V2_pos_id, _B6} = protocol:uint32(_B5),
        {V2_partner_id, _B7} = protocol:uint32(_B6),
        {{V2_set_id, V2_pos_id, V2_partner_id}, _B7}
    end),
    {ok, {V1_result, V1_msg, V1_old_set_id, V1_fetter}};

unpack(11303, srv, _B0) ->
    {V1_set_id, _B1} = protocol:uint32(_B0),
    {V1_pos_id, _B2} = protocol:uint32(_B1),
    {V1_partner_id, _B3} = protocol:uint32(_B2),
    {ok, {V1_set_id, V1_pos_id, V1_partner_id}};

unpack(11303, cli, _B0) ->
    {V1_result, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_old_set_id, _B3} = protocol:uint32(_B2),
    {V1_fetter, _B9} = protocol:array(_B3, fun(_B4) ->
        {V2_set_id, _B5} = protocol:uint32(_B4),
        {V2_pos_id, _B6} = protocol:uint32(_B5),
        {V2_partner_id, _B7} = protocol:uint32(_B6),
        {{V2_set_id, V2_pos_id, V2_partner_id}, _B7}
    end),
    {ok, {V1_result, V1_msg, V1_old_set_id, V1_fetter}};

unpack(11304, srv, _B0) ->
    {V1_set_id, _B1} = protocol:uint32(_B0),
    {V1_id, _B2} = protocol:uint32(_B1),
    {ok, {V1_set_id, V1_id}};

unpack(11304, cli, _B0) ->
    {V1_result, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_result, V1_msg}};

unpack(11305, srv, _B0) ->
    {V1_set_id, _B1} = protocol:uint32(_B0),
    {V1_id, _B2} = protocol:uint32(_B1),
    {ok, {V1_set_id, V1_id}};

unpack(11305, cli, _B0) ->
    {V1_result, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_result, V1_msg}};

unpack(11306, srv, _B0) ->
    {V1_id, _B1} = protocol:uint32(_B0),
    {V1_set_id, _B2} = protocol:uint32(_B1),
    {ok, {V1_id, V1_set_id}};

unpack(11306, cli, _B0) ->
    {V1_result, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_id, _B3} = protocol:uint32(_B2),
    {ok, {V1_result, V1_msg, V1_id}};

unpack(11307, srv, _B0) ->
    {V1_set_id, _B1} = protocol:uint32(_B0),
    {ok, {V1_set_id}};

unpack(11307, cli, _B0) ->
    {V1_result, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_fetter, _B8} = protocol:array(_B2, fun(_B3) ->
        {V2_set_id, _B4} = protocol:uint32(_B3),
        {V2_pos_id, _B5} = protocol:uint32(_B4),
        {V2_partner_id, _B6} = protocol:uint32(_B5),
        {{V2_set_id, V2_pos_id, V2_partner_id}, _B6}
    end),
    {ok, {V1_result, V1_msg, V1_fetter}};

unpack(11308, srv, _B0) ->
    {ok, {}};

unpack(11308, cli, _B0) ->
    {V1_star, _B22} = protocol:array(_B0, fun(_B1) ->
        {V2_set_id, _B2} = protocol:uint32(_B1),
        {V2_add_attr, _B7} = protocol:array(_B2, fun(_B3) ->
            {V3_attr_id, _B4} = protocol:uint32(_B3),
            {V3_attr_val, _B5} = protocol:uint32(_B4),
            {{V3_attr_id, V3_attr_val}, _B5}
        end),
        {V2_set_skill_id, _B8} = protocol:uint32(_B7),
        {V2_power, _B9} = protocol:uint32(_B8),
        {V2_natals, _B20} = protocol:array(_B9, fun(_B10) ->
            {V3_id, _B11} = protocol:uint32(_B10),
            {V3_base_id, _B12} = protocol:uint32(_B11),
            {V3_type, _B13} = protocol:uint32(_B12),
            {V3_enchant, _B14} = protocol:uint32(_B13),
            {V3_break_count, _B15} = protocol:uint32(_B14),
            {V3_star_lev, _B16} = protocol:uint32(_B15),
            {V3_score, _B17} = protocol:uint32(_B16),
            {V3_all_score, _B18} = protocol:uint32(_B17),
            {{V3_id, V3_base_id, V3_type, V3_enchant, V3_break_count, V3_star_lev, V3_score, V3_all_score}, _B18}
        end),
        {{V2_set_id, V2_add_attr, V2_set_skill_id, V2_power, V2_natals}, _B20}
    end),
    {V1_fetters, _B28} = protocol:array(_B22, fun(_B23) ->
        {V2_set_id, _B24} = protocol:uint32(_B23),
        {V2_pos_id, _B25} = protocol:uint32(_B24),
        {V2_partner_id, _B26} = protocol:uint32(_B25),
        {{V2_set_id, V2_pos_id, V2_partner_id}, _B26}
    end),
    {ok, {V1_star, V1_fetters}};

unpack(11310, srv, _B0) ->
    {V1_set_id, _B1} = protocol:uint32(_B0),
    {V1_id, _B2} = protocol:uint32(_B1),
    {ok, {V1_set_id, V1_id}};

unpack(11310, cli, _B0) ->
    {V1_result, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_set_id, _B3} = protocol:uint32(_B2),
    {V1_id, _B4} = protocol:uint32(_B3),
    {V1_lev, _B5} = protocol:uint32(_B4),
    {ok, {V1_result, V1_msg, V1_set_id, V1_id, V1_lev}};

unpack(11311, srv, _B0) ->
    {V1_set_id, _B1} = protocol:uint32(_B0),
    {V1_id, _B2} = protocol:uint32(_B1),
    {ok, {V1_set_id, V1_id}};

unpack(11311, cli, _B0) ->
    {V1_result, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_set_id, _B3} = protocol:uint32(_B2),
    {V1_id, _B4} = protocol:uint32(_B3),
    {ok, {V1_result, V1_msg, V1_set_id, V1_id}};

unpack(11320, srv, _B0) ->
    {ok, {}};

unpack(11320, cli, _B0) ->
    {V1_result, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_max_tower, _B3} = protocol:uint32(_B2),
    {V1_count, _B4} = protocol:uint32(_B3),
    {V1_buy_count, _B5} = protocol:uint32(_B4),
    {V1_award_list, _B10} = protocol:array(_B5, fun(_B6) ->
        {V2_id, _B7} = protocol:uint32(_B6),
        {V2_status, _B8} = protocol:uint8(_B7),
        {{V2_id, V2_status}, _B8}
    end),
    {ok, {V1_result, V1_msg, V1_max_tower, V1_count, V1_buy_count, V1_award_list}};

unpack(11321, srv, _B0) ->
    {ok, {}};

unpack(11321, cli, _B0) ->
    {V1_result, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_count, _B3} = protocol:uint32(_B2),
    {V1_buy_count, _B4} = protocol:uint32(_B3),
    {ok, {V1_result, V1_msg, V1_count, V1_buy_count}};

unpack(11322, srv, _B0) ->
    {V1_tower, _B1} = protocol:uint32(_B0),
    {ok, {V1_tower}};

unpack(11322, cli, _B0) ->
    {V1_result, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_result, V1_msg}};

unpack(11323, srv, _B0) ->
    {ok, {}};

unpack(11323, cli, _B0) ->
    {V1_result, _B1} = protocol:uint8(_B0),
    {V1_max_tower, _B2} = protocol:uint32(_B1),
    {V1_tower, _B3} = protocol:uint32(_B2),
    {V1_timer, _B4} = protocol:uint32(_B3),
    {V1_count, _B5} = protocol:uint32(_B4),
    {V1_first_award, _B10} = protocol:array(_B5, fun(_B6) ->
        {V2_item_id, _B7} = protocol:uint32(_B6),
        {V2_num, _B8} = protocol:uint32(_B7),
        {{V2_item_id, V2_num}, _B8}
    end),
    {V1_award, _B15} = protocol:array(_B10, fun(_B11) ->
        {V2_item_id, _B12} = protocol:uint32(_B11),
        {V2_num, _B13} = protocol:uint32(_B12),
        {{V2_item_id, V2_num}, _B13}
    end),
    {V1_target_role_name, _B16} = protocol:string(_B15),
    {V1_hurt_statistics, _B38} = protocol:array(_B16, fun(_B17) ->
        {V2_type, _B18} = protocol:uint8(_B17),
        {V2_partner_hurts, _B36} = protocol:array(_B18, fun(_B19) ->
            {V3_rid, _B20} = protocol:uint32(_B19),
            {V3_srvid, _B21} = protocol:string(_B20),
            {V3_id, _B22} = protocol:uint32(_B21),
            {V3_bid, _B23} = protocol:uint32(_B22),
            {V3_star, _B24} = protocol:uint32(_B23),
            {V3_lev, _B25} = protocol:uint32(_B24),
            {V3_camp_type, _B26} = protocol:uint32(_B25),
            {V3_dps, _B27} = protocol:uint32(_B26),
            {V3_cure, _B28} = protocol:uint32(_B27),
            {V3_ext_data, _B33} = protocol:array(_B28, fun(_B29) ->
                {V4_key, _B30} = protocol:uint32(_B29),
                {V4_val, _B31} = protocol:uint32(_B30),
                {{V4_key, V4_val}, _B31}
            end),
            {V3_be_hurt, _B34} = protocol:uint32(_B33),
            {{V3_rid, V3_srvid, V3_id, V3_bid, V3_star, V3_lev, V3_camp_type, V3_dps, V3_cure, V3_ext_data, V3_be_hurt}, _B34}
        end),
        {{V2_type, V2_partner_hurts}, _B36}
    end),
    {V1_replay_id, _B39} = protocol:uint32(_B38),
    {V1_is_skip, _B40} = protocol:uint8(_B39),
    {ok, {V1_result, V1_max_tower, V1_tower, V1_timer, V1_count, V1_first_award, V1_award, V1_target_role_name, V1_hurt_statistics, V1_replay_id, V1_is_skip}};

unpack(11324, srv, _B0) ->
    {V1_tower, _B1} = protocol:uint32(_B0),
    {ok, {V1_tower}};

unpack(11324, cli, _B0) ->
    {V1_result, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_count, _B3} = protocol:uint32(_B2),
    {V1_buy_count, _B4} = protocol:uint32(_B3),
    {ok, {V1_result, V1_msg, V1_count, V1_buy_count}};

unpack(11325, srv, _B0) ->
    {V1_tower, _B1} = protocol:uint32(_B0),
    {ok, {V1_tower}};

unpack(11325, cli, _B0) ->
    {V1_tower_replay_data, _B13} = protocol:array(_B0, fun(_B1) ->
        {V2_type, _B2} = protocol:uint8(_B1),
        {V2_rid, _B3} = protocol:uint32(_B2),
        {V2_sid, _B4} = protocol:string(_B3),
        {V2_name, _B5} = protocol:string(_B4),
        {V2_face_id, _B6} = protocol:uint32(_B5),
        {V2_power, _B7} = protocol:uint32(_B6),
        {V2_time, _B8} = protocol:uint32(_B7),
        {V2_replay_id, _B9} = protocol:uint32(_B8),
        {V2_face_update_time, _B10} = protocol:uint32(_B9),
        {V2_face_file, _B11} = protocol:string(_B10),
        {{V2_type, V2_rid, V2_sid, V2_name, V2_face_id, V2_power, V2_time, V2_replay_id, V2_face_update_time, V2_face_file}, _B11}
    end),
    {V1_m_replay_id, _B14} = protocol:uint32(_B13),
    {V1_my_time, _B15} = protocol:uint32(_B14),
    {ok, {V1_tower_replay_data, V1_m_replay_id, V1_my_time}};

unpack(11326, srv, _B0) ->
    {ok, {}};

unpack(11326, cli, _B0) ->
    {V1_tower, _B1} = protocol:uint32(_B0),
    {ok, {V1_tower}};

unpack(11327, srv, _B0) ->
    {ok, {}};

unpack(11327, cli, _B0) ->
    {V1_rank_lists, _B8} = protocol:array(_B0, fun(_B1) ->
        {V2_rid, _B2} = protocol:uint32(_B1),
        {V2_srv_id, _B3} = protocol:string(_B2),
        {V2_name, _B4} = protocol:string(_B3),
        {V2_rank, _B5} = protocol:uint32(_B4),
        {V2_tower, _B6} = protocol:uint32(_B5),
        {{V2_rid, V2_srv_id, V2_name, V2_rank, V2_tower}, _B6}
    end),
    {ok, {V1_rank_lists}};

unpack(11328, srv, _B0) ->
    {V1_id, _B1} = protocol:uint32(_B0),
    {ok, {V1_id}};

unpack(11328, cli, _B0) ->
    {V1_result, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_result, V1_msg}};

unpack(11329, srv, _B0) ->
    {ok, {}};

unpack(11329, cli, _B0) ->
    {V1_award_list, _B5} = protocol:array(_B0, fun(_B1) ->
        {V2_id, _B2} = protocol:uint32(_B1),
        {V2_status, _B3} = protocol:uint8(_B2),
        {{V2_id, V2_status}, _B3}
    end),
    {ok, {V1_award_list}};

unpack(11330, srv, _B0) ->
    {ok, {}};

unpack(11330, cli, _B0) ->
    {V1_quality, _B1} = protocol:uint32(_B0),
    {V1_luck, _B2} = protocol:uint32(_B1),
    {V1_end_count, _B3} = protocol:uint32(_B2),
    {V1_ref_count, _B4} = protocol:uint32(_B3),
    {V1_day_gold_count, _B5} = protocol:uint32(_B4),
    {V1_flag, _B6} = protocol:uint8(_B5),
    {ok, {V1_quality, V1_luck, V1_end_count, V1_ref_count, V1_day_gold_count, V1_flag}};

unpack(11331, srv, _B0) ->
    {V1_type, _B1} = protocol:uint8(_B0),
    {V1_count, _B2} = protocol:uint8(_B1),
    {ok, {V1_type, V1_count}};

unpack(11331, cli, _B0) ->
    {V1_result, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_end_count, _B3} = protocol:uint32(_B2),
    {V1_quality, _B4} = protocol:uint32(_B3),
    {V1_day_gold_count, _B5} = protocol:uint32(_B4),
    {V1_flag, _B6} = protocol:uint8(_B5),
    {V1_award, _B11} = protocol:array(_B6, fun(_B7) ->
        {V2_item_id, _B8} = protocol:uint32(_B7),
        {V2_num, _B9} = protocol:uint32(_B8),
        {{V2_item_id, V2_num}, _B9}
    end),
    {V1_award2, _B16} = protocol:array(_B11, fun(_B12) ->
        {V2_item_id, _B13} = protocol:uint32(_B12),
        {V2_num, _B14} = protocol:uint32(_B13),
        {{V2_item_id, V2_num}, _B14}
    end),
    {ok, {V1_result, V1_msg, V1_end_count, V1_quality, V1_day_gold_count, V1_flag, V1_award, V1_award2}};

unpack(11332, srv, _B0) ->
    {ok, {}};

unpack(11332, cli, _B0) ->
    {V1_result, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_luck, _B3} = protocol:uint32(_B2),
    {V1_ref_count, _B4} = protocol:uint32(_B3),
    {ok, {V1_result, V1_msg, V1_luck, V1_ref_count}};

unpack(11333, srv, _B0) ->
    {V1_replay_id, _B1} = protocol:uint32(_B0),
    {V1_channel, _B2} = protocol:uint16(_B1),
    {V1_tower, _B3} = protocol:uint32(_B2),
    {ok, {V1_replay_id, V1_channel, V1_tower}};

unpack(11333, cli, _B0) ->
    {V1_result, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_result, V1_msg}};

unpack(Code, _Type, _Data) ->
    {error, {unknown_unpack_command, Code}}.

%% 协议打包解释

pack_mate(_Code) -> <<0>>.

%% 数据版本转换处理

convert_data(_Code, Data) -> Data.
