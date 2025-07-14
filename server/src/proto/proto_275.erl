%%----------------------------------------------------
%% 圣夜奇境boss 
%% 该文件由程序生成，不要手动修改
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(proto_275).
-export([
        pack/3
        ,unpack/3
        ,pack_mate/1
        ,convert_data/2
    ]
).
-include("formation.hrl").
-include("combat.hrl").
-define(pcd(D, P, T), proto_lib:convert_data(D, P, T)).

%%----------------------------------------------------
%% @doc 打包命令
%%----------------------------------------------------
-spec pack(srv | cli, non_neg_integer(), tuple()) ->
    {ok, binary()} | {error, {unknown_pack_command, non_neg_integer()}}.

pack(27500, cli, {V0_id}) ->
    D_a_t_a = <<V0_id:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27500:16, D_a_t_a/binary>>};

pack(27500, srv, {V0_flag, V0_end_time, V0_id, V0_develop, V0_boss_list}) ->
    D_a_t_a = <<V0_flag:8, V0_end_time:32, V0_id:8, V0_develop:32, (length(V0_boss_list)):16, (list_to_binary([<<V1_boss_id:32, V1_status:8, V1_hp:32, V1_max_hp:32>> || {V1_boss_id, V1_status, V1_hp, V1_max_hp} <- V0_boss_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27500:16, D_a_t_a/binary>>};

pack(27501, cli, {V0_id, V0_boss_id, V0_formation_type, V0_pos_info, V0_hallows_id}) ->
    D_a_t_a = <<V0_id:8, V0_boss_id:8, V0_formation_type:16, (length(V0_pos_info)):16, (list_to_binary([<<V1_pos:8, V1_id:32>> || #formation_pos{pos = V1_pos, id = V1_id} <- V0_pos_info]))/binary, V0_hallows_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27501:16, D_a_t_a/binary>>};

pack(27501, srv, {V0_flag, V0_msg}) ->
    D_a_t_a = <<V0_flag:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27501:16, D_a_t_a/binary>>};

pack(27502, cli, {V0_id}) ->
    D_a_t_a = <<V0_id:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27502:16, D_a_t_a/binary>>};

pack(27502, srv, {V0_id, V0_rank_list}) ->
    D_a_t_a = <<V0_id:8, (length(V0_rank_list)):16, (list_to_binary([<<V1_rid:32, (protocol:pack(string, V1_srv_id))/binary, (protocol:pack(string, V1_name))/binary, V1_dps:32, V1_lev:32, V1_face_id:32, V1_avatar_bid:32, V1_power:32, V1_rank:32, V1_worship_num:32, V1_worship_status:32>> || {{V1_rid, V1_srv_id}, V1_name, V1_dps, V1_lev, V1_face_id, V1_avatar_bid, V1_power, V1_rank, V1_worship_num, V1_worship_status} <- V0_rank_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27502:16, D_a_t_a/binary>>};

pack(27503, cli, {V0_id, V0_num}) ->
    D_a_t_a = <<V0_id:8, V0_num:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27503:16, D_a_t_a/binary>>};

pack(27503, srv, {V0_id, V0_guild_stage_rank, {{V0_r_gid, V0_r_srv_id}, V0_r_name, V0_r_dps, V0_r_rank, V0_r_leader_name, V0_r_member, V0_r_member_max, V0_r_lev}}) ->
    D_a_t_a = <<V0_id:8, (length(V0_guild_stage_rank)):16, (list_to_binary([<<V1_gid:32, (protocol:pack(string, V1_srv_id))/binary, (protocol:pack(string, V1_name))/binary, V1_dps:32, V1_rank:32, (protocol:pack(string, V1_leader_name))/binary, V1_member:32, V1_member_max:32, V1_lev:32>> || {{V1_gid, V1_srv_id}, V1_name, V1_dps, V1_rank, V1_leader_name, V1_member, V1_member_max, V1_lev} <- V0_guild_stage_rank]))/binary, V0_r_gid:32, (protocol:pack(string, V0_r_srv_id))/binary, (protocol:pack(string, V0_r_name))/binary, V0_r_dps:32, V0_r_rank:32, (protocol:pack(string, V0_r_leader_name))/binary, V0_r_member:32, V0_r_member_max:32, V0_r_lev:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27503:16, D_a_t_a/binary>>};

pack(27504, cli, {}) ->
    {ok, <<2:32, 27504:16>>};

pack(27504, srv, {V0_buffs}) ->
    D_a_t_a = <<(length(V0_buffs)):16, (list_to_binary([<<V1_buff_id:8, V1_val:32>> || {V1_buff_id, V1_val} <- V0_buffs]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27504:16, D_a_t_a/binary>>};

pack(27505, cli, {}) ->
    {ok, <<2:32, 27505:16>>};

pack(27505, srv, {V0_kill_num, V0_all_num}) ->
    D_a_t_a = <<V0_kill_num:8, V0_all_num:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27505:16, D_a_t_a/binary>>};

pack(27506, cli, {}) ->
    {ok, <<2:32, 27506:16>>};

pack(27506, srv, {V0_id, V0_boss_id, V0_all_dps, V0_best_partner, V0_award_list, V0_target_role_name, V0_hurt_statistics}) ->
    D_a_t_a = <<V0_id:8, V0_boss_id:8, V0_all_dps:32, V0_best_partner:32, (length(V0_award_list)):16, (list_to_binary([<<V1_bid:32, V1_num:32>> || {V1_bid, V1_num} <- V0_award_list]))/binary, (protocol:pack(string, V0_target_role_name))/binary, (length(V0_hurt_statistics)):16, (list_to_binary([<<V1_type:8, (length(V1_partner_hurts)):16, (list_to_binary([<<V2_rid:32, (protocol:pack(string, V2_srvid))/binary, V2_id:32, V2_bid:32, V2_star:32, V2_lev:32, V2_camp_type:32, V2_dps:32, V2_cure:32, (length(V2_ext_data)):16, (list_to_binary([<<V3_key:32, V3_val:32>> || {V3_key, V3_val} <- V2_ext_data]))/binary, V2_be_hurt:32>> || #partner_hurt{master_id = {V2_rid, V2_srvid}, id = V2_id, bid = V2_bid, star = V2_star, lev = V2_lev, camp_type = V2_camp_type, dps = V2_dps, cure = V2_cure, ext_data = V2_ext_data, be_hurt = V2_be_hurt} <- V1_partner_hurts]))/binary>> || {V1_type, V1_partner_hurts} <- V0_hurt_statistics]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27506:16, D_a_t_a/binary>>};

pack(Code, _Type, _Data) ->
    {error, {unknown_pack_command, Code}}.

%%----------------------------------------------------
%% @doc 解包命令
%%----------------------------------------------------
-spec unpack(srv | cli, non_neg_integer(), binary()) ->
    {ok, tuple()} | {error, {unknown_unpack_command, non_neg_integer()}}.

unpack(27500, srv, _B0) ->
    {V1_id, _B1} = protocol:uint8(_B0),
    {ok, {V1_id}};

unpack(27500, cli, _B0) ->
    {V1_flag, _B1} = protocol:uint8(_B0),
    {V1_end_time, _B2} = protocol:uint32(_B1),
    {V1_id, _B3} = protocol:uint8(_B2),
    {V1_develop, _B4} = protocol:uint32(_B3),
    {V1_boss_list, _B11} = protocol:array(_B4, fun(_B5) ->
        {V2_boss_id, _B6} = protocol:uint32(_B5),
        {V2_status, _B7} = protocol:uint8(_B6),
        {V2_hp, _B8} = protocol:uint32(_B7),
        {V2_max_hp, _B9} = protocol:uint32(_B8),
        {{V2_boss_id, V2_status, V2_hp, V2_max_hp}, _B9}
    end),
    {ok, {V1_flag, V1_end_time, V1_id, V1_develop, V1_boss_list}};

unpack(27501, srv, _B0) ->
    {V1_id, _B1} = protocol:uint8(_B0),
    {V1_boss_id, _B2} = protocol:uint8(_B1),
    {V1_formation_type, _B3} = protocol:uint16(_B2),
    {V1_pos_info, _B8} = protocol:array(_B3, fun(_B4) ->
        {V2_pos, _B5} = protocol:uint8(_B4),
        {V2_id, _B6} = protocol:uint32(_B5),
        {{V2_pos, V2_id}, _B6}
    end),
    {V1_hallows_id, _B9} = protocol:uint32(_B8),
    {ok, {V1_id, V1_boss_id, V1_formation_type, V1_pos_info, V1_hallows_id}};

unpack(27501, cli, _B0) ->
    {V1_flag, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_flag, V1_msg}};

unpack(27502, srv, _B0) ->
    {V1_id, _B1} = protocol:uint8(_B0),
    {ok, {V1_id}};

unpack(27502, cli, _B0) ->
    {V1_id, _B1} = protocol:uint8(_B0),
    {V1_rank_list, _B15} = protocol:array(_B1, fun(_B2) ->
        {V2_rid, _B3} = protocol:uint32(_B2),
        {V2_srv_id, _B4} = protocol:string(_B3),
        {V2_name, _B5} = protocol:string(_B4),
        {V2_dps, _B6} = protocol:uint32(_B5),
        {V2_lev, _B7} = protocol:uint32(_B6),
        {V2_face_id, _B8} = protocol:uint32(_B7),
        {V2_avatar_bid, _B9} = protocol:uint32(_B8),
        {V2_power, _B10} = protocol:uint32(_B9),
        {V2_rank, _B11} = protocol:uint32(_B10),
        {V2_worship_num, _B12} = protocol:uint32(_B11),
        {V2_worship_status, _B13} = protocol:uint32(_B12),
        {{V2_rid, V2_srv_id, V2_name, V2_dps, V2_lev, V2_face_id, V2_avatar_bid, V2_power, V2_rank, V2_worship_num, V2_worship_status}, _B13}
    end),
    {ok, {V1_id, V1_rank_list}};

unpack(27503, srv, _B0) ->
    {V1_id, _B1} = protocol:uint8(_B0),
    {V1_num, _B2} = protocol:uint8(_B1),
    {ok, {V1_id, V1_num}};

unpack(27503, cli, _B0) ->
    {V1_id, _B1} = protocol:uint8(_B0),
    {V1_guild_stage_rank, _B13} = protocol:array(_B1, fun(_B2) ->
        {V2_gid, _B3} = protocol:uint32(_B2),
        {V2_srv_id, _B4} = protocol:string(_B3),
        {V2_name, _B5} = protocol:string(_B4),
        {V2_dps, _B6} = protocol:uint32(_B5),
        {V2_rank, _B7} = protocol:uint32(_B6),
        {V2_leader_name, _B8} = protocol:string(_B7),
        {V2_member, _B9} = protocol:uint32(_B8),
        {V2_member_max, _B10} = protocol:uint32(_B9),
        {V2_lev, _B11} = protocol:uint32(_B10),
        {{V2_gid, V2_srv_id, V2_name, V2_dps, V2_rank, V2_leader_name, V2_member, V2_member_max, V2_lev}, _B11}
    end),
    {V1_r_gid, _B14} = protocol:tuple(_B13),
    {V1_r_name, _B15} = protocol:string(_B14),
    {V1_r_dps, _B16} = protocol:uint32(_B15),
    {V1_r_rank, _B17} = protocol:uint32(_B16),
    {V1_r_leader_name, _B18} = protocol:string(_B17),
    {V1_r_member, _B19} = protocol:uint32(_B18),
    {V1_r_member_max, _B20} = protocol:uint32(_B19),
    {V1_r_lev, _B21} = protocol:uint32(_B20),
    {ok, {V1_id, V1_guild_stage_rank, V1_r_gid, V1_r_name, V1_r_dps, V1_r_rank, V1_r_leader_name, V1_r_member, V1_r_member_max, V1_r_lev}};

unpack(27504, srv, _B0) ->
    {ok, {}};

unpack(27504, cli, _B0) ->
    {V1_buffs, _B5} = protocol:array(_B0, fun(_B1) ->
        {V2_buff_id, _B2} = protocol:uint8(_B1),
        {V2_val, _B3} = protocol:uint32(_B2),
        {{V2_buff_id, V2_val}, _B3}
    end),
    {ok, {V1_buffs}};

unpack(27505, srv, _B0) ->
    {ok, {}};

unpack(27505, cli, _B0) ->
    {V1_kill_num, _B1} = protocol:uint8(_B0),
    {V1_all_num, _B2} = protocol:uint32(_B1),
    {ok, {V1_kill_num, V1_all_num}};

unpack(27506, srv, _B0) ->
    {ok, {}};

unpack(27506, cli, _B0) ->
    {V1_id, _B1} = protocol:uint8(_B0),
    {V1_boss_id, _B2} = protocol:uint8(_B1),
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
    {ok, {V1_id, V1_boss_id, V1_all_dps, V1_best_partner, V1_award_list, V1_target_role_name, V1_hurt_statistics}};

unpack(Code, _Type, _Data) ->
    {error, {unknown_unpack_command, Code}}.

%% 协议打包解释

pack_mate(_Code) -> <<0>>.

%% 数据版本转换处理

convert_data(_Code, Data) -> Data.
