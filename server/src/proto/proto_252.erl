%%----------------------------------------------------
%% 天界副本 
%% 该文件由程序生成，不要手动修改
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(proto_252).
-export([
        pack/3
        ,unpack/3
        ,pack_mate/1
        ,convert_data/2
    ]
).
-include("dungeon_heaven.hrl").
-include("combat.hrl").
-include("formation.hrl").
-include("holy_eqm.hrl").
-define(pcd(D, P, T), proto_lib:convert_data(D, P, T)).

%%----------------------------------------------------
%% @doc 打包命令
%%----------------------------------------------------
-spec pack(srv | cli, non_neg_integer(), tuple()) ->
    {ok, binary()} | {error, {unknown_pack_command, non_neg_integer()}}.

pack(25200, cli, {}) ->
    {ok, <<2:32, 25200:16>>};

pack(25200, srv, {V0_count, V0_buy_count, V0_max_dun_id, V0_chapter_info}) ->
    D_a_t_a = <<V0_count:8, V0_buy_count:8, V0_max_dun_id:32, (length(V0_chapter_info)):16, (list_to_binary([<<V1_id:32, V1_all_star:8, (length(V1_award_info)):16, (list_to_binary([<<V2_id:8, V2_flag:8>> || {V2_id, V2_flag} <- V1_award_info]))/binary, V1_is_finish:8>> || {V1_id, V1_all_star, V1_award_info, V1_is_finish} <- V0_chapter_info]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 25200:16, D_a_t_a/binary>>};

pack(25201, cli, {V0_id}) ->
    D_a_t_a = <<V0_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 25201:16, D_a_t_a/binary>>};

pack(25201, srv, {V0_id, V0_all_star, V0_dun_info}) ->
    D_a_t_a = <<V0_id:32, V0_all_star:8, (length(V0_dun_info)):16, (list_to_binary([<<V1_id:32, V1_state:32, V1_star:32, (length(V1_star_info)):16, (list_to_binary([<<V2_star_id:8, V2_flag:8>> || {V2_star_id, V2_flag} <- V1_star_info]))/binary>> || #heaven_dun{id = V1_id, state = V1_state, star = V1_star, star_info = V1_star_info} <- V0_dun_info]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 25201:16, D_a_t_a/binary>>};

pack(25203, cli, {}) ->
    {ok, <<2:32, 25203:16>>};

pack(25203, srv, {V0_count, V0_buy_count, V0_max_dun_id, V0_chapter_info}) ->
    D_a_t_a = <<V0_count:8, V0_buy_count:8, V0_max_dun_id:32, (length(V0_chapter_info)):16, (list_to_binary([<<V1_id:32, V1_all_star:8, (length(V1_award_info)):16, (list_to_binary([<<V2_id:8, V2_flag:8>> || {V2_id, V2_flag} <- V1_award_info]))/binary, V1_is_finish:8>> || {V1_id, V1_all_star, V1_award_info, V1_is_finish} <- V0_chapter_info]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 25203:16, D_a_t_a/binary>>};

pack(25204, cli, {}) ->
    {ok, <<2:32, 25204:16>>};

pack(25204, srv, {V0_id, V0_dun_info}) ->
    D_a_t_a = <<V0_id:32, (length(V0_dun_info)):16, (list_to_binary([<<V1_id:32, V1_state:32, V1_star:32, (length(V1_star_info)):16, (list_to_binary([<<V2_star_id:8, V2_flag:8>> || {V2_star_id, V2_flag} <- V1_star_info]))/binary>> || #heaven_dun{id = V1_id, state = V1_state, star = V1_star, star_info = V1_star_info} <- V0_dun_info]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 25204:16, D_a_t_a/binary>>};

pack(25205, cli, {V0_id, V0_order_id}) ->
    D_a_t_a = <<V0_id:32, V0_order_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 25205:16, D_a_t_a/binary>>};

pack(25205, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 25205:16, D_a_t_a/binary>>};

pack(25206, cli, {}) ->
    {ok, <<2:32, 25206:16>>};

pack(25206, srv, {V0_result, V0_id, V0_order_id, V0_star_info, V0_award, V0_all_hurt_statistics}) ->
    D_a_t_a = <<V0_result:8, V0_id:32, V0_order_id:32, (length(V0_star_info)):16, (list_to_binary([<<V1_id:32, V1_state:32>> || {V1_id, V1_state} <- V0_star_info]))/binary, (length(V0_award)):16, (list_to_binary([<<V1_item_id:32, V1_num:32>> || {V1_item_id, V1_num} <- V0_award]))/binary, (length(V0_all_hurt_statistics)):16, (list_to_binary([<<V1_type:8, V1_a_round:8, V1_b_round:8, (protocol:pack(string, V1_target_role_name))/binary, (length(V1_hurt_statistics)):16, (list_to_binary([<<V2_type:8, (length(V2_partner_hurts)):16, (list_to_binary([<<V3_rid:32, (protocol:pack(string, V3_srvid))/binary, V3_id:32, V3_bid:32, V3_star:32, V3_lev:32, V3_camp_type:32, V3_dps:32, V3_cure:32, (length(V3_ext_data)):16, (list_to_binary([<<V4_key:32, V4_val:32>> || {V4_key, V4_val} <- V3_ext_data]))/binary, V3_be_hurt:32>> || #partner_hurt{master_id = {V3_rid, V3_srvid}, id = V3_id, bid = V3_bid, star = V3_star, lev = V3_lev, camp_type = V3_camp_type, dps = V3_dps, cure = V3_cure, ext_data = V3_ext_data, be_hurt = V3_be_hurt} <- V2_partner_hurts]))/binary>> || {V2_type, V2_partner_hurts} <- V1_hurt_statistics]))/binary>> || {V1_type, V1_a_round, V1_b_round, V1_target_role_name, V1_hurt_statistics} <- V0_all_hurt_statistics]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 25206:16, D_a_t_a/binary>>};

pack(25207, cli, {}) ->
    {ok, <<2:32, 25207:16>>};

pack(25207, srv, {V0_code, V0_msg, V0_count, V0_buy_count}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_count:8, V0_buy_count:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 25207:16, D_a_t_a/binary>>};

pack(25208, cli, {V0_id, V0_order_id}) ->
    D_a_t_a = <<V0_id:32, V0_order_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 25208:16, D_a_t_a/binary>>};

pack(25208, srv, {V0_code, V0_msg, V0_count}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_count:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 25208:16, D_a_t_a/binary>>};

pack(25210, cli, {V0_type}) ->
    D_a_t_a = <<V0_type:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 25210:16, D_a_t_a/binary>>};

pack(25210, srv, {V0_type, V0_formations}) ->
    D_a_t_a = <<V0_type:8, (length(V0_formations)):16, (list_to_binary([<<V1_order:8, V1_formation_type:8, (length(V1_pos_info)):16, (list_to_binary([<<V2_pos:8, V2_id:32>> || #formation_pos{pos = V2_pos, id = V2_id} <- V1_pos_info]))/binary, V1_hallows_id:32>> || {V1_order, V1_formation_type, V1_pos_info, V1_hallows_id} <- V0_formations]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 25210:16, D_a_t_a/binary>>};

pack(25211, cli, {V0_type, V0_formations}) ->
    D_a_t_a = <<V0_type:8, (length(V0_formations)):16, (list_to_binary([<<V1_order:8, V1_formation_type:8, (length(V1_pos_info)):16, (list_to_binary([<<V2_pos:8, V2_id:32>> || {V2_pos, V2_id} <- V1_pos_info]))/binary, V1_hallows_id:32>> || {V1_order, V1_formation_type, V1_pos_info, V1_hallows_id} <- V0_formations]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 25211:16, D_a_t_a/binary>>};

pack(25211, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 25211:16, D_a_t_a/binary>>};

pack(25215, cli, {V0_id, V0_award_id}) ->
    D_a_t_a = <<V0_id:32, V0_award_id:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 25215:16, D_a_t_a/binary>>};

pack(25215, srv, {V0_code, V0_msg, V0_id, V0_award_info}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_id:32, (length(V0_award_info)):16, (list_to_binary([<<V1_id:8, V1_flag:8>> || {V1_id, V1_flag} <- V0_award_info]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 25215:16, D_a_t_a/binary>>};

pack(25216, cli, {}) ->
    {ok, <<2:32, 25216:16>>};

pack(25216, srv, {V0_combat_type, V0_flag}) ->
    D_a_t_a = <<V0_combat_type:32, V0_flag:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 25216:16, D_a_t_a/binary>>};

pack(25217, cli, {V0_group_id, V0_times, V0_recruit_type}) ->
    D_a_t_a = <<V0_group_id:16, V0_times:8, V0_recruit_type:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 25217:16, D_a_t_a/binary>>};

pack(25217, srv, {V0_group_id, V0_times, V0_recruit_type, V0_rewards}) ->
    D_a_t_a = <<V0_group_id:16, V0_times:8, V0_recruit_type:8, (length(V0_rewards)):16, (list_to_binary([<<V1_id:32, V1_base_id:32, V1_num:32>> || {V1_id, V1_base_id, V1_num} <- V0_rewards]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 25217:16, D_a_t_a/binary>>};

pack(25218, cli, {V0_type, V0_group_id}) ->
    D_a_t_a = <<V0_type:8, V0_group_id:16>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 25218:16, D_a_t_a/binary>>};

pack(25218, srv, {V0_type, V0_group_id, V0_log_list}) ->
    D_a_t_a = <<V0_type:8, V0_group_id:16, (length(V0_log_list)):16, (list_to_binary([<<(protocol:pack(string, V1_role_name))/binary, V1_bid:32, V1_num:32>> || {V1_role_name, V1_bid, V1_num} <- V0_log_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 25218:16, D_a_t_a/binary>>};

pack(25219, cli, {}) ->
    {ok, <<2:32, 25219:16>>};

pack(25219, srv, {V0_recruit_list}) ->
    D_a_t_a = <<(length(V0_recruit_list)):16, (list_to_binary([<<V1_group_id:16, V1_free_times:8, V1_reset_time:32, V1_baodi_count:32, (length(V1_lucky_holy_eqm)):16, (list_to_binary([<<V2_pos:8, V2_lucky_holy_eqm:32>> || {V2_pos, V2_lucky_holy_eqm} <- V1_lucky_holy_eqm]))/binary, V1_all_award_count:32, (length(V1_do_awards)):16, (list_to_binary([<<V2_award_id:32>> || V2_award_id <- V1_do_awards]))/binary, V1_day_count:32, V1_is_open:8>> || {V1_group_id, V1_free_times, V1_reset_time, V1_baodi_count, V1_lucky_holy_eqm, V1_all_award_count, V1_do_awards, V1_day_count, V1_is_open} <- V0_recruit_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 25219:16, D_a_t_a/binary>>};

pack(25220, cli, {}) ->
    {ok, <<2:32, 25220:16>>};

pack(25220, srv, {V0_num, V0_holy_eqm_set_cell}) ->
    D_a_t_a = <<V0_num:32, (length(V0_holy_eqm_set_cell)):16, (list_to_binary([<<V1_id:32, V1_partner_id:32, (protocol:pack(string, V1_name))/binary, (length(V1_list)):16, (list_to_binary([<<V2_partner_id:32, V2_item_id:32>> || {V2_partner_id, V2_item_id} <- V1_list]))/binary>> || #holy_eqm_set_cell{id = V1_id, partner_id = V1_partner_id, name = V1_name, list = V1_list} <- V0_holy_eqm_set_cell]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 25220:16, D_a_t_a/binary>>};

pack(25221, cli, {V0_id, V0_partner_id, V0_name, V0_holy_eqm}) ->
    D_a_t_a = <<V0_id:32, V0_partner_id:32, (protocol:pack(string, V0_name))/binary, (length(V0_holy_eqm)):16, (list_to_binary([<<V1_partner_id:32, V1_item_id:32>> || {V1_partner_id, V1_item_id} <- V0_holy_eqm]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 25221:16, D_a_t_a/binary>>};

pack(25221, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 25221:16, D_a_t_a/binary>>};

pack(25222, cli, {}) ->
    {ok, <<2:32, 25222:16>>};

pack(25222, srv, {V0_holy_eqm_set_cell}) ->
    D_a_t_a = <<(length(V0_holy_eqm_set_cell)):16, (list_to_binary([<<V1_id:32, V1_partner_id:32, (protocol:pack(string, V1_name))/binary, (length(V1_list)):16, (list_to_binary([<<V2_partner_id:32, V2_item_id:32>> || {V2_partner_id, V2_item_id} <- V1_list]))/binary>> || #holy_eqm_set_cell{id = V1_id, partner_id = V1_partner_id, name = V1_name, list = V1_list} <- V0_holy_eqm_set_cell]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 25222:16, D_a_t_a/binary>>};

pack(25223, cli, {}) ->
    {ok, <<2:32, 25223:16>>};

pack(25223, srv, {V0_code, V0_msg, V0_num}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_num:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 25223:16, D_a_t_a/binary>>};

pack(25224, cli, {V0_partner_id, V0_id}) ->
    D_a_t_a = <<V0_partner_id:32, V0_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 25224:16, D_a_t_a/binary>>};

pack(25224, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 25224:16, D_a_t_a/binary>>};

pack(25230, cli, {V0_group_id, V0_lucky_holy_eqm}) ->
    D_a_t_a = <<V0_group_id:16, (length(V0_lucky_holy_eqm)):16, (list_to_binary([<<V1_pos:8, V1_lucky_holy_eqm:32>> || {V1_pos, V1_lucky_holy_eqm} <- V0_lucky_holy_eqm]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 25230:16, D_a_t_a/binary>>};

pack(25230, srv, {V0_flag, V0_msg}) ->
    D_a_t_a = <<V0_flag:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 25230:16, D_a_t_a/binary>>};

pack(25231, cli, {V0_group_id, V0_id}) ->
    D_a_t_a = <<V0_group_id:16, V0_id:16>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 25231:16, D_a_t_a/binary>>};

pack(25231, srv, {V0_flag, V0_msg}) ->
    D_a_t_a = <<V0_flag:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 25231:16, D_a_t_a/binary>>};

pack(25232, cli, {}) ->
    {ok, <<2:32, 25232:16>>};

pack(25232, srv, {V0_score}) ->
    D_a_t_a = <<V0_score:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 25232:16, D_a_t_a/binary>>};

pack(Code, _Type, _Data) ->
    {error, {unknown_pack_command, Code}}.

%%----------------------------------------------------
%% @doc 解包命令
%%----------------------------------------------------
-spec unpack(srv | cli, non_neg_integer(), binary()) ->
    {ok, tuple()} | {error, {unknown_unpack_command, non_neg_integer()}}.

unpack(25200, srv, _B0) ->
    {ok, {}};

unpack(25200, cli, _B0) ->
    {V1_count, _B1} = protocol:uint8(_B0),
    {V1_buy_count, _B2} = protocol:uint8(_B1),
    {V1_max_dun_id, _B3} = protocol:uint32(_B2),
    {V1_chapter_info, _B14} = protocol:array(_B3, fun(_B4) ->
        {V2_id, _B5} = protocol:uint32(_B4),
        {V2_all_star, _B6} = protocol:uint8(_B5),
        {V2_award_info, _B11} = protocol:array(_B6, fun(_B7) ->
            {V3_id, _B8} = protocol:uint8(_B7),
            {V3_flag, _B9} = protocol:uint8(_B8),
            {{V3_id, V3_flag}, _B9}
        end),
        {V2_is_finish, _B12} = protocol:uint8(_B11),
        {{V2_id, V2_all_star, V2_award_info, V2_is_finish}, _B12}
    end),
    {ok, {V1_count, V1_buy_count, V1_max_dun_id, V1_chapter_info}};

unpack(25201, srv, _B0) ->
    {V1_id, _B1} = protocol:uint32(_B0),
    {ok, {V1_id}};

unpack(25201, cli, _B0) ->
    {V1_id, _B1} = protocol:uint32(_B0),
    {V1_all_star, _B2} = protocol:uint8(_B1),
    {V1_dun_info, _B13} = protocol:array(_B2, fun(_B3) ->
        {V2_id, _B4} = protocol:uint32(_B3),
        {V2_state, _B5} = protocol:uint32(_B4),
        {V2_star, _B6} = protocol:uint32(_B5),
        {V2_star_info, _B11} = protocol:array(_B6, fun(_B7) ->
            {V3_star_id, _B8} = protocol:uint8(_B7),
            {V3_flag, _B9} = protocol:uint8(_B8),
            {{V3_star_id, V3_flag}, _B9}
        end),
        {{V2_id, V2_state, V2_star, V2_star_info}, _B11}
    end),
    {ok, {V1_id, V1_all_star, V1_dun_info}};

unpack(25203, srv, _B0) ->
    {ok, {}};

unpack(25203, cli, _B0) ->
    {V1_count, _B1} = protocol:uint8(_B0),
    {V1_buy_count, _B2} = protocol:uint8(_B1),
    {V1_max_dun_id, _B3} = protocol:uint32(_B2),
    {V1_chapter_info, _B14} = protocol:array(_B3, fun(_B4) ->
        {V2_id, _B5} = protocol:uint32(_B4),
        {V2_all_star, _B6} = protocol:uint8(_B5),
        {V2_award_info, _B11} = protocol:array(_B6, fun(_B7) ->
            {V3_id, _B8} = protocol:uint8(_B7),
            {V3_flag, _B9} = protocol:uint8(_B8),
            {{V3_id, V3_flag}, _B9}
        end),
        {V2_is_finish, _B12} = protocol:uint8(_B11),
        {{V2_id, V2_all_star, V2_award_info, V2_is_finish}, _B12}
    end),
    {ok, {V1_count, V1_buy_count, V1_max_dun_id, V1_chapter_info}};

unpack(25204, srv, _B0) ->
    {ok, {}};

unpack(25204, cli, _B0) ->
    {V1_id, _B1} = protocol:uint32(_B0),
    {V1_dun_info, _B12} = protocol:array(_B1, fun(_B2) ->
        {V2_id, _B3} = protocol:uint32(_B2),
        {V2_state, _B4} = protocol:uint32(_B3),
        {V2_star, _B5} = protocol:uint32(_B4),
        {V2_star_info, _B10} = protocol:array(_B5, fun(_B6) ->
            {V3_star_id, _B7} = protocol:uint8(_B6),
            {V3_flag, _B8} = protocol:uint8(_B7),
            {{V3_star_id, V3_flag}, _B8}
        end),
        {{V2_id, V2_state, V2_star, V2_star_info}, _B10}
    end),
    {ok, {V1_id, V1_dun_info}};

unpack(25205, srv, _B0) ->
    {V1_id, _B1} = protocol:uint32(_B0),
    {V1_order_id, _B2} = protocol:uint32(_B1),
    {ok, {V1_id, V1_order_id}};

unpack(25205, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(25206, srv, _B0) ->
    {ok, {}};

unpack(25206, cli, _B0) ->
    {V1_result, _B1} = protocol:uint8(_B0),
    {V1_id, _B2} = protocol:uint32(_B1),
    {V1_order_id, _B3} = protocol:uint32(_B2),
    {V1_star_info, _B8} = protocol:array(_B3, fun(_B4) ->
        {V2_id, _B5} = protocol:uint32(_B4),
        {V2_state, _B6} = protocol:uint32(_B5),
        {{V2_id, V2_state}, _B6}
    end),
    {V1_award, _B13} = protocol:array(_B8, fun(_B9) ->
        {V2_item_id, _B10} = protocol:uint32(_B9),
        {V2_num, _B11} = protocol:uint32(_B10),
        {{V2_item_id, V2_num}, _B11}
    end),
    {V1_all_hurt_statistics, _B42} = protocol:array(_B13, fun(_B14) ->
        {V2_type, _B15} = protocol:uint8(_B14),
        {V2_a_round, _B16} = protocol:uint8(_B15),
        {V2_b_round, _B17} = protocol:uint8(_B16),
        {V2_target_role_name, _B18} = protocol:string(_B17),
        {V2_hurt_statistics, _B40} = protocol:array(_B18, fun(_B19) ->
            {V3_type, _B20} = protocol:uint8(_B19),
            {V3_partner_hurts, _B38} = protocol:array(_B20, fun(_B21) ->
                {V4_rid, _B22} = protocol:uint32(_B21),
                {V4_srvid, _B23} = protocol:string(_B22),
                {V4_id, _B24} = protocol:uint32(_B23),
                {V4_bid, _B25} = protocol:uint32(_B24),
                {V4_star, _B26} = protocol:uint32(_B25),
                {V4_lev, _B27} = protocol:uint32(_B26),
                {V4_camp_type, _B28} = protocol:uint32(_B27),
                {V4_dps, _B29} = protocol:uint32(_B28),
                {V4_cure, _B30} = protocol:uint32(_B29),
                {V4_ext_data, _B35} = protocol:array(_B30, fun(_B31) ->
                    {V5_key, _B32} = protocol:uint32(_B31),
                    {V5_val, _B33} = protocol:uint32(_B32),
                    {{V5_key, V5_val}, _B33}
                end),
                {V4_be_hurt, _B36} = protocol:uint32(_B35),
                {{V4_rid, V4_srvid, V4_id, V4_bid, V4_star, V4_lev, V4_camp_type, V4_dps, V4_cure, V4_ext_data, V4_be_hurt}, _B36}
            end),
            {{V3_type, V3_partner_hurts}, _B38}
        end),
        {{V2_type, V2_a_round, V2_b_round, V2_target_role_name, V2_hurt_statistics}, _B40}
    end),
    {ok, {V1_result, V1_id, V1_order_id, V1_star_info, V1_award, V1_all_hurt_statistics}};

unpack(25207, srv, _B0) ->
    {ok, {}};

unpack(25207, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_count, _B3} = protocol:uint8(_B2),
    {V1_buy_count, _B4} = protocol:uint8(_B3),
    {ok, {V1_code, V1_msg, V1_count, V1_buy_count}};

unpack(25208, srv, _B0) ->
    {V1_id, _B1} = protocol:uint32(_B0),
    {V1_order_id, _B2} = protocol:uint32(_B1),
    {ok, {V1_id, V1_order_id}};

unpack(25208, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_count, _B3} = protocol:uint8(_B2),
    {ok, {V1_code, V1_msg, V1_count}};

unpack(25210, srv, _B0) ->
    {V1_type, _B1} = protocol:uint8(_B0),
    {ok, {V1_type}};

unpack(25210, cli, _B0) ->
    {V1_type, _B1} = protocol:uint8(_B0),
    {V1_formations, _B12} = protocol:array(_B1, fun(_B2) ->
        {V2_order, _B3} = protocol:uint8(_B2),
        {V2_formation_type, _B4} = protocol:uint8(_B3),
        {V2_pos_info, _B9} = protocol:array(_B4, fun(_B5) ->
            {V3_pos, _B6} = protocol:uint8(_B5),
            {V3_id, _B7} = protocol:uint32(_B6),
            {{V3_pos, V3_id}, _B7}
        end),
        {V2_hallows_id, _B10} = protocol:uint32(_B9),
        {{V2_order, V2_formation_type, V2_pos_info, V2_hallows_id}, _B10}
    end),
    {ok, {V1_type, V1_formations}};

unpack(25211, srv, _B0) ->
    {V1_type, _B1} = protocol:uint8(_B0),
    {V1_formations, _B12} = protocol:array(_B1, fun(_B2) ->
        {V2_order, _B3} = protocol:uint8(_B2),
        {V2_formation_type, _B4} = protocol:uint8(_B3),
        {V2_pos_info, _B9} = protocol:array(_B4, fun(_B5) ->
            {V3_pos, _B6} = protocol:uint8(_B5),
            {V3_id, _B7} = protocol:uint32(_B6),
            {{V3_pos, V3_id}, _B7}
        end),
        {V2_hallows_id, _B10} = protocol:uint32(_B9),
        {{V2_order, V2_formation_type, V2_pos_info, V2_hallows_id}, _B10}
    end),
    {ok, {V1_type, V1_formations}};

unpack(25211, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(25215, srv, _B0) ->
    {V1_id, _B1} = protocol:uint32(_B0),
    {V1_award_id, _B2} = protocol:uint8(_B1),
    {ok, {V1_id, V1_award_id}};

unpack(25215, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_id, _B3} = protocol:uint32(_B2),
    {V1_award_info, _B8} = protocol:array(_B3, fun(_B4) ->
        {V2_id, _B5} = protocol:uint8(_B4),
        {V2_flag, _B6} = protocol:uint8(_B5),
        {{V2_id, V2_flag}, _B6}
    end),
    {ok, {V1_code, V1_msg, V1_id, V1_award_info}};

unpack(25216, srv, _B0) ->
    {ok, {}};

unpack(25216, cli, _B0) ->
    {V1_combat_type, _B1} = protocol:uint32(_B0),
    {V1_flag, _B2} = protocol:uint8(_B1),
    {ok, {V1_combat_type, V1_flag}};

unpack(25217, srv, _B0) ->
    {V1_group_id, _B1} = protocol:uint16(_B0),
    {V1_times, _B2} = protocol:uint8(_B1),
    {V1_recruit_type, _B3} = protocol:uint8(_B2),
    {ok, {V1_group_id, V1_times, V1_recruit_type}};

unpack(25217, cli, _B0) ->
    {V1_group_id, _B1} = protocol:uint16(_B0),
    {V1_times, _B2} = protocol:uint8(_B1),
    {V1_recruit_type, _B3} = protocol:uint8(_B2),
    {V1_rewards, _B9} = protocol:array(_B3, fun(_B4) ->
        {V2_id, _B5} = protocol:uint32(_B4),
        {V2_base_id, _B6} = protocol:uint32(_B5),
        {V2_num, _B7} = protocol:uint32(_B6),
        {{V2_id, V2_base_id, V2_num}, _B7}
    end),
    {ok, {V1_group_id, V1_times, V1_recruit_type, V1_rewards}};

unpack(25218, srv, _B0) ->
    {V1_type, _B1} = protocol:uint8(_B0),
    {V1_group_id, _B2} = protocol:uint16(_B1),
    {ok, {V1_type, V1_group_id}};

unpack(25218, cli, _B0) ->
    {V1_type, _B1} = protocol:uint8(_B0),
    {V1_group_id, _B2} = protocol:uint16(_B1),
    {V1_log_list, _B8} = protocol:array(_B2, fun(_B3) ->
        {V2_role_name, _B4} = protocol:string(_B3),
        {V2_bid, _B5} = protocol:uint32(_B4),
        {V2_num, _B6} = protocol:uint32(_B5),
        {{V2_role_name, V2_bid, V2_num}, _B6}
    end),
    {ok, {V1_type, V1_group_id, V1_log_list}};

unpack(25219, srv, _B0) ->
    {ok, {}};

unpack(25219, cli, _B0) ->
    {V1_recruit_list, _B19} = protocol:array(_B0, fun(_B1) ->
        {V2_group_id, _B2} = protocol:uint16(_B1),
        {V2_free_times, _B3} = protocol:uint8(_B2),
        {V2_reset_time, _B4} = protocol:uint32(_B3),
        {V2_baodi_count, _B5} = protocol:uint32(_B4),
        {V2_lucky_holy_eqm, _B10} = protocol:array(_B5, fun(_B6) ->
            {V3_pos, _B7} = protocol:uint8(_B6),
            {V3_lucky_holy_eqm, _B8} = protocol:uint32(_B7),
            {{V3_pos, V3_lucky_holy_eqm}, _B8}
        end),
        {V2_all_award_count, _B11} = protocol:uint32(_B10),
        {V2_do_awards, _B15} = protocol:array(_B11, fun(_B12) ->
            {V3_award_id, _B13} = protocol:uint32(_B12),
            {V3_award_id, _B13}
        end),
        {V2_day_count, _B16} = protocol:uint32(_B15),
        {V2_is_open, _B17} = protocol:uint8(_B16),
        {{V2_group_id, V2_free_times, V2_reset_time, V2_baodi_count, V2_lucky_holy_eqm, V2_all_award_count, V2_do_awards, V2_day_count, V2_is_open}, _B17}
    end),
    {ok, {V1_recruit_list}};

unpack(25220, srv, _B0) ->
    {ok, {}};

unpack(25220, cli, _B0) ->
    {V1_num, _B1} = protocol:uint32(_B0),
    {V1_holy_eqm_set_cell, _B12} = protocol:array(_B1, fun(_B2) ->
        {V2_id, _B3} = protocol:uint32(_B2),
        {V2_partner_id, _B4} = protocol:uint32(_B3),
        {V2_name, _B5} = protocol:string(_B4),
        {V2_list, _B10} = protocol:array(_B5, fun(_B6) ->
            {V3_partner_id, _B7} = protocol:uint32(_B6),
            {V3_item_id, _B8} = protocol:uint32(_B7),
            {{V3_partner_id, V3_item_id}, _B8}
        end),
        {{V2_id, V2_partner_id, V2_name, V2_list}, _B10}
    end),
    {ok, {V1_num, V1_holy_eqm_set_cell}};

unpack(25221, srv, _B0) ->
    {V1_id, _B1} = protocol:uint32(_B0),
    {V1_partner_id, _B2} = protocol:uint32(_B1),
    {V1_name, _B3} = protocol:string(_B2),
    {V1_holy_eqm, _B8} = protocol:array(_B3, fun(_B4) ->
        {V2_partner_id, _B5} = protocol:uint32(_B4),
        {V2_item_id, _B6} = protocol:uint32(_B5),
        {{V2_partner_id, V2_item_id}, _B6}
    end),
    {ok, {V1_id, V1_partner_id, V1_name, V1_holy_eqm}};

unpack(25221, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(25222, srv, _B0) ->
    {ok, {}};

unpack(25222, cli, _B0) ->
    {V1_holy_eqm_set_cell, _B11} = protocol:array(_B0, fun(_B1) ->
        {V2_id, _B2} = protocol:uint32(_B1),
        {V2_partner_id, _B3} = protocol:uint32(_B2),
        {V2_name, _B4} = protocol:string(_B3),
        {V2_list, _B9} = protocol:array(_B4, fun(_B5) ->
            {V3_partner_id, _B6} = protocol:uint32(_B5),
            {V3_item_id, _B7} = protocol:uint32(_B6),
            {{V3_partner_id, V3_item_id}, _B7}
        end),
        {{V2_id, V2_partner_id, V2_name, V2_list}, _B9}
    end),
    {ok, {V1_holy_eqm_set_cell}};

unpack(25223, srv, _B0) ->
    {ok, {}};

unpack(25223, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_num, _B3} = protocol:uint32(_B2),
    {ok, {V1_code, V1_msg, V1_num}};

unpack(25224, srv, _B0) ->
    {V1_partner_id, _B1} = protocol:uint32(_B0),
    {V1_id, _B2} = protocol:uint32(_B1),
    {ok, {V1_partner_id, V1_id}};

unpack(25224, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(25230, srv, _B0) ->
    {V1_group_id, _B1} = protocol:uint16(_B0),
    {V1_lucky_holy_eqm, _B6} = protocol:array(_B1, fun(_B2) ->
        {V2_pos, _B3} = protocol:uint8(_B2),
        {V2_lucky_holy_eqm, _B4} = protocol:uint32(_B3),
        {{V2_pos, V2_lucky_holy_eqm}, _B4}
    end),
    {ok, {V1_group_id, V1_lucky_holy_eqm}};

unpack(25230, cli, _B0) ->
    {V1_flag, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_flag, V1_msg}};

unpack(25231, srv, _B0) ->
    {V1_group_id, _B1} = protocol:uint16(_B0),
    {V1_id, _B2} = protocol:uint16(_B1),
    {ok, {V1_group_id, V1_id}};

unpack(25231, cli, _B0) ->
    {V1_flag, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_flag, V1_msg}};

unpack(25232, srv, _B0) ->
    {ok, {}};

unpack(25232, cli, _B0) ->
    {V1_score, _B1} = protocol:uint32(_B0),
    {ok, {V1_score}};

unpack(Code, _Type, _Data) ->
    {error, {unknown_unpack_command, Code}}.

%% 协议打包解释

pack_mate(_Code) -> <<0>>.

%% 数据版本转换处理

convert_data(_Code, Data) -> Data.
