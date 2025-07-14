%%----------------------------------------------------
%% 回归活动 
%% 该文件由程序生成，不要手动修改
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(proto_279).
-export([
        pack/3
        ,unpack/3
        ,pack_mate/1
        ,convert_data/2
    ]
).
-include("common.hrl").
-include("quest.hrl").
-include("holiday_petard.hrl").
-define(pcd(D, P, T), proto_lib:convert_data(D, P, T)).

%%----------------------------------------------------
%% @doc 打包命令
%%----------------------------------------------------
-spec pack(srv | cli, non_neg_integer(), tuple()) ->
    {ok, binary()} | {error, {unknown_pack_command, non_neg_integer()}}.

pack(27900, cli, {}) ->
    {ok, <<2:32, 27900:16>>};

pack(27900, srv, {V0_flag, V0_endtime}) ->
    D_a_t_a = <<V0_flag:8, V0_endtime:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27900:16, D_a_t_a/binary>>};

pack(27901, cli, {}) ->
    {ok, <<2:32, 27901:16>>};

pack(27901, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27901:16, D_a_t_a/binary>>};

pack(27902, cli, {}) ->
    {ok, <<2:32, 27902:16>>};

pack(27902, srv, {V0_period, V0_open_day, V0_is_open}) ->
    D_a_t_a = <<V0_period:16, V0_open_day:16, V0_is_open:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27902:16, D_a_t_a/binary>>};

pack(27903, cli, {}) ->
    {ok, <<2:32, 27903:16>>};

pack(27903, srv, {V0_endtime, V0_starttime, V0_draw_time, V0_limit_draw_time, V0_free_time, V0_award_list}) ->
    D_a_t_a = <<V0_endtime:32, V0_starttime:32, V0_draw_time:32, V0_limit_draw_time:32, V0_free_time:8, (length(V0_award_list)):16, (list_to_binary([<<V1_type_id:32, V1_get_count:32, V1_limit_count:32, V1_is_show:8>> || {V1_type_id, V1_get_count, V1_limit_count, V1_is_show} <- V0_award_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27903:16, D_a_t_a/binary>>};

pack(27904, cli, {V0_type}) ->
    D_a_t_a = <<V0_type:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27904:16, D_a_t_a/binary>>};

pack(27904, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27904:16, D_a_t_a/binary>>};

pack(27905, cli, {}) ->
    {ok, <<2:32, 27905:16>>};

pack(27905, srv, {V0_quest_list, V0_endtime, V0_period}) ->
    D_a_t_a = <<(length(V0_quest_list)):16, (list_to_binary([<<V1_id:32, V1_finish:8, V1_target_val:32, V1_value:32, V1_ref_time:32>> || {V1_id, V1_finish, V1_target_val, V1_value, V1_ref_time} <- V0_quest_list]))/binary, V0_endtime:32, V0_period:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27905:16, D_a_t_a/binary>>};

pack(27906, cli, {}) ->
    {ok, <<2:32, 27906:16>>};

pack(27906, srv, {V0_id, V0_finish, V0_target_val, V0_value, V0_ref_time}) ->
    D_a_t_a = <<V0_id:32, V0_finish:8, V0_target_val:32, V0_value:32, V0_ref_time:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27906:16, D_a_t_a/binary>>};

pack(27907, cli, {V0_id}) ->
    D_a_t_a = <<V0_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27907:16, D_a_t_a/binary>>};

pack(27907, srv, {V0_code, V0_msg, V0_id}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27907:16, D_a_t_a/binary>>};

pack(27908, cli, {}) ->
    {ok, <<2:32, 27908:16>>};

pack(27908, srv, {V0_endtime, V0_status_list}) ->
    D_a_t_a = <<V0_endtime:32, (length(V0_status_list)):16, (list_to_binary([<<V1_day:16, V1_status:8>> || {V1_day, V1_status} <- V0_status_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27908:16, D_a_t_a/binary>>};

pack(27909, cli, {V0_day}) ->
    D_a_t_a = <<V0_day:16>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27909:16, D_a_t_a/binary>>};

pack(27909, srv, {V0_code, V0_msg, V0_day}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_day:16>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27909:16, D_a_t_a/binary>>};

pack(27910, cli, {}) ->
    {ok, <<2:32, 27910:16>>};

pack(27910, srv, {V0_red_packet_list, V0_get_num, V0_max_num}) ->
    D_a_t_a = <<(length(V0_red_packet_list)):16, (list_to_binary([<<V1_red_packet_id:32, V1_msg_id:16, (protocol:pack(string, V1_name))/binary, V1_status:8>> || {V1_red_packet_id, V1_msg_id, V1_name, V1_status} <- V0_red_packet_list]))/binary, V0_get_num:16, V0_max_num:16>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27910:16, D_a_t_a/binary>>};

pack(27911, cli, {V0_red_packet_id}) ->
    D_a_t_a = <<V0_red_packet_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27911:16, D_a_t_a/binary>>};

pack(27911, srv, {V0_code, V0_msg, V0_get_red_packet_list, V0_red_packet_id, V0_get_num, V0_max_num, V0_end_time, V0_send_name, V0_send_face_id, V0_send_avatar_bid}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, (length(V0_get_red_packet_list)):16, (list_to_binary([<<V1_r_rid:32, (protocol:pack(string, V1_r_srvid))/binary, V1_red_id:32, (protocol:pack(string, V1_name))/binary, V1_lev:32, V1_face_id:32, V1_avatar_bid:32, V1_time:32, (length(V1_item)):16, (list_to_binary([<<V2_item_id:16, V2_num:32>> || {V2_item_id, V2_num} <- V1_item]))/binary>> || #get_red_packet_info{r_id = {V1_r_rid, V1_r_srvid}, red_id = V1_red_id, name = V1_name, lev = V1_lev, face_id = V1_face_id, avatar_bid = V1_avatar_bid, time = V1_time, item = V1_item} <- V0_get_red_packet_list]))/binary, V0_red_packet_id:32, V0_get_num:16, V0_max_num:16, V0_end_time:32, (protocol:pack(string, V0_send_name))/binary, V0_send_face_id:32, V0_send_avatar_bid:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27911:16, D_a_t_a/binary>>};

pack(27912, cli, {}) ->
    {ok, <<2:32, 27912:16>>};

pack(27912, srv, {V0_code, V0_msg, V0_get_num, V0_max_num}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_get_num:16, V0_max_num:16>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27912:16, D_a_t_a/binary>>};

pack(27913, cli, {}) ->
    {ok, <<2:32, 27913:16>>};

pack(27913, srv, {V0_get_red_packet_list}) ->
    D_a_t_a = <<(length(V0_get_red_packet_list)):16, (list_to_binary([<<V1_r_rid:32, (protocol:pack(string, V1_r_srvid))/binary, V1_red_id:32, (protocol:pack(string, V1_name))/binary, V1_lev:32, V1_face_id:32, V1_avatar_bid:32, V1_time:32, (length(V1_item)):16, (list_to_binary([<<V2_item_id:16, V2_num:32>> || {V2_item_id, V2_num} <- V1_item]))/binary>> || #get_red_packet_info{r_id = {V1_r_rid, V1_r_srvid}, red_id = V1_red_id, name = V1_name, lev = V1_lev, face_id = V1_face_id, avatar_bid = V1_avatar_bid, time = V1_time, item = V1_item} <- V0_get_red_packet_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27913:16, D_a_t_a/binary>>};

pack(27914, cli, {}) ->
    {ok, <<2:32, 27914:16>>};

pack(27914, srv, {V0_endtime, V0_get_count, V0_limit_count, V0_buy_info}) ->
    D_a_t_a = <<V0_endtime:32, V0_get_count:32, V0_limit_count:32, (length(V0_buy_info)):16, (list_to_binary([<<V1_id:32, V1_day_num:32, V1_all_num:32>> || {V1_id, V1_day_num, V1_all_num} <- V0_buy_info]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27914:16, D_a_t_a/binary>>};

pack(27915, cli, {V0_id}) ->
    D_a_t_a = <<V0_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27915:16, D_a_t_a/binary>>};

pack(27915, srv, {V0_code, V0_msg, V0_id}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27915:16, D_a_t_a/binary>>};

pack(27916, cli, {}) ->
    {ok, <<2:32, 27916:16>>};

pack(27916, srv, {V0_flag, V0_msg}) ->
    D_a_t_a = <<V0_flag:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 27916:16, D_a_t_a/binary>>};

pack(Code, _Type, _Data) ->
    {error, {unknown_pack_command, Code}}.

%%----------------------------------------------------
%% @doc 解包命令
%%----------------------------------------------------
-spec unpack(srv | cli, non_neg_integer(), binary()) ->
    {ok, tuple()} | {error, {unknown_unpack_command, non_neg_integer()}}.

unpack(27900, srv, _B0) ->
    {ok, {}};

unpack(27900, cli, _B0) ->
    {V1_flag, _B1} = protocol:uint8(_B0),
    {V1_endtime, _B2} = protocol:uint32(_B1),
    {ok, {V1_flag, V1_endtime}};

unpack(27901, srv, _B0) ->
    {ok, {}};

unpack(27901, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(27902, srv, _B0) ->
    {ok, {}};

unpack(27902, cli, _B0) ->
    {V1_period, _B1} = protocol:uint16(_B0),
    {V1_open_day, _B2} = protocol:uint16(_B1),
    {V1_is_open, _B3} = protocol:uint8(_B2),
    {ok, {V1_period, V1_open_day, V1_is_open}};

unpack(27903, srv, _B0) ->
    {ok, {}};

unpack(27903, cli, _B0) ->
    {V1_endtime, _B1} = protocol:uint32(_B0),
    {V1_starttime, _B2} = protocol:uint32(_B1),
    {V1_draw_time, _B3} = protocol:uint32(_B2),
    {V1_limit_draw_time, _B4} = protocol:uint32(_B3),
    {V1_free_time, _B5} = protocol:uint8(_B4),
    {V1_award_list, _B12} = protocol:array(_B5, fun(_B6) ->
        {V2_type_id, _B7} = protocol:uint32(_B6),
        {V2_get_count, _B8} = protocol:uint32(_B7),
        {V2_limit_count, _B9} = protocol:uint32(_B8),
        {V2_is_show, _B10} = protocol:uint8(_B9),
        {{V2_type_id, V2_get_count, V2_limit_count, V2_is_show}, _B10}
    end),
    {ok, {V1_endtime, V1_starttime, V1_draw_time, V1_limit_draw_time, V1_free_time, V1_award_list}};

unpack(27904, srv, _B0) ->
    {V1_type, _B1} = protocol:uint8(_B0),
    {ok, {V1_type}};

unpack(27904, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(27905, srv, _B0) ->
    {ok, {}};

unpack(27905, cli, _B0) ->
    {V1_quest_list, _B8} = protocol:array(_B0, fun(_B1) ->
        {V2_id, _B2} = protocol:uint32(_B1),
        {V2_finish, _B3} = protocol:uint8(_B2),
        {V2_target_val, _B4} = protocol:uint32(_B3),
        {V2_value, _B5} = protocol:uint32(_B4),
        {V2_ref_time, _B6} = protocol:uint32(_B5),
        {{V2_id, V2_finish, V2_target_val, V2_value, V2_ref_time}, _B6}
    end),
    {V1_endtime, _B9} = protocol:uint32(_B8),
    {V1_period, _B10} = protocol:uint32(_B9),
    {ok, {V1_quest_list, V1_endtime, V1_period}};

unpack(27906, srv, _B0) ->
    {ok, {}};

unpack(27906, cli, _B0) ->
    {V1_id, _B1} = protocol:uint32(_B0),
    {V1_finish, _B2} = protocol:uint8(_B1),
    {V1_target_val, _B3} = protocol:uint32(_B2),
    {V1_value, _B4} = protocol:uint32(_B3),
    {V1_ref_time, _B5} = protocol:uint32(_B4),
    {ok, {V1_id, V1_finish, V1_target_val, V1_value, V1_ref_time}};

unpack(27907, srv, _B0) ->
    {V1_id, _B1} = protocol:uint32(_B0),
    {ok, {V1_id}};

unpack(27907, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_id, _B3} = protocol:uint32(_B2),
    {ok, {V1_code, V1_msg, V1_id}};

unpack(27908, srv, _B0) ->
    {ok, {}};

unpack(27908, cli, _B0) ->
    {V1_endtime, _B1} = protocol:uint32(_B0),
    {V1_status_list, _B6} = protocol:array(_B1, fun(_B2) ->
        {V2_day, _B3} = protocol:uint16(_B2),
        {V2_status, _B4} = protocol:uint8(_B3),
        {{V2_day, V2_status}, _B4}
    end),
    {ok, {V1_endtime, V1_status_list}};

unpack(27909, srv, _B0) ->
    {V1_day, _B1} = protocol:uint16(_B0),
    {ok, {V1_day}};

unpack(27909, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_day, _B3} = protocol:uint16(_B2),
    {ok, {V1_code, V1_msg, V1_day}};

unpack(27910, srv, _B0) ->
    {ok, {}};

unpack(27910, cli, _B0) ->
    {V1_red_packet_list, _B7} = protocol:array(_B0, fun(_B1) ->
        {V2_red_packet_id, _B2} = protocol:uint32(_B1),
        {V2_msg_id, _B3} = protocol:uint16(_B2),
        {V2_name, _B4} = protocol:string(_B3),
        {V2_status, _B5} = protocol:uint8(_B4),
        {{V2_red_packet_id, V2_msg_id, V2_name, V2_status}, _B5}
    end),
    {V1_get_num, _B8} = protocol:uint16(_B7),
    {V1_max_num, _B9} = protocol:uint16(_B8),
    {ok, {V1_red_packet_list, V1_get_num, V1_max_num}};

unpack(27911, srv, _B0) ->
    {V1_red_packet_id, _B1} = protocol:uint32(_B0),
    {ok, {V1_red_packet_id}};

unpack(27911, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_get_red_packet_list, _B18} = protocol:array(_B2, fun(_B3) ->
        {V2_r_rid, _B4} = protocol:uint32(_B3),
        {V2_r_srvid, _B5} = protocol:string(_B4),
        {V2_red_id, _B6} = protocol:uint32(_B5),
        {V2_name, _B7} = protocol:string(_B6),
        {V2_lev, _B8} = protocol:uint32(_B7),
        {V2_face_id, _B9} = protocol:uint32(_B8),
        {V2_avatar_bid, _B10} = protocol:uint32(_B9),
        {V2_time, _B11} = protocol:uint32(_B10),
        {V2_item, _B16} = protocol:array(_B11, fun(_B12) ->
            {V3_item_id, _B13} = protocol:uint16(_B12),
            {V3_num, _B14} = protocol:uint32(_B13),
            {{V3_item_id, V3_num}, _B14}
        end),
        {{V2_r_rid, V2_r_srvid, V2_red_id, V2_name, V2_lev, V2_face_id, V2_avatar_bid, V2_time, V2_item}, _B16}
    end),
    {V1_red_packet_id, _B19} = protocol:uint32(_B18),
    {V1_get_num, _B20} = protocol:uint16(_B19),
    {V1_max_num, _B21} = protocol:uint16(_B20),
    {V1_end_time, _B22} = protocol:uint32(_B21),
    {V1_send_name, _B23} = protocol:string(_B22),
    {V1_send_face_id, _B24} = protocol:uint32(_B23),
    {V1_send_avatar_bid, _B25} = protocol:uint32(_B24),
    {ok, {V1_code, V1_msg, V1_get_red_packet_list, V1_red_packet_id, V1_get_num, V1_max_num, V1_end_time, V1_send_name, V1_send_face_id, V1_send_avatar_bid}};

unpack(27912, srv, _B0) ->
    {ok, {}};

unpack(27912, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_get_num, _B3} = protocol:uint16(_B2),
    {V1_max_num, _B4} = protocol:uint16(_B3),
    {ok, {V1_code, V1_msg, V1_get_num, V1_max_num}};

unpack(27913, srv, _B0) ->
    {ok, {}};

unpack(27913, cli, _B0) ->
    {V1_get_red_packet_list, _B16} = protocol:array(_B0, fun(_B1) ->
        {V2_r_rid, _B2} = protocol:uint32(_B1),
        {V2_r_srvid, _B3} = protocol:string(_B2),
        {V2_red_id, _B4} = protocol:uint32(_B3),
        {V2_name, _B5} = protocol:string(_B4),
        {V2_lev, _B6} = protocol:uint32(_B5),
        {V2_face_id, _B7} = protocol:uint32(_B6),
        {V2_avatar_bid, _B8} = protocol:uint32(_B7),
        {V2_time, _B9} = protocol:uint32(_B8),
        {V2_item, _B14} = protocol:array(_B9, fun(_B10) ->
            {V3_item_id, _B11} = protocol:uint16(_B10),
            {V3_num, _B12} = protocol:uint32(_B11),
            {{V3_item_id, V3_num}, _B12}
        end),
        {{V2_r_rid, V2_r_srvid, V2_red_id, V2_name, V2_lev, V2_face_id, V2_avatar_bid, V2_time, V2_item}, _B14}
    end),
    {ok, {V1_get_red_packet_list}};

unpack(27914, srv, _B0) ->
    {ok, {}};

unpack(27914, cli, _B0) ->
    {V1_endtime, _B1} = protocol:uint32(_B0),
    {V1_get_count, _B2} = protocol:uint32(_B1),
    {V1_limit_count, _B3} = protocol:uint32(_B2),
    {V1_buy_info, _B9} = protocol:array(_B3, fun(_B4) ->
        {V2_id, _B5} = protocol:uint32(_B4),
        {V2_day_num, _B6} = protocol:uint32(_B5),
        {V2_all_num, _B7} = protocol:uint32(_B6),
        {{V2_id, V2_day_num, V2_all_num}, _B7}
    end),
    {ok, {V1_endtime, V1_get_count, V1_limit_count, V1_buy_info}};

unpack(27915, srv, _B0) ->
    {V1_id, _B1} = protocol:uint32(_B0),
    {ok, {V1_id}};

unpack(27915, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_id, _B3} = protocol:uint32(_B2),
    {ok, {V1_code, V1_msg, V1_id}};

unpack(27916, srv, _B0) ->
    {ok, {}};

unpack(27916, cli, _B0) ->
    {V1_flag, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_flag, V1_msg}};

unpack(Code, _Type, _Data) ->
    {error, {unknown_unpack_command, Code}}.

%% 协议打包解释

pack_mate(_Code) -> <<0>>.

%% 数据版本转换处理

convert_data(_Code, Data) -> Data.
