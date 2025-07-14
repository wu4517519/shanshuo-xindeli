%%----------------------------------------------------
%% 排行榜协议 
%% 该文件由程序生成，不要手动修改
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(proto_129).
-export([
        pack/3
        ,unpack/3
        ,pack_mate/1
        ,convert_data/2
    ]
).
-include("rank.hrl").
-include("guild.hrl").
-define(pcd(D, P, T), proto_lib:convert_data(D, P, T)).

%%----------------------------------------------------
%% @doc 打包命令
%%----------------------------------------------------
-spec pack(srv | cli, non_neg_integer(), tuple()) ->
    {ok, binary()} | {error, {unknown_pack_command, non_neg_integer()}}.

pack(12900, cli, {V0_type, V0_start, V0_num, V0_is_cluster}) ->
    D_a_t_a = <<V0_type:16, V0_start:8, V0_num:8, V0_is_cluster:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 12900:16, D_a_t_a/binary>>};

pack(12900, srv, {V0_is_cluster, V0_type, V0_start, V0_num, V0_len, V0_time, V0_my_idx, V0_lev, V0_face_id, V0_avatar_bid, V0_name, V0_my_val1, V0_my_val2, V0_my_val3, V0_rank_list, V0_face_update_time, V0_face_file}) ->
    D_a_t_a = <<V0_is_cluster:8, V0_type:16, V0_start:8, V0_num:8, V0_len:8, V0_time:32, V0_my_idx:16, V0_lev:8, V0_face_id:16, V0_avatar_bid:16, (protocol:pack(string, V0_name))/binary, V0_my_val1:32, V0_my_val2:32, V0_my_val3:32, (length(V0_rank_list)):16, (list_to_binary([<<V1_rid:32, (protocol:pack(string, V1_srv_id))/binary, (protocol:pack(string, V1_name))/binary, (protocol:pack(string, V1_guild_name))/binary, V1_lev:8, V1_face_id:32, V1_avatar_bid:32, V1_val1:32, V1_val2:32, V1_val3:32, V1_idx:8, (protocol:pack(string, V1_desc))/binary, V1_look_id:32, V1_face_update_time:32, (protocol:pack(string, V1_face_file))/binary>> || #rank_rc{rid = V1_rid, srv_id = V1_srv_id, name = V1_name, guild_name = V1_guild_name, lev = V1_lev, face_id = V1_face_id, avatar_bid = V1_avatar_bid, val1 = V1_val1, val2 = V1_val2, val3 = V1_val3, idx = V1_idx, desc = V1_desc, look_id = V1_look_id, face_update_time = V1_face_update_time, face_file = V1_face_file} <- V0_rank_list]))/binary, V0_face_update_time:32, (protocol:pack(string, V0_face_file))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 12900:16, D_a_t_a/binary>>};

pack(12901, cli, {V0_type, V0_is_cluster}) ->
    D_a_t_a = <<V0_type:16, V0_is_cluster:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 12901:16, D_a_t_a/binary>>};

pack(12901, srv, {V0_is_cluster, V0_type, V0_time}) ->
    D_a_t_a = <<V0_is_cluster:8, V0_type:16, V0_time:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 12901:16, D_a_t_a/binary>>};

pack(12902, cli, {V0_is_cluster}) ->
    D_a_t_a = <<V0_is_cluster:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 12902:16, D_a_t_a/binary>>};

pack(12902, srv, {V0_is_cluster, V0_rank_list}) ->
    D_a_t_a = <<V0_is_cluster:8, (length(V0_rank_list)):16, (list_to_binary([<<V1_type:16, (protocol:pack(string, V1_name))/binary, V1_rid:32, (protocol:pack(string, V1_srv_id))/binary, (protocol:pack(string, V1_guild_name))/binary, V1_face_id:32, V1_avatar_bid:32, V1_val1:32, V1_val2:32, V1_val3:32, V1_face_update_time:32, (protocol:pack(string, V1_face_file))/binary>> || {V1_type, {V1_name, V1_rid, V1_srv_id, V1_guild_name, V1_face_id, V1_avatar_bid, V1_val1, V1_val2, V1_val3, V1_face_update_time, V1_face_file}} <- V0_rank_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 12902:16, D_a_t_a/binary>>};

pack(12903, cli, {V0_start, V0_num, V0_is_cluster}) ->
    D_a_t_a = <<V0_start:8, V0_num:8, V0_is_cluster:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 12903:16, D_a_t_a/binary>>};

pack(12903, srv, {V0_start, V0_num, V0_len, V0_time, V0_my_idx, V0_gname, V0_leader_name, V0_glev, V0_power, V0_rank_list}) ->
    D_a_t_a = <<V0_start:8, V0_num:8, V0_len:8, V0_time:32, V0_my_idx:16, (protocol:pack(string, V0_gname))/binary, (protocol:pack(string, V0_leader_name))/binary, V0_glev:8, V0_power:32, (length(V0_rank_list)):16, (list_to_binary([<<(protocol:pack(string, V1_name))/binary, V1_lev:8, V1_members_num:8, V1_members_max:8, (protocol:pack(string, V1_leader_name))/binary, V1_power:32, V1_idx:8, V1_leader_rid:32, (protocol:pack(string, V1_leader_srvid))/binary, V1_leader_face:32, V1_leader_lev:8, V1_leader_avatar_bid:32, V1_leader_look_id:32, V1_leader_face_update_time:32, (protocol:pack(string, V1_leader_face_file))/binary>> || #guild_rank{name = V1_name, lev = V1_lev, members_num = V1_members_num, members_max = V1_members_max, leader_name = V1_leader_name, power = V1_power, index = V1_idx, leader_id = {V1_leader_rid, V1_leader_srvid}, leader_face = V1_leader_face, leader_lev = V1_leader_lev, leader_avatar_bid = V1_leader_avatar_bid, leader_look_id = V1_leader_look_id, leader_face_update_time = V1_leader_face_update_time, leader_face_file = V1_leader_face_file} <- V0_rank_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 12903:16, D_a_t_a/binary>>};

pack(12904, cli, {V0_start, V0_num}) ->
    D_a_t_a = <<V0_start:8, V0_num:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 12904:16, D_a_t_a/binary>>};

pack(12904, srv, {V0_start, V0_num, V0_len, V0_time, V0_my_idx, V0_lev, V0_face_id, V0_avatar_bid, V0_name, V0_pid, V0_pbid, V0_plev, V0_pquality, V0_pstar, V0_power, V0_face_update_time, V0_face_file, V0_rank_list}) ->
    D_a_t_a = <<V0_start:8, V0_num:8, V0_len:8, V0_time:32, V0_my_idx:16, V0_lev:8, V0_face_id:16, V0_avatar_bid:32, (protocol:pack(string, V0_name))/binary, V0_pid:16, V0_pbid:16, V0_plev:8, V0_pquality:8, V0_pstar:8, V0_power:32, V0_face_update_time:32, (protocol:pack(string, V0_face_file))/binary, (length(V0_rank_list)):16, (list_to_binary([<<V1_rid:32, (protocol:pack(string, V1_srv_id))/binary, (protocol:pack(string, V1_name))/binary, V1_lev:8, V1_face_id:32, V1_avatar_bid:32, V1_power:32, V1_idx:8, V1_pid:16, V1_pbid:16, V1_plev:8, V1_pquality:8, V1_pstar:8, V1_look_id:32>> || {V1_rid, V1_srv_id, V1_name, V1_lev, V1_face_id, V1_avatar_bid, V1_power, V1_idx, V1_pid, V1_pbid, V1_plev, V1_pquality, V1_pstar, V1_look_id} <- V0_rank_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 12904:16, D_a_t_a/binary>>};

pack(Code, _Type, _Data) ->
    {error, {unknown_pack_command, Code}}.

%%----------------------------------------------------
%% @doc 解包命令
%%----------------------------------------------------
-spec unpack(srv | cli, non_neg_integer(), binary()) ->
    {ok, tuple()} | {error, {unknown_unpack_command, non_neg_integer()}}.

unpack(12900, srv, _B0) ->
    {V1_type, _B1} = protocol:uint16(_B0),
    {V1_start, _B2} = protocol:uint8(_B1),
    {V1_num, _B3} = protocol:uint8(_B2),
    {V1_is_cluster, _B4} = protocol:uint8(_B3),
    {ok, {V1_type, V1_start, V1_num, V1_is_cluster}};

unpack(12900, cli, _B0) ->
    {V1_is_cluster, _B1} = protocol:uint8(_B0),
    {V1_type, _B2} = protocol:uint16(_B1),
    {V1_start, _B3} = protocol:uint8(_B2),
    {V1_num, _B4} = protocol:uint8(_B3),
    {V1_len, _B5} = protocol:uint8(_B4),
    {V1_time, _B6} = protocol:uint32(_B5),
    {V1_my_idx, _B7} = protocol:uint16(_B6),
    {V1_lev, _B8} = protocol:uint8(_B7),
    {V1_face_id, _B9} = protocol:uint16(_B8),
    {V1_avatar_bid, _B10} = protocol:uint16(_B9),
    {V1_name, _B11} = protocol:string(_B10),
    {V1_my_val1, _B12} = protocol:uint32(_B11),
    {V1_my_val2, _B13} = protocol:uint32(_B12),
    {V1_my_val3, _B14} = protocol:uint32(_B13),
    {V1_rank_list, _B32} = protocol:array(_B14, fun(_B15) ->
        {V2_rid, _B16} = protocol:uint32(_B15),
        {V2_srv_id, _B17} = protocol:string(_B16),
        {V2_name, _B18} = protocol:string(_B17),
        {V2_guild_name, _B19} = protocol:string(_B18),
        {V2_lev, _B20} = protocol:uint8(_B19),
        {V2_face_id, _B21} = protocol:uint32(_B20),
        {V2_avatar_bid, _B22} = protocol:uint32(_B21),
        {V2_val1, _B23} = protocol:uint32(_B22),
        {V2_val2, _B24} = protocol:uint32(_B23),
        {V2_val3, _B25} = protocol:uint32(_B24),
        {V2_idx, _B26} = protocol:uint8(_B25),
        {V2_desc, _B27} = protocol:string(_B26),
        {V2_look_id, _B28} = protocol:uint32(_B27),
        {V2_face_update_time, _B29} = protocol:uint32(_B28),
        {V2_face_file, _B30} = protocol:string(_B29),
        {{V2_rid, V2_srv_id, V2_name, V2_guild_name, V2_lev, V2_face_id, V2_avatar_bid, V2_val1, V2_val2, V2_val3, V2_idx, V2_desc, V2_look_id, V2_face_update_time, V2_face_file}, _B30}
    end),
    {V1_face_update_time, _B33} = protocol:uint32(_B32),
    {V1_face_file, _B34} = protocol:string(_B33),
    {ok, {V1_is_cluster, V1_type, V1_start, V1_num, V1_len, V1_time, V1_my_idx, V1_lev, V1_face_id, V1_avatar_bid, V1_name, V1_my_val1, V1_my_val2, V1_my_val3, V1_rank_list, V1_face_update_time, V1_face_file}};

unpack(12901, srv, _B0) ->
    {V1_type, _B1} = protocol:uint16(_B0),
    {V1_is_cluster, _B2} = protocol:uint8(_B1),
    {ok, {V1_type, V1_is_cluster}};

unpack(12901, cli, _B0) ->
    {V1_is_cluster, _B1} = protocol:uint8(_B0),
    {V1_type, _B2} = protocol:uint16(_B1),
    {V1_time, _B3} = protocol:uint32(_B2),
    {ok, {V1_is_cluster, V1_type, V1_time}};

unpack(12902, srv, _B0) ->
    {V1_is_cluster, _B1} = protocol:uint8(_B0),
    {ok, {V1_is_cluster}};

unpack(12902, cli, _B0) ->
    {V1_is_cluster, _B1} = protocol:uint8(_B0),
    {V1_rank_list, _B16} = protocol:array(_B1, fun(_B2) ->
        {V2_type, _B3} = protocol:uint16(_B2),
        {V2_name, _B4} = protocol:string(_B3),
        {V2_rid, _B5} = protocol:uint32(_B4),
        {V2_srv_id, _B6} = protocol:string(_B5),
        {V2_guild_name, _B7} = protocol:string(_B6),
        {V2_face_id, _B8} = protocol:uint32(_B7),
        {V2_avatar_bid, _B9} = protocol:uint32(_B8),
        {V2_val1, _B10} = protocol:uint32(_B9),
        {V2_val2, _B11} = protocol:uint32(_B10),
        {V2_val3, _B12} = protocol:uint32(_B11),
        {V2_face_update_time, _B13} = protocol:uint32(_B12),
        {V2_face_file, _B14} = protocol:string(_B13),
        {{V2_type, V2_name, V2_rid, V2_srv_id, V2_guild_name, V2_face_id, V2_avatar_bid, V2_val1, V2_val2, V2_val3, V2_face_update_time, V2_face_file}, _B14}
    end),
    {ok, {V1_is_cluster, V1_rank_list}};

unpack(12903, srv, _B0) ->
    {V1_start, _B1} = protocol:uint8(_B0),
    {V1_num, _B2} = protocol:uint8(_B1),
    {V1_is_cluster, _B3} = protocol:uint8(_B2),
    {ok, {V1_start, V1_num, V1_is_cluster}};

unpack(12903, cli, _B0) ->
    {V1_start, _B1} = protocol:uint8(_B0),
    {V1_num, _B2} = protocol:uint8(_B1),
    {V1_len, _B3} = protocol:uint8(_B2),
    {V1_time, _B4} = protocol:uint32(_B3),
    {V1_my_idx, _B5} = protocol:uint16(_B4),
    {V1_gname, _B6} = protocol:string(_B5),
    {V1_leader_name, _B7} = protocol:string(_B6),
    {V1_glev, _B8} = protocol:uint8(_B7),
    {V1_power, _B9} = protocol:uint32(_B8),
    {V1_rank_list, _B27} = protocol:array(_B9, fun(_B10) ->
        {V2_name, _B11} = protocol:string(_B10),
        {V2_lev, _B12} = protocol:uint8(_B11),
        {V2_members_num, _B13} = protocol:uint8(_B12),
        {V2_members_max, _B14} = protocol:uint8(_B13),
        {V2_leader_name, _B15} = protocol:string(_B14),
        {V2_power, _B16} = protocol:uint32(_B15),
        {V2_idx, _B17} = protocol:uint8(_B16),
        {V2_leader_rid, _B18} = protocol:uint32(_B17),
        {V2_leader_srvid, _B19} = protocol:string(_B18),
        {V2_leader_face, _B20} = protocol:uint32(_B19),
        {V2_leader_lev, _B21} = protocol:uint8(_B20),
        {V2_leader_avatar_bid, _B22} = protocol:uint32(_B21),
        {V2_leader_look_id, _B23} = protocol:uint32(_B22),
        {V2_leader_face_update_time, _B24} = protocol:uint32(_B23),
        {V2_leader_face_file, _B25} = protocol:string(_B24),
        {{V2_name, V2_lev, V2_members_num, V2_members_max, V2_leader_name, V2_power, V2_idx, V2_leader_rid, V2_leader_srvid, V2_leader_face, V2_leader_lev, V2_leader_avatar_bid, V2_leader_look_id, V2_leader_face_update_time, V2_leader_face_file}, _B25}
    end),
    {ok, {V1_start, V1_num, V1_len, V1_time, V1_my_idx, V1_gname, V1_leader_name, V1_glev, V1_power, V1_rank_list}};

unpack(12904, srv, _B0) ->
    {V1_start, _B1} = protocol:uint8(_B0),
    {V1_num, _B2} = protocol:uint8(_B1),
    {ok, {V1_start, V1_num}};

unpack(12904, cli, _B0) ->
    {V1_start, _B1} = protocol:uint8(_B0),
    {V1_num, _B2} = protocol:uint8(_B1),
    {V1_len, _B3} = protocol:uint8(_B2),
    {V1_time, _B4} = protocol:uint32(_B3),
    {V1_my_idx, _B5} = protocol:uint16(_B4),
    {V1_lev, _B6} = protocol:uint8(_B5),
    {V1_face_id, _B7} = protocol:uint16(_B6),
    {V1_avatar_bid, _B8} = protocol:uint32(_B7),
    {V1_name, _B9} = protocol:string(_B8),
    {V1_pid, _B10} = protocol:uint16(_B9),
    {V1_pbid, _B11} = protocol:uint16(_B10),
    {V1_plev, _B12} = protocol:uint8(_B11),
    {V1_pquality, _B13} = protocol:uint8(_B12),
    {V1_pstar, _B14} = protocol:uint8(_B13),
    {V1_power, _B15} = protocol:uint32(_B14),
    {V1_face_update_time, _B16} = protocol:uint32(_B15),
    {V1_face_file, _B17} = protocol:string(_B16),
    {V1_rank_list, _B34} = protocol:array(_B17, fun(_B18) ->
        {V2_rid, _B19} = protocol:uint32(_B18),
        {V2_srv_id, _B20} = protocol:string(_B19),
        {V2_name, _B21} = protocol:string(_B20),
        {V2_lev, _B22} = protocol:uint8(_B21),
        {V2_face_id, _B23} = protocol:uint32(_B22),
        {V2_avatar_bid, _B24} = protocol:uint32(_B23),
        {V2_power, _B25} = protocol:uint32(_B24),
        {V2_idx, _B26} = protocol:uint8(_B25),
        {V2_pid, _B27} = protocol:uint16(_B26),
        {V2_pbid, _B28} = protocol:uint16(_B27),
        {V2_plev, _B29} = protocol:uint8(_B28),
        {V2_pquality, _B30} = protocol:uint8(_B29),
        {V2_pstar, _B31} = protocol:uint8(_B30),
        {V2_look_id, _B32} = protocol:uint32(_B31),
        {{V2_rid, V2_srv_id, V2_name, V2_lev, V2_face_id, V2_avatar_bid, V2_power, V2_idx, V2_pid, V2_pbid, V2_plev, V2_pquality, V2_pstar, V2_look_id}, _B32}
    end),
    {ok, {V1_start, V1_num, V1_len, V1_time, V1_my_idx, V1_lev, V1_face_id, V1_avatar_bid, V1_name, V1_pid, V1_pbid, V1_plev, V1_pquality, V1_pstar, V1_power, V1_face_update_time, V1_face_file, V1_rank_list}};

unpack(Code, _Type, _Data) ->
    {error, {unknown_unpack_command, Code}}.

%% 协议打包解释

pack_mate(_Code) -> <<0>>.

%% 数据版本转换处理

convert_data(_Code, Data) -> Data.
