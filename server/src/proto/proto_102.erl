%%----------------------------------------------------
%% 地图相关RPC调用 
%% 该文件由程序生成，不要手动修改
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(proto_102).
-export([
        pack/3
        ,unpack/3
        ,pack_mate/1
        ,convert_data/2
    ]
).
-include("role.hrl").
-include("unit.hrl").
-include("item.hrl").
-include("attr.hrl").
-define(pcd(D, P, T), proto_lib:convert_data(D, P, T)).

%%----------------------------------------------------
%% @doc 打包命令
%%----------------------------------------------------
-spec pack(srv | cli, non_neg_integer(), tuple()) ->
    {ok, binary()} | {error, {unknown_pack_command, non_neg_integer()}}.

pack(10200, cli, {V0_battle_id, V0_id, V0_code}) ->
    D_a_t_a = <<V0_battle_id:32, V0_id:32, V0_code:16>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 10200:16, D_a_t_a/binary>>};

pack(10200, srv, {V0_result, V0_msg, V0_battle_id, V0_id, V0_time}) ->
    D_a_t_a = <<V0_result:8, (protocol:pack(string, V0_msg))/binary, V0_battle_id:32, V0_id:32, V0_time:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 10200:16, D_a_t_a/binary>>};

pack(10210, srv, {V0_bid, V0_res_id, V0_x, V0_y, V0_dir}) ->
    D_a_t_a = <<V0_bid:32, V0_res_id:32, V0_x:16, V0_y:16, V0_dir:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 10210:16, D_a_t_a/binary>>};

pack(10211, srv, {V0_bid, V0_dynamic_block}) ->
    D_a_t_a = <<V0_bid:32, (length(V0_dynamic_block)):16, (list_to_binary([<<V1_id:8, V1_val:8>> || {V1_id, V1_val} <- V0_dynamic_block]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 10211:16, D_a_t_a/binary>>};

pack(10213, srv, #map_role{rid = V0_rid, srv_id = V0_srv_id, name = V0_name, speed = V0_speed, dir = V0_dir, x = V0_x, y = V0_y, face = V0_face, lev = V0_lev, sex = V0_sex, avatar = V0_avatar, status = V0_status, event = V0_event, looks = V0_looks}) ->
    D_a_t_a = <<V0_rid:32, (protocol:pack(string, V0_srv_id))/binary, (protocol:pack(string, V0_name))/binary, V0_speed:16, V0_dir:8, V0_x:16, V0_y:16, V0_face:32, V0_lev:8, V0_sex:8, V0_avatar:32, V0_status:8, V0_event:8, (length(V0_looks)):16, (list_to_binary([<<V1_looks_type:32, V1_looks_mode:32, V1_looks_val:32, (protocol:pack(string, V1_looks_str))/binary>> || {V1_looks_type, V1_looks_mode, V1_looks_val, V1_looks_str} <- V0_looks]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 10213:16, D_a_t_a/binary>>};

pack(10214, srv, {V0_bid, V0_role_ids}) ->
    D_a_t_a = <<V0_bid:32, (length(V0_role_ids)):16, (list_to_binary([<<V1_rid:32, (protocol:pack(string, V1_srv_id))/binary>> || {V1_rid, V1_srv_id} <- V0_role_ids]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 10214:16, D_a_t_a/binary>>};

pack(10215, cli, {V0_base_id, V0_x, V0_y, V0_dir}) ->
    D_a_t_a = <<V0_base_id:32, V0_x:16, V0_y:16, V0_dir:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 10215:16, D_a_t_a/binary>>};

pack(10215, srv, {V0_rid, V0_srv_id, V0_dir, V0_dx, V0_dy}) ->
    D_a_t_a = <<V0_rid:32, (protocol:pack(string, V0_srv_id))/binary, V0_dir:8, V0_dx:16, V0_dy:16>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 10215:16, D_a_t_a/binary>>};

pack(10216, srv, {V0_role_list}) ->
    D_a_t_a = <<(length(V0_role_list)):16, (list_to_binary([<<V1_rid:32, (protocol:pack(string, V1_srv_id))/binary, (protocol:pack(string, V1_name))/binary, V1_speed:16, V1_dir:8, V1_x:16, V1_y:16, V1_face:32, V1_lev:8, V1_sex:8, V1_avatar:32, V1_status:8, V1_event:8, (length(V1_looks)):16, (list_to_binary([<<V2_looks_type:32, V2_looks_mode:32, V2_looks_val:32, (protocol:pack(string, V2_looks_str))/binary>> || {V2_looks_type, V2_looks_mode, V2_looks_val, V2_looks_str} <- V1_looks]))/binary>> || #map_role{rid = V1_rid, srv_id = V1_srv_id, name = V1_name, speed = V1_speed, dir = V1_dir, x = V1_x, y = V1_y, face = V1_face, lev = V1_lev, sex = V1_sex, avatar = V1_avatar, status = V1_status, event = V1_event, looks = V1_looks} <- V0_role_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 10216:16, D_a_t_a/binary>>};

pack(10217, srv, #map_role{rid = V0_rid, srv_id = V0_srv_id, name = V0_name, speed = V0_speed, dir = V0_dir, x = V0_x, y = V0_y, face = V0_face, lev = V0_lev, sex = V0_sex, avatar = V0_avatar, status = V0_status, event = V0_event, looks = V0_looks}) ->
    D_a_t_a = <<V0_rid:32, (protocol:pack(string, V0_srv_id))/binary, (protocol:pack(string, V0_name))/binary, V0_speed:16, V0_dir:8, V0_x:16, V0_y:16, V0_face:32, V0_lev:8, V0_sex:8, V0_avatar:32, V0_status:8, V0_event:8, (length(V0_looks)):16, (list_to_binary([<<V1_looks_type:32, V1_looks_mode:32, V1_looks_val:32, (protocol:pack(string, V1_looks_str))/binary>> || {V1_looks_type, V1_looks_mode, V1_looks_val, V1_looks_str} <- V0_looks]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 10217:16, D_a_t_a/binary>>};

pack(10219, srv, {{V0_rid, V0_srv_id}, V0_type, V0_looks}) ->
    D_a_t_a = <<V0_rid:32, (protocol:pack(string, V0_srv_id))/binary, V0_type:8, (length(V0_looks)):16, (list_to_binary([<<V1_looks_type:32, V1_looks_mode:32, V1_looks_val:32, (protocol:pack(string, V1_looks_str))/binary>> || {V1_looks_type, V1_looks_mode, V1_looks_val, V1_looks_str} <- V0_looks]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 10219:16, D_a_t_a/binary>>};

pack(10220, srv, {V0_unit_list}) ->
    D_a_t_a = <<(length(V0_unit_list)):16, (list_to_binary([<<V1_battle_id:32, V1_id:32, V1_base_id:32, (protocol:pack(string, V1_name))/binary, V1_status:8, V1_speed:16, V1_x:16, V1_y:16, V1_lev:8, (length(V1_looks)):16, (list_to_binary([<<V2_looks_type:32, V2_looks_mode:32, V2_looks_val:32, (protocol:pack(string, V2_looks_str))/binary>> || {V2_looks_type, V2_looks_mode, V2_looks_val, V2_looks_str} <- V1_looks]))/binary>> || #map_unit{id = {V1_battle_id, V1_id}, base_id = V1_base_id, name = V1_name, status = V1_status, speed = V1_speed, x = V1_x, y = V1_y, lev = V1_lev, looks = V1_looks} <- V0_unit_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 10220:16, D_a_t_a/binary>>};

pack(10222, srv, {V0_role_list}) ->
    D_a_t_a = <<(length(V0_role_list)):16, (list_to_binary([<<V1_rid:32, (protocol:pack(string, V1_srv_id))/binary, (protocol:pack(string, V1_name))/binary, V1_speed:16, V1_dir:8, V1_x:16, V1_y:16, V1_face:32, V1_lev:8, V1_sex:8, V1_avatar:32, V1_status:8, V1_event:8, (length(V1_looks)):16, (list_to_binary([<<V2_looks_type:32, V2_looks_mode:32, V2_looks_val:32, (protocol:pack(string, V2_looks_str))/binary>> || {V2_looks_type, V2_looks_mode, V2_looks_val, V2_looks_str} <- V1_looks]))/binary>> || #map_role{rid = V1_rid, srv_id = V1_srv_id, name = V1_name, speed = V1_speed, dir = V1_dir, x = V1_x, y = V1_y, face = V1_face, lev = V1_lev, sex = V1_sex, avatar = V1_avatar, status = V1_status, event = V1_event, looks = V1_looks} <- V0_role_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 10222:16, D_a_t_a/binary>>};

pack(10250, srv, {{V0_rid, V0_srv_id}, V0_act_type, V0_num}) ->
    D_a_t_a = <<V0_rid:32, (protocol:pack(string, V0_srv_id))/binary, V0_act_type:32, V0_num:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 10250:16, D_a_t_a/binary>>};

pack(10260, srv, #map_unit{id = {V0_battle_id, V0_id}, base_id = V0_base_id, name = V0_name, status = V0_status, speed = V0_speed, x = V0_x, y = V0_y, lev = V0_lev, looks = V0_looks}) ->
    D_a_t_a = <<V0_battle_id:32, V0_id:32, V0_base_id:32, (protocol:pack(string, V0_name))/binary, V0_status:8, V0_speed:16, V0_x:16, V0_y:16, V0_lev:8, (length(V0_looks)):16, (list_to_binary([<<V1_looks_type:32, V1_looks_mode:32, V1_looks_val:32, (protocol:pack(string, V1_looks_str))/binary>> || {V1_looks_type, V1_looks_mode, V1_looks_val, V1_looks_str} <- V0_looks]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 10260:16, D_a_t_a/binary>>};

pack(10262, srv, {V0_battle_id, V0_id}) ->
    D_a_t_a = <<V0_battle_id:32, V0_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 10262:16, D_a_t_a/binary>>};

pack(10264, srv, {V0_battle_id, V0_id, V0_dx, V0_dy}) ->
    D_a_t_a = <<V0_battle_id:32, V0_id:32, V0_dx:16, V0_dy:16>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 10264:16, D_a_t_a/binary>>};

pack(10265, srv, {{V0_battle_id, V0_id}, V0_msg}) ->
    D_a_t_a = <<V0_battle_id:32, V0_id:32, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 10265:16, D_a_t_a/binary>>};

pack(10266, srv, #map_unit{id = {V0_battle_id, V0_id}, base_id = V0_base_id, name = V0_name, status = V0_status, speed = V0_speed, x = V0_x, y = V0_y, lev = V0_lev, looks = V0_looks}) ->
    D_a_t_a = <<V0_battle_id:32, V0_id:32, V0_base_id:32, (protocol:pack(string, V0_name))/binary, V0_status:8, V0_speed:16, V0_x:16, V0_y:16, V0_lev:8, (length(V0_looks)):16, (list_to_binary([<<V1_looks_type:32, V1_looks_mode:32, V1_looks_val:32, (protocol:pack(string, V1_looks_str))/binary>> || {V1_looks_type, V1_looks_mode, V1_looks_val, V1_looks_str} <- V0_looks]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 10266:16, D_a_t_a/binary>>};

pack(Code, _Type, _Data) ->
    {error, {unknown_pack_command, Code}}.

%%----------------------------------------------------
%% @doc 解包命令
%%----------------------------------------------------
-spec unpack(srv | cli, non_neg_integer(), binary()) ->
    {ok, tuple()} | {error, {unknown_unpack_command, non_neg_integer()}}.

unpack(10200, srv, _B0) ->
    {V1_battle_id, _B1} = protocol:uint32(_B0),
    {V1_id, _B2} = protocol:uint32(_B1),
    {V1_code, _B3} = protocol:uint16(_B2),
    {ok, {V1_battle_id, V1_id, V1_code}};

unpack(10200, cli, _B0) ->
    {V1_result, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_battle_id, _B3} = protocol:uint32(_B2),
    {V1_id, _B4} = protocol:uint32(_B3),
    {V1_time, _B5} = protocol:uint32(_B4),
    {ok, {V1_result, V1_msg, V1_battle_id, V1_id, V1_time}};

unpack(10210, cli, _B0) ->
    {V1_bid, _B1} = protocol:uint32(_B0),
    {V1_res_id, _B2} = protocol:uint32(_B1),
    {V1_x, _B3} = protocol:uint16(_B2),
    {V1_y, _B4} = protocol:uint16(_B3),
    {V1_dir, _B5} = protocol:uint8(_B4),
    {ok, {V1_bid, V1_res_id, V1_x, V1_y, V1_dir}};

unpack(10211, cli, _B0) ->
    {V1_bid, _B1} = protocol:uint32(_B0),
    {V1_dynamic_block, _B6} = protocol:array(_B1, fun(_B2) ->
        {V2_id, _B3} = protocol:uint8(_B2),
        {V2_val, _B4} = protocol:uint8(_B3),
        {{V2_id, V2_val}, _B4}
    end),
    {ok, {V1_bid, V1_dynamic_block}};

unpack(10213, cli, _B0) ->
    {V1_rid, _B1} = protocol:uint32(_B0),
    {V1_srv_id, _B2} = protocol:string(_B1),
    {V1_name, _B3} = protocol:string(_B2),
    {V1_speed, _B4} = protocol:uint16(_B3),
    {V1_dir, _B5} = protocol:uint8(_B4),
    {V1_x, _B6} = protocol:uint16(_B5),
    {V1_y, _B7} = protocol:uint16(_B6),
    {V1_face, _B8} = protocol:uint32(_B7),
    {V1_lev, _B9} = protocol:uint8(_B8),
    {V1_sex, _B10} = protocol:uint8(_B9),
    {V1_avatar, _B11} = protocol:uint32(_B10),
    {V1_status, _B12} = protocol:uint8(_B11),
    {V1_event, _B13} = protocol:uint8(_B12),
    {V1_looks, _B20} = protocol:array(_B13, fun(_B14) ->
        {V2_looks_type, _B15} = protocol:uint32(_B14),
        {V2_looks_mode, _B16} = protocol:uint32(_B15),
        {V2_looks_val, _B17} = protocol:uint32(_B16),
        {V2_looks_str, _B18} = protocol:string(_B17),
        {{V2_looks_type, V2_looks_mode, V2_looks_val, V2_looks_str}, _B18}
    end),
    {ok, {V1_rid, V1_srv_id, V1_name, V1_speed, V1_dir, V1_x, V1_y, V1_face, V1_lev, V1_sex, V1_avatar, V1_status, V1_event, V1_looks}};

unpack(10214, cli, _B0) ->
    {V1_bid, _B1} = protocol:uint32(_B0),
    {V1_role_ids, _B6} = protocol:array(_B1, fun(_B2) ->
        {V2_rid, _B3} = protocol:uint32(_B2),
        {V2_srv_id, _B4} = protocol:string(_B3),
        {{V2_rid, V2_srv_id}, _B4}
    end),
    {ok, {V1_bid, V1_role_ids}};

unpack(10215, srv, _B0) ->
    {V1_base_id, _B1} = protocol:uint32(_B0),
    {V1_x, _B2} = protocol:uint16(_B1),
    {V1_y, _B3} = protocol:uint16(_B2),
    {V1_dir, _B4} = protocol:uint8(_B3),
    {ok, {V1_base_id, V1_x, V1_y, V1_dir}};

unpack(10215, cli, _B0) ->
    {V1_rid, _B1} = protocol:uint32(_B0),
    {V1_srv_id, _B2} = protocol:string(_B1),
    {V1_dir, _B3} = protocol:uint8(_B2),
    {V1_dx, _B4} = protocol:uint16(_B3),
    {V1_dy, _B5} = protocol:uint16(_B4),
    {ok, {V1_rid, V1_srv_id, V1_dir, V1_dx, V1_dy}};

unpack(10216, cli, _B0) ->
    {V1_role_list, _B23} = protocol:array(_B0, fun(_B1) ->
        {V2_rid, _B2} = protocol:uint32(_B1),
        {V2_srv_id, _B3} = protocol:string(_B2),
        {V2_name, _B4} = protocol:string(_B3),
        {V2_speed, _B5} = protocol:uint16(_B4),
        {V2_dir, _B6} = protocol:uint8(_B5),
        {V2_x, _B7} = protocol:uint16(_B6),
        {V2_y, _B8} = protocol:uint16(_B7),
        {V2_face, _B9} = protocol:uint32(_B8),
        {V2_lev, _B10} = protocol:uint8(_B9),
        {V2_sex, _B11} = protocol:uint8(_B10),
        {V2_avatar, _B12} = protocol:uint32(_B11),
        {V2_status, _B13} = protocol:uint8(_B12),
        {V2_event, _B14} = protocol:uint8(_B13),
        {V2_looks, _B21} = protocol:array(_B14, fun(_B15) ->
            {V3_looks_type, _B16} = protocol:uint32(_B15),
            {V3_looks_mode, _B17} = protocol:uint32(_B16),
            {V3_looks_val, _B18} = protocol:uint32(_B17),
            {V3_looks_str, _B19} = protocol:string(_B18),
            {{V3_looks_type, V3_looks_mode, V3_looks_val, V3_looks_str}, _B19}
        end),
        {{V2_rid, V2_srv_id, V2_name, V2_speed, V2_dir, V2_x, V2_y, V2_face, V2_lev, V2_sex, V2_avatar, V2_status, V2_event, V2_looks}, _B21}
    end),
    {ok, {V1_role_list}};

unpack(10217, cli, _B0) ->
    {V1_rid, _B1} = protocol:uint32(_B0),
    {V1_srv_id, _B2} = protocol:string(_B1),
    {V1_name, _B3} = protocol:string(_B2),
    {V1_speed, _B4} = protocol:uint16(_B3),
    {V1_dir, _B5} = protocol:uint8(_B4),
    {V1_x, _B6} = protocol:uint16(_B5),
    {V1_y, _B7} = protocol:uint16(_B6),
    {V1_face, _B8} = protocol:uint32(_B7),
    {V1_lev, _B9} = protocol:uint8(_B8),
    {V1_sex, _B10} = protocol:uint8(_B9),
    {V1_avatar, _B11} = protocol:uint32(_B10),
    {V1_status, _B12} = protocol:uint8(_B11),
    {V1_event, _B13} = protocol:uint8(_B12),
    {V1_looks, _B20} = protocol:array(_B13, fun(_B14) ->
        {V2_looks_type, _B15} = protocol:uint32(_B14),
        {V2_looks_mode, _B16} = protocol:uint32(_B15),
        {V2_looks_val, _B17} = protocol:uint32(_B16),
        {V2_looks_str, _B18} = protocol:string(_B17),
        {{V2_looks_type, V2_looks_mode, V2_looks_val, V2_looks_str}, _B18}
    end),
    {ok, {V1_rid, V1_srv_id, V1_name, V1_speed, V1_dir, V1_x, V1_y, V1_face, V1_lev, V1_sex, V1_avatar, V1_status, V1_event, V1_looks}};

unpack(10219, cli, _B0) ->
    {V1_rid, _B1} = protocol:uint32(_B0),
    {V1_srv_id, _B2} = protocol:string(_B1),
    {V1_type, _B3} = protocol:uint8(_B2),
    {V1_looks, _B10} = protocol:array(_B3, fun(_B4) ->
        {V2_looks_type, _B5} = protocol:uint32(_B4),
        {V2_looks_mode, _B6} = protocol:uint32(_B5),
        {V2_looks_val, _B7} = protocol:uint32(_B6),
        {V2_looks_str, _B8} = protocol:string(_B7),
        {{V2_looks_type, V2_looks_mode, V2_looks_val, V2_looks_str}, _B8}
    end),
    {ok, {V1_rid, V1_srv_id, V1_type, V1_looks}};

unpack(10220, cli, _B0) ->
    {V1_unit_list, _B19} = protocol:array(_B0, fun(_B1) ->
        {V2_battle_id, _B2} = protocol:uint32(_B1),
        {V2_id, _B3} = protocol:uint32(_B2),
        {V2_base_id, _B4} = protocol:uint32(_B3),
        {V2_name, _B5} = protocol:string(_B4),
        {V2_status, _B6} = protocol:uint8(_B5),
        {V2_speed, _B7} = protocol:uint16(_B6),
        {V2_x, _B8} = protocol:uint16(_B7),
        {V2_y, _B9} = protocol:uint16(_B8),
        {V2_lev, _B10} = protocol:uint8(_B9),
        {V2_looks, _B17} = protocol:array(_B10, fun(_B11) ->
            {V3_looks_type, _B12} = protocol:uint32(_B11),
            {V3_looks_mode, _B13} = protocol:uint32(_B12),
            {V3_looks_val, _B14} = protocol:uint32(_B13),
            {V3_looks_str, _B15} = protocol:string(_B14),
            {{V3_looks_type, V3_looks_mode, V3_looks_val, V3_looks_str}, _B15}
        end),
        {{V2_battle_id, V2_id, V2_base_id, V2_name, V2_status, V2_speed, V2_x, V2_y, V2_lev, V2_looks}, _B17}
    end),
    {ok, {V1_unit_list}};

unpack(10222, cli, _B0) ->
    {V1_role_list, _B23} = protocol:array(_B0, fun(_B1) ->
        {V2_rid, _B2} = protocol:uint32(_B1),
        {V2_srv_id, _B3} = protocol:string(_B2),
        {V2_name, _B4} = protocol:string(_B3),
        {V2_speed, _B5} = protocol:uint16(_B4),
        {V2_dir, _B6} = protocol:uint8(_B5),
        {V2_x, _B7} = protocol:uint16(_B6),
        {V2_y, _B8} = protocol:uint16(_B7),
        {V2_face, _B9} = protocol:uint32(_B8),
        {V2_lev, _B10} = protocol:uint8(_B9),
        {V2_sex, _B11} = protocol:uint8(_B10),
        {V2_avatar, _B12} = protocol:uint32(_B11),
        {V2_status, _B13} = protocol:uint8(_B12),
        {V2_event, _B14} = protocol:uint8(_B13),
        {V2_looks, _B21} = protocol:array(_B14, fun(_B15) ->
            {V3_looks_type, _B16} = protocol:uint32(_B15),
            {V3_looks_mode, _B17} = protocol:uint32(_B16),
            {V3_looks_val, _B18} = protocol:uint32(_B17),
            {V3_looks_str, _B19} = protocol:string(_B18),
            {{V3_looks_type, V3_looks_mode, V3_looks_val, V3_looks_str}, _B19}
        end),
        {{V2_rid, V2_srv_id, V2_name, V2_speed, V2_dir, V2_x, V2_y, V2_face, V2_lev, V2_sex, V2_avatar, V2_status, V2_event, V2_looks}, _B21}
    end),
    {ok, {V1_role_list}};

unpack(10250, cli, _B0) ->
    {V1_rid, _B1} = protocol:uint32(_B0),
    {V1_srv_id, _B2} = protocol:string(_B1),
    {V1_act_type, _B3} = protocol:uint32(_B2),
    {V1_num, _B4} = protocol:uint8(_B3),
    {ok, {V1_rid, V1_srv_id, V1_act_type, V1_num}};

unpack(10260, cli, _B0) ->
    {V1_battle_id, _B1} = protocol:uint32(_B0),
    {V1_id, _B2} = protocol:uint32(_B1),
    {V1_base_id, _B3} = protocol:uint32(_B2),
    {V1_name, _B4} = protocol:string(_B3),
    {V1_status, _B5} = protocol:uint8(_B4),
    {V1_speed, _B6} = protocol:uint16(_B5),
    {V1_x, _B7} = protocol:uint16(_B6),
    {V1_y, _B8} = protocol:uint16(_B7),
    {V1_lev, _B9} = protocol:uint8(_B8),
    {V1_looks, _B16} = protocol:array(_B9, fun(_B10) ->
        {V2_looks_type, _B11} = protocol:uint32(_B10),
        {V2_looks_mode, _B12} = protocol:uint32(_B11),
        {V2_looks_val, _B13} = protocol:uint32(_B12),
        {V2_looks_str, _B14} = protocol:string(_B13),
        {{V2_looks_type, V2_looks_mode, V2_looks_val, V2_looks_str}, _B14}
    end),
    {ok, {V1_battle_id, V1_id, V1_base_id, V1_name, V1_status, V1_speed, V1_x, V1_y, V1_lev, V1_looks}};

unpack(10262, cli, _B0) ->
    {V1_battle_id, _B1} = protocol:uint32(_B0),
    {V1_id, _B2} = protocol:uint32(_B1),
    {ok, {V1_battle_id, V1_id}};

unpack(10264, cli, _B0) ->
    {V1_battle_id, _B1} = protocol:uint32(_B0),
    {V1_id, _B2} = protocol:uint32(_B1),
    {V1_dx, _B3} = protocol:uint16(_B2),
    {V1_dy, _B4} = protocol:uint16(_B3),
    {ok, {V1_battle_id, V1_id, V1_dx, V1_dy}};

unpack(10265, cli, _B0) ->
    {V1_battle_id, _B1} = protocol:uint32(_B0),
    {V1_id, _B2} = protocol:uint32(_B1),
    {V1_msg, _B3} = protocol:string(_B2),
    {ok, {V1_battle_id, V1_id, V1_msg}};

unpack(10266, cli, _B0) ->
    {V1_battle_id, _B1} = protocol:uint32(_B0),
    {V1_id, _B2} = protocol:uint32(_B1),
    {V1_base_id, _B3} = protocol:uint32(_B2),
    {V1_name, _B4} = protocol:string(_B3),
    {V1_status, _B5} = protocol:uint8(_B4),
    {V1_speed, _B6} = protocol:uint16(_B5),
    {V1_x, _B7} = protocol:uint16(_B6),
    {V1_y, _B8} = protocol:uint16(_B7),
    {V1_lev, _B9} = protocol:uint8(_B8),
    {V1_looks, _B16} = protocol:array(_B9, fun(_B10) ->
        {V2_looks_type, _B11} = protocol:uint32(_B10),
        {V2_looks_mode, _B12} = protocol:uint32(_B11),
        {V2_looks_val, _B13} = protocol:uint32(_B12),
        {V2_looks_str, _B14} = protocol:string(_B13),
        {{V2_looks_type, V2_looks_mode, V2_looks_val, V2_looks_str}, _B14}
    end),
    {ok, {V1_battle_id, V1_id, V1_base_id, V1_name, V1_status, V1_speed, V1_x, V1_y, V1_lev, V1_looks}};

unpack(Code, _Type, _Data) ->
    {error, {unknown_unpack_command, Code}}.

%% 协议打包解释

pack_mate(_Code) -> <<0>>.

%% 数据版本转换处理

convert_data(_Code, Data) -> Data.
