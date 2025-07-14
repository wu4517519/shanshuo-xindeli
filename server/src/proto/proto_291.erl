%%----------------------------------------------------
%% 英灵武神殿 
%% 该文件由程序生成，不要手动修改
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(proto_291).
-export([
        pack/3
        ,unpack/3
        ,pack_mate/1
        ,convert_data/2
    ]
).
-include("formation.hrl").
-include("common.hrl").
-include("combat.hrl").
-include("holiday_practise_tower.hrl").
-define(pcd(D, P, T), proto_lib:convert_data(D, P, T)).

%%----------------------------------------------------
%% @doc 打包命令
%%----------------------------------------------------
-spec pack(srv | cli, non_neg_integer(), tuple()) ->
    {ok, binary()} | {error, {unknown_pack_command, non_neg_integer()}}.

pack(29100, cli, {}) ->
    {ok, <<2:32, 29100:16>>};

pack(29100, srv, {V0_flag, V0_id, V0_time, V0_last_buy_time, V0_radio, V0_last_unixtime, V0_practise_role_rank, V0_role_rank, V0_is_recombat}) ->
    D_a_t_a = <<V0_flag:8, V0_id:32, V0_time:32, V0_last_buy_time:32, V0_radio:8, V0_last_unixtime:32, (length(V0_practise_role_rank)):16, (list_to_binary([<<V1_rid:32, (protocol:pack(string, V1_srv_id))/binary, V1_lev:32, V1_face_id:32, V1_avatar_bid:32, (protocol:pack(string, V1_name))/binary, V1_val:32, V1_unixtime:32, V1_power:32, V1_rank:32, V1_video_id:32, V1_face_update_time:32, (protocol:pack(string, V1_face_file))/binary>> || #practise_role_rank{id = {V1_rid, V1_srv_id}, lev = V1_lev, face_id = V1_face_id, avatar_bid = V1_avatar_bid, name = V1_name, val = V1_val, unixtime = V1_unixtime, power = V1_power, rank = V1_rank, video_id = V1_video_id, face_update_time = V1_face_update_time, face_file = V1_face_file} <- V0_practise_role_rank]))/binary, V0_role_rank:32, V0_is_recombat:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 29100:16, D_a_t_a/binary>>};

pack(29101, cli, {V0_id, V0_formation_type, V0_pos_info, V0_hallows_id}) ->
    D_a_t_a = <<V0_id:32, V0_formation_type:16, (length(V0_pos_info)):16, (list_to_binary([<<V1_pos:8, V1_id:32>> || #formation_pos{pos = V1_pos, id = V1_id} <- V0_pos_info]))/binary, V0_hallows_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 29101:16, D_a_t_a/binary>>};

pack(29101, srv, {V0_flag, V0_msg}) ->
    D_a_t_a = <<V0_flag:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 29101:16, D_a_t_a/binary>>};

pack(29102, cli, {}) ->
    {ok, <<2:32, 29102:16>>};

pack(29102, srv, {V0_flag, V0_all_dps, V0_best_partner, V0_bid, V0_lev, V0_star, V0_use_skin, V0_target_role_name, V0_hurt_statistics, V0_reward, V0_last_anew_times, V0_number}) ->
    D_a_t_a = <<V0_flag:8, V0_all_dps:32, V0_best_partner:32, V0_bid:32, V0_lev:16, V0_star:8, V0_use_skin:32, (protocol:pack(string, V0_target_role_name))/binary, (length(V0_hurt_statistics)):16, (list_to_binary([<<V1_type:8, (length(V1_partner_hurts)):16, (list_to_binary([<<V2_rid:32, (protocol:pack(string, V2_srvid))/binary, V2_id:32, V2_bid:32, V2_star:32, V2_lev:32, V2_camp_type:32, V2_dps:32, V2_cure:32, (length(V2_ext_data)):16, (list_to_binary([<<V3_key:32, V3_val:32>> || {V3_key, V3_val} <- V2_ext_data]))/binary, V2_be_hurt:32>> || #partner_hurt{master_id = {V2_rid, V2_srvid}, id = V2_id, bid = V2_bid, star = V2_star, lev = V2_lev, camp_type = V2_camp_type, dps = V2_dps, cure = V2_cure, ext_data = V2_ext_data, be_hurt = V2_be_hurt} <- V1_partner_hurts]))/binary>> || {V1_type, V1_partner_hurts} <- V0_hurt_statistics]))/binary, (length(V0_reward)):16, (list_to_binary([<<V1_base_id:32, V1_num:32>> || {V1_base_id, V1_num} <- V0_reward]))/binary, V0_last_anew_times:32, V0_number:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 29102:16, D_a_t_a/binary>>};

pack(29103, cli, {}) ->
    {ok, <<2:32, 29103:16>>};

pack(29103, srv, {V0_flag, V0_msg}) ->
    D_a_t_a = <<V0_flag:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 29103:16, D_a_t_a/binary>>};

pack(29104, cli, {}) ->
    {ok, <<2:32, 29104:16>>};

pack(29104, srv, {V0_flag, V0_msg}) ->
    D_a_t_a = <<V0_flag:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 29104:16, D_a_t_a/binary>>};

pack(29105, cli, {}) ->
    {ok, <<2:32, 29105:16>>};

pack(29105, srv, {V0_flag, V0_practise_role_rank, V0_role_rank, V0_role_val, V0_role_unixtime, V0_role_video_id}) ->
    D_a_t_a = <<V0_flag:8, (length(V0_practise_role_rank)):16, (list_to_binary([<<V1_rid:32, (protocol:pack(string, V1_srv_id))/binary, V1_lev:32, V1_face_id:32, V1_avatar_bid:32, (protocol:pack(string, V1_name))/binary, V1_val:32, V1_unixtime:32, V1_power:32, V1_rank:32, V1_video_id:32, V1_face_update_time:32, (protocol:pack(string, V1_face_file))/binary>> || #practise_role_rank{id = {V1_rid, V1_srv_id}, lev = V1_lev, face_id = V1_face_id, avatar_bid = V1_avatar_bid, name = V1_name, val = V1_val, unixtime = V1_unixtime, power = V1_power, rank = V1_rank, video_id = V1_video_id, face_update_time = V1_face_update_time, face_file = V1_face_file} <- V0_practise_role_rank]))/binary, V0_role_rank:32, V0_role_val:32, V0_role_unixtime:32, V0_role_video_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 29105:16, D_a_t_a/binary>>};

pack(29106, cli, {}) ->
    {ok, <<2:32, 29106:16>>};

pack(29106, srv, {V0_role_rank}) ->
    D_a_t_a = <<V0_role_rank:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 29106:16, D_a_t_a/binary>>};

pack(29107, cli, {V0_type}) ->
    D_a_t_a = <<V0_type:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 29107:16, D_a_t_a/binary>>};

pack(29107, srv, {}) ->
    {ok, <<2:32, 29107:16>>};

pack(Code, _Type, _Data) ->
    {error, {unknown_pack_command, Code}}.

%%----------------------------------------------------
%% @doc 解包命令
%%----------------------------------------------------
-spec unpack(srv | cli, non_neg_integer(), binary()) ->
    {ok, tuple()} | {error, {unknown_unpack_command, non_neg_integer()}}.

unpack(29100, srv, _B0) ->
    {ok, {}};

unpack(29100, cli, _B0) ->
    {V1_flag, _B1} = protocol:uint8(_B0),
    {V1_id, _B2} = protocol:uint32(_B1),
    {V1_time, _B3} = protocol:uint32(_B2),
    {V1_last_buy_time, _B4} = protocol:uint32(_B3),
    {V1_radio, _B5} = protocol:uint8(_B4),
    {V1_last_unixtime, _B6} = protocol:uint32(_B5),
    {V1_practise_role_rank, _B22} = protocol:array(_B6, fun(_B7) ->
        {V2_rid, _B8} = protocol:uint32(_B7),
        {V2_srv_id, _B9} = protocol:string(_B8),
        {V2_lev, _B10} = protocol:uint32(_B9),
        {V2_face_id, _B11} = protocol:uint32(_B10),
        {V2_avatar_bid, _B12} = protocol:uint32(_B11),
        {V2_name, _B13} = protocol:string(_B12),
        {V2_val, _B14} = protocol:uint32(_B13),
        {V2_unixtime, _B15} = protocol:uint32(_B14),
        {V2_power, _B16} = protocol:uint32(_B15),
        {V2_rank, _B17} = protocol:uint32(_B16),
        {V2_video_id, _B18} = protocol:uint32(_B17),
        {V2_face_update_time, _B19} = protocol:uint32(_B18),
        {V2_face_file, _B20} = protocol:string(_B19),
        {{V2_rid, V2_srv_id, V2_lev, V2_face_id, V2_avatar_bid, V2_name, V2_val, V2_unixtime, V2_power, V2_rank, V2_video_id, V2_face_update_time, V2_face_file}, _B20}
    end),
    {V1_role_rank, _B23} = protocol:uint32(_B22),
    {V1_is_recombat, _B24} = protocol:uint8(_B23),
    {ok, {V1_flag, V1_id, V1_time, V1_last_buy_time, V1_radio, V1_last_unixtime, V1_practise_role_rank, V1_role_rank, V1_is_recombat}};

unpack(29101, srv, _B0) ->
    {V1_id, _B1} = protocol:uint32(_B0),
    {V1_formation_type, _B2} = protocol:uint16(_B1),
    {V1_pos_info, _B7} = protocol:array(_B2, fun(_B3) ->
        {V2_pos, _B4} = protocol:uint8(_B3),
        {V2_id, _B5} = protocol:uint32(_B4),
        {{V2_pos, V2_id}, _B5}
    end),
    {V1_hallows_id, _B8} = protocol:uint32(_B7),
    {ok, {V1_id, V1_formation_type, V1_pos_info, V1_hallows_id}};

unpack(29101, cli, _B0) ->
    {V1_flag, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_flag, V1_msg}};

unpack(29102, srv, _B0) ->
    {ok, {}};

unpack(29102, cli, _B0) ->
    {V1_flag, _B1} = protocol:uint8(_B0),
    {V1_all_dps, _B2} = protocol:uint32(_B1),
    {V1_best_partner, _B3} = protocol:uint32(_B2),
    {V1_bid, _B4} = protocol:uint32(_B3),
    {V1_lev, _B5} = protocol:uint16(_B4),
    {V1_star, _B6} = protocol:uint8(_B5),
    {V1_use_skin, _B7} = protocol:uint32(_B6),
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
    {V1_reward, _B35} = protocol:array(_B30, fun(_B31) ->
        {V2_base_id, _B32} = protocol:uint32(_B31),
        {V2_num, _B33} = protocol:uint32(_B32),
        {{V2_base_id, V2_num}, _B33}
    end),
    {V1_last_anew_times, _B36} = protocol:uint32(_B35),
    {V1_number, _B37} = protocol:uint32(_B36),
    {ok, {V1_flag, V1_all_dps, V1_best_partner, V1_bid, V1_lev, V1_star, V1_use_skin, V1_target_role_name, V1_hurt_statistics, V1_reward, V1_last_anew_times, V1_number}};

unpack(29103, srv, _B0) ->
    {ok, {}};

unpack(29103, cli, _B0) ->
    {V1_flag, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_flag, V1_msg}};

unpack(29104, srv, _B0) ->
    {ok, {}};

unpack(29104, cli, _B0) ->
    {V1_flag, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_flag, V1_msg}};

unpack(29105, srv, _B0) ->
    {ok, {}};

unpack(29105, cli, _B0) ->
    {V1_flag, _B1} = protocol:uint8(_B0),
    {V1_practise_role_rank, _B17} = protocol:array(_B1, fun(_B2) ->
        {V2_rid, _B3} = protocol:uint32(_B2),
        {V2_srv_id, _B4} = protocol:string(_B3),
        {V2_lev, _B5} = protocol:uint32(_B4),
        {V2_face_id, _B6} = protocol:uint32(_B5),
        {V2_avatar_bid, _B7} = protocol:uint32(_B6),
        {V2_name, _B8} = protocol:string(_B7),
        {V2_val, _B9} = protocol:uint32(_B8),
        {V2_unixtime, _B10} = protocol:uint32(_B9),
        {V2_power, _B11} = protocol:uint32(_B10),
        {V2_rank, _B12} = protocol:uint32(_B11),
        {V2_video_id, _B13} = protocol:uint32(_B12),
        {V2_face_update_time, _B14} = protocol:uint32(_B13),
        {V2_face_file, _B15} = protocol:string(_B14),
        {{V2_rid, V2_srv_id, V2_lev, V2_face_id, V2_avatar_bid, V2_name, V2_val, V2_unixtime, V2_power, V2_rank, V2_video_id, V2_face_update_time, V2_face_file}, _B15}
    end),
    {V1_role_rank, _B18} = protocol:uint32(_B17),
    {V1_role_val, _B19} = protocol:uint32(_B18),
    {V1_role_unixtime, _B20} = protocol:uint32(_B19),
    {V1_role_video_id, _B21} = protocol:uint32(_B20),
    {ok, {V1_flag, V1_practise_role_rank, V1_role_rank, V1_role_val, V1_role_unixtime, V1_role_video_id}};

unpack(29106, srv, _B0) ->
    {ok, {}};

unpack(29106, cli, _B0) ->
    {V1_role_rank, _B1} = protocol:uint32(_B0),
    {ok, {V1_role_rank}};

unpack(29107, srv, _B0) ->
    {V1_type, _B1} = protocol:uint8(_B0),
    {ok, {V1_type}};

unpack(29107, cli, _B0) ->
    {ok, {}};

unpack(Code, _Type, _Data) ->
    {error, {unknown_unpack_command, Code}}.

%% 协议打包解释

pack_mate(_Code) -> <<0>>.

%% 数据版本转换处理

convert_data(_Code, Data) -> Data.
