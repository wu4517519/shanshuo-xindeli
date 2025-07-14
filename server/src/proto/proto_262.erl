%%----------------------------------------------------
%% 竞技场协议 
%% 该文件由程序生成，不要手动修改
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(proto_262).
-export([
        pack/3
        ,unpack/3
        ,pack_mate/1
        ,convert_data/2
    ]
).
-include("arena.hrl").
-include("attr.hrl").
-include("arena_champion.hrl").
-include("combat.hrl").
-define(pcd(D, P, T), proto_lib:convert_data(D, P, T)).

%%----------------------------------------------------
%% @doc 打包命令
%%----------------------------------------------------
-spec pack(srv | cli, non_neg_integer(), tuple()) ->
    {ok, binary()} | {error, {unknown_pack_command, non_neg_integer()}}.

pack(26200, cli, {}) ->
    {ok, <<2:32, 26200:16>>};

pack(26200, srv, {V0_start_time, V0_end_time, V0_step, V0_step_status, V0_step_status_time, V0_round, V0_round_status, V0_round_status_time, V0_flag, V0_srv_id, V0_is_open}) ->
    D_a_t_a = <<V0_start_time:32, V0_end_time:32, V0_step:8, V0_step_status:8, V0_step_status_time:32, V0_round:8, V0_round_status:8, V0_round_status_time:32, V0_flag:8, (protocol:pack(string, V0_srv_id))/binary, V0_is_open:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26200:16, D_a_t_a/binary>>};

pack(26201, cli, {}) ->
    {ok, <<2:32, 26201:16>>};

pack(26201, srv, {V0_rank, V0_best_rank, V0_can_bet, V0_group}) ->
    D_a_t_a = <<V0_rank:16, V0_best_rank:16, V0_can_bet:32, V0_group:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26201:16, D_a_t_a/binary>>};

pack(26202, cli, {}) ->
    {ok, <<2:32, 26202:16>>};

pack(26202, srv, #champion_pk{step = V0_step, round = V0_round, group = V0_group, a_bet = V0_a_bet, a_id = {V0_a_rid, V0_a_srv_id}, a_name = V0_a_name, a_lev = V0_a_lev, a_face = V0_a_face, a_face_update_time = V0_a_face_update_time, a_face_file = V0_a_face_file, a_avatar_id = V0_a_avatar_id, a_sex = V0_a_sex, a_power = V0_a_power, a_formation_type = V0_a_formation_type, a_formation_lev = V0_a_formation_lev, a_plist = V0_a_plist, b_bet = V0_b_bet, b_id = {V0_b_rid, V0_b_srv_id}, b_name = V0_b_name, b_lev = V0_b_lev, b_face = V0_b_face, b_face_update_time = V0_b_face_update_time, b_face_file = V0_b_face_file, b_avatar_id = V0_b_avatar_id, b_sex = V0_b_sex, b_power = V0_b_power, b_formation_type = V0_b_formation_type, b_formation_lev = V0_b_formation_lev, b_plist = V0_b_plist, ret = V0_ret, replay_id = V0_replay_id, a_sprite_lev = V0_a_sprite_lev, a_sprites = V0_a_sprites, b_sprite_lev = V0_b_sprite_lev, b_sprites = V0_b_sprites}) ->
    D_a_t_a = <<V0_step:8, V0_round:8, V0_group:8, V0_a_bet:32, V0_a_rid:32, (protocol:pack(string, V0_a_srv_id))/binary, (protocol:pack(string, V0_a_name))/binary, V0_a_lev:16, V0_a_face:32, V0_a_face_update_time:32, (protocol:pack(string, V0_a_face_file))/binary, V0_a_avatar_id:32, V0_a_sex:8, V0_a_power:32, V0_a_formation_type:8, V0_a_formation_lev:8, (length(V0_a_plist)):16, (list_to_binary([<<V1_pos:8, V1_bid:32, V1_lev:16, V1_quality:8, V1_star:8, V1_break_lev:8, V1_hurt:32, V1_behurt:32, V1_curt:32, (length(V1_ext_data)):16, (list_to_binary([<<V2_key:32, V2_val:32>> || {V2_key, V2_val} <- V1_ext_data]))/binary>> || #{pos := V1_pos, bid := V1_bid, lev := V1_lev, quality := V1_quality, star := V1_star, break_lev := V1_break_lev, hurt := V1_hurt, behurt := V1_behurt, curt := V1_curt, ext_data := V1_ext_data} <- V0_a_plist]))/binary, V0_b_bet:32, V0_b_rid:32, (protocol:pack(string, V0_b_srv_id))/binary, (protocol:pack(string, V0_b_name))/binary, V0_b_lev:16, V0_b_face:32, V0_b_face_update_time:32, (protocol:pack(string, V0_b_face_file))/binary, V0_b_avatar_id:32, V0_b_sex:8, V0_b_power:32, V0_b_formation_type:8, V0_b_formation_lev:8, (length(V0_b_plist)):16, (list_to_binary([<<V1_pos:8, V1_bid:32, V1_lev:16, V1_quality:8, V1_star:8, V1_break_lev:8, V1_hurt:32, V1_behurt:32, V1_curt:32, (length(V1_ext_data)):16, (list_to_binary([<<V2_key:32, V2_val:32>> || {V2_key, V2_val} <- V1_ext_data]))/binary>> || #{pos := V1_pos, bid := V1_bid, lev := V1_lev, quality := V1_quality, star := V1_star, break_lev := V1_break_lev, hurt := V1_hurt, behurt := V1_behurt, curt := V1_curt, ext_data := V1_ext_data} <- V0_b_plist]))/binary, V0_ret:8, V0_replay_id:32, V0_a_sprite_lev:16, (length(V0_a_sprites)):16, (list_to_binary([<<V1_pos:8, V1_item_bid:32>> || {V1_pos, V1_item_bid} <- V0_a_sprites]))/binary, V0_b_sprite_lev:16, (length(V0_b_sprites)):16, (list_to_binary([<<V1_pos:8, V1_item_bid:32>> || {V1_pos, V1_item_bid} <- V0_b_sprites]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26202:16, D_a_t_a/binary>>};

pack(26203, cli, {}) ->
    {ok, <<2:32, 26203:16>>};

pack(26203, srv, {V0_bet_type, V0_bet_val, V0_a_bet_ratio, V0_b_bet_ratio, #champion_pk{step = V0_step, round = V0_round, group = V0_group, a_bet = V0_a_bet, a_id = {V0_a_rid, V0_a_srv_id}, a_name = V0_a_name, a_lev = V0_a_lev, a_face = V0_a_face, a_face_update_time = V0_a_face_update_time, a_face_file = V0_a_face_file, a_avatar_id = V0_a_avatar_id, a_sex = V0_a_sex, a_power = V0_a_power, a_formation_type = V0_a_formation_type, a_formation_lev = V0_a_formation_lev, a_plist = V0_a_plist, b_bet = V0_b_bet, b_id = {V0_b_rid, V0_b_srv_id}, b_name = V0_b_name, b_lev = V0_b_lev, b_face = V0_b_face, b_face_update_time = V0_b_face_update_time, b_face_file = V0_b_face_file, b_avatar_id = V0_b_avatar_id, b_sex = V0_b_sex, b_power = V0_b_power, b_formation_type = V0_b_formation_type, b_formation_lev = V0_b_formation_lev, b_plist = V0_b_plist, ret = V0_ret, replay_id = V0_replay_id, a_sprite_lev = V0_a_sprite_lev, a_sprites = V0_a_sprites, b_sprite_lev = V0_b_sprite_lev, b_sprites = V0_b_sprites}}) ->
    D_a_t_a = <<V0_bet_type:8, V0_bet_val:32, V0_a_bet_ratio:16, V0_b_bet_ratio:16, V0_step:8, V0_round:8, V0_group:8, V0_a_bet:32, V0_a_rid:32, (protocol:pack(string, V0_a_srv_id))/binary, (protocol:pack(string, V0_a_name))/binary, V0_a_lev:16, V0_a_face:32, V0_a_face_update_time:32, (protocol:pack(string, V0_a_face_file))/binary, V0_a_avatar_id:32, V0_a_sex:8, V0_a_power:32, V0_a_formation_type:8, V0_a_formation_lev:8, (length(V0_a_plist)):16, (list_to_binary([<<V1_pos:8, V1_bid:32, V1_lev:16, V1_quality:8, V1_star:8, V1_break_lev:8, V1_hurt:32, V1_behurt:32, V1_curt:32, (length(V1_ext_data)):16, (list_to_binary([<<V2_key:32, V2_val:32>> || {V2_key, V2_val} <- V1_ext_data]))/binary>> || #{pos := V1_pos, bid := V1_bid, lev := V1_lev, quality := V1_quality, star := V1_star, break_lev := V1_break_lev, hurt := V1_hurt, behurt := V1_behurt, curt := V1_curt, ext_data := V1_ext_data} <- V0_a_plist]))/binary, V0_b_bet:32, V0_b_rid:32, (protocol:pack(string, V0_b_srv_id))/binary, (protocol:pack(string, V0_b_name))/binary, V0_b_lev:16, V0_b_face:32, V0_b_face_update_time:32, (protocol:pack(string, V0_b_face_file))/binary, V0_b_avatar_id:32, V0_b_sex:8, V0_b_power:32, V0_b_formation_type:8, V0_b_formation_lev:8, (length(V0_b_plist)):16, (list_to_binary([<<V1_pos:8, V1_bid:32, V1_lev:16, V1_quality:8, V1_star:8, V1_break_lev:8, V1_hurt:32, V1_behurt:32, V1_curt:32, (length(V1_ext_data)):16, (list_to_binary([<<V2_key:32, V2_val:32>> || {V2_key, V2_val} <- V1_ext_data]))/binary>> || #{pos := V1_pos, bid := V1_bid, lev := V1_lev, quality := V1_quality, star := V1_star, break_lev := V1_break_lev, hurt := V1_hurt, behurt := V1_behurt, curt := V1_curt, ext_data := V1_ext_data} <- V0_b_plist]))/binary, V0_ret:8, V0_replay_id:32, V0_a_sprite_lev:16, (length(V0_a_sprites)):16, (list_to_binary([<<V1_pos:8, V1_item_bid:32>> || {V1_pos, V1_item_bid} <- V0_a_sprites]))/binary, V0_b_sprite_lev:16, (length(V0_b_sprites)):16, (list_to_binary([<<V1_pos:8, V1_item_bid:32>> || {V1_pos, V1_item_bid} <- V0_b_sprites]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26203:16, D_a_t_a/binary>>};

pack(26204, cli, {V0_bet_type, V0_bet_val}) ->
    D_a_t_a = <<V0_bet_type:8, V0_bet_val:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26204:16, D_a_t_a/binary>>};

pack(26204, srv, {V0_code, V0_msg, V0_can_bet, V0_bet_type, V0_bet_val}) ->
    D_a_t_a = <<V0_code:8, (protocol:pack(string, V0_msg))/binary, V0_can_bet:32, V0_bet_type:8, V0_bet_val:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26204:16, D_a_t_a/binary>>};

pack(26205, cli, {}) ->
    {ok, <<2:32, 26205:16>>};

pack(26205, srv, {V0_list}) ->
    D_a_t_a = <<(length(V0_list)):16, (list_to_binary([<<V1_id:16, V1_target:8, V1_bet:32, V1_get_bet:32, V1_step:8, V1_round:8, V1_group:8, V1_a_bet:32, V1_a_rid:32, (protocol:pack(string, V1_a_srv_id))/binary, (protocol:pack(string, V1_a_name))/binary, V1_a_lev:16, V1_a_face:32, V1_a_face_update_time:32, (protocol:pack(string, V1_a_face_file))/binary, V1_a_avatar_id:32, V1_a_sex:8, V1_a_power:32, V1_a_formation_type:8, V1_a_formation_lev:8, (length(V1_a_plist)):16, (list_to_binary([<<V2_pos:8, V2_bid:32, V2_lev:16, V2_quality:8, V2_star:8, V2_break_lev:8, V2_hurt:32, V2_behurt:32, V2_curt:32, (length(V2_ext_data)):16, (list_to_binary([<<V3_key:32, V3_val:32>> || {V3_key, V3_val} <- V2_ext_data]))/binary>> || #{pos := V2_pos, bid := V2_bid, lev := V2_lev, quality := V2_quality, star := V2_star, break_lev := V2_break_lev, hurt := V2_hurt, behurt := V2_behurt, curt := V2_curt, ext_data := V2_ext_data} <- V1_a_plist]))/binary, V1_b_bet:32, V1_b_rid:32, (protocol:pack(string, V1_b_srv_id))/binary, (protocol:pack(string, V1_b_name))/binary, V1_b_lev:16, V1_b_face:32, V1_b_face_update_time:32, (protocol:pack(string, V1_b_face_file))/binary, V1_b_avatar_id:32, V1_b_sex:8, V1_b_power:32, V1_b_formation_type:8, V1_b_formation_lev:8, (length(V1_b_plist)):16, (list_to_binary([<<V2_pos:8, V2_bid:32, V2_lev:16, V2_quality:8, V2_star:8, V2_break_lev:8, V2_hurt:32, V2_behurt:32, V2_curt:32, (length(V2_ext_data)):16, (list_to_binary([<<V3_key:32, V3_val:32>> || {V3_key, V3_val} <- V2_ext_data]))/binary>> || #{pos := V2_pos, bid := V2_bid, lev := V2_lev, quality := V2_quality, star := V2_star, break_lev := V2_break_lev, hurt := V2_hurt, behurt := V2_behurt, curt := V2_curt, ext_data := V2_ext_data} <- V1_b_plist]))/binary, V1_ret:8, V1_replay_id:32, V1_a_sprite_lev:16, (length(V1_a_sprites)):16, (list_to_binary([<<V2_pos:8, V2_item_bid:32>> || {V2_pos, V2_item_bid} <- V1_a_sprites]))/binary, V1_b_sprite_lev:16, (length(V1_b_sprites)):16, (list_to_binary([<<V2_pos:8, V2_item_bid:32>> || {V2_pos, V2_item_bid} <- V1_b_sprites]))/binary>> || {V1_id, V1_target, V1_bet, V1_get_bet, #champion_pk{step = V1_step, round = V1_round, group = V1_group, a_bet = V1_a_bet, a_id = {V1_a_rid, V1_a_srv_id}, a_name = V1_a_name, a_lev = V1_a_lev, a_face = V1_a_face, a_face_update_time = V1_a_face_update_time, a_face_file = V1_a_face_file, a_avatar_id = V1_a_avatar_id, a_sex = V1_a_sex, a_power = V1_a_power, a_formation_type = V1_a_formation_type, a_formation_lev = V1_a_formation_lev, a_plist = V1_a_plist, b_bet = V1_b_bet, b_id = {V1_b_rid, V1_b_srv_id}, b_name = V1_b_name, b_lev = V1_b_lev, b_face = V1_b_face, b_face_update_time = V1_b_face_update_time, b_face_file = V1_b_face_file, b_avatar_id = V1_b_avatar_id, b_sex = V1_b_sex, b_power = V1_b_power, b_formation_type = V1_b_formation_type, b_formation_lev = V1_b_formation_lev, b_plist = V1_b_plist, ret = V1_ret, replay_id = V1_replay_id, a_sprite_lev = V1_a_sprite_lev, a_sprites = V1_a_sprites, b_sprite_lev = V1_b_sprite_lev, b_sprites = V1_b_sprites}} <- V0_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26205:16, D_a_t_a/binary>>};

pack(26206, cli, {}) ->
    {ok, <<2:32, 26206:16>>};

pack(26206, srv, {V0_rank, V0_cnum, V0_win}) ->
    D_a_t_a = <<V0_rank:16, V0_cnum:8, V0_win:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26206:16, D_a_t_a/binary>>};

pack(26207, srv, {V0_a_bet, V0_b_bet, V0_a_bet_ratio, V0_b_bet_ratio}) ->
    D_a_t_a = <<V0_a_bet:32, V0_b_bet:32, V0_a_bet_ratio:16, V0_b_bet_ratio:16>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26207:16, D_a_t_a/binary>>};

pack(26208, cli, {}) ->
    {ok, <<2:32, 26208:16>>};

pack(26208, srv, {V0_list}) ->
    D_a_t_a = <<(length(V0_list)):16, (list_to_binary([<<V1_id:16, V1_score:16, V1_step:8, V1_round:8, V1_group:8, V1_a_bet:32, V1_a_rid:32, (protocol:pack(string, V1_a_srv_id))/binary, (protocol:pack(string, V1_a_name))/binary, V1_a_lev:16, V1_a_face:32, V1_a_face_update_time:32, (protocol:pack(string, V1_a_face_file))/binary, V1_a_avatar_id:32, V1_a_sex:8, V1_a_power:32, V1_a_formation_type:8, V1_a_formation_lev:8, (length(V1_a_plist)):16, (list_to_binary([<<V2_pos:8, V2_bid:32, V2_lev:16, V2_quality:8, V2_star:8, V2_break_lev:8, V2_hurt:32, V2_behurt:32, V2_curt:32, (length(V2_ext_data)):16, (list_to_binary([<<V3_key:32, V3_val:32>> || {V3_key, V3_val} <- V2_ext_data]))/binary>> || #{pos := V2_pos, bid := V2_bid, lev := V2_lev, quality := V2_quality, star := V2_star, break_lev := V2_break_lev, hurt := V2_hurt, behurt := V2_behurt, curt := V2_curt, ext_data := V2_ext_data} <- V1_a_plist]))/binary, V1_b_bet:32, V1_b_rid:32, (protocol:pack(string, V1_b_srv_id))/binary, (protocol:pack(string, V1_b_name))/binary, V1_b_lev:16, V1_b_face:32, V1_b_face_update_time:32, (protocol:pack(string, V1_b_face_file))/binary, V1_b_avatar_id:32, V1_b_sex:8, V1_b_power:32, V1_b_formation_type:8, V1_b_formation_lev:8, (length(V1_b_plist)):16, (list_to_binary([<<V2_pos:8, V2_bid:32, V2_lev:16, V2_quality:8, V2_star:8, V2_break_lev:8, V2_hurt:32, V2_behurt:32, V2_curt:32, (length(V2_ext_data)):16, (list_to_binary([<<V3_key:32, V3_val:32>> || {V3_key, V3_val} <- V2_ext_data]))/binary>> || #{pos := V2_pos, bid := V2_bid, lev := V2_lev, quality := V2_quality, star := V2_star, break_lev := V2_break_lev, hurt := V2_hurt, behurt := V2_behurt, curt := V2_curt, ext_data := V2_ext_data} <- V1_b_plist]))/binary, V1_ret:8, V1_replay_id:32, V1_a_sprite_lev:16, (length(V1_a_sprites)):16, (list_to_binary([<<V2_pos:8, V2_item_bid:32>> || {V2_pos, V2_item_bid} <- V1_a_sprites]))/binary, V1_b_sprite_lev:16, (length(V1_b_sprites)):16, (list_to_binary([<<V2_pos:8, V2_item_bid:32>> || {V2_pos, V2_item_bid} <- V1_b_sprites]))/binary>> || {V1_id, V1_score, #champion_pk{step = V1_step, round = V1_round, group = V1_group, a_bet = V1_a_bet, a_id = {V1_a_rid, V1_a_srv_id}, a_name = V1_a_name, a_lev = V1_a_lev, a_face = V1_a_face, a_face_update_time = V1_a_face_update_time, a_face_file = V1_a_face_file, a_avatar_id = V1_a_avatar_id, a_sex = V1_a_sex, a_power = V1_a_power, a_formation_type = V1_a_formation_type, a_formation_lev = V1_a_formation_lev, a_plist = V1_a_plist, b_bet = V1_b_bet, b_id = {V1_b_rid, V1_b_srv_id}, b_name = V1_b_name, b_lev = V1_b_lev, b_face = V1_b_face, b_face_update_time = V1_b_face_update_time, b_face_file = V1_b_face_file, b_avatar_id = V1_b_avatar_id, b_sex = V1_b_sex, b_power = V1_b_power, b_formation_type = V1_b_formation_type, b_formation_lev = V1_b_formation_lev, b_plist = V1_b_plist, ret = V1_ret, replay_id = V1_replay_id, a_sprite_lev = V1_a_sprite_lev, a_sprites = V1_a_sprites, b_sprite_lev = V1_b_sprite_lev, b_sprites = V1_b_sprites}} <- V0_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26208:16, D_a_t_a/binary>>};

pack(26209, cli, {}) ->
    {ok, <<2:32, 26209:16>>};

pack(26209, srv, {V0_list}) ->
    D_a_t_a = <<(length(V0_list)):16, (list_to_binary([<<V1_group:8, (length(V1_pos_list)):16, (list_to_binary([<<V2_pos:8, V2_rid:32, (protocol:pack(string, V2_srv_id))/binary, (protocol:pack(string, V2_name))/binary, V2_ret:8, V2_replay_id:32>> || #champion_32_pk{pos = V2_pos, id = {V2_rid, V2_srv_id}, name = V2_name, ret = V2_ret, replay_id = V2_replay_id} <- V1_pos_list]))/binary>> || {V1_group, V1_pos_list} <- V0_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26209:16, D_a_t_a/binary>>};

pack(26210, cli, {}) ->
    {ok, <<2:32, 26210:16>>};

pack(26210, srv, {V0_pos_list}) ->
    D_a_t_a = <<(length(V0_pos_list)):16, (list_to_binary([<<V1_pos:8, V1_rid:32, (protocol:pack(string, V1_srv_id))/binary, (protocol:pack(string, V1_name))/binary, V1_face:32, V1_ret:8, V1_replay_id:32, V1_face_update_time:32, (protocol:pack(string, V1_face_file))/binary>> || #champion_32_pk{pos = V1_pos, id = {V1_rid, V1_srv_id}, name = V1_name, face = V1_face, ret = V1_ret, replay_id = V1_replay_id, face_update_time = V1_face_update_time, face_file = V1_face_file} <- V0_pos_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26210:16, D_a_t_a/binary>>};

pack(26211, cli, {}) ->
    {ok, <<2:32, 26211:16>>};

pack(26211, srv, {V0_group, V0_pos}) ->
    D_a_t_a = <<V0_group:8, V0_pos:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26211:16, D_a_t_a/binary>>};

pack(26212, cli, {V0_group, V0_pos}) ->
    D_a_t_a = <<V0_group:8, V0_pos:8>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26212:16, D_a_t_a/binary>>};

pack(26212, srv, #champion_pk{step = V0_step, round = V0_round, group = V0_group, a_bet = V0_a_bet, a_id = {V0_a_rid, V0_a_srv_id}, a_name = V0_a_name, a_lev = V0_a_lev, a_face = V0_a_face, a_face_update_time = V0_a_face_update_time, a_face_file = V0_a_face_file, a_avatar_id = V0_a_avatar_id, a_sex = V0_a_sex, a_power = V0_a_power, a_formation_type = V0_a_formation_type, a_formation_lev = V0_a_formation_lev, a_plist = V0_a_plist, b_bet = V0_b_bet, b_id = {V0_b_rid, V0_b_srv_id}, b_name = V0_b_name, b_lev = V0_b_lev, b_face = V0_b_face, b_face_update_time = V0_b_face_update_time, b_face_file = V0_b_face_file, b_avatar_id = V0_b_avatar_id, b_sex = V0_b_sex, b_power = V0_b_power, b_formation_type = V0_b_formation_type, b_formation_lev = V0_b_formation_lev, b_plist = V0_b_plist, ret = V0_ret, replay_id = V0_replay_id, a_sprite_lev = V0_a_sprite_lev, a_sprites = V0_a_sprites, b_sprite_lev = V0_b_sprite_lev, b_sprites = V0_b_sprites}) ->
    D_a_t_a = <<V0_step:8, V0_round:8, V0_group:8, V0_a_bet:32, V0_a_rid:32, (protocol:pack(string, V0_a_srv_id))/binary, (protocol:pack(string, V0_a_name))/binary, V0_a_lev:16, V0_a_face:32, V0_a_face_update_time:32, (protocol:pack(string, V0_a_face_file))/binary, V0_a_avatar_id:32, V0_a_sex:8, V0_a_power:32, V0_a_formation_type:8, V0_a_formation_lev:8, (length(V0_a_plist)):16, (list_to_binary([<<V1_pos:8, V1_bid:32, V1_lev:16, V1_quality:8, V1_star:8, V1_break_lev:8, V1_hurt:32, V1_behurt:32, V1_curt:32, (length(V1_ext_data)):16, (list_to_binary([<<V2_key:32, V2_val:32>> || {V2_key, V2_val} <- V1_ext_data]))/binary>> || #{pos := V1_pos, bid := V1_bid, lev := V1_lev, quality := V1_quality, star := V1_star, break_lev := V1_break_lev, hurt := V1_hurt, behurt := V1_behurt, curt := V1_curt, ext_data := V1_ext_data} <- V0_a_plist]))/binary, V0_b_bet:32, V0_b_rid:32, (protocol:pack(string, V0_b_srv_id))/binary, (protocol:pack(string, V0_b_name))/binary, V0_b_lev:16, V0_b_face:32, V0_b_face_update_time:32, (protocol:pack(string, V0_b_face_file))/binary, V0_b_avatar_id:32, V0_b_sex:8, V0_b_power:32, V0_b_formation_type:8, V0_b_formation_lev:8, (length(V0_b_plist)):16, (list_to_binary([<<V1_pos:8, V1_bid:32, V1_lev:16, V1_quality:8, V1_star:8, V1_break_lev:8, V1_hurt:32, V1_behurt:32, V1_curt:32, (length(V1_ext_data)):16, (list_to_binary([<<V2_key:32, V2_val:32>> || {V2_key, V2_val} <- V1_ext_data]))/binary>> || #{pos := V1_pos, bid := V1_bid, lev := V1_lev, quality := V1_quality, star := V1_star, break_lev := V1_break_lev, hurt := V1_hurt, behurt := V1_behurt, curt := V1_curt, ext_data := V1_ext_data} <- V0_b_plist]))/binary, V0_ret:8, V0_replay_id:32, V0_a_sprite_lev:16, (length(V0_a_sprites)):16, (list_to_binary([<<V1_pos:8, V1_item_bid:32>> || {V1_pos, V1_item_bid} <- V0_a_sprites]))/binary, V0_b_sprite_lev:16, (length(V0_b_sprites)):16, (list_to_binary([<<V1_pos:8, V1_item_bid:32>> || {V1_pos, V1_item_bid} <- V0_b_sprites]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26212:16, D_a_t_a/binary>>};

pack(26213, cli, {}) ->
    {ok, <<2:32, 26213:16>>};

pack(26213, srv, {V0_rank_list}) ->
    D_a_t_a = <<(length(V0_rank_list)):16, (list_to_binary([<<V1_rid:32, (protocol:pack(string, V1_srv_id))/binary, (protocol:pack(string, V1_name))/binary, V1_lev:16, V1_rank:8, V1_sex:8, V1_lookid:32, V1_worship:32, V1_worship_status:8>> || {#arena_champion_role{id = {V1_rid, V1_srv_id}, name = V1_name, lev = V1_lev, rank = V1_rank, sex = V1_sex, lookid = V1_lookid}, V1_worship, V1_worship_status} <- V0_rank_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26213:16, D_a_t_a/binary>>};

pack(26214, cli, {}) ->
    {ok, <<2:32, 26214:16>>};

pack(26214, srv, {V0_rank, V0_worship, V0_power, V0_rank_list, V0_score}) ->
    D_a_t_a = <<V0_rank:16, V0_worship:32, V0_power:32, (length(V0_rank_list)):16, (list_to_binary([<<V1_rid:32, (protocol:pack(string, V1_srv_id))/binary, (protocol:pack(string, V1_name))/binary, V1_lev:16, V1_face:32, V1_sex:8, V1_rank:16, V1_score:16, V1_power:32, V1_face_update_time:32, (protocol:pack(string, V1_face_file))/binary, V1_worship:32, V1_worship_status:8>> || {#arena_champion_role{id = {V1_rid, V1_srv_id}, name = V1_name, lev = V1_lev, face = V1_face, sex = V1_sex, rank = V1_rank, score = V1_score, max_power = V1_power, face_update_time = V1_face_update_time, face_file = V1_face_file}, V1_worship, V1_worship_status} <- V0_rank_list]))/binary, V0_score:32>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26214:16, D_a_t_a/binary>>};

pack(26215, srv, {V0_time, V0_rank_list}) ->
    D_a_t_a = <<V0_time:32, (length(V0_rank_list)):16, (list_to_binary([<<V1_rid:32, (protocol:pack(string, V1_srv_id))/binary, (protocol:pack(string, V1_name))/binary, V1_lev:16, V1_face:32, V1_sex:8, V1_rank:16, V1_face_update_time:32, (protocol:pack(string, V1_face_file))/binary>> || {#arena_champion_role{id = {V1_rid, V1_srv_id}, name = V1_name, lev = V1_lev, face = V1_face, sex = V1_sex, rank = V1_rank, face_update_time = V1_face_update_time, face_file = V1_face_file}} <- V0_rank_list]))/binary>>,
    {ok, <<(byte_size(D_a_t_a) + 2):32, 26215:16, D_a_t_a/binary>>};

pack(26216, cli, {}) ->
    {ok, <<2:32, 26216:16>>};

pack(26216, srv, {}) ->
    {ok, <<2:32, 26216:16>>};

pack(Code, _Type, _Data) ->
    {error, {unknown_pack_command, Code}}.

%%----------------------------------------------------
%% @doc 解包命令
%%----------------------------------------------------
-spec unpack(srv | cli, non_neg_integer(), binary()) ->
    {ok, tuple()} | {error, {unknown_unpack_command, non_neg_integer()}}.

unpack(26200, srv, _B0) ->
    {ok, {}};

unpack(26200, cli, _B0) ->
    {V1_start_time, _B1} = protocol:uint32(_B0),
    {V1_end_time, _B2} = protocol:uint32(_B1),
    {V1_step, _B3} = protocol:uint8(_B2),
    {V1_step_status, _B4} = protocol:uint8(_B3),
    {V1_step_status_time, _B5} = protocol:uint32(_B4),
    {V1_round, _B6} = protocol:uint8(_B5),
    {V1_round_status, _B7} = protocol:uint8(_B6),
    {V1_round_status_time, _B8} = protocol:uint32(_B7),
    {V1_flag, _B9} = protocol:uint8(_B8),
    {V1_srv_id, _B10} = protocol:string(_B9),
    {V1_is_open, _B11} = protocol:uint8(_B10),
    {ok, {V1_start_time, V1_end_time, V1_step, V1_step_status, V1_step_status_time, V1_round, V1_round_status, V1_round_status_time, V1_flag, V1_srv_id, V1_is_open}};

unpack(26201, srv, _B0) ->
    {ok, {}};

unpack(26201, cli, _B0) ->
    {V1_rank, _B1} = protocol:uint16(_B0),
    {V1_best_rank, _B2} = protocol:uint16(_B1),
    {V1_can_bet, _B3} = protocol:uint32(_B2),
    {V1_group, _B4} = protocol:uint8(_B3),
    {ok, {V1_rank, V1_best_rank, V1_can_bet, V1_group}};

unpack(26202, srv, _B0) ->
    {ok, {}};

unpack(26202, cli, _B0) ->
    {V1_step, _B1} = protocol:uint8(_B0),
    {V1_round, _B2} = protocol:uint8(_B1),
    {V1_group, _B3} = protocol:uint8(_B2),
    {V1_a_bet, _B4} = protocol:uint32(_B3),
    {V1_a_rid, _B5} = protocol:uint32(_B4),
    {V1_a_srv_id, _B6} = protocol:string(_B5),
    {V1_a_name, _B7} = protocol:string(_B6),
    {V1_a_lev, _B8} = protocol:uint16(_B7),
    {V1_a_face, _B9} = protocol:uint32(_B8),
    {V1_a_face_update_time, _B10} = protocol:uint32(_B9),
    {V1_a_face_file, _B11} = protocol:string(_B10),
    {V1_a_avatar_id, _B12} = protocol:uint32(_B11),
    {V1_a_sex, _B13} = protocol:uint8(_B12),
    {V1_a_power, _B14} = protocol:uint32(_B13),
    {V1_a_formation_type, _B15} = protocol:uint8(_B14),
    {V1_a_formation_lev, _B16} = protocol:uint8(_B15),
    {V1_a_plist, _B33} = protocol:array(_B16, fun(_B17) ->
        {V2_pos, _B18} = protocol:uint8(_B17),
        {V2_bid, _B19} = protocol:uint32(_B18),
        {V2_lev, _B20} = protocol:uint16(_B19),
        {V2_quality, _B21} = protocol:uint8(_B20),
        {V2_star, _B22} = protocol:uint8(_B21),
        {V2_break_lev, _B23} = protocol:uint8(_B22),
        {V2_hurt, _B24} = protocol:uint32(_B23),
        {V2_behurt, _B25} = protocol:uint32(_B24),
        {V2_curt, _B26} = protocol:uint32(_B25),
        {V2_ext_data, _B31} = protocol:array(_B26, fun(_B27) ->
            {V3_key, _B28} = protocol:uint32(_B27),
            {V3_val, _B29} = protocol:uint32(_B28),
            {{V3_key, V3_val}, _B29}
        end),
        {{V2_pos, V2_bid, V2_lev, V2_quality, V2_star, V2_break_lev, V2_hurt, V2_behurt, V2_curt, V2_ext_data}, _B31}
    end),
    {V1_b_bet, _B34} = protocol:uint32(_B33),
    {V1_b_rid, _B35} = protocol:uint32(_B34),
    {V1_b_srv_id, _B36} = protocol:string(_B35),
    {V1_b_name, _B37} = protocol:string(_B36),
    {V1_b_lev, _B38} = protocol:uint16(_B37),
    {V1_b_face, _B39} = protocol:uint32(_B38),
    {V1_b_face_update_time, _B40} = protocol:uint32(_B39),
    {V1_b_face_file, _B41} = protocol:string(_B40),
    {V1_b_avatar_id, _B42} = protocol:uint32(_B41),
    {V1_b_sex, _B43} = protocol:uint8(_B42),
    {V1_b_power, _B44} = protocol:uint32(_B43),
    {V1_b_formation_type, _B45} = protocol:uint8(_B44),
    {V1_b_formation_lev, _B46} = protocol:uint8(_B45),
    {V1_b_plist, _B63} = protocol:array(_B46, fun(_B47) ->
        {V2_pos, _B48} = protocol:uint8(_B47),
        {V2_bid, _B49} = protocol:uint32(_B48),
        {V2_lev, _B50} = protocol:uint16(_B49),
        {V2_quality, _B51} = protocol:uint8(_B50),
        {V2_star, _B52} = protocol:uint8(_B51),
        {V2_break_lev, _B53} = protocol:uint8(_B52),
        {V2_hurt, _B54} = protocol:uint32(_B53),
        {V2_behurt, _B55} = protocol:uint32(_B54),
        {V2_curt, _B56} = protocol:uint32(_B55),
        {V2_ext_data, _B61} = protocol:array(_B56, fun(_B57) ->
            {V3_key, _B58} = protocol:uint32(_B57),
            {V3_val, _B59} = protocol:uint32(_B58),
            {{V3_key, V3_val}, _B59}
        end),
        {{V2_pos, V2_bid, V2_lev, V2_quality, V2_star, V2_break_lev, V2_hurt, V2_behurt, V2_curt, V2_ext_data}, _B61}
    end),
    {V1_ret, _B64} = protocol:uint8(_B63),
    {V1_replay_id, _B65} = protocol:uint32(_B64),
    {V1_a_sprite_lev, _B66} = protocol:uint16(_B65),
    {V1_a_sprites, _B71} = protocol:array(_B66, fun(_B67) ->
        {V2_pos, _B68} = protocol:uint8(_B67),
        {V2_item_bid, _B69} = protocol:uint32(_B68),
        {{V2_pos, V2_item_bid}, _B69}
    end),
    {V1_b_sprite_lev, _B72} = protocol:uint16(_B71),
    {V1_b_sprites, _B77} = protocol:array(_B72, fun(_B73) ->
        {V2_pos, _B74} = protocol:uint8(_B73),
        {V2_item_bid, _B75} = protocol:uint32(_B74),
        {{V2_pos, V2_item_bid}, _B75}
    end),
    {ok, {V1_step, V1_round, V1_group, V1_a_bet, V1_a_rid, V1_a_srv_id, V1_a_name, V1_a_lev, V1_a_face, V1_a_face_update_time, V1_a_face_file, V1_a_avatar_id, V1_a_sex, V1_a_power, V1_a_formation_type, V1_a_formation_lev, V1_a_plist, V1_b_bet, V1_b_rid, V1_b_srv_id, V1_b_name, V1_b_lev, V1_b_face, V1_b_face_update_time, V1_b_face_file, V1_b_avatar_id, V1_b_sex, V1_b_power, V1_b_formation_type, V1_b_formation_lev, V1_b_plist, V1_ret, V1_replay_id, V1_a_sprite_lev, V1_a_sprites, V1_b_sprite_lev, V1_b_sprites}};

unpack(26203, srv, _B0) ->
    {ok, {}};

unpack(26203, cli, _B0) ->
    {V1_bet_type, _B1} = protocol:uint8(_B0),
    {V1_bet_val, _B2} = protocol:uint32(_B1),
    {V1_a_bet_ratio, _B3} = protocol:uint16(_B2),
    {V1_b_bet_ratio, _B4} = protocol:uint16(_B3),
    {V1_step, _B5} = protocol:uint8(_B4),
    {V1_round, _B6} = protocol:uint8(_B5),
    {V1_group, _B7} = protocol:uint8(_B6),
    {V1_a_bet, _B8} = protocol:uint32(_B7),
    {V1_a_rid, _B9} = protocol:uint32(_B8),
    {V1_a_srv_id, _B10} = protocol:string(_B9),
    {V1_a_name, _B11} = protocol:string(_B10),
    {V1_a_lev, _B12} = protocol:uint16(_B11),
    {V1_a_face, _B13} = protocol:uint32(_B12),
    {V1_a_face_update_time, _B14} = protocol:uint32(_B13),
    {V1_a_face_file, _B15} = protocol:string(_B14),
    {V1_a_avatar_id, _B16} = protocol:uint32(_B15),
    {V1_a_sex, _B17} = protocol:uint8(_B16),
    {V1_a_power, _B18} = protocol:uint32(_B17),
    {V1_a_formation_type, _B19} = protocol:uint8(_B18),
    {V1_a_formation_lev, _B20} = protocol:uint8(_B19),
    {V1_a_plist, _B37} = protocol:array(_B20, fun(_B21) ->
        {V2_pos, _B22} = protocol:uint8(_B21),
        {V2_bid, _B23} = protocol:uint32(_B22),
        {V2_lev, _B24} = protocol:uint16(_B23),
        {V2_quality, _B25} = protocol:uint8(_B24),
        {V2_star, _B26} = protocol:uint8(_B25),
        {V2_break_lev, _B27} = protocol:uint8(_B26),
        {V2_hurt, _B28} = protocol:uint32(_B27),
        {V2_behurt, _B29} = protocol:uint32(_B28),
        {V2_curt, _B30} = protocol:uint32(_B29),
        {V2_ext_data, _B35} = protocol:array(_B30, fun(_B31) ->
            {V3_key, _B32} = protocol:uint32(_B31),
            {V3_val, _B33} = protocol:uint32(_B32),
            {{V3_key, V3_val}, _B33}
        end),
        {{V2_pos, V2_bid, V2_lev, V2_quality, V2_star, V2_break_lev, V2_hurt, V2_behurt, V2_curt, V2_ext_data}, _B35}
    end),
    {V1_b_bet, _B38} = protocol:uint32(_B37),
    {V1_b_rid, _B39} = protocol:uint32(_B38),
    {V1_b_srv_id, _B40} = protocol:string(_B39),
    {V1_b_name, _B41} = protocol:string(_B40),
    {V1_b_lev, _B42} = protocol:uint16(_B41),
    {V1_b_face, _B43} = protocol:uint32(_B42),
    {V1_b_face_update_time, _B44} = protocol:uint32(_B43),
    {V1_b_face_file, _B45} = protocol:string(_B44),
    {V1_b_avatar_id, _B46} = protocol:uint32(_B45),
    {V1_b_sex, _B47} = protocol:uint8(_B46),
    {V1_b_power, _B48} = protocol:uint32(_B47),
    {V1_b_formation_type, _B49} = protocol:uint8(_B48),
    {V1_b_formation_lev, _B50} = protocol:uint8(_B49),
    {V1_b_plist, _B67} = protocol:array(_B50, fun(_B51) ->
        {V2_pos, _B52} = protocol:uint8(_B51),
        {V2_bid, _B53} = protocol:uint32(_B52),
        {V2_lev, _B54} = protocol:uint16(_B53),
        {V2_quality, _B55} = protocol:uint8(_B54),
        {V2_star, _B56} = protocol:uint8(_B55),
        {V2_break_lev, _B57} = protocol:uint8(_B56),
        {V2_hurt, _B58} = protocol:uint32(_B57),
        {V2_behurt, _B59} = protocol:uint32(_B58),
        {V2_curt, _B60} = protocol:uint32(_B59),
        {V2_ext_data, _B65} = protocol:array(_B60, fun(_B61) ->
            {V3_key, _B62} = protocol:uint32(_B61),
            {V3_val, _B63} = protocol:uint32(_B62),
            {{V3_key, V3_val}, _B63}
        end),
        {{V2_pos, V2_bid, V2_lev, V2_quality, V2_star, V2_break_lev, V2_hurt, V2_behurt, V2_curt, V2_ext_data}, _B65}
    end),
    {V1_ret, _B68} = protocol:uint8(_B67),
    {V1_replay_id, _B69} = protocol:uint32(_B68),
    {V1_a_sprite_lev, _B70} = protocol:uint16(_B69),
    {V1_a_sprites, _B75} = protocol:array(_B70, fun(_B71) ->
        {V2_pos, _B72} = protocol:uint8(_B71),
        {V2_item_bid, _B73} = protocol:uint32(_B72),
        {{V2_pos, V2_item_bid}, _B73}
    end),
    {V1_b_sprite_lev, _B76} = protocol:uint16(_B75),
    {V1_b_sprites, _B81} = protocol:array(_B76, fun(_B77) ->
        {V2_pos, _B78} = protocol:uint8(_B77),
        {V2_item_bid, _B79} = protocol:uint32(_B78),
        {{V2_pos, V2_item_bid}, _B79}
    end),
    {ok, {V1_bet_type, V1_bet_val, V1_a_bet_ratio, V1_b_bet_ratio, V1_step, V1_round, V1_group, V1_a_bet, V1_a_rid, V1_a_srv_id, V1_a_name, V1_a_lev, V1_a_face, V1_a_face_update_time, V1_a_face_file, V1_a_avatar_id, V1_a_sex, V1_a_power, V1_a_formation_type, V1_a_formation_lev, V1_a_plist, V1_b_bet, V1_b_rid, V1_b_srv_id, V1_b_name, V1_b_lev, V1_b_face, V1_b_face_update_time, V1_b_face_file, V1_b_avatar_id, V1_b_sex, V1_b_power, V1_b_formation_type, V1_b_formation_lev, V1_b_plist, V1_ret, V1_replay_id, V1_a_sprite_lev, V1_a_sprites, V1_b_sprite_lev, V1_b_sprites}};

unpack(26204, srv, _B0) ->
    {V1_bet_type, _B1} = protocol:uint8(_B0),
    {V1_bet_val, _B2} = protocol:uint32(_B1),
    {ok, {V1_bet_type, V1_bet_val}};

unpack(26204, cli, _B0) ->
    {V1_code, _B1} = protocol:uint8(_B0),
    {V1_msg, _B2} = protocol:string(_B1),
    {V1_can_bet, _B3} = protocol:uint32(_B2),
    {V1_bet_type, _B4} = protocol:uint8(_B3),
    {V1_bet_val, _B5} = protocol:uint32(_B4),
    {ok, {V1_code, V1_msg, V1_can_bet, V1_bet_type, V1_bet_val}};

unpack(26205, srv, _B0) ->
    {ok, {}};

unpack(26205, cli, _B0) ->
    {V1_list, _B84} = protocol:array(_B0, fun(_B1) ->
        {V2_id, _B2} = protocol:uint16(_B1),
        {V2_target, _B3} = protocol:uint8(_B2),
        {V2_bet, _B4} = protocol:uint32(_B3),
        {V2_get_bet, _B5} = protocol:uint32(_B4),
        {V2_step, _B6} = protocol:uint8(_B5),
        {V2_round, _B7} = protocol:uint8(_B6),
        {V2_group, _B8} = protocol:uint8(_B7),
        {V2_a_bet, _B9} = protocol:uint32(_B8),
        {V2_a_rid, _B10} = protocol:uint32(_B9),
        {V2_a_srv_id, _B11} = protocol:string(_B10),
        {V2_a_name, _B12} = protocol:string(_B11),
        {V2_a_lev, _B13} = protocol:uint16(_B12),
        {V2_a_face, _B14} = protocol:uint32(_B13),
        {V2_a_face_update_time, _B15} = protocol:uint32(_B14),
        {V2_a_face_file, _B16} = protocol:string(_B15),
        {V2_a_avatar_id, _B17} = protocol:uint32(_B16),
        {V2_a_sex, _B18} = protocol:uint8(_B17),
        {V2_a_power, _B19} = protocol:uint32(_B18),
        {V2_a_formation_type, _B20} = protocol:uint8(_B19),
        {V2_a_formation_lev, _B21} = protocol:uint8(_B20),
        {V2_a_plist, _B38} = protocol:array(_B21, fun(_B22) ->
            {V3_pos, _B23} = protocol:uint8(_B22),
            {V3_bid, _B24} = protocol:uint32(_B23),
            {V3_lev, _B25} = protocol:uint16(_B24),
            {V3_quality, _B26} = protocol:uint8(_B25),
            {V3_star, _B27} = protocol:uint8(_B26),
            {V3_break_lev, _B28} = protocol:uint8(_B27),
            {V3_hurt, _B29} = protocol:uint32(_B28),
            {V3_behurt, _B30} = protocol:uint32(_B29),
            {V3_curt, _B31} = protocol:uint32(_B30),
            {V3_ext_data, _B36} = protocol:array(_B31, fun(_B32) ->
                {V4_key, _B33} = protocol:uint32(_B32),
                {V4_val, _B34} = protocol:uint32(_B33),
                {{V4_key, V4_val}, _B34}
            end),
            {{V3_pos, V3_bid, V3_lev, V3_quality, V3_star, V3_break_lev, V3_hurt, V3_behurt, V3_curt, V3_ext_data}, _B36}
        end),
        {V2_b_bet, _B39} = protocol:uint32(_B38),
        {V2_b_rid, _B40} = protocol:uint32(_B39),
        {V2_b_srv_id, _B41} = protocol:string(_B40),
        {V2_b_name, _B42} = protocol:string(_B41),
        {V2_b_lev, _B43} = protocol:uint16(_B42),
        {V2_b_face, _B44} = protocol:uint32(_B43),
        {V2_b_face_update_time, _B45} = protocol:uint32(_B44),
        {V2_b_face_file, _B46} = protocol:string(_B45),
        {V2_b_avatar_id, _B47} = protocol:uint32(_B46),
        {V2_b_sex, _B48} = protocol:uint8(_B47),
        {V2_b_power, _B49} = protocol:uint32(_B48),
        {V2_b_formation_type, _B50} = protocol:uint8(_B49),
        {V2_b_formation_lev, _B51} = protocol:uint8(_B50),
        {V2_b_plist, _B68} = protocol:array(_B51, fun(_B52) ->
            {V3_pos, _B53} = protocol:uint8(_B52),
            {V3_bid, _B54} = protocol:uint32(_B53),
            {V3_lev, _B55} = protocol:uint16(_B54),
            {V3_quality, _B56} = protocol:uint8(_B55),
            {V3_star, _B57} = protocol:uint8(_B56),
            {V3_break_lev, _B58} = protocol:uint8(_B57),
            {V3_hurt, _B59} = protocol:uint32(_B58),
            {V3_behurt, _B60} = protocol:uint32(_B59),
            {V3_curt, _B61} = protocol:uint32(_B60),
            {V3_ext_data, _B66} = protocol:array(_B61, fun(_B62) ->
                {V4_key, _B63} = protocol:uint32(_B62),
                {V4_val, _B64} = protocol:uint32(_B63),
                {{V4_key, V4_val}, _B64}
            end),
            {{V3_pos, V3_bid, V3_lev, V3_quality, V3_star, V3_break_lev, V3_hurt, V3_behurt, V3_curt, V3_ext_data}, _B66}
        end),
        {V2_ret, _B69} = protocol:uint8(_B68),
        {V2_replay_id, _B70} = protocol:uint32(_B69),
        {V2_a_sprite_lev, _B71} = protocol:uint16(_B70),
        {V2_a_sprites, _B76} = protocol:array(_B71, fun(_B72) ->
            {V3_pos, _B73} = protocol:uint8(_B72),
            {V3_item_bid, _B74} = protocol:uint32(_B73),
            {{V3_pos, V3_item_bid}, _B74}
        end),
        {V2_b_sprite_lev, _B77} = protocol:uint16(_B76),
        {V2_b_sprites, _B82} = protocol:array(_B77, fun(_B78) ->
            {V3_pos, _B79} = protocol:uint8(_B78),
            {V3_item_bid, _B80} = protocol:uint32(_B79),
            {{V3_pos, V3_item_bid}, _B80}
        end),
        {{V2_id, V2_target, V2_bet, V2_get_bet, V2_step, V2_round, V2_group, V2_a_bet, V2_a_rid, V2_a_srv_id, V2_a_name, V2_a_lev, V2_a_face, V2_a_face_update_time, V2_a_face_file, V2_a_avatar_id, V2_a_sex, V2_a_power, V2_a_formation_type, V2_a_formation_lev, V2_a_plist, V2_b_bet, V2_b_rid, V2_b_srv_id, V2_b_name, V2_b_lev, V2_b_face, V2_b_face_update_time, V2_b_face_file, V2_b_avatar_id, V2_b_sex, V2_b_power, V2_b_formation_type, V2_b_formation_lev, V2_b_plist, V2_ret, V2_replay_id, V2_a_sprite_lev, V2_a_sprites, V2_b_sprite_lev, V2_b_sprites}, _B82}
    end),
    {ok, {V1_list}};

unpack(26206, srv, _B0) ->
    {ok, {}};

unpack(26206, cli, _B0) ->
    {V1_rank, _B1} = protocol:uint16(_B0),
    {V1_cnum, _B2} = protocol:uint8(_B1),
    {V1_win, _B3} = protocol:uint8(_B2),
    {ok, {V1_rank, V1_cnum, V1_win}};

unpack(26207, cli, _B0) ->
    {V1_a_bet, _B1} = protocol:uint32(_B0),
    {V1_b_bet, _B2} = protocol:uint32(_B1),
    {V1_a_bet_ratio, _B3} = protocol:uint16(_B2),
    {V1_b_bet_ratio, _B4} = protocol:uint16(_B3),
    {ok, {V1_a_bet, V1_b_bet, V1_a_bet_ratio, V1_b_bet_ratio}};

unpack(26208, srv, _B0) ->
    {ok, {}};

unpack(26208, cli, _B0) ->
    {V1_list, _B82} = protocol:array(_B0, fun(_B1) ->
        {V2_id, _B2} = protocol:uint16(_B1),
        {V2_score, _B3} = protocol:uint16(_B2),
        {V2_step, _B4} = protocol:uint8(_B3),
        {V2_round, _B5} = protocol:uint8(_B4),
        {V2_group, _B6} = protocol:uint8(_B5),
        {V2_a_bet, _B7} = protocol:uint32(_B6),
        {V2_a_rid, _B8} = protocol:uint32(_B7),
        {V2_a_srv_id, _B9} = protocol:string(_B8),
        {V2_a_name, _B10} = protocol:string(_B9),
        {V2_a_lev, _B11} = protocol:uint16(_B10),
        {V2_a_face, _B12} = protocol:uint32(_B11),
        {V2_a_face_update_time, _B13} = protocol:uint32(_B12),
        {V2_a_face_file, _B14} = protocol:string(_B13),
        {V2_a_avatar_id, _B15} = protocol:uint32(_B14),
        {V2_a_sex, _B16} = protocol:uint8(_B15),
        {V2_a_power, _B17} = protocol:uint32(_B16),
        {V2_a_formation_type, _B18} = protocol:uint8(_B17),
        {V2_a_formation_lev, _B19} = protocol:uint8(_B18),
        {V2_a_plist, _B36} = protocol:array(_B19, fun(_B20) ->
            {V3_pos, _B21} = protocol:uint8(_B20),
            {V3_bid, _B22} = protocol:uint32(_B21),
            {V3_lev, _B23} = protocol:uint16(_B22),
            {V3_quality, _B24} = protocol:uint8(_B23),
            {V3_star, _B25} = protocol:uint8(_B24),
            {V3_break_lev, _B26} = protocol:uint8(_B25),
            {V3_hurt, _B27} = protocol:uint32(_B26),
            {V3_behurt, _B28} = protocol:uint32(_B27),
            {V3_curt, _B29} = protocol:uint32(_B28),
            {V3_ext_data, _B34} = protocol:array(_B29, fun(_B30) ->
                {V4_key, _B31} = protocol:uint32(_B30),
                {V4_val, _B32} = protocol:uint32(_B31),
                {{V4_key, V4_val}, _B32}
            end),
            {{V3_pos, V3_bid, V3_lev, V3_quality, V3_star, V3_break_lev, V3_hurt, V3_behurt, V3_curt, V3_ext_data}, _B34}
        end),
        {V2_b_bet, _B37} = protocol:uint32(_B36),
        {V2_b_rid, _B38} = protocol:uint32(_B37),
        {V2_b_srv_id, _B39} = protocol:string(_B38),
        {V2_b_name, _B40} = protocol:string(_B39),
        {V2_b_lev, _B41} = protocol:uint16(_B40),
        {V2_b_face, _B42} = protocol:uint32(_B41),
        {V2_b_face_update_time, _B43} = protocol:uint32(_B42),
        {V2_b_face_file, _B44} = protocol:string(_B43),
        {V2_b_avatar_id, _B45} = protocol:uint32(_B44),
        {V2_b_sex, _B46} = protocol:uint8(_B45),
        {V2_b_power, _B47} = protocol:uint32(_B46),
        {V2_b_formation_type, _B48} = protocol:uint8(_B47),
        {V2_b_formation_lev, _B49} = protocol:uint8(_B48),
        {V2_b_plist, _B66} = protocol:array(_B49, fun(_B50) ->
            {V3_pos, _B51} = protocol:uint8(_B50),
            {V3_bid, _B52} = protocol:uint32(_B51),
            {V3_lev, _B53} = protocol:uint16(_B52),
            {V3_quality, _B54} = protocol:uint8(_B53),
            {V3_star, _B55} = protocol:uint8(_B54),
            {V3_break_lev, _B56} = protocol:uint8(_B55),
            {V3_hurt, _B57} = protocol:uint32(_B56),
            {V3_behurt, _B58} = protocol:uint32(_B57),
            {V3_curt, _B59} = protocol:uint32(_B58),
            {V3_ext_data, _B64} = protocol:array(_B59, fun(_B60) ->
                {V4_key, _B61} = protocol:uint32(_B60),
                {V4_val, _B62} = protocol:uint32(_B61),
                {{V4_key, V4_val}, _B62}
            end),
            {{V3_pos, V3_bid, V3_lev, V3_quality, V3_star, V3_break_lev, V3_hurt, V3_behurt, V3_curt, V3_ext_data}, _B64}
        end),
        {V2_ret, _B67} = protocol:uint8(_B66),
        {V2_replay_id, _B68} = protocol:uint32(_B67),
        {V2_a_sprite_lev, _B69} = protocol:uint16(_B68),
        {V2_a_sprites, _B74} = protocol:array(_B69, fun(_B70) ->
            {V3_pos, _B71} = protocol:uint8(_B70),
            {V3_item_bid, _B72} = protocol:uint32(_B71),
            {{V3_pos, V3_item_bid}, _B72}
        end),
        {V2_b_sprite_lev, _B75} = protocol:uint16(_B74),
        {V2_b_sprites, _B80} = protocol:array(_B75, fun(_B76) ->
            {V3_pos, _B77} = protocol:uint8(_B76),
            {V3_item_bid, _B78} = protocol:uint32(_B77),
            {{V3_pos, V3_item_bid}, _B78}
        end),
        {{V2_id, V2_score, V2_step, V2_round, V2_group, V2_a_bet, V2_a_rid, V2_a_srv_id, V2_a_name, V2_a_lev, V2_a_face, V2_a_face_update_time, V2_a_face_file, V2_a_avatar_id, V2_a_sex, V2_a_power, V2_a_formation_type, V2_a_formation_lev, V2_a_plist, V2_b_bet, V2_b_rid, V2_b_srv_id, V2_b_name, V2_b_lev, V2_b_face, V2_b_face_update_time, V2_b_face_file, V2_b_avatar_id, V2_b_sex, V2_b_power, V2_b_formation_type, V2_b_formation_lev, V2_b_plist, V2_ret, V2_replay_id, V2_a_sprite_lev, V2_a_sprites, V2_b_sprite_lev, V2_b_sprites}, _B80}
    end),
    {ok, {V1_list}};

unpack(26209, srv, _B0) ->
    {ok, {}};

unpack(26209, cli, _B0) ->
    {V1_list, _B13} = protocol:array(_B0, fun(_B1) ->
        {V2_group, _B2} = protocol:uint8(_B1),
        {V2_pos_list, _B11} = protocol:array(_B2, fun(_B3) ->
            {V3_pos, _B4} = protocol:uint8(_B3),
            {V3_rid, _B5} = protocol:uint32(_B4),
            {V3_srv_id, _B6} = protocol:string(_B5),
            {V3_name, _B7} = protocol:string(_B6),
            {V3_ret, _B8} = protocol:uint8(_B7),
            {V3_replay_id, _B9} = protocol:uint32(_B8),
            {{V3_pos, V3_rid, V3_srv_id, V3_name, V3_ret, V3_replay_id}, _B9}
        end),
        {{V2_group, V2_pos_list}, _B11}
    end),
    {ok, {V1_list}};

unpack(26210, srv, _B0) ->
    {ok, {}};

unpack(26210, cli, _B0) ->
    {V1_pos_list, _B12} = protocol:array(_B0, fun(_B1) ->
        {V2_pos, _B2} = protocol:uint8(_B1),
        {V2_rid, _B3} = protocol:uint32(_B2),
        {V2_srv_id, _B4} = protocol:string(_B3),
        {V2_name, _B5} = protocol:string(_B4),
        {V2_face, _B6} = protocol:uint32(_B5),
        {V2_ret, _B7} = protocol:uint8(_B6),
        {V2_replay_id, _B8} = protocol:uint32(_B7),
        {V2_face_update_time, _B9} = protocol:uint32(_B8),
        {V2_face_file, _B10} = protocol:string(_B9),
        {{V2_pos, V2_rid, V2_srv_id, V2_name, V2_face, V2_ret, V2_replay_id, V2_face_update_time, V2_face_file}, _B10}
    end),
    {ok, {V1_pos_list}};

unpack(26211, srv, _B0) ->
    {ok, {}};

unpack(26211, cli, _B0) ->
    {V1_group, _B1} = protocol:uint8(_B0),
    {V1_pos, _B2} = protocol:uint8(_B1),
    {ok, {V1_group, V1_pos}};

unpack(26212, srv, _B0) ->
    {V1_group, _B1} = protocol:uint8(_B0),
    {V1_pos, _B2} = protocol:uint8(_B1),
    {ok, {V1_group, V1_pos}};

unpack(26212, cli, _B0) ->
    {V1_step, _B1} = protocol:uint8(_B0),
    {V1_round, _B2} = protocol:uint8(_B1),
    {V1_group, _B3} = protocol:uint8(_B2),
    {V1_a_bet, _B4} = protocol:uint32(_B3),
    {V1_a_rid, _B5} = protocol:uint32(_B4),
    {V1_a_srv_id, _B6} = protocol:string(_B5),
    {V1_a_name, _B7} = protocol:string(_B6),
    {V1_a_lev, _B8} = protocol:uint16(_B7),
    {V1_a_face, _B9} = protocol:uint32(_B8),
    {V1_a_face_update_time, _B10} = protocol:uint32(_B9),
    {V1_a_face_file, _B11} = protocol:string(_B10),
    {V1_a_avatar_id, _B12} = protocol:uint32(_B11),
    {V1_a_sex, _B13} = protocol:uint8(_B12),
    {V1_a_power, _B14} = protocol:uint32(_B13),
    {V1_a_formation_type, _B15} = protocol:uint8(_B14),
    {V1_a_formation_lev, _B16} = protocol:uint8(_B15),
    {V1_a_plist, _B33} = protocol:array(_B16, fun(_B17) ->
        {V2_pos, _B18} = protocol:uint8(_B17),
        {V2_bid, _B19} = protocol:uint32(_B18),
        {V2_lev, _B20} = protocol:uint16(_B19),
        {V2_quality, _B21} = protocol:uint8(_B20),
        {V2_star, _B22} = protocol:uint8(_B21),
        {V2_break_lev, _B23} = protocol:uint8(_B22),
        {V2_hurt, _B24} = protocol:uint32(_B23),
        {V2_behurt, _B25} = protocol:uint32(_B24),
        {V2_curt, _B26} = protocol:uint32(_B25),
        {V2_ext_data, _B31} = protocol:array(_B26, fun(_B27) ->
            {V3_key, _B28} = protocol:uint32(_B27),
            {V3_val, _B29} = protocol:uint32(_B28),
            {{V3_key, V3_val}, _B29}
        end),
        {{V2_pos, V2_bid, V2_lev, V2_quality, V2_star, V2_break_lev, V2_hurt, V2_behurt, V2_curt, V2_ext_data}, _B31}
    end),
    {V1_b_bet, _B34} = protocol:uint32(_B33),
    {V1_b_rid, _B35} = protocol:uint32(_B34),
    {V1_b_srv_id, _B36} = protocol:string(_B35),
    {V1_b_name, _B37} = protocol:string(_B36),
    {V1_b_lev, _B38} = protocol:uint16(_B37),
    {V1_b_face, _B39} = protocol:uint32(_B38),
    {V1_b_face_update_time, _B40} = protocol:uint32(_B39),
    {V1_b_face_file, _B41} = protocol:string(_B40),
    {V1_b_avatar_id, _B42} = protocol:uint32(_B41),
    {V1_b_sex, _B43} = protocol:uint8(_B42),
    {V1_b_power, _B44} = protocol:uint32(_B43),
    {V1_b_formation_type, _B45} = protocol:uint8(_B44),
    {V1_b_formation_lev, _B46} = protocol:uint8(_B45),
    {V1_b_plist, _B63} = protocol:array(_B46, fun(_B47) ->
        {V2_pos, _B48} = protocol:uint8(_B47),
        {V2_bid, _B49} = protocol:uint32(_B48),
        {V2_lev, _B50} = protocol:uint16(_B49),
        {V2_quality, _B51} = protocol:uint8(_B50),
        {V2_star, _B52} = protocol:uint8(_B51),
        {V2_break_lev, _B53} = protocol:uint8(_B52),
        {V2_hurt, _B54} = protocol:uint32(_B53),
        {V2_behurt, _B55} = protocol:uint32(_B54),
        {V2_curt, _B56} = protocol:uint32(_B55),
        {V2_ext_data, _B61} = protocol:array(_B56, fun(_B57) ->
            {V3_key, _B58} = protocol:uint32(_B57),
            {V3_val, _B59} = protocol:uint32(_B58),
            {{V3_key, V3_val}, _B59}
        end),
        {{V2_pos, V2_bid, V2_lev, V2_quality, V2_star, V2_break_lev, V2_hurt, V2_behurt, V2_curt, V2_ext_data}, _B61}
    end),
    {V1_ret, _B64} = protocol:uint8(_B63),
    {V1_replay_id, _B65} = protocol:uint32(_B64),
    {V1_a_sprite_lev, _B66} = protocol:uint16(_B65),
    {V1_a_sprites, _B71} = protocol:array(_B66, fun(_B67) ->
        {V2_pos, _B68} = protocol:uint8(_B67),
        {V2_item_bid, _B69} = protocol:uint32(_B68),
        {{V2_pos, V2_item_bid}, _B69}
    end),
    {V1_b_sprite_lev, _B72} = protocol:uint16(_B71),
    {V1_b_sprites, _B77} = protocol:array(_B72, fun(_B73) ->
        {V2_pos, _B74} = protocol:uint8(_B73),
        {V2_item_bid, _B75} = protocol:uint32(_B74),
        {{V2_pos, V2_item_bid}, _B75}
    end),
    {ok, {V1_step, V1_round, V1_group, V1_a_bet, V1_a_rid, V1_a_srv_id, V1_a_name, V1_a_lev, V1_a_face, V1_a_face_update_time, V1_a_face_file, V1_a_avatar_id, V1_a_sex, V1_a_power, V1_a_formation_type, V1_a_formation_lev, V1_a_plist, V1_b_bet, V1_b_rid, V1_b_srv_id, V1_b_name, V1_b_lev, V1_b_face, V1_b_face_update_time, V1_b_face_file, V1_b_avatar_id, V1_b_sex, V1_b_power, V1_b_formation_type, V1_b_formation_lev, V1_b_plist, V1_ret, V1_replay_id, V1_a_sprite_lev, V1_a_sprites, V1_b_sprite_lev, V1_b_sprites}};

unpack(26213, srv, _B0) ->
    {ok, {}};

unpack(26213, cli, _B0) ->
    {V1_rank_list, _B12} = protocol:array(_B0, fun(_B1) ->
        {V2_rid, _B2} = protocol:uint32(_B1),
        {V2_srv_id, _B3} = protocol:string(_B2),
        {V2_name, _B4} = protocol:string(_B3),
        {V2_lev, _B5} = protocol:uint16(_B4),
        {V2_rank, _B6} = protocol:uint8(_B5),
        {V2_sex, _B7} = protocol:uint8(_B6),
        {V2_lookid, _B8} = protocol:uint32(_B7),
        {V2_worship, _B9} = protocol:uint32(_B8),
        {V2_worship_status, _B10} = protocol:uint8(_B9),
        {{V2_rid, V2_srv_id, V2_name, V2_lev, V2_rank, V2_sex, V2_lookid, V2_worship, V2_worship_status}, _B10}
    end),
    {ok, {V1_rank_list}};

unpack(26214, srv, _B0) ->
    {ok, {}};

unpack(26214, cli, _B0) ->
    {V1_rank, _B1} = protocol:uint16(_B0),
    {V1_worship, _B2} = protocol:uint32(_B1),
    {V1_power, _B3} = protocol:uint32(_B2),
    {V1_rank_list, _B19} = protocol:array(_B3, fun(_B4) ->
        {V2_rid, _B5} = protocol:uint32(_B4),
        {V2_srv_id, _B6} = protocol:string(_B5),
        {V2_name, _B7} = protocol:string(_B6),
        {V2_lev, _B8} = protocol:uint16(_B7),
        {V2_face, _B9} = protocol:uint32(_B8),
        {V2_sex, _B10} = protocol:uint8(_B9),
        {V2_rank, _B11} = protocol:uint16(_B10),
        {V2_score, _B12} = protocol:uint16(_B11),
        {V2_power, _B13} = protocol:uint32(_B12),
        {V2_face_update_time, _B14} = protocol:uint32(_B13),
        {V2_face_file, _B15} = protocol:string(_B14),
        {V2_worship, _B16} = protocol:uint32(_B15),
        {V2_worship_status, _B17} = protocol:uint8(_B16),
        {{V2_rid, V2_srv_id, V2_name, V2_lev, V2_face, V2_sex, V2_rank, V2_score, V2_power, V2_face_update_time, V2_face_file, V2_worship, V2_worship_status}, _B17}
    end),
    {V1_score, _B20} = protocol:uint32(_B19),
    {ok, {V1_rank, V1_worship, V1_power, V1_rank_list, V1_score}};

unpack(26215, cli, _B0) ->
    {V1_time, _B1} = protocol:uint32(_B0),
    {V1_rank_list, _B13} = protocol:array(_B1, fun(_B2) ->
        {V2_rid, _B3} = protocol:uint32(_B2),
        {V2_srv_id, _B4} = protocol:string(_B3),
        {V2_name, _B5} = protocol:string(_B4),
        {V2_lev, _B6} = protocol:uint16(_B5),
        {V2_face, _B7} = protocol:uint32(_B6),
        {V2_sex, _B8} = protocol:uint8(_B7),
        {V2_rank, _B9} = protocol:uint16(_B8),
        {V2_face_update_time, _B10} = protocol:uint32(_B9),
        {V2_face_file, _B11} = protocol:string(_B10),
        {{V2_rid, V2_srv_id, V2_name, V2_lev, V2_face, V2_sex, V2_rank, V2_face_update_time, V2_face_file}, _B11}
    end),
    {ok, {V1_time, V1_rank_list}};

unpack(26216, srv, _B0) ->
    {ok, {}};

unpack(26216, cli, _B0) ->
    {ok, {}};

unpack(Code, _Type, _Data) ->
    {error, {unknown_unpack_command, Code}}.

%% 协议打包解释

pack_mate(_Code) -> <<0>>.

%% 数据版本转换处理

convert_data(_Code, Data) -> Data.
