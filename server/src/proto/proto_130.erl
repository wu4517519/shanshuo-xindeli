%%----------------------------------------------------
%%  
%% 该文件由程序生成，不要手动修改
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(proto_130).
-export([
        pack/3
        ,unpack/3
        ,pack_mate/1
        ,convert_data/2
    ]
).
-include("formation.hrl").
-include("dungeon.hrl").
-include("combat.hrl").
-define(pcd(D, P, T), proto_lib:convert_data(D, P, T)).

%%----------------------------------------------------
%% @doc 打包命令
%%----------------------------------------------------
-spec pack(srv | cli, non_neg_integer(), tuple()) ->
    {ok, binary()} | {error, {unknown_pack_command, non_neg_integer()}}.

pack(13000, cli, {}) ->
    {ok, <<2:32, 13000:16>>};

pack(13000, srv, {V0_mode, V0_chapter_id, V0_dun_id, V0_status, V0_is_first, V0_cool_time, V0_max_dun_id, V0_auto_num, V0_auto_num_max, V0_mode_list}) ->
    D_a_t_a = <<V0_mode:8, V0_chapter_id:8, V0_dun_id:32, V0_status:8, V0_is_first:8, V0_cool_time:32, V0_max_dun_id:32, V0_auto_num:8, V0_auto_num_max:8, (length(V0_mode_list)):16, (list_to_binary([<<V1_mode:8, (length(V1_chapter_list)):16, (list_to_binary([<<V2_chapter_id:8, V2_status:8, (length(V2_dun_list)):16, (list_to_binary([<<V3_dun_id:32, V3_status:8, V3_cool_time:32, V3_auto_num:8>> || {V3_dun_id, V3_status, V3_cool_time, V3_auto_num} <- V2_dun_list]))/binary>> || {V2_chapter_id, V2_status, V2_dun_list} <- V1_chapter_list]))/binary>> || {V1_mode, V1_chapter_list} <- V0_mode_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 13000:16, D_a_t_a/binary>>};

pack(13001, srv, {V0_mode, V0_chapter_id, V0_dun_id, V0_status, V0_is_first, V0_cool_time, V0_max_dun_id}) ->
    D_a_t_a = <<V0_mode:8, V0_chapter_id:8, V0_dun_id:32, V0_status:8, V0_is_first:8, V0_cool_time:32, V0_max_dun_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 13001:16, D_a_t_a/binary>>};

pack(13002, cli, {}) ->
    {ok, <<2:32, 13002:16>>};

pack(13002, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 13002:16, D_a_t_a/binary>>};

pack(13003, cli, {V0_is_auto}) ->
    D_a_t_a = <<V0_is_auto:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 13003:16, D_a_t_a/binary>>};

pack(13003, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 13003:16, D_a_t_a/binary>>};

pack(13004, cli, {}) ->
    {ok, <<2:32, 13004:16>>};

pack(13004, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 13004:16, D_a_t_a/binary>>};

pack(13005, cli, {V0_dun_id, V0_num}) ->
    D_a_t_a = <<V0_dun_id:32, V0_num:16>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 13005:16, D_a_t_a/binary>>};

pack(13005, srv, {V0_code, V0_msg, V0_dun_id, V0_num, V0_items}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_dun_id:32, V0_num:16, (length(V0_items)):16, (list_to_binary([<<V1_bid:32, V1_num:32>> || {V1_bid, V1_num} <- V0_items]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 13005:16, D_a_t_a/binary>>};

pack(13006, cli, {}) ->
    {ok, <<2:32, 13006:16>>};

pack(13006, srv, {V0_fast_combat_num, V0_fast_combat_max, V0_auto_num, V0_auto_num_max, V0_is_auto_combat, V0_fast_combat_add_time, V0_fast_combat_w_num, V0_fast_combat_p_num, V0_fast_combat_free_num, V0_is_holiday}) ->
    D_a_t_a = <<V0_fast_combat_num:8, V0_fast_combat_max:8, V0_auto_num:8, V0_auto_num_max:8, V0_is_auto_combat:8, V0_fast_combat_add_time:16, V0_fast_combat_w_num:8, V0_fast_combat_p_num:8, V0_fast_combat_free_num:8, V0_is_holiday:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 13006:16, D_a_t_a/binary>>};

pack(13007, srv, {V0_type, V0_dun_id, V0_time, V0_old_lev, V0_new_lev, V0_items, V0_auto_start_dun_id, V0_auto_end_dun_id, V0_fast_add_time1, V0_fast_add_time2, V0_old_exp, V0_new_exp, V0_vip_buff, V0_honor_buff}) ->
    D_a_t_a = <<V0_type:8, V0_dun_id:32, V0_time:32, V0_old_lev:8, V0_new_lev:8, (length(V0_items)):16, (list_to_binary([<<V1_bid:32, V1_num:32>> || {V1_bid, V1_num} <- V0_items]))/binary, V0_auto_start_dun_id:32, V0_auto_end_dun_id:32, V0_fast_add_time1:32, V0_fast_add_time2:32, V0_old_exp:32, V0_new_exp:32, V0_vip_buff:32, V0_honor_buff:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 13007:16, D_a_t_a/binary>>};

pack(13008, cli, {}) ->
    {ok, <<2:32, 13008:16>>};

pack(13008, srv, {V0_list}) ->
    D_a_t_a = <<(length(V0_list)):16, (list_to_binary([<<V1_id:8>> || V1_id <- V0_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 13008:16, D_a_t_a/binary>>};

pack(13009, cli, {V0_id}) ->
    D_a_t_a = <<V0_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 13009:16, D_a_t_a/binary>>};

pack(13009, srv, {V0_code, V0_msg, V0_id}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 13009:16, D_a_t_a/binary>>};

pack(13010, srv, {V0_dun_id, V0_chapter_id}) ->
    D_a_t_a = <<V0_dun_id:32, V0_chapter_id:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 13010:16, D_a_t_a/binary>>};

pack(13011, cli, {}) ->
    {ok, <<2:32, 13011:16>>};

pack(13011, srv, {V0_buff_list}) ->
    D_a_t_a = <<(length(V0_buff_list)):16, (list_to_binary([<<V1_bid:32, V1_end_time:32>> || {V1_bid, V1_end_time} <- V0_buff_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 13011:16, D_a_t_a/binary>>};

pack(13012, cli, {}) ->
    {ok, <<2:32, 13012:16>>};

pack(13012, srv, {V0_chapter_list}) ->
    D_a_t_a = <<(length(V0_chapter_list)):16, (list_to_binary([<<V1_chapter_id:32, (length(V1_award_list)):16, (list_to_binary([<<V2_award_id:32, V2_status:32>> || {V2_award_id, V2_status} <- V1_award_list]))/binary>> || {V1_chapter_id, V1_award_list} <- V0_chapter_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 13012:16, D_a_t_a/binary>>};

pack(13013, cli, {}) ->
    {ok, <<2:32, 13013:16>>};

pack(13013, srv, {V0_chapter_list}) ->
    D_a_t_a = <<(length(V0_chapter_list)):16, (list_to_binary([<<V1_chapter_id:32, (length(V1_award_list)):16, (list_to_binary([<<V2_award_id:32, V2_status:32>> || {V2_award_id, V2_status} <- V1_award_list]))/binary>> || {V1_chapter_id, V1_award_list} <- V0_chapter_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 13013:16, D_a_t_a/binary>>};

pack(13014, cli, {V0_chapter_id, V0_award_id}) ->
    D_a_t_a = <<V0_chapter_id:32, V0_award_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 13014:16, D_a_t_a/binary>>};

pack(13014, srv, {V0_code, V0_msg, V0_chapter_id, V0_award_id, V0_status}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_chapter_id:32, V0_award_id:32, V0_status:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 13014:16, D_a_t_a/binary>>};

pack(13015, cli, {V0_dun_id}) ->
    D_a_t_a = <<V0_dun_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 13015:16, D_a_t_a/binary>>};

pack(13015, srv, {V0_dungeon_replay_log}) ->
    D_a_t_a = <<(length(V0_dungeon_replay_log)):16, (list_to_binary([<<V1_rid:32, (protocol:pack(string, V1_sid))/binary, (protocol:pack(string, V1_name))/binary, V1_face_id:32, V1_power:32, V1_time:32, V1_repaly_id:32, V1_type:8, V1_face_update_time:32, (protocol:pack(string, V1_face_file))/binary>> || #dungeon_replay_log{rid = V1_rid, sid = V1_sid, name = V1_name, face_id = V1_face_id, power = V1_power, time = V1_time, repaly_id = V1_repaly_id, type = V1_type, face_update_time = V1_face_update_time, face_file = V1_face_file} <- V0_dungeon_replay_log]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 13015:16, D_a_t_a/binary>>};

pack(13016, srv, {V0_result, V0_item_rewards, V0_combat_type, V0_partner_bid, V0_partner_hurt, V0_partner_total_hurt, V0_lev, V0_exp, V0_new_lev, V0_new_exp, V0_auto_num, V0_target_role_name, V0_hurt_statistics, V0_use_skin}) ->
    D_a_t_a = <<V0_result:8, (length(V0_item_rewards)):16, (list_to_binary([<<V1_bid:32, V1_is_bind:8, V1_num:32, V1_id:32>> || {V1_bid, V1_is_bind, V1_num, V1_id} <- V0_item_rewards]))/binary, V0_combat_type:16, V0_partner_bid:32, V0_partner_hurt:32, V0_partner_total_hurt:32, V0_lev:8, V0_exp:32, V0_new_lev:8, V0_new_exp:32, V0_auto_num:16, (protocol:pack(string, V0_target_role_name))/binary, (length(V0_hurt_statistics)):16, (list_to_binary([<<V1_type:8, (length(V1_partner_hurts)):16, (list_to_binary([<<V2_rid:32, (protocol:pack(string, V2_srvid))/binary, V2_id:32, V2_bid:32, V2_star:32, V2_lev:32, V2_camp_type:32, V2_dps:32, V2_cure:32, (length(V2_ext_data)):16, (list_to_binary([<<V3_key:32, V3_val:32>> || {V3_key, V3_val} <- V2_ext_data]))/binary, V2_be_hurt:32>> || #partner_hurt{master_id = {V2_rid, V2_srvid}, id = V2_id, bid = V2_bid, star = V2_star, lev = V2_lev, camp_type = V2_camp_type, dps = V2_dps, cure = V2_cure, ext_data = V2_ext_data, be_hurt = V2_be_hurt} <- V1_partner_hurts]))/binary>> || {V1_type, V1_partner_hurts} <- V0_hurt_statistics]))/binary, V0_use_skin:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 13016:16, D_a_t_a/binary>>};

pack(13017, cli, {}) ->
    {ok, <<2:32, 13017:16>>};

pack(13017, srv, {V0_hook_time, V0_list}) ->
    D_a_t_a = <<V0_hook_time:32, (length(V0_list)):16, (list_to_binary([<<V1_bid:32, V1_num:32>> || {V1_bid, V1_num} <- V0_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 13017:16, D_a_t_a/binary>>};

pack(13018, cli, {}) ->
    {ok, <<2:32, 13018:16>>};

pack(13018, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 13018:16, D_a_t_a/binary>>};

pack(13019, cli, {}) ->
    {ok, <<2:32, 13019:16>>};

pack(13019, srv, {}) ->
    {ok, <<2:32, 13019:16>>};

pack(13020, cli, {}) ->
    {ok, <<2:32, 13020:16>>};

pack(13020, srv, {V0_val}) ->
    D_a_t_a = <<V0_val:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 13020:16, D_a_t_a/binary>>};

pack(13030, cli, {}) ->
    {ok, <<2:32, 13030:16>>};

pack(13030, srv, {V0_list, V0_pass_list}) ->
    D_a_t_a = <<(length(V0_list)):16, (list_to_binary([<<V1_type:32, V1_day_num:8>> || {V1_type, V1_day_num} <- V0_list]))/binary, (length(V0_pass_list)):16, (list_to_binary([<<V1_id:32>> || V1_id <- V0_pass_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 13030:16, D_a_t_a/binary>>};

pack(13031, cli, {V0_id}) ->
    D_a_t_a = <<V0_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 13031:16, D_a_t_a/binary>>};

pack(13031, srv, {V0_code, V0_msg}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 13031:16, D_a_t_a/binary>>};

pack(13032, cli, {V0_id}) ->
    D_a_t_a = <<V0_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 13032:16, D_a_t_a/binary>>};

pack(13032, srv, {V0_code, V0_msg, V0_id}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_id:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 13032:16, D_a_t_a/binary>>};

pack(Code, _Type, _Data) ->
    {error, {unknown_pack_command, Code}}.

%%----------------------------------------------------
%% @doc 解包命令
%%----------------------------------------------------
-spec unpack(srv | cli, non_neg_integer(), binary()) ->
    {ok, tuple()} | {error, {unknown_unpack_command, non_neg_integer()}}.

unpack(13000, srv, _B0) ->
    {ok, {}};

unpack(13000, cli, _B0) ->
    {V1_mode, _B1} = protocol:uint8(_B0),
    {V1_chapter_id, _B2} = protocol:uint8(_B1),
    {V1_dun_id, _B3} = protocol:uint32(_B2),
    {V1_status, _B4} = protocol:uint8(_B3),
    {V1_is_first, _B5} = protocol:uint8(_B4),
    {V1_cool_time, _B6} = protocol:uint32(_B5),
    {V1_max_dun_id, _B7} = protocol:uint32(_B6),
    {V1_auto_num, _B8} = protocol:uint8(_B7),
    {V1_auto_num_max, _B9} = protocol:uint8(_B8),
    {V1_mode_list, _B25} = protocol:array(_B9, fun(_B10) ->
        {V2_mode, _B11} = protocol:uint8(_B10),
        {V2_chapter_list, _B23} = protocol:array(_B11, fun(_B12) ->
            {V3_chapter_id, _B13} = protocol:uint8(_B12),
            {V3_status, _B14} = protocol:uint8(_B13),
            {V3_dun_list, _B21} = protocol:array(_B14, fun(_B15) ->
                {V4_dun_id, _B16} = protocol:uint32(_B15),
                {V4_status, _B17} = protocol:uint8(_B16),
                {V4_cool_time, _B18} = protocol:uint32(_B17),
                {V4_auto_num, _B19} = protocol:uint8(_B18),
                {{V4_dun_id, V4_status, V4_cool_time, V4_auto_num}, _B19}
            end),
            {{V3_chapter_id, V3_status, V3_dun_list}, _B21}
        end),
        {{V2_mode, V2_chapter_list}, _B23}
    end),
    {ok, {V1_mode, V1_chapter_id, V1_dun_id, V1_status, V1_is_first, V1_cool_time, V1_max_dun_id, V1_auto_num, V1_auto_num_max, V1_mode_list}};

unpack(13001, cli, _B0) ->
    {V1_mode, _B1} = protocol:uint8(_B0),
    {V1_chapter_id, _B2} = protocol:uint8(_B1),
    {V1_dun_id, _B3} = protocol:uint32(_B2),
    {V1_status, _B4} = protocol:uint8(_B3),
    {V1_is_first, _B5} = protocol:uint8(_B4),
    {V1_cool_time, _B6} = protocol:uint32(_B5),
    {V1_max_dun_id, _B7} = protocol:uint32(_B6),
    {ok, {V1_mode, V1_chapter_id, V1_dun_id, V1_status, V1_is_first, V1_cool_time, V1_max_dun_id}};

unpack(13002, srv, _B0) ->
    {ok, {}};

unpack(13002, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(13003, srv, _B0) ->
    {V1_is_auto, _B1} = protocol:uint8(_B0),
    {ok, {V1_is_auto}};

unpack(13003, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(13004, srv, _B0) ->
    {ok, {}};

unpack(13004, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(13005, srv, _B0) ->
    {V1_dun_id, _B1} = protocol:uint32(_B0),
    {V1_num, _B2} = protocol:uint16(_B1),
    {ok, {V1_dun_id, V1_num}};

unpack(13005, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_dun_id, _B3} = protocol:uint32(_B2),
    {V1_num, _B4} = protocol:uint16(_B3),
    {V1_items, _B9} = protocol:array(_B4, fun(_B5) ->
        {V2_bid, _B6} = protocol:uint32(_B5),
        {V2_num, _B7} = protocol:uint32(_B6),
        {{V2_bid, V2_num}, _B7}
    end),
    {ok, {V1_code, V1_msg, V1_dun_id, V1_num, V1_items}};

unpack(13006, srv, _B0) ->
    {ok, {}};

unpack(13006, cli, _B0) ->
    {V1_fast_combat_num, _B1} = protocol:uint8(_B0),
    {V1_fast_combat_max, _B2} = protocol:uint8(_B1),
    {V1_auto_num, _B3} = protocol:uint8(_B2),
    {V1_auto_num_max, _B4} = protocol:uint8(_B3),
    {V1_is_auto_combat, _B5} = protocol:uint8(_B4),
    {V1_fast_combat_add_time, _B6} = protocol:uint16(_B5),
    {V1_fast_combat_w_num, _B7} = protocol:uint8(_B6),
    {V1_fast_combat_p_num, _B8} = protocol:uint8(_B7),
    {V1_fast_combat_free_num, _B9} = protocol:uint8(_B8),
    {V1_is_holiday, _B10} = protocol:uint8(_B9),
    {ok, {V1_fast_combat_num, V1_fast_combat_max, V1_auto_num, V1_auto_num_max, V1_is_auto_combat, V1_fast_combat_add_time, V1_fast_combat_w_num, V1_fast_combat_p_num, V1_fast_combat_free_num, V1_is_holiday}};

unpack(13007, cli, _B0) ->
    {V1_type, _B1} = protocol:uint8(_B0),
    {V1_dun_id, _B2} = protocol:uint32(_B1),
    {V1_time, _B3} = protocol:uint32(_B2),
    {V1_old_lev, _B4} = protocol:uint8(_B3),
    {V1_new_lev, _B5} = protocol:uint8(_B4),
    {V1_items, _B10} = protocol:array(_B5, fun(_B6) ->
        {V2_bid, _B7} = protocol:uint32(_B6),
        {V2_num, _B8} = protocol:uint32(_B7),
        {{V2_bid, V2_num}, _B8}
    end),
    {V1_auto_start_dun_id, _B11} = protocol:uint32(_B10),
    {V1_auto_end_dun_id, _B12} = protocol:uint32(_B11),
    {V1_fast_add_time1, _B13} = protocol:uint32(_B12),
    {V1_fast_add_time2, _B14} = protocol:uint32(_B13),
    {V1_old_exp, _B15} = protocol:uint32(_B14),
    {V1_new_exp, _B16} = protocol:uint32(_B15),
    {V1_vip_buff, _B17} = protocol:uint32(_B16),
    {V1_honor_buff, _B18} = protocol:uint32(_B17),
    {ok, {V1_type, V1_dun_id, V1_time, V1_old_lev, V1_new_lev, V1_items, V1_auto_start_dun_id, V1_auto_end_dun_id, V1_fast_add_time1, V1_fast_add_time2, V1_old_exp, V1_new_exp, V1_vip_buff, V1_honor_buff}};

unpack(13008, srv, _B0) ->
    {ok, {}};

unpack(13008, cli, _B0) ->
    {V1_list, _B4} = protocol:array(_B0, fun(_B1) ->
        {V2_id, _B2} = protocol:uint8(_B1),
        {V2_id, _B2}
    end),
    {ok, {V1_list}};

unpack(13009, srv, _B0) ->
    {V1_id, _B1} = protocol:uint32(_B0),
    {ok, {V1_id}};

unpack(13009, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_id, _B3} = protocol:uint32(_B2),
    {ok, {V1_code, V1_msg, V1_id}};

unpack(13010, cli, _B0) ->
    {V1_dun_id, _B1} = protocol:uint32(_B0),
    {V1_chapter_id, _B2} = protocol:uint8(_B1),
    {ok, {V1_dun_id, V1_chapter_id}};

unpack(13011, srv, _B0) ->
    {ok, {}};

unpack(13011, cli, _B0) ->
    {V1_buff_list, _B5} = protocol:array(_B0, fun(_B1) ->
        {V2_bid, _B2} = protocol:uint32(_B1),
        {V2_end_time, _B3} = protocol:uint32(_B2),
        {{V2_bid, V2_end_time}, _B3}
    end),
    {ok, {V1_buff_list}};

unpack(13012, srv, _B0) ->
    {ok, {}};

unpack(13012, cli, _B0) ->
    {V1_chapter_list, _B9} = protocol:array(_B0, fun(_B1) ->
        {V2_chapter_id, _B2} = protocol:uint32(_B1),
        {V2_award_list, _B7} = protocol:array(_B2, fun(_B3) ->
            {V3_award_id, _B4} = protocol:uint32(_B3),
            {V3_status, _B5} = protocol:uint32(_B4),
            {{V3_award_id, V3_status}, _B5}
        end),
        {{V2_chapter_id, V2_award_list}, _B7}
    end),
    {ok, {V1_chapter_list}};

unpack(13013, srv, _B0) ->
    {ok, {}};

unpack(13013, cli, _B0) ->
    {V1_chapter_list, _B9} = protocol:array(_B0, fun(_B1) ->
        {V2_chapter_id, _B2} = protocol:uint32(_B1),
        {V2_award_list, _B7} = protocol:array(_B2, fun(_B3) ->
            {V3_award_id, _B4} = protocol:uint32(_B3),
            {V3_status, _B5} = protocol:uint32(_B4),
            {{V3_award_id, V3_status}, _B5}
        end),
        {{V2_chapter_id, V2_award_list}, _B7}
    end),
    {ok, {V1_chapter_list}};

unpack(13014, srv, _B0) ->
    {V1_chapter_id, _B1} = protocol:uint32(_B0),
    {V1_award_id, _B2} = protocol:uint32(_B1),
    {ok, {V1_chapter_id, V1_award_id}};

unpack(13014, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_chapter_id, _B3} = protocol:uint32(_B2),
    {V1_award_id, _B4} = protocol:uint32(_B3),
    {V1_status, _B5} = protocol:uint32(_B4),
    {ok, {V1_code, V1_msg, V1_chapter_id, V1_award_id, V1_status}};

unpack(13015, srv, _B0) ->
    {V1_dun_id, _B1} = protocol:uint32(_B0),
    {ok, {V1_dun_id}};

unpack(13015, cli, _B0) ->
    {V1_dungeon_replay_log, _B13} = protocol:array(_B0, fun(_B1) ->
        {V2_rid, _B2} = protocol:uint32(_B1),
        {V2_sid, _B3} = protocol:string(_B2),
        {V2_name, _B4} = protocol:string(_B3),
        {V2_face_id, _B5} = protocol:uint32(_B4),
        {V2_power, _B6} = protocol:uint32(_B5),
        {V2_time, _B7} = protocol:uint32(_B6),
        {V2_repaly_id, _B8} = protocol:uint32(_B7),
        {V2_type, _B9} = protocol:uint8(_B8),
        {V2_face_update_time, _B10} = protocol:uint32(_B9),
        {V2_face_file, _B11} = protocol:string(_B10),
        {{V2_rid, V2_sid, V2_name, V2_face_id, V2_power, V2_time, V2_repaly_id, V2_type, V2_face_update_time, V2_face_file}, _B11}
    end),
    {ok, {V1_dungeon_replay_log}};

unpack(13016, cli, _B0) ->
    {V1_result, _B1} = protocol:uint8(_B0),
    {V1_item_rewards, _B8} = protocol:array(_B1, fun(_B2) ->
        {V2_bid, _B3} = protocol:uint32(_B2),
        {V2_is_bind, _B4} = protocol:uint8(_B3),
        {V2_num, _B5} = protocol:uint32(_B4),
        {V2_id, _B6} = protocol:uint32(_B5),
        {{V2_bid, V2_is_bind, V2_num, V2_id}, _B6}
    end),
    {V1_combat_type, _B9} = protocol:uint16(_B8),
    {V1_partner_bid, _B10} = protocol:uint32(_B9),
    {V1_partner_hurt, _B11} = protocol:uint32(_B10),
    {V1_partner_total_hurt, _B12} = protocol:uint32(_B11),
    {V1_lev, _B13} = protocol:uint8(_B12),
    {V1_exp, _B14} = protocol:uint32(_B13),
    {V1_new_lev, _B15} = protocol:uint8(_B14),
    {V1_new_exp, _B16} = protocol:uint32(_B15),
    {V1_auto_num, _B17} = protocol:uint16(_B16),
    {V1_target_role_name, _B18} = protocol:string(_B17),
    {V1_hurt_statistics, _B40} = protocol:array(_B18, fun(_B19) ->
        {V2_type, _B20} = protocol:uint8(_B19),
        {V2_partner_hurts, _B38} = protocol:array(_B20, fun(_B21) ->
            {V3_rid, _B22} = protocol:uint32(_B21),
            {V3_srvid, _B23} = protocol:string(_B22),
            {V3_id, _B24} = protocol:uint32(_B23),
            {V3_bid, _B25} = protocol:uint32(_B24),
            {V3_star, _B26} = protocol:uint32(_B25),
            {V3_lev, _B27} = protocol:uint32(_B26),
            {V3_camp_type, _B28} = protocol:uint32(_B27),
            {V3_dps, _B29} = protocol:uint32(_B28),
            {V3_cure, _B30} = protocol:uint32(_B29),
            {V3_ext_data, _B35} = protocol:array(_B30, fun(_B31) ->
                {V4_key, _B32} = protocol:uint32(_B31),
                {V4_val, _B33} = protocol:uint32(_B32),
                {{V4_key, V4_val}, _B33}
            end),
            {V3_be_hurt, _B36} = protocol:uint32(_B35),
            {{V3_rid, V3_srvid, V3_id, V3_bid, V3_star, V3_lev, V3_camp_type, V3_dps, V3_cure, V3_ext_data, V3_be_hurt}, _B36}
        end),
        {{V2_type, V2_partner_hurts}, _B38}
    end),
    {V1_use_skin, _B41} = protocol:uint32(_B40),
    {ok, {V1_result, V1_item_rewards, V1_combat_type, V1_partner_bid, V1_partner_hurt, V1_partner_total_hurt, V1_lev, V1_exp, V1_new_lev, V1_new_exp, V1_auto_num, V1_target_role_name, V1_hurt_statistics, V1_use_skin}};

unpack(13017, srv, _B0) ->
    {ok, {}};

unpack(13017, cli, _B0) ->
    {V1_hook_time, _B1} = protocol:uint32(_B0),
    {V1_list, _B6} = protocol:array(_B1, fun(_B2) ->
        {V2_bid, _B3} = protocol:uint32(_B2),
        {V2_num, _B4} = protocol:uint32(_B3),
        {{V2_bid, V2_num}, _B4}
    end),
    {ok, {V1_hook_time, V1_list}};

unpack(13018, srv, _B0) ->
    {ok, {}};

unpack(13018, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(13019, srv, _B0) ->
    {ok, {}};

unpack(13019, cli, _B0) ->
    {ok, {}};

unpack(13020, srv, _B0) ->
    {ok, {}};

unpack(13020, cli, _B0) ->
    {V1_val, _B1} = protocol:uint32(_B0),
    {ok, {V1_val}};

unpack(13030, srv, _B0) ->
    {ok, {}};

unpack(13030, cli, _B0) ->
    {V1_list, _B5} = protocol:array(_B0, fun(_B1) ->
        {V2_type, _B2} = protocol:uint32(_B1),
        {V2_day_num, _B3} = protocol:uint8(_B2),
        {{V2_type, V2_day_num}, _B3}
    end),
    {V1_pass_list, _B9} = protocol:array(_B5, fun(_B6) ->
        {V2_id, _B7} = protocol:uint32(_B6),
        {V2_id, _B7}
    end),
    {ok, {V1_list, V1_pass_list}};

unpack(13031, srv, _B0) ->
    {V1_id, _B1} = protocol:uint32(_B0),
    {ok, {V1_id}};

unpack(13031, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {ok, {V1_code, V1_msg}};

unpack(13032, srv, _B0) ->
    {V1_id, _B1} = protocol:uint32(_B0),
    {ok, {V1_id}};

unpack(13032, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_id, _B3} = protocol:uint32(_B2),
    {ok, {V1_code, V1_msg, V1_id}};

unpack(Code, _Type, _Data) ->
    {error, {unknown_unpack_command, Code}}.

%% 协议打包解释

pack_mate(_Code) -> <<0>>.

%% 数据版本转换处理

convert_data(_Code, Data) -> Data.
