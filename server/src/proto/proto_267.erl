%%----------------------------------------------------
%% 开学副本 
%% 该文件由程序生成，不要手动修改
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(proto_267).
-export([
        pack/3
        ,unpack/3
        ,pack_mate/1
        ,convert_data/2
    ]
).
-include("common.hrl").
-include("quest.hrl").
-include("holiday_term_begins.hrl").
-include("combat.hrl").
-define(pcd(D, P, T), proto_lib:convert_data(D, P, T)).

%%----------------------------------------------------
%% @doc 打包命令
%%----------------------------------------------------
-spec pack(srv | cli, non_neg_integer(), tuple()) ->
    {ok, binary()} | {error, {unknown_pack_command, non_neg_integer()}}.

pack(26700, cli, {}) ->
    {ok, <<2:32, 26700:16>>};

pack(26700, srv, {V0_round, V0_end_time, V0_difficulty, V0_order, V0_cha_count, V0_buy_count, V0_hp_per, V0_boss_flag, V0_paper_sum, V0_boss_id, V0_boss_time, V0_boss_hp_per, V0_dps, V0_buff_per, V0_boss_rank}) ->
    D_a_t_a = <<V0_round:8, V0_end_time:32, V0_difficulty:32, V0_order:32, V0_cha_count:32, V0_buy_count:32, V0_hp_per:32, V0_boss_flag:8, V0_paper_sum:32, V0_boss_id:32, V0_boss_time:32, V0_boss_hp_per:32, V0_dps:32, V0_buff_per:32, V0_boss_rank:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26700:16, D_a_t_a/binary>>};

pack(26701, cli, {}) ->
    {ok, <<2:32, 26701:16>>};

pack(26701, srv, {V0_code, V0_msg, V0_count, V0_buy_count}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_count:32, V0_buy_count:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26701:16, D_a_t_a/binary>>};

pack(26702, cli, {}) ->
    {ok, <<2:32, 26702:16>>};

pack(26702, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26702:16, D_a_t_a/binary>>};

pack(26703, srv, {V0_bossid, V0_result, V0_award_list, V0_target_role_name, V0_hurt_statistics}) ->
    D_a_t_a = <<V0_bossid:32, V0_result:8, (length(V0_award_list)):16, (list_to_binary([<<V1_bid:32, V1_num:32>> || {V1_bid, V1_num} <- V0_award_list]))/binary, (protocol:pack(string, V0_target_role_name))/binary, (length(V0_hurt_statistics)):16, (list_to_binary([<<V1_type:8, (length(V1_partner_hurts)):16, (list_to_binary([<<V2_rid:32, (protocol:pack(string, V2_srvid))/binary, V2_id:32, V2_bid:32, V2_star:32, V2_lev:32, V2_camp_type:32, V2_dps:32, V2_cure:32, (length(V2_ext_data)):16, (list_to_binary([<<V3_key:32, V3_val:32>> || {V3_key, V3_val} <- V2_ext_data]))/binary, V2_be_hurt:32>> || #partner_hurt{master_id = {V2_rid, V2_srvid}, id = V2_id, bid = V2_bid, star = V2_star, lev = V2_lev, camp_type = V2_camp_type, dps = V2_dps, cure = V2_cure, ext_data = V2_ext_data, be_hurt = V2_be_hurt} <- V1_partner_hurts]))/binary>> || {V1_type, V1_partner_hurts} <- V0_hurt_statistics]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26703:16, D_a_t_a/binary>>};

pack(26704, cli, {V0_count}) ->
    D_a_t_a = <<V0_count:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26704:16, D_a_t_a/binary>>};

pack(26704, srv, {V0_code, V0_msg, V0_paper_sum}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_paper_sum:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26704:16, D_a_t_a/binary>>};

pack(26705, cli, {}) ->
    {ok, <<2:32, 26705:16>>};

pack(26705, srv, {V0_collect_schedule, V0_num}) ->
    D_a_t_a = <<(length(V0_collect_schedule)):16, (list_to_binary([<<V1_id:8, V1_staus:8>> || {V1_id, V1_staus} <- V0_collect_schedule]))/binary, V0_num:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26705:16, D_a_t_a/binary>>};

pack(26706, cli, {V0_id}) ->
    D_a_t_a = <<V0_id:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26706:16, D_a_t_a/binary>>};

pack(26706, srv, {V0_code, V0_msg, V0_id}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_id:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26706:16, D_a_t_a/binary>>};

pack(26707, cli, {}) ->
    {ok, <<2:32, 26707:16>>};

pack(26707, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26707:16, D_a_t_a/binary>>};

pack(26708, srv, {V0_bossid, V0_result, V0_all_dps, V0_best_partner, V0_award_list, V0_target_role_name, V0_hurt_statistics}) ->
    D_a_t_a = <<V0_bossid:32, V0_result:8, V0_all_dps:32, V0_best_partner:32, (length(V0_award_list)):16, (list_to_binary([<<V1_bid:32, V1_num:32>> || {V1_bid, V1_num} <- V0_award_list]))/binary, (protocol:pack(string, V0_target_role_name))/binary, (length(V0_hurt_statistics)):16, (list_to_binary([<<V1_type:8, (length(V1_partner_hurts)):16, (list_to_binary([<<V2_rid:32, (protocol:pack(string, V2_srvid))/binary, V2_id:32, V2_bid:32, V2_star:32, V2_lev:32, V2_camp_type:32, V2_dps:32, V2_cure:32, (length(V2_ext_data)):16, (list_to_binary([<<V3_key:32, V3_val:32>> || {V3_key, V3_val} <- V2_ext_data]))/binary, V2_be_hurt:32>> || #partner_hurt{master_id = {V2_rid, V2_srvid}, id = V2_id, bid = V2_bid, star = V2_star, lev = V2_lev, camp_type = V2_camp_type, dps = V2_dps, cure = V2_cure, ext_data = V2_ext_data, be_hurt = V2_be_hurt} <- V1_partner_hurts]))/binary>> || {V1_type, V1_partner_hurts} <- V0_hurt_statistics]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26708:16, D_a_t_a/binary>>};

pack(26709, cli, {}) ->
    {ok, <<2:32, 26709:16>>};

pack(26709, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26709:16, D_a_t_a/binary>>};

pack(26710, cli, {}) ->
    {ok, <<2:32, 26710:16>>};

pack(26710, srv, {V0_rank, V0_mydps, V0_rank_per, V0_next_power, V0_rank_list}) ->
    D_a_t_a = <<V0_rank:32, V0_mydps:64, V0_rank_per:32, V0_next_power:32, (length(V0_rank_list)):16, (list_to_binary([<<V1_rank:32, V1_r_rid:32, (protocol:pack(string, V1_r_srvid))/binary, (protocol:pack(string, V1_name))/binary, (protocol:pack(string, V1_family_name))/binary, V1_all_dps:64, V1_face_id:32, V1_lev:32, V1_power:32, V1_avatar_bid:32>> || #holiday_term_begins_boss_rank_role{rank = V1_rank, r_id = {V1_r_rid, V1_r_srvid}, name = V1_name, family_name = V1_family_name, all_dps = V1_all_dps, face_id = V1_face_id, lev = V1_lev, power = V1_power, avatar_bid = V1_avatar_bid} <- V0_rank_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26710:16, D_a_t_a/binary>>};

pack(26711, cli, {}) ->
    {ok, <<2:32, 26711:16>>};

pack(26711, srv, {V0_round, V0_rank, V0_count, V0_order}) ->
    D_a_t_a = <<V0_round:8, V0_rank:32, V0_count:32, V0_order:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26711:16, D_a_t_a/binary>>};

pack(26712, cli, {V0_num, V0_flag}) ->
    D_a_t_a = <<V0_num:16, V0_flag:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26712:16, D_a_t_a/binary>>};

pack(26712, srv, {V0_code, V0_msg, V0_flag}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_flag:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26712:16, D_a_t_a/binary>>};

pack(Code, _Type, _Data) ->
    {error, {unknown_pack_command, Code}}.

%%----------------------------------------------------
%% @doc 解包命令
%%----------------------------------------------------
-spec unpack(srv | cli, non_neg_integer(), binary()) ->
    {ok, tuple()} | {error, {unknown_unpack_command, non_neg_integer()}}.

unpack(26700, srv, _B0) ->
    {ok, {}};

unpack(26700, cli, _B0) ->
    {V1_round, _B1} = protocol:uint8(_B0),
    {V1_end_time, _B2} = protocol:uint32(_B1),
    {V1_difficulty, _B3} = protocol:uint32(_B2),
    {V1_order, _B4} = protocol:uint32(_B3),
    {V1_cha_count, _B5} = protocol:uint32(_B4),
    {V1_buy_count, _B6} = protocol:uint32(_B5),
    {V1_hp_per, _B7} = protocol:uint32(_B6),
    {V1_boss_flag, _B8} = protocol:uint8(_B7),
    {V1_paper_sum, _B9} = protocol:uint32(_B8),
    {V1_boss_id, _B10} = protocol:uint32(_B9),
    {V1_boss_time, _B11} = protocol:uint32(_B10),
    {V1_boss_hp_per, _B12} = protocol:uint32(_B11),
    {V1_dps, _B13} = protocol:uint32(_B12),
    {V1_buff_per, _B14} = protocol:uint32(_B13),
    {V1_boss_rank, _B15} = protocol:uint32(_B14),
    {ok, {V1_round, V1_end_time, V1_difficulty, V1_order, V1_cha_count, V1_buy_count, V1_hp_per, V1_boss_flag, V1_paper_sum, V1_boss_id, V1_boss_time, V1_boss_hp_per, V1_dps, V1_buff_per, V1_boss_rank}};

unpack(26701, srv, _B0) ->
    {ok, {}};

unpack(26701, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_count, _B3} = protocol:uint32(_B2),
    {V1_buy_count, _B4} = protocol:uint32(_B3),
    {ok, {V1_code, V1_msg, V1_count, V1_buy_count}};

unpack(26702, srv, _B0) ->
    {ok, {}};

unpack(26702, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(26703, cli, _B0) ->
    {V1_bossid, _B1} = protocol:uint32(_B0),
    {V1_result, _B2} = protocol:uint8(_B1),
    {V1_award_list, _B7} = protocol:array(_B2, fun(_B3) ->
        {V2_bid, _B4} = protocol:uint32(_B3),
        {V2_num, _B5} = protocol:uint32(_B4),
        {{V2_bid, V2_num}, _B5}
    end),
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
    {ok, {V1_bossid, V1_result, V1_award_list, V1_target_role_name, V1_hurt_statistics}};

unpack(26704, srv, _B0) ->
    {V1_count, _B1} = protocol:uint32(_B0),
    {ok, {V1_count}};

unpack(26704, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_paper_sum, _B3} = protocol:uint32(_B2),
    {ok, {V1_code, V1_msg, V1_paper_sum}};

unpack(26705, srv, _B0) ->
    {ok, {}};

unpack(26705, cli, _B0) ->
    {V1_collect_schedule, _B5} = protocol:array(_B0, fun(_B1) ->
        {V2_id, _B2} = protocol:uint8(_B1),
        {V2_staus, _B3} = protocol:uint8(_B2),
        {{V2_id, V2_staus}, _B3}
    end),
    {V1_num, _B6} = protocol:uint32(_B5),
    {ok, {V1_collect_schedule, V1_num}};

unpack(26706, srv, _B0) ->
    {V1_id, _B1} = protocol:uint8(_B0),
    {ok, {V1_id}};

unpack(26706, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_id, _B3} = protocol:uint8(_B2),
    {ok, {V1_code, V1_msg, V1_id}};

unpack(26707, srv, _B0) ->
    {ok, {}};

unpack(26707, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(26708, cli, _B0) ->
    {V1_bossid, _B1} = protocol:uint32(_B0),
    {V1_result, _B2} = protocol:uint8(_B1),
    {V1_all_dps, _B3} = protocol:uint32(_B2),
    {V1_best_partner, _B4} = protocol:uint32(_B3),
    {V1_award_list, _B9} = protocol:array(_B4, fun(_B5) ->
        {V2_bid, _B6} = protocol:uint32(_B5),
        {V2_num, _B7} = protocol:uint32(_B6),
        {{V2_bid, V2_num}, _B7}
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
    {ok, {V1_bossid, V1_result, V1_all_dps, V1_best_partner, V1_award_list, V1_target_role_name, V1_hurt_statistics}};

unpack(26709, srv, _B0) ->
    {ok, {}};

unpack(26709, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(26710, srv, _B0) ->
    {ok, {}};

unpack(26710, cli, _B0) ->
    {V1_rank, _B1} = protocol:uint32(_B0),
    {V1_mydps, _B2} = protocol:uint64(_B1),
    {V1_rank_per, _B3} = protocol:uint32(_B2),
    {V1_next_power, _B4} = protocol:uint32(_B3),
    {V1_rank_list, _B17} = protocol:array(_B4, fun(_B5) ->
        {V2_rank, _B6} = protocol:uint32(_B5),
        {V2_r_rid, _B7} = protocol:uint32(_B6),
        {V2_r_srvid, _B8} = protocol:string(_B7),
        {V2_name, _B9} = protocol:string(_B8),
        {V2_family_name, _B10} = protocol:string(_B9),
        {V2_all_dps, _B11} = protocol:uint64(_B10),
        {V2_face_id, _B12} = protocol:uint32(_B11),
        {V2_lev, _B13} = protocol:uint32(_B12),
        {V2_power, _B14} = protocol:uint32(_B13),
        {V2_avatar_bid, _B15} = protocol:uint32(_B14),
        {{V2_rank, V2_r_rid, V2_r_srvid, V2_name, V2_family_name, V2_all_dps, V2_face_id, V2_lev, V2_power, V2_avatar_bid}, _B15}
    end),
    {ok, {V1_rank, V1_mydps, V1_rank_per, V1_next_power, V1_rank_list}};

unpack(26711, srv, _B0) ->
    {ok, {}};

unpack(26711, cli, _B0) ->
    {V1_round, _B1} = protocol:uint8(_B0),
    {V1_rank, _B2} = protocol:uint32(_B1),
    {V1_count, _B3} = protocol:uint32(_B2),
    {V1_order, _B4} = protocol:uint8(_B3),
    {ok, {V1_round, V1_rank, V1_count, V1_order}};

unpack(26712, srv, _B0) ->
    {V1_num, _B1} = protocol:uint16(_B0),
    {V1_flag, _B2} = protocol:uint8(_B1),
    {ok, {V1_num, V1_flag}};

unpack(26712, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_flag, _B3} = protocol:uint8(_B2),
    {ok, {V1_code, V1_msg, V1_flag}};

unpack(Code, _Type, _Data) ->
    {error, {unknown_unpack_command, Code}}.

%% 协议打包解释

pack_mate(_Code) -> <<0>>.

%% 数据版本转换处理

convert_data(_Code, Data) -> Data.
