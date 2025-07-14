%%----------------------------------------------------
%% 最强仙尊—— 
%% 该文件由程序生成，不要手动修改
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(proto_207).
-export([
        pack/3
        ,unpack/3
        ,pack_mate/1
        ,convert_data/2
    ]
).
-include("primus.hrl").
-include("combat.hrl").
-define(pcd(D, P, T), proto_lib:convert_data(D, P, T)).

%%----------------------------------------------------
%% @doc 打包命令
%%----------------------------------------------------
-spec pack(srv | cli, non_neg_integer(), tuple()) ->
    {ok, binary()} | {error, {unknown_pack_command, non_neg_integer()}}.

pack(20700, cli, {}) ->
    {ok, <<2:32, 20700:16>>};

pack(20700, srv, {V0_num, V0_time}) ->
    D_a_t_a = <<V0_num:8, V0_time:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20700:16, D_a_t_a/binary>>};

pack(20701, cli, {}) ->
    {ok, <<2:32, 20701:16>>};

pack(20701, srv, {V0_list}) ->
    D_a_t_a = <<(length(V0_list)):16, (list_to_binary([<<V1_pos:8, V1_num:32, V1_status:8, V1_look_id:32, V1_rid:32, (protocol:pack(string, V1_srv_id))/binary, (protocol:pack(string, V1_name))/binary, V1_lev:16, V1_face_id:32, V1_unit_id:32, V1_face_update_time:32, (protocol:pack(string, V1_face_file))/binary>> || {V1_pos, V1_num, V1_status, V1_look_id, V1_rid, V1_srv_id, V1_name, V1_lev, V1_face_id, V1_unit_id, V1_face_update_time, V1_face_file} <- V0_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20701:16, D_a_t_a/binary>>};

pack(20702, cli, {V0_pos, V0_num}) ->
    D_a_t_a = <<V0_pos:8, V0_num:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20702:16, D_a_t_a/binary>>};

pack(20702, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20702:16, D_a_t_a/binary>>};

pack(20703, cli, {V0_pos}) ->
    D_a_t_a = <<V0_pos:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20703:16, D_a_t_a/binary>>};

pack(20703, srv, {V0_pos, V0_list}) ->
    D_a_t_a = <<V0_pos:8, (length(V0_list)):16, (list_to_binary([<<V1_rid:32, (protocol:pack(string, V1_srv_id))/binary, (protocol:pack(string, V1_name))/binary, V1_lev:8, V1_power:32, V1_face_id:32, V1_time:32, V1_num:32, V1_replay_id:32, V1_formation_type:8, V1_formation_lev:8, V1_face_update_time:32, (protocol:pack(string, V1_face_file))/binary, (length(V1_partner_list)):16, (list_to_binary([<<V2_bid:32, V2_lev:16, V2_star:8>> || #{bid := V2_bid, lev := V2_lev, star := V2_star} <- V1_partner_list]))/binary>> || #primus_log{role_id = {V1_rid, V1_srv_id}, name = V1_name, lev = V1_lev, power = V1_power, face_id = V1_face_id, time = V1_time, num = V1_num, replay_id = V1_replay_id, formation_type = V1_formation_type, formation_lev = V1_formation_lev, face_update_time = V1_face_update_time, face_file = V1_face_file, partner_list = V1_partner_list} <- V0_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20703:16, D_a_t_a/binary>>};

pack(20705, srv, {V0_pos, V0_num1, V0_num2, V0_target_role_name, V0_hurt_statistics}) ->
    D_a_t_a = <<V0_pos:8, V0_num1:32, V0_num2:32, (protocol:pack(string, V0_target_role_name))/binary, (length(V0_hurt_statistics)):16, (list_to_binary([<<V1_type:8, (length(V1_partner_hurts)):16, (list_to_binary([<<V2_rid:32, (protocol:pack(string, V2_srvid))/binary, V2_id:32, V2_bid:32, V2_star:32, V2_lev:32, V2_camp_type:32, V2_dps:32, V2_cure:32, (length(V2_ext_data)):16, (list_to_binary([<<V3_key:32, V3_val:32>> || {V3_key, V3_val} <- V2_ext_data]))/binary, V2_be_hurt:32>> || #partner_hurt{master_id = {V2_rid, V2_srvid}, id = V2_id, bid = V2_bid, star = V2_star, lev = V2_lev, camp_type = V2_camp_type, dps = V2_dps, cure = V2_cure, ext_data = V2_ext_data, be_hurt = V2_be_hurt} <- V1_partner_hurts]))/binary>> || {V1_type, V1_partner_hurts} <- V0_hurt_statistics]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20705:16, D_a_t_a/binary>>};

pack(20706, cli, {}) ->
    {ok, <<2:32, 20706:16>>};

pack(20706, srv, {V0_is_show}) ->
    D_a_t_a = <<V0_is_show:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 20706:16, D_a_t_a/binary>>};

pack(Code, _Type, _Data) ->
    {error, {unknown_pack_command, Code}}.

%%----------------------------------------------------
%% @doc 解包命令
%%----------------------------------------------------
-spec unpack(srv | cli, non_neg_integer(), binary()) ->
    {ok, tuple()} | {error, {unknown_unpack_command, non_neg_integer()}}.

unpack(20700, srv, _B0) ->
    {ok, {}};

unpack(20700, cli, _B0) ->
    {V1_num, _B1} = protocol:uint8(_B0),
    {V1_time, _B2} = protocol:uint32(_B1),
    {ok, {V1_num, V1_time}};

unpack(20701, srv, _B0) ->
    {ok, {}};

unpack(20701, cli, _B0) ->
    {V1_list, _B15} = protocol:array(_B0, fun(_B1) ->
        {V2_pos, _B2} = protocol:uint8(_B1),
        {V2_num, _B3} = protocol:uint32(_B2),
        {V2_status, _B4} = protocol:uint8(_B3),
        {V2_look_id, _B5} = protocol:uint32(_B4),
        {V2_rid, _B6} = protocol:uint32(_B5),
        {V2_srv_id, _B7} = protocol:string(_B6),
        {V2_name, _B8} = protocol:string(_B7),
        {V2_lev, _B9} = protocol:uint16(_B8),
        {V2_face_id, _B10} = protocol:uint32(_B9),
        {V2_unit_id, _B11} = protocol:uint32(_B10),
        {V2_face_update_time, _B12} = protocol:uint32(_B11),
        {V2_face_file, _B13} = protocol:string(_B12),
        {{V2_pos, V2_num, V2_status, V2_look_id, V2_rid, V2_srv_id, V2_name, V2_lev, V2_face_id, V2_unit_id, V2_face_update_time, V2_face_file}, _B13}
    end),
    {ok, {V1_list}};

unpack(20702, srv, _B0) ->
    {V1_pos, _B1} = protocol:uint8(_B0),
    {V1_num, _B2} = protocol:uint8(_B1),
    {ok, {V1_pos, V1_num}};

unpack(20702, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(20703, srv, _B0) ->
    {V1_pos, _B1} = protocol:uint8(_B0),
    {ok, {V1_pos}};

unpack(20703, cli, _B0) ->
    {V1_pos, _B1} = protocol:uint8(_B0),
    {V1_list, _B23} = protocol:array(_B1, fun(_B2) ->
        {V2_rid, _B3} = protocol:uint32(_B2),
        {V2_srv_id, _B4} = protocol:string(_B3),
        {V2_name, _B5} = protocol:string(_B4),
        {V2_lev, _B6} = protocol:uint8(_B5),
        {V2_power, _B7} = protocol:uint32(_B6),
        {V2_face_id, _B8} = protocol:uint32(_B7),
        {V2_time, _B9} = protocol:uint32(_B8),
        {V2_num, _B10} = protocol:uint32(_B9),
        {V2_replay_id, _B11} = protocol:uint32(_B10),
        {V2_formation_type, _B12} = protocol:uint8(_B11),
        {V2_formation_lev, _B13} = protocol:uint8(_B12),
        {V2_face_update_time, _B14} = protocol:uint32(_B13),
        {V2_face_file, _B15} = protocol:string(_B14),
        {V2_partner_list, _B21} = protocol:array(_B15, fun(_B16) ->
            {V3_bid, _B17} = protocol:uint32(_B16),
            {V3_lev, _B18} = protocol:uint16(_B17),
            {V3_star, _B19} = protocol:uint8(_B18),
            {{V3_bid, V3_lev, V3_star}, _B19}
        end),
        {{V2_rid, V2_srv_id, V2_name, V2_lev, V2_power, V2_face_id, V2_time, V2_num, V2_replay_id, V2_formation_type, V2_formation_lev, V2_face_update_time, V2_face_file, V2_partner_list}, _B21}
    end),
    {ok, {V1_pos, V1_list}};

unpack(20705, cli, _B0) ->
    {V1_pos, _B1} = protocol:uint8(_B0),
    {V1_num1, _B2} = protocol:uint32(_B1),
    {V1_num2, _B3} = protocol:uint32(_B2),
    {V1_target_role_name, _B4} = protocol:string(_B3),
    {V1_hurt_statistics, _B26} = protocol:array(_B4, fun(_B5) ->
        {V2_type, _B6} = protocol:uint8(_B5),
        {V2_partner_hurts, _B24} = protocol:array(_B6, fun(_B7) ->
            {V3_rid, _B8} = protocol:uint32(_B7),
            {V3_srvid, _B9} = protocol:string(_B8),
            {V3_id, _B10} = protocol:uint32(_B9),
            {V3_bid, _B11} = protocol:uint32(_B10),
            {V3_star, _B12} = protocol:uint32(_B11),
            {V3_lev, _B13} = protocol:uint32(_B12),
            {V3_camp_type, _B14} = protocol:uint32(_B13),
            {V3_dps, _B15} = protocol:uint32(_B14),
            {V3_cure, _B16} = protocol:uint32(_B15),
            {V3_ext_data, _B21} = protocol:array(_B16, fun(_B17) ->
                {V4_key, _B18} = protocol:uint32(_B17),
                {V4_val, _B19} = protocol:uint32(_B18),
                {{V4_key, V4_val}, _B19}
            end),
            {V3_be_hurt, _B22} = protocol:uint32(_B21),
            {{V3_rid, V3_srvid, V3_id, V3_bid, V3_star, V3_lev, V3_camp_type, V3_dps, V3_cure, V3_ext_data, V3_be_hurt}, _B22}
        end),
        {{V2_type, V2_partner_hurts}, _B24}
    end),
    {ok, {V1_pos, V1_num1, V1_num2, V1_target_role_name, V1_hurt_statistics}};

unpack(20706, srv, _B0) ->
    {ok, {}};

unpack(20706, cli, _B0) ->
    {V1_is_show, _B1} = protocol:uint8(_B0),
    {ok, {V1_is_show}};

unpack(Code, _Type, _Data) ->
    {error, {unknown_unpack_command, Code}}.

%% 协议打包解释

pack_mate(_Code) -> <<0>>.

%% 数据版本转换处理

convert_data(_Code, Data) -> Data.
