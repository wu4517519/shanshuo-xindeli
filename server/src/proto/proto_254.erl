%%----------------------------------------------------
%% 活动boss 
%% 该文件由程序生成，不要手动修改
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(proto_254).
-export([
        pack/3
        ,unpack/3
        ,pack_mate/1
        ,convert_data/2
    ]
).
-include("combat.hrl").
-define(pcd(D, P, T), proto_lib:convert_data(D, P, T)).

%%----------------------------------------------------
%% @doc 打包命令
%%----------------------------------------------------
-spec pack(srv | cli, non_neg_integer(), tuple()) ->
    {ok, binary()} | {error, {unknown_pack_command, non_neg_integer()}}.

pack(25400, cli, {}) ->
    {ok, <<2:32, 25400:16>>};

pack(25400, srv, {V0_order, V0_score, V0_rank, V0_count}) ->
    D_a_t_a = <<V0_order:8, V0_score:32, V0_rank:32, V0_count:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 25400:16, D_a_t_a/binary>>};

pack(25401, cli, {}) ->
    {ok, <<2:32, 25401:16>>};

pack(25401, srv, {V0_order, V0_score, V0_rank, V0_count, V0_buy_count, V0_hp_per, V0_award_info}) ->
    D_a_t_a = <<V0_order:8, V0_score:32, V0_rank:32, V0_count:8, V0_buy_count:8, V0_hp_per:32, (length(V0_award_info)):16, (list_to_binary([<<V1_award_id:32>> || V1_award_id <- V0_award_info]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 25401:16, D_a_t_a/binary>>};

pack(25402, cli, {}) ->
    {ok, <<2:32, 25402:16>>};

pack(25402, srv, {V0_code, V0_msg, V0_count, V0_buy_count}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_count:8, V0_buy_count:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 25402:16, D_a_t_a/binary>>};

pack(25403, cli, {}) ->
    {ok, <<2:32, 25403:16>>};

pack(25403, srv, {V0_code, V0_msg, V0_award_info}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, (length(V0_award_info)):16, (list_to_binary([<<V1_award_id:32>> || V1_award_id <- V0_award_info]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 25403:16, D_a_t_a/binary>>};

pack(25404, cli, {}) ->
    {ok, <<2:32, 25404:16>>};

pack(25404, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 25404:16, D_a_t_a/binary>>};

pack(25405, cli, {}) ->
    {ok, <<2:32, 25405:16>>};

pack(25405, srv, {V0_result, V0_dps_score, V0_kill_score, V0_all_dps, V0_best_partner, V0_target_role_name, V0_hurt_statistics}) ->
    D_a_t_a = <<V0_result:8, V0_dps_score:32, V0_kill_score:32, V0_all_dps:32, V0_best_partner:32, (protocol:pack(string, V0_target_role_name))/binary, (length(V0_hurt_statistics)):16, (list_to_binary([<<V1_type:8, (length(V1_partner_hurts)):16, (list_to_binary([<<V2_rid:32, (protocol:pack(string, V2_srvid))/binary, V2_id:32, V2_bid:32, V2_star:32, V2_lev:32, V2_camp_type:32, V2_dps:32, V2_cure:32, (length(V2_ext_data)):16, (list_to_binary([<<V3_key:32, V3_val:32>> || {V3_key, V3_val} <- V2_ext_data]))/binary, V2_be_hurt:32>> || #partner_hurt{master_id = {V2_rid, V2_srvid}, id = V2_id, bid = V2_bid, star = V2_star, lev = V2_lev, camp_type = V2_camp_type, dps = V2_dps, cure = V2_cure, ext_data = V2_ext_data, be_hurt = V2_be_hurt} <- V1_partner_hurts]))/binary>> || {V1_type, V1_partner_hurts} <- V0_hurt_statistics]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 25405:16, D_a_t_a/binary>>};

pack(25410, cli, {}) ->
    {ok, <<2:32, 25410:16>>};

pack(25410, srv, {V0_round, V0_difficulty, V0_order, V0_order_type, V0_round_combat, V0_round_boss, V0_count, V0_buy_count, V0_endtime, V0_hp_per, V0_status}) ->
    D_a_t_a = <<V0_round:8, V0_difficulty:8, V0_order:8, V0_order_type:8, V0_round_combat:32, V0_round_boss:32, V0_count:8, V0_buy_count:8, V0_endtime:32, V0_hp_per:32, V0_status:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 25410:16, D_a_t_a/binary>>};

pack(25411, cli, {}) ->
    {ok, <<2:32, 25411:16>>};

pack(25411, srv, {V0_code, V0_msg, V0_count, V0_buy_count}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_count:8, V0_buy_count:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 25411:16, D_a_t_a/binary>>};

pack(25412, cli, {}) ->
    {ok, <<2:32, 25412:16>>};

pack(25412, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 25412:16, D_a_t_a/binary>>};

pack(25413, cli, {}) ->
    {ok, <<2:32, 25413:16>>};

pack(25413, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 25413:16, D_a_t_a/binary>>};

pack(25414, cli, {}) ->
    {ok, <<2:32, 25414:16>>};

pack(25414, srv, {V0_p_list}) ->
    D_a_t_a = <<(length(V0_p_list)):16, (list_to_binary([<<V1_id:32, V1_count:8>> || {V1_id, V1_count} <- V0_p_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 25414:16, D_a_t_a/binary>>};

pack(Code, _Type, _Data) ->
    {error, {unknown_pack_command, Code}}.

%%----------------------------------------------------
%% @doc 解包命令
%%----------------------------------------------------
-spec unpack(srv | cli, non_neg_integer(), binary()) ->
    {ok, tuple()} | {error, {unknown_unpack_command, non_neg_integer()}}.

unpack(25400, srv, _B0) ->
    {ok, {}};

unpack(25400, cli, _B0) ->
    {V1_order, _B1} = protocol:uint8(_B0),
    {V1_score, _B2} = protocol:uint32(_B1),
    {V1_rank, _B3} = protocol:uint32(_B2),
    {V1_count, _B4} = protocol:uint8(_B3),
    {ok, {V1_order, V1_score, V1_rank, V1_count}};

unpack(25401, srv, _B0) ->
    {ok, {}};

unpack(25401, cli, _B0) ->
    {V1_order, _B1} = protocol:uint8(_B0),
    {V1_score, _B2} = protocol:uint32(_B1),
    {V1_rank, _B3} = protocol:uint32(_B2),
    {V1_count, _B4} = protocol:uint8(_B3),
    {V1_buy_count, _B5} = protocol:uint8(_B4),
    {V1_hp_per, _B6} = protocol:uint32(_B5),
    {V1_award_info, _B10} = protocol:array(_B6, fun(_B7) ->
        {V2_award_id, _B8} = protocol:uint32(_B7),
        {V2_award_id, _B8}
    end),
    {ok, {V1_order, V1_score, V1_rank, V1_count, V1_buy_count, V1_hp_per, V1_award_info}};

unpack(25402, srv, _B0) ->
    {ok, {}};

unpack(25402, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_count, _B3} = protocol:uint8(_B2),
    {V1_buy_count, _B4} = protocol:uint8(_B3),
    {ok, {V1_code, V1_msg, V1_count, V1_buy_count}};

unpack(25403, srv, _B0) ->
    {ok, {}};

unpack(25403, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_award_info, _B6} = protocol:array(_B2, fun(_B3) ->
        {V2_award_id, _B4} = protocol:uint32(_B3),
        {V2_award_id, _B4}
    end),
    {ok, {V1_code, V1_msg, V1_award_info}};

unpack(25404, srv, _B0) ->
    {ok, {}};

unpack(25404, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(25405, srv, _B0) ->
    {ok, {}};

unpack(25405, cli, _B0) ->
    {V1_result, _B1} = protocol:uint8(_B0),
    {V1_dps_score, _B2} = protocol:uint32(_B1),
    {V1_kill_score, _B3} = protocol:uint32(_B2),
    {V1_all_dps, _B4} = protocol:uint32(_B3),
    {V1_best_partner, _B5} = protocol:uint32(_B4),
    {V1_target_role_name, _B6} = protocol:string(_B5),
    {V1_hurt_statistics, _B28} = protocol:array(_B6, fun(_B7) ->
        {V2_type, _B8} = protocol:uint8(_B7),
        {V2_partner_hurts, _B26} = protocol:array(_B8, fun(_B9) ->
            {V3_rid, _B10} = protocol:uint32(_B9),
            {V3_srvid, _B11} = protocol:string(_B10),
            {V3_id, _B12} = protocol:uint32(_B11),
            {V3_bid, _B13} = protocol:uint32(_B12),
            {V3_star, _B14} = protocol:uint32(_B13),
            {V3_lev, _B15} = protocol:uint32(_B14),
            {V3_camp_type, _B16} = protocol:uint32(_B15),
            {V3_dps, _B17} = protocol:uint32(_B16),
            {V3_cure, _B18} = protocol:uint32(_B17),
            {V3_ext_data, _B23} = protocol:array(_B18, fun(_B19) ->
                {V4_key, _B20} = protocol:uint32(_B19),
                {V4_val, _B21} = protocol:uint32(_B20),
                {{V4_key, V4_val}, _B21}
            end),
            {V3_be_hurt, _B24} = protocol:uint32(_B23),
            {{V3_rid, V3_srvid, V3_id, V3_bid, V3_star, V3_lev, V3_camp_type, V3_dps, V3_cure, V3_ext_data, V3_be_hurt}, _B24}
        end),
        {{V2_type, V2_partner_hurts}, _B26}
    end),
    {ok, {V1_result, V1_dps_score, V1_kill_score, V1_all_dps, V1_best_partner, V1_target_role_name, V1_hurt_statistics}};

unpack(25410, srv, _B0) ->
    {ok, {}};

unpack(25410, cli, _B0) ->
    {V1_round, _B1} = protocol:uint8(_B0),
    {V1_difficulty, _B2} = protocol:uint8(_B1),
    {V1_order, _B3} = protocol:uint8(_B2),
    {V1_order_type, _B4} = protocol:uint8(_B3),
    {V1_round_combat, _B5} = protocol:uint32(_B4),
    {V1_round_boss, _B6} = protocol:uint32(_B5),
    {V1_count, _B7} = protocol:uint8(_B6),
    {V1_buy_count, _B8} = protocol:uint8(_B7),
    {V1_endtime, _B9} = protocol:uint32(_B8),
    {V1_hp_per, _B10} = protocol:uint32(_B9),
    {V1_status, _B11} = protocol:uint8(_B10),
    {ok, {V1_round, V1_difficulty, V1_order, V1_order_type, V1_round_combat, V1_round_boss, V1_count, V1_buy_count, V1_endtime, V1_hp_per, V1_status}};

unpack(25411, srv, _B0) ->
    {ok, {}};

unpack(25411, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_count, _B3} = protocol:uint8(_B2),
    {V1_buy_count, _B4} = protocol:uint8(_B3),
    {ok, {V1_code, V1_msg, V1_count, V1_buy_count}};

unpack(25412, srv, _B0) ->
    {ok, {}};

unpack(25412, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(25413, srv, _B0) ->
    {ok, {}};

unpack(25413, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(25414, srv, _B0) ->
    {ok, {}};

unpack(25414, cli, _B0) ->
    {V1_p_list, _B5} = protocol:array(_B0, fun(_B1) ->
        {V2_id, _B2} = protocol:uint32(_B1),
        {V2_count, _B3} = protocol:uint8(_B2),
        {{V2_id, V2_count}, _B3}
    end),
    {ok, {V1_p_list}};

unpack(Code, _Type, _Data) ->
    {error, {unknown_unpack_command, Code}}.

%% 协议打包解释

pack_mate(_Code) -> <<0>>.

%% 数据版本转换处理

convert_data(_Code, Data) -> Data.
