%%----------------------------------------------------
%% 公会秘境 
%% 该文件由程序生成，不要手动修改
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(proto_268).
-export([
        pack/3
        ,unpack/3
        ,pack_mate/1
        ,convert_data/2
    ]
).
-include("guild_secret_area.hrl").
-include("formation.hrl").
-include("combat.hrl").
-define(pcd(D, P, T), proto_lib:convert_data(D, P, T)).

%%----------------------------------------------------
%% @doc 打包命令
%%----------------------------------------------------
-spec pack(srv | cli, non_neg_integer(), tuple()) ->
    {ok, binary()} | {error, {unknown_pack_command, non_neg_integer()}}.

pack(26800, cli, {}) ->
    {ok, <<2:32, 26800:16>>};

pack(26800, srv, {V0_count, V0_last_buy_time, V0_loss_list, #guild_secret_area{boss_detail = #boss_detail{bid = V0_bid, hp = V0_hp, max_hp = V0_max_hp, end_time = V0_end_time, count_time = V0_count_time}, boss_list = V0_boss_list}, V0_progress_reward, V0_dps, V0_button, V0_is_reward}) ->
    D_a_t_a = <<V0_count:32, V0_last_buy_time:32, (length(V0_loss_list)):16, (list_to_binary([<<V1_loss_id:32, V1_num:32>> || {V1_loss_id, V1_num} <- V0_loss_list]))/binary, V0_bid:32, V0_hp:32, V0_max_hp:32, V0_end_time:32, V0_count_time:32, (length(V0_boss_list)):16, (list_to_binary([<<V1_boss_id:32>> || V1_boss_id <- V0_boss_list]))/binary, (length(V0_progress_reward)):16, (list_to_binary([<<V1_order:32>> || V1_order <- V0_progress_reward]))/binary, V0_dps:32, V0_button:8, V0_is_reward:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26800:16, D_a_t_a/binary>>};

pack(26801, cli, {V0_boss_id}) ->
    D_a_t_a = <<V0_boss_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26801:16, D_a_t_a/binary>>};

pack(26801, srv, {V0_flag, V0_msg}) ->
    D_a_t_a = <<V0_flag:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26801:16, D_a_t_a/binary>>};

pack(26802, cli, {V0_boss_id, V0_formation_type, V0_pos_info, V0_hallows_id}) ->
    D_a_t_a = <<V0_boss_id:32, V0_formation_type:16, (length(V0_pos_info)):16, (list_to_binary([<<V1_pos:8, V1_id:32>> || #formation_pos{pos = V1_pos, id = V1_id} <- V0_pos_info]))/binary, V0_hallows_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26802:16, D_a_t_a/binary>>};

pack(26802, srv, {V0_flag, V0_msg, V0_combat_type}) ->
    D_a_t_a = <<V0_flag:8, (protocol:pack(string, V0_msg))/binary, V0_combat_type:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26802:16, D_a_t_a/binary>>};

pack(26803, cli, {V0_boss_id}) ->
    D_a_t_a = <<V0_boss_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26803:16, D_a_t_a/binary>>};

pack(26803, srv, {V0_flag, V0_msg, V0_count, V0_last_buy_time}) ->
    D_a_t_a = <<V0_flag:8, (protocol:pack(string, V0_msg))/binary, V0_count:32, V0_last_buy_time:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26803:16, D_a_t_a/binary>>};

pack(26804, cli, {V0_boss_id, V0_number}) ->
    D_a_t_a = <<V0_boss_id:32, V0_number:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26804:16, D_a_t_a/binary>>};

pack(26804, srv, {V0_flag, V0_msg, V0_number}) ->
    D_a_t_a = <<V0_flag:8, (protocol:pack(string, V0_msg))/binary, V0_number:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26804:16, D_a_t_a/binary>>};

pack(26805, cli, {V0_boss_id}) ->
    D_a_t_a = <<V0_boss_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26805:16, D_a_t_a/binary>>};

pack(26805, srv, {V0_flag, V0_msg}) ->
    D_a_t_a = <<V0_flag:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26805:16, D_a_t_a/binary>>};

pack(26806, cli, {V0_boss_id, V0_num}) ->
    D_a_t_a = <<V0_boss_id:32, V0_num:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26806:16, D_a_t_a/binary>>};

pack(26806, srv, {V0_boss_id, V0_dps_list}) ->
    D_a_t_a = <<V0_boss_id:32, (length(V0_dps_list)):16, (list_to_binary([<<V1_rid:32, (protocol:pack(string, V1_srv_id))/binary, V1_lev:32, V1_face_id:32, V1_avatar_bid:32, (protocol:pack(string, V1_name))/binary, V1_dps:32, V1_rank:32, V1_max_dps:32, V1_power:32, V1_face_update_time:32, (protocol:pack(string, V1_face_file))/binary>> || #role_rank{r_id = {V1_rid, V1_srv_id}, lev = V1_lev, face_id = V1_face_id, avatar_bid = V1_avatar_bid, name = V1_name, dps = V1_dps, rank = V1_rank, max_dps = V1_max_dps, power = V1_power, face_update_time = V1_face_update_time, face_file = V1_face_file} <- V0_dps_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26806:16, D_a_t_a/binary>>};

pack(26807, cli, {}) ->
    {ok, <<2:32, 26807:16>>};

pack(26807, srv, {V0_flag, V0_end_time}) ->
    D_a_t_a = <<V0_flag:8, V0_end_time:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26807:16, D_a_t_a/binary>>};

pack(26808, cli, {}) ->
    {ok, <<2:32, 26808:16>>};

pack(26808, srv, {V0_flag, V0_time, V0_market_reward, V0_boss_reward}) ->
    D_a_t_a = <<V0_flag:8, V0_time:32, (length(V0_market_reward)):16, (list_to_binary([<<V1_id:32, V1_num:32>> || {V1_id, V1_num} <- V0_market_reward]))/binary, (length(V0_boss_reward)):16, (list_to_binary([<<V1_bid:32, V1_num:32>> || {V1_bid, V1_num} <- V0_boss_reward]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26808:16, D_a_t_a/binary>>};

pack(26809, cli, {}) ->
    {ok, <<2:32, 26809:16>>};

pack(26809, srv, {V0_result, V0_reward, V0_hurt_statistics}) ->
    D_a_t_a = <<V0_result:8, (length(V0_reward)):16, (list_to_binary([<<V1_bid:32, V1_num:32>> || {V1_bid, V1_num} <- V0_reward]))/binary, (length(V0_hurt_statistics)):16, (list_to_binary([<<V1_type:8, (length(V1_partner_hurts)):16, (list_to_binary([<<V2_rid:32, (protocol:pack(string, V2_srvid))/binary, V2_id:32, V2_bid:32, V2_star:32, V2_lev:32, V2_camp_type:32, V2_dps:32, V2_cure:32, (length(V2_ext_data)):16, (list_to_binary([<<V3_key:32, V3_val:32>> || {V3_key, V3_val} <- V2_ext_data]))/binary, V2_be_hurt:32>> || #partner_hurt{master_id = {V2_rid, V2_srvid}, id = V2_id, bid = V2_bid, star = V2_star, lev = V2_lev, camp_type = V2_camp_type, dps = V2_dps, cure = V2_cure, ext_data = V2_ext_data, be_hurt = V2_be_hurt} <- V1_partner_hurts]))/binary>> || {V1_type, V1_partner_hurts} <- V0_hurt_statistics]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26809:16, D_a_t_a/binary>>};

pack(26810, cli, {}) ->
    {ok, <<2:32, 26810:16>>};

pack(26810, srv, {V0_vitality}) ->
    D_a_t_a = <<V0_vitality:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26810:16, D_a_t_a/binary>>};

pack(Code, _Type, _Data) ->
    {error, {unknown_pack_command, Code}}.

%%----------------------------------------------------
%% @doc 解包命令
%%----------------------------------------------------
-spec unpack(srv | cli, non_neg_integer(), binary()) ->
    {ok, tuple()} | {error, {unknown_unpack_command, non_neg_integer()}}.

unpack(26800, srv, _B0) ->
    {ok, {}};

unpack(26800, cli, _B0) ->
    {V1_count, _B1} = protocol:uint32(_B0),
    {V1_last_buy_time, _B2} = protocol:uint32(_B1),
    {V1_loss_list, _B7} = protocol:array(_B2, fun(_B3) ->
        {V2_loss_id, _B4} = protocol:uint32(_B3),
        {V2_num, _B5} = protocol:uint32(_B4),
        {{V2_loss_id, V2_num}, _B5}
    end),
    {V1_bid, _B8} = protocol:uint32(_B7),
    {V1_hp, _B9} = protocol:uint32(_B8),
    {V1_max_hp, _B10} = protocol:uint32(_B9),
    {V1_end_time, _B11} = protocol:uint32(_B10),
    {V1_count_time, _B12} = protocol:uint32(_B11),
    {V1_boss_list, _B16} = protocol:array(_B12, fun(_B13) ->
        {V2_boss_id, _B14} = protocol:uint32(_B13),
        {V2_boss_id, _B14}
    end),
    {V1_progress_reward, _B20} = protocol:array(_B16, fun(_B17) ->
        {V2_order, _B18} = protocol:uint32(_B17),
        {V2_order, _B18}
    end),
    {V1_dps, _B21} = protocol:uint32(_B20),
    {V1_button, _B22} = protocol:uint8(_B21),
    {V1_is_reward, _B23} = protocol:uint8(_B22),
    {ok, {V1_count, V1_last_buy_time, V1_loss_list, V1_bid, V1_hp, V1_max_hp, V1_end_time, V1_count_time, V1_boss_list, V1_progress_reward, V1_dps, V1_button, V1_is_reward}};

unpack(26801, srv, _B0) ->
    {V1_boss_id, _B1} = protocol:uint32(_B0),
    {ok, {V1_boss_id}};

unpack(26801, cli, _B0) ->
    {V1_flag, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_flag, V1_msg}};

unpack(26802, srv, _B0) ->
    {V1_boss_id, _B1} = protocol:uint32(_B0),
    {V1_formation_type, _B2} = protocol:uint16(_B1),
    {V1_pos_info, _B7} = protocol:array(_B2, fun(_B3) ->
        {V2_pos, _B4} = protocol:uint8(_B3),
        {V2_id, _B5} = protocol:uint32(_B4),
        {{V2_pos, V2_id}, _B5}
    end),
    {V1_hallows_id, _B8} = protocol:uint32(_B7),
    {ok, {V1_boss_id, V1_formation_type, V1_pos_info, V1_hallows_id}};

unpack(26802, cli, _B0) ->
    {V1_flag, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_combat_type, _B3} = protocol:uint8(_B2),
    {ok, {V1_flag, V1_msg, V1_combat_type}};

unpack(26803, srv, _B0) ->
    {V1_boss_id, _B1} = protocol:uint32(_B0),
    {ok, {V1_boss_id}};

unpack(26803, cli, _B0) ->
    {V1_flag, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_count, _B3} = protocol:uint32(_B2),
    {V1_last_buy_time, _B4} = protocol:uint32(_B3),
    {ok, {V1_flag, V1_msg, V1_count, V1_last_buy_time}};

unpack(26804, srv, _B0) ->
    {V1_boss_id, _B1} = protocol:uint32(_B0),
    {V1_number, _B2} = protocol:uint32(_B1),
    {ok, {V1_boss_id, V1_number}};

unpack(26804, cli, _B0) ->
    {V1_flag, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_number, _B3} = protocol:uint32(_B2),
    {ok, {V1_flag, V1_msg, V1_number}};

unpack(26805, srv, _B0) ->
    {V1_boss_id, _B1} = protocol:uint32(_B0),
    {ok, {V1_boss_id}};

unpack(26805, cli, _B0) ->
    {V1_flag, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_flag, V1_msg}};

unpack(26806, srv, _B0) ->
    {V1_boss_id, _B1} = protocol:uint32(_B0),
    {V1_num, _B2} = protocol:uint32(_B1),
    {ok, {V1_boss_id, V1_num}};

unpack(26806, cli, _B0) ->
    {V1_boss_id, _B1} = protocol:uint32(_B0),
    {V1_dps_list, _B16} = protocol:array(_B1, fun(_B2) ->
        {V2_rid, _B3} = protocol:uint32(_B2),
        {V2_srv_id, _B4} = protocol:string(_B3),
        {V2_lev, _B5} = protocol:uint32(_B4),
        {V2_face_id, _B6} = protocol:uint32(_B5),
        {V2_avatar_bid, _B7} = protocol:uint32(_B6),
        {V2_name, _B8} = protocol:string(_B7),
        {V2_dps, _B9} = protocol:uint32(_B8),
        {V2_rank, _B10} = protocol:uint32(_B9),
        {V2_max_dps, _B11} = protocol:uint32(_B10),
        {V2_power, _B12} = protocol:uint32(_B11),
        {V2_face_update_time, _B13} = protocol:uint32(_B12),
        {V2_face_file, _B14} = protocol:string(_B13),
        {{V2_rid, V2_srv_id, V2_lev, V2_face_id, V2_avatar_bid, V2_name, V2_dps, V2_rank, V2_max_dps, V2_power, V2_face_update_time, V2_face_file}, _B14}
    end),
    {ok, {V1_boss_id, V1_dps_list}};

unpack(26807, srv, _B0) ->
    {ok, {}};

unpack(26807, cli, _B0) ->
    {V1_flag, _B1} = protocol:uint8(_B0),
    {V1_end_time, _B2} = protocol:uint32(_B1),
    {ok, {V1_flag, V1_end_time}};

unpack(26808, srv, _B0) ->
    {ok, {}};

unpack(26808, cli, _B0) ->
    {V1_flag, _B1} = protocol:uint8(_B0),
    {V1_time, _B2} = protocol:uint32(_B1),
    {V1_market_reward, _B7} = protocol:array(_B2, fun(_B3) ->
        {V2_id, _B4} = protocol:uint32(_B3),
        {V2_num, _B5} = protocol:uint32(_B4),
        {{V2_id, V2_num}, _B5}
    end),
    {V1_boss_reward, _B12} = protocol:array(_B7, fun(_B8) ->
        {V2_bid, _B9} = protocol:uint32(_B8),
        {V2_num, _B10} = protocol:uint32(_B9),
        {{V2_bid, V2_num}, _B10}
    end),
    {ok, {V1_flag, V1_time, V1_market_reward, V1_boss_reward}};

unpack(26809, srv, _B0) ->
    {ok, {}};

unpack(26809, cli, _B0) ->
    {V1_result, _B1} = protocol:uint8(_B0),
    {V1_reward, _B6} = protocol:array(_B1, fun(_B2) ->
        {V2_bid, _B3} = protocol:uint32(_B2),
        {V2_num, _B4} = protocol:uint32(_B3),
        {{V2_bid, V2_num}, _B4}
    end),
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
    {ok, {V1_result, V1_reward, V1_hurt_statistics}};

unpack(26810, srv, _B0) ->
    {ok, {}};

unpack(26810, cli, _B0) ->
    {V1_vitality, _B1} = protocol:uint32(_B0),
    {ok, {V1_vitality}};

unpack(Code, _Type, _Data) ->
    {error, {unknown_unpack_command, Code}}.

%% 协议打包解释

pack_mate(_Code) -> <<0>>.

%% 数据版本转换处理

convert_data(_Code, Data) -> Data.
