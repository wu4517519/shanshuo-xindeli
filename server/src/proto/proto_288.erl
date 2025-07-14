%%----------------------------------------------------
%% 情人节Boss 
%% 该文件由程序生成，不要手动修改
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(proto_288).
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
-define(pcd(D, P, T), proto_lib:convert_data(D, P, T)).

%%----------------------------------------------------
%% @doc 打包命令
%%----------------------------------------------------
-spec pack(srv | cli, non_neg_integer(), tuple()) ->
    {ok, binary()} | {error, {unknown_pack_command, non_neg_integer()}}.

pack(28800, cli, {}) ->
    {ok, <<2:32, 28800:16>>};

pack(28800, srv, {V0_id, V0_time, V0_buy_time}) ->
    D_a_t_a = <<V0_id:32, V0_time:8, V0_buy_time:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 28800:16, D_a_t_a/binary>>};

pack(28801, cli, {V0_id, V0_formation_type, V0_pos_info, V0_hallows_id}) ->
    D_a_t_a = <<V0_id:32, V0_formation_type:16, (length(V0_pos_info)):16, (list_to_binary([<<V1_pos:8, V1_id:32>> || #formation_pos{pos = V1_pos, id = V1_id} <- V0_pos_info]))/binary, V0_hallows_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 28801:16, D_a_t_a/binary>>};

pack(28801, srv, {V0_flag, V0_msg}) ->
    D_a_t_a = <<V0_flag:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 28801:16, D_a_t_a/binary>>};

pack(28802, cli, {}) ->
    {ok, <<2:32, 28802:16>>};

pack(28802, srv, {V0_all_dps, V0_best_partner, V0_bid, V0_lev, V0_star, V0_use_skin, V0_target_role_name, V0_hurt_statistics, V0_reward}) ->
    D_a_t_a = <<V0_all_dps:32, V0_best_partner:32, V0_bid:32, V0_lev:16, V0_star:8, V0_use_skin:32, (protocol:pack(string, V0_target_role_name))/binary, (length(V0_hurt_statistics)):16, (list_to_binary([<<V1_type:8, (length(V1_partner_hurts)):16, (list_to_binary([<<V2_rid:32, (protocol:pack(string, V2_srvid))/binary, V2_id:32, V2_bid:32, V2_star:32, V2_lev:32, V2_camp_type:32, V2_dps:32, V2_cure:32, (length(V2_ext_data)):16, (list_to_binary([<<V3_key:32, V3_val:32>> || {V3_key, V3_val} <- V2_ext_data]))/binary, V2_be_hurt:32>> || #partner_hurt{master_id = {V2_rid, V2_srvid}, id = V2_id, bid = V2_bid, star = V2_star, lev = V2_lev, camp_type = V2_camp_type, dps = V2_dps, cure = V2_cure, ext_data = V2_ext_data, be_hurt = V2_be_hurt} <- V1_partner_hurts]))/binary>> || {V1_type, V1_partner_hurts} <- V0_hurt_statistics]))/binary, (length(V0_reward)):16, (list_to_binary([<<V1_base_id:32, V1_num:32>> || {V1_base_id, V1_num} <- V0_reward]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 28802:16, D_a_t_a/binary>>};

pack(28803, cli, {}) ->
    {ok, <<2:32, 28803:16>>};

pack(28803, srv, {V0_flag, V0_msg}) ->
    D_a_t_a = <<V0_flag:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 28803:16, D_a_t_a/binary>>};

pack(Code, _Type, _Data) ->
    {error, {unknown_pack_command, Code}}.

%%----------------------------------------------------
%% @doc 解包命令
%%----------------------------------------------------
-spec unpack(srv | cli, non_neg_integer(), binary()) ->
    {ok, tuple()} | {error, {unknown_unpack_command, non_neg_integer()}}.

unpack(28800, srv, _B0) ->
    {ok, {}};

unpack(28800, cli, _B0) ->
    {V1_id, _B1} = protocol:uint32(_B0),
    {V1_time, _B2} = protocol:uint8(_B1),
    {V1_buy_time, _B3} = protocol:uint8(_B2),
    {ok, {V1_id, V1_time, V1_buy_time}};

unpack(28801, srv, _B0) ->
    {V1_id, _B1} = protocol:uint32(_B0),
    {V1_formation_type, _B2} = protocol:uint16(_B1),
    {V1_pos_info, _B7} = protocol:array(_B2, fun(_B3) ->
        {V2_pos, _B4} = protocol:uint8(_B3),
        {V2_id, _B5} = protocol:uint32(_B4),
        {{V2_pos, V2_id}, _B5}
    end),
    {V1_hallows_id, _B8} = protocol:uint32(_B7),
    {ok, {V1_id, V1_formation_type, V1_pos_info, V1_hallows_id}};

unpack(28801, cli, _B0) ->
    {V1_flag, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_flag, V1_msg}};

unpack(28802, srv, _B0) ->
    {ok, {}};

unpack(28802, cli, _B0) ->
    {V1_all_dps, _B1} = protocol:uint32(_B0),
    {V1_best_partner, _B2} = protocol:uint32(_B1),
    {V1_bid, _B3} = protocol:uint32(_B2),
    {V1_lev, _B4} = protocol:uint16(_B3),
    {V1_star, _B5} = protocol:uint8(_B4),
    {V1_use_skin, _B6} = protocol:uint32(_B5),
    {V1_target_role_name, _B7} = protocol:string(_B6),
    {V1_hurt_statistics, _B29} = protocol:array(_B7, fun(_B8) ->
        {V2_type, _B9} = protocol:uint8(_B8),
        {V2_partner_hurts, _B27} = protocol:array(_B9, fun(_B10) ->
            {V3_rid, _B11} = protocol:uint32(_B10),
            {V3_srvid, _B12} = protocol:string(_B11),
            {V3_id, _B13} = protocol:uint32(_B12),
            {V3_bid, _B14} = protocol:uint32(_B13),
            {V3_star, _B15} = protocol:uint32(_B14),
            {V3_lev, _B16} = protocol:uint32(_B15),
            {V3_camp_type, _B17} = protocol:uint32(_B16),
            {V3_dps, _B18} = protocol:uint32(_B17),
            {V3_cure, _B19} = protocol:uint32(_B18),
            {V3_ext_data, _B24} = protocol:array(_B19, fun(_B20) ->
                {V4_key, _B21} = protocol:uint32(_B20),
                {V4_val, _B22} = protocol:uint32(_B21),
                {{V4_key, V4_val}, _B22}
            end),
            {V3_be_hurt, _B25} = protocol:uint32(_B24),
            {{V3_rid, V3_srvid, V3_id, V3_bid, V3_star, V3_lev, V3_camp_type, V3_dps, V3_cure, V3_ext_data, V3_be_hurt}, _B25}
        end),
        {{V2_type, V2_partner_hurts}, _B27}
    end),
    {V1_reward, _B34} = protocol:array(_B29, fun(_B30) ->
        {V2_base_id, _B31} = protocol:uint32(_B30),
        {V2_num, _B32} = protocol:uint32(_B31),
        {{V2_base_id, V2_num}, _B32}
    end),
    {ok, {V1_all_dps, V1_best_partner, V1_bid, V1_lev, V1_star, V1_use_skin, V1_target_role_name, V1_hurt_statistics, V1_reward}};

unpack(28803, srv, _B0) ->
    {ok, {}};

unpack(28803, cli, _B0) ->
    {V1_flag, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_flag, V1_msg}};

unpack(Code, _Type, _Data) ->
    {error, {unknown_unpack_command, Code}}.

%% 协议打包解释

pack_mate(_Code) -> <<0>>.

%% 数据版本转换处理

convert_data(_Code, Data) -> Data.
