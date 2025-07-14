%----------------------------------------------------
%% 角色数据结构转换接口
%%
%% @author cayleung@gmail.com
%%----------------------------------------------------
-module(role_convert).
-export([
    do/2
]
).

-include("common.hrl").
-include("role.hrl").
-include("attr.hrl").
-include("pos.hrl").
-include("link.hrl").
-include("assets.hrl").
-include("combat.hrl").
-include("role_online.hrl").
-include("skill.hrl").
-include("guild.hrl").
-include("friend.hrl").
-include("role_base.hrl").
-include("partner.hrl").
-include("arena.hrl").
-include("vip.hrl").
-include("avatar.hrl").
-include("say.hrl").
-include("var.hrl").
-include("looks.hrl").
-include("dungeon.hrl").
-include("adventure.hrl").
-include("formation.hrl").
-include("zs_war.hrl").
-include("hallows.hrl").
-include("guild_quest.hrl").
-include("sky_ladder.hrl").
-include("star.hrl").
-include("invite_code.hrl").
-include("arena_elite.hrl").
-include("guild_skill.hrl").
-include("halidom.hrl").
-include("arena_cluster.hrl").
-include("role_room.hrl").
-include("honor.hrl").
-include("home.hrl").
-include("resonate.hrl").
-include("holiday_return_new.hrl").
-include("holiday_nian.hrl").

%% @spec do(Type, Role) -> {ok, Record} | {error, term()}
%% Type = map_role
%% Role = #role{}
%% Record = record()
%% @doc 将角色转换为指定的数据类型
%% 转换成map_role数据
do(map_role, _Role = #role{id = {Rid, SrvId}, pid = Pid, link = #link{conn_pid = ConnPid}, name = Name, face_id = Face, lev = Lev,
    sex = Sex, career = Career, status = Status, s_event = Event, s_looks = Looks, 
    pos = #pos{map_id = MapId, x = X, y = Y, dir = Dir}, power = Fc, m_avatar = #m_avatar{used = Avatar}}) ->
    {ok, #map_role{pid = Pid, conn_pid = ConnPid, rid = Rid, srv_id = SrvId, name = Name, lev = Lev, sex = Sex,
        career = Career, face = Face, looks = Looks, status = Status, event = Event, speed = 25, map = MapId,
        x = X, y = Y, dir = Dir, fc = Fc, avatar = Avatar}};

do(combat_role, #role{id = Rid, pid = Pid, guild_bag = #guild_bag{id = Gid, name = Gname}, link = #link{conn_pid = ConnPid}, name = Name, is_auto = IsAuto, lev = Lev, is_in_backstage = IsInBackStage, face_id = FaceId}) ->
    IsOffline = (not util:is_process_alive(ConnPid)) orelse (IsInBackStage =:= true),
    {ok, #combat_role{id = Rid, pid = Pid, conn_pid = ConnPid, group = ?COMBAT_GROUP_A, is_auto = util:int_to_atom(IsAuto), name = Name, lev = Lev, is_offline = IsOffline, face_id = FaceId, gid = Gid, gname = Gname}};

%% @doc 好友信息
do(role_friend, Role = #role{id = Rid, name = Name, sex = Sex, career = Career, face_id = FaceId, lev = Lev, power = Power, guild_bag = #guild_bag{id = Gid, name = Gname}, m_avatar = #m_avatar{used = AvatarBaseId}, m_home = #m_home{look_id = LookId, soft = Soft, list = ItemList}}) ->
    IsHome = util:if_true(LookId =/= 0 andalso ItemList =/= [], ?true, ?false),
    {_, FaceFile, FaceUpdateTime} = role_face:face_info(Role),
    {ok, #role_friend{id = Rid, name = Name ,sex = Sex, career = Career, face_id = FaceId, lev = Lev, power = Power, login_time = date:unixtime(), is_online = ?true,
        gid = Gid, gname = Gname, main_partner_id = 0, partner_bid = 0, partner_lev = 0, partner_star = 0, is_home = IsHome, avatar_bid = AvatarBaseId, soft = Soft, face_update_time = FaceUpdateTime, face_file = FaceFile}};

%% @doc 请求增加好友信息
do(friend_req, Role = #role{id = Rid, name = Name, sex = Sex, career = Career, face_id = FaceID, lev = Lev, power = Power, m_avatar = #m_avatar{used = AvatarBaseId}}) ->
    {_, FaceFile, FaceUpdateTime} = role_face:face_info(Role),
    {ok, #friend_req{id = Rid, name = Name, sex = Sex, career = Career, face_id = util:if_true(holiday_return_new:is_return(Rid) =:= ?true, FaceID * 10000, FaceID), lev = Lev, power = Power, avatar_bid = AvatarBaseId, face_update_time = FaceUpdateTime, face_file = FaceFile}};

%% @doc 转换成基础角色信息
do(role_base, Role = #role{id = RoleId, pid = Pid, name = Name, sex = Sex, career = Career, lev = Lev, power = AllPower, face_id = FaceId, link = #link{conn_pid = ConnPid}, m_vip = #m_vip{lev = VipLev}}) ->
    {_, FaceFile, FaceUpdateTime} = role_face:face_info(Role),
    {ok, #role_base{id = RoleId, pid = Pid, conn_pid = ConnPid, name = Name, sex = Sex, career = Career, lev = Lev, power = AllPower, face_id = FaceId, face_file = FaceFile, face_update_time = FaceUpdateTime, vip_lev = VipLev}};

%% @doc 公会成员
do(guild_member, Role = #role{id = RoleId, pid = Pid, name = Name, lev = Lev, face_id = Face, sex = Sex, power = Power, m_avatar = #m_avatar{used = AvatarBaseId}, m_guild_quest = #m_guild_quest{lev = ActiveLev}, m_look = #m_look{use_id = LookId}}) ->
    Now = date:unixtime(),
    {_, FaceFile, FaceUpdateTime} = role_face:face_info(Role),
    {ok, #guild_member{id = RoleId, pid = Pid, name = Name, lev = Lev, face = Face, sex = Sex, power = Power, join_time = Now, login_time = Now, avatar_bid = AvatarBaseId, active_lev = ActiveLev, look_id = LookId, face_update_time = FaceUpdateTime, face_file = FaceFile}};

%% @doc 公会成员申请
do(guild_apply, Role = #role{id = RoleId, pid = Pid, name = Name, face_id = Face, lev = Lev, power = Power}) ->
    {_, FaceFile, FaceUpdateTime} = role_face:face_info(Role),
    {ok, #guild_apply{id = RoleId, pid = Pid, name = Name, face = Face, lev = Lev, power = Power, apply_time = date:unixtime(), face_update_time = FaceUpdateTime, face_file = FaceFile}};

%% @doc 转换成角色机器人信息
do(role_robot, Role = #role{id = RoleId, m_arena_peak_champion = MArenaPeakChampion, m_sprite_tree = SpriteTree, m_resonate = #m_resonate{lev = ResonateLev}, account = Account, max_power = MaxPower, platform = Platform, zone_id = ZoneId, channel = Channel, m_hallows = MHallows, m_dungeon = #m_dungeon{max_dun_id = MaxDunId}, name = Name, city = City, sex = Sex, career = Career, lev = Lev, power = AllPower, face_id = FaceId, m_avatar = #m_avatar{used = AvatarBaseId, frames = AvatarFrames}, m_say = #m_say{frames = SayFrames}, partner_bag = #partner_bag{partner_list = PartnerList},
    guild_bag = #guild_bag{id = Gid, name = Gname}, m_room = #m_room{room_bbs_set = BbsSet, city_id = CityId, honor_badges = Honors, honor_point = HonorPoint, use_badges = UseList, fanse_list = FanseList}, m_room_grow = #m_room_grow{info = GrowInfo}, m_honor = #m_honor{used = Honor}, m_vip = #m_vip{lev = VipLev}, m_formation = MFormation, signature = Signature, m_star = MStar, m_star_tower = #m_star_tower{max_tower = MaxTower}, m_guild_skill = MGuildSkill, m_halidom = MHalidom,
    backdrop_id = BackdropId, m_home = #m_home{soft = Soft}, m_look = #m_look{use_id = LookId}, m_holiday_nian = #m_holiday_nian{face = Face}}) ->
    PosInfo = formation_lib:list_partners(Role),
    AutoPK = var:get_var(Role, other, ?var_other_auto_pk, 1),
    Manifesto = arena_elite_manifesto:get_manifesto(Role),
    {_, #role{m_arena_elite = #m_arena_elite{defens = ArenaEliteDefens, lev = EliteLev}}, _} = arena_elite_lib:get_formation_sys(Role, ?m_arena_elite_defens_king),
    {_, _, ArenaClusterFormations} = arena_cluster:get_formation_sys_def(Role),
    ArenaClusterPosInfos = lists:flatten([PosInfo1 || {_, _, PosInfo1, _, _} <- ArenaClusterFormations]),
    ArenaPeakFormations = arena_peak_champion:get_formation_ids(Role),
%%    IsShowVip = var:get_var(Role, other, ?var_other_is_show_vip, 0),
    IsShowVip = 0,
    IsOpenHome = util:if_true(home:check_open(Role), ?true, ?false),
    InFormationMap1 = get_partner_in_formation(Role),
    InFormationMap2 = do_get_partner_in_formation(ArenaClusterPosInfos, InFormationMap1),
    InFormationMap3 = do_get_partner_in_formation(ArenaPeakFormations, InFormationMap2),
    InFormationMap = do_get_partner_in_formation(ArenaEliteDefens, InFormationMap3),
    NewPartnerList = [P#partner{score_lists = [], step_attr = undefined} || P = #partner{id = PId, lev = PLev, star = PStar} <- PartnerList, (PLev > 1 orelse PStar > 4 orelse maps:get(PId, InFormationMap,?false) =/= ?false)],
    {_, FaceFile, FaceUpdateTime} = role_face:face_info(Role),
    {ok, #role_robot{id = RoleId, m_sprite_tree = SpriteTree, account = Account, platform = Platform, zone_id = ZoneId, channel = Channel, arena_elite_defens = ArenaEliteDefens,  name = Name, m_hallows = MHallows#m_hallows{quest_list = [], look_quest_list = []}, pos_info = PosInfo, max_dun_id = MaxDunId, city = City, gid = Gid, gname = Gname, sex = Sex, career = Career, lev = Lev, power = AllPower, face_id = FaceId, avatar_bid = AvatarBaseId, partners = NewPartnerList,
        vip_lev = VipLev, m_formation = MFormation, sign = Signature, avatar_frames = AvatarFrames, say_frames = SayFrames, m_star = MStar, auto_pk = AutoPK, max_star_tower = MaxTower, elite_lev = EliteLev, m_guild_skill = MGuildSkill, m_halidom = MHalidom, is_show_vip = IsShowVip,
        arena_elite_manifesto = Manifesto, arena_cluster_formation = ArenaClusterFormations, city_id = CityId, honor = Honor, honor_badges = Honors, honor_point = HonorPoint, use_badges = UseList, fanse_list = FanseList, grow_info = GrowInfo,
        room_bbs_set = BbsSet, backdrop_id = BackdropId, is_open_home = IsOpenHome, soft = Soft, max_power = MaxPower, m_resonate_lev = ResonateLev, look_id = LookId, m_arena_peak_champion = MArenaPeakChampion, holiday_nian_face = Face, face_file = FaceFile, face_update_time = FaceUpdateTime}};

%% @doc 转换成竞技场
do(arena_role, Role = #role{id = RoleId, name = Name, sex = Sex, lev = Lev, guild_bag = #guild_bag{id = Gid, name = GuildName}, face_id = FaceId, arena_power = Power, m_look = #m_look{use_id = LookId}, m_avatar = #m_avatar{used = AvatarBaseId}, max_power = MaxPower}) ->
    ChampionPower = formation:get_sys_formation_power(Role, ?FORMATION_SYS_TYPE_ARENA_CHAMPION),
    {_, FaceFile, FaceUpdateTime} = role_face:face_info(Role),
    {ok, #arena_role{id = RoleId, name = Name, sex = Sex, lev = Lev, gid = Gid, gname = GuildName, time = date:unixtime(), face = FaceId, power = Power, champion_power = ChampionPower, lookid = LookId, avatar_id = AvatarBaseId, max_power = MaxPower, face_update_time = FaceUpdateTime, face_file = FaceFile}};

%% @doc 转换成众神战场成员信息
do(zs_war_role, #role{id = Rid, name = Name, lev = Lev, face_id = FaceId, pid = Pid, power = Power, max_power = MaxPower, m_avatar = #m_avatar{used = AvatarId}, guild_bag = #guild_bag{id = Gid, name = GName}, m_look = #m_look{use_id = LookId}}) ->
    {ok, #zs_war_role{id = Rid, name = Name, lev = Lev, face = FaceId, pid = Pid, power = Power, max_power = MaxPower, lookid = LookId, group = zs_war_data:get_group(Lev), avatar_id = AvatarId, gid = Gid, gname = GName, arena_rank = util:if_val(arena_lib:role_rank(Rid), 0, 99999)}};

%% @doc 转换成天梯赛
do(sky_ladder_role, Role = #role{id = RoleId, name = Name, sex = Sex, lev = Lev, guild_bag = #guild_bag{id = Gid, name = GuildName}, face_id = FaceId, power = Power, m_look = #m_look{use_id = LookId}, m_avatar = #m_avatar{used = AvatarBaseId}, m_vip = #m_vip{lev = VipLev}}) ->
    {_, FaceFile, FaceUpdateTime} = role_face:face_info(Role),
    {ok, #sky_ladder_role{id = RoleId, name = Name, sex = Sex, lev = Lev, vip = VipLev, gid = Gid, gname = GuildName, time = date:unixtime(), face = FaceId, power = Power, lookid = LookId, avatar_id = AvatarBaseId, face_update_time = FaceUpdateTime, face_file = FaceFile}};

%% @doc 转换成跨服竞技场
do(arena_cluster_role, Role = #role{id = RoleId, name = Name, sex = Sex, lev = Lev, guild_bag = #guild_bag{id = Gid, name = GuildName}, face_id = FaceId, arena_power = Power, m_look = #m_look{use_id = LookId}, m_avatar = #m_avatar{used = AvatarBaseId}, max_power = MaxPower}) ->
    {_, FaceFile, FaceUpdateTime} = role_face:face_info(Role),
    Ext = util:if_true(FaceUpdateTime > 0, [{?arena_cluster_role_ext_face, {FaceUpdateTime, FaceFile}}], []),
    {ok, #arena_cluster_role{id = RoleId, name = Name, sex = Sex, lev = Lev, gid = Gid, gname = GuildName, time = date:unixtime(), face = FaceId, power = Power, lookid = LookId, avatar_id = AvatarBaseId, max_power = MaxPower, score = arena_cluster_data:get_const(init_score), ext = Ext}};

%% @doc 邀请码绑定信息
do(invite_code_bind, #role{id = RoleId, name = Name, sex = Sex, lev = Lev, face_id = FaceId, power = Power, m_avatar = #m_avatar{used = AvatarBaseId}, m_vip = #m_vip{lev = VipLev}, account = Account, reg_idfa = RegIdfa, reg_ip = RegIp}) ->
    Now = date:unixtime(),
    {ok, #invite_code_bind{role_id = RoleId, name = Name, sex = Sex, lev = Lev, vip = VipLev, time = Now, login_time = Now, face = FaceId, power = Power, avatar_bid = AvatarBaseId, account = Account, reg_idfa = RegIdfa, reg_ip = RegIp}};

%% @doc 邀请码绑定信息
do(home_rand_visit, Role = #role{id = RoleId, name = Name, sex = Sex, lev = Lev, face_id = FaceId, power = Power, m_home = #m_home{soft = Soft}}) ->
    Now = date:unixtime(),
    {_, FaceFile, FaceUpdateTime} = role_face:face_info(Role),
    {ok, #home_rand_visit{id = RoleId, name = Name, sex = Sex, lev = Lev, face = FaceId, face_file = FaceFile, face_update_time = FaceUpdateTime, power = Power, last_login = Now, soft = Soft}};

do(_Type, _Role) ->
    ?ERR("错误转换类型:~w", [_Type]),
    {error, _Type}.

%% 获取所有上阵伙伴
get_partner_in_formation(_Role = #role{m_formation = #m_formation{all_lineups = Lines, sys_formations = SysFormations}}) ->
    PMap = do_get_partner_in_formation(Lines, #{}),
    do_get_partner_in_formation(SysFormations, PMap).
do_get_partner_in_formation([], PMap) ->
    PMap;
do_get_partner_in_formation([#m_arena_elite_defens{formations = Formations} | T], PMap) ->
    PosInfo = lists:flatten([PosInfo1 || {_, _, PosInfo1, _} <- Formations]),
    NewPMap = do_get_partner_in_formation(PosInfo, PMap),
    do_get_partner_in_formation(T, NewPMap);
do_get_partner_in_formation([#formation_lineup{pos_info = PosInfo} | T], PMap) ->
    NewPMap = do_get_partner_in_formation(PosInfo, PMap),
    do_get_partner_in_formation(T, NewPMap);
do_get_partner_in_formation([#formation_sys{pos_info = PosInfo} | T], PMap) ->
    NewPMap = do_get_partner_in_formation(PosInfo, PMap),
    do_get_partner_in_formation(T, NewPMap);
do_get_partner_in_formation([#formation_pos{id = PId} | T], PMap) when PId > 0 ->
    NewPMap = maps:put(PId, 1, PMap),
    do_get_partner_in_formation(T, NewPMap);
do_get_partner_in_formation([{_Pos, PId} | T], PMap) when PId > 0 ->
    NewPMap = maps:put(PId, 1, PMap),
    do_get_partner_in_formation(T, NewPMap);
do_get_partner_in_formation([PId | T], PMap) when is_integer(PId) andalso PId > 0 ->
    NewPMap = maps:put(PId, 1, PMap),
    do_get_partner_in_formation(T, NewPMap);
do_get_partner_in_formation([_ | T], PMap) ->
    do_get_partner_in_formation(T, PMap).
