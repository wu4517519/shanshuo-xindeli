%%----------------------------------------------------
% 角色信息查看 相关
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(role_view).
-export([
     find/3
     ,find_attr/2
     ,pack/4
     ,to_attr_ext_data/4
]).
-include("common.hrl").
-include("role.hrl").
-include("partner.hrl").
-include("guild.hrl").
-include("vip.hrl").
-include("combat.hrl").
-include("avatar.hrl").
-include("dungeon.hrl").
-include("arena.hrl").
-include("rank.hrl").
-include("star.hrl").
-include("arena_elite.hrl").
-include("guild_skill.hrl").
-include("halidom.hrl").
-include("var.hrl").
-include("role_room.hrl").
-include("honor.hrl").
-include("formation.hrl").
-include("resonate.hrl").
-include("sprite.hrl").
-include("hallows.hrl").

%% @doc 角色信息查看
-spec find(#role{}, role_id(), atom()) -> ok | false.
find(Role = #role{id = RoleId}, RoleId, Type) ->
    pack(Role, get('@conn_pid'), Type, #{});
find(Role = #role{id = RoleId}, TarRid, Type) ->
    IsFans = util:if_true(role_room:is_fanse(Role, TarRid), ?true, ?false),
    IsFriend = util:if_true(friend_lib:is_friend(Role, TarRid), ?true, ?false),
    case role_query:pid(by_id, TarRid) of
        {ok, Pid} ->
            role:apply(async, Pid, {?MODULE, pack, [get('@conn_pid'), Type, #{is_fans => IsFans, is_friend => IsFriend, role_id => RoleId}]}),
            ok;
        _ ->
            case role_robot:get_role(TarRid) of
                {ok, Robot} ->
                    pack(Robot, get('@conn_pid'), Type, #{is_fans => IsFans, is_friend => IsFriend, role_id => RoleId});
                _ ->
                    role:pack_send(12741, {?T("角色不存在")}),
                    false
            end
    end.

%% @doc 查看额外属性
find_attr(Role, PartnerId) ->
    case partner_lib:get_partner(Role, PartnerId) of
        P = #partner{all_attr = AllAttr} ->
            ExtData = to_attr_ext_data([guild_skill, halidom, guild_break_attr, guild_break_skill], Role, P, []),
            sys_conn:pack_send(11063, {PartnerId, AllAttr, ExtData}),
            ok;
        _ ->
            skip
    end.

%% @doc 打包推送相关信息
-spec pack(#role{}, pid(), atom(), atom()) -> ok.
pack(Role = #role{}, ConnPid, {partner, PartnerId}, _Maps) ->
    case partner_lib:get_partner(Role, PartnerId) of
        false ->
            sys_conn:pack_send(ConnPid, 12741, {?T("伙伴不存在")});
        P ->
            sys_conn:pack_send(ConnPid, 11061, partner_share:to_share_data(Role, P))
    end,
    ok;
pack(Role = #role_robot{partners = Partners}, ConnPid, {partner, PartnerId}, _Maps) ->
    case lists:keyfind(PartnerId, #partner.id, Partners) of
        false ->
            sys_conn:pack_send(ConnPid, 12741, {?T("伙伴不存在")});
        P ->
            sys_conn:pack_send(ConnPid, 11061, partner_share:to_share_data(Role, P)),
            ok
    end,
    ok;
pack(Role = #role{id = RoleId = {Rid, SrvId}, m_dungeon = #m_dungeon{max_dun_id = MaxDunId}, m_star_tower = #m_star_tower{max_tower = MaxTower},
    partner_bag = #partner_bag{partner_list = PatrtnerList}, m_vip = #m_vip{lev = VipLev}, name = Name, city = City, lev = Lev, m_formation = #m_formation{sys_formations = SysFormations},
    face_id = FaceId, m_avatar = #m_avatar{used = AvatarBaseId}, power = Power, guild_bag = #guild_bag{id = {Gid, GSrvid}, name = Gname},
    sex = Sex, m_arena_elite = #m_arena_elite{lev = EliteLev}, m_room = #m_room{city_id = CityId, room_bbs_set = BbsSet, use_badges = UseBadges, honor_badges = Honors, fanse_list = FanseList}, m_honor = #m_honor{used = Honor},
    backdrop_id = BackdropId},
    ConnPid, base_info, Maps) ->
    PL = [partner_lib:get_partner(Role, IdT)|| IdT <- formation_lib:list_partners(Role) ],
    PList = [{Id,Bid,Lev1,Star,Quality,0, UseSkin, util:if_true(EndTime > 0, 1, 0), Resonate_lev} || #partner{id = Id, bid=Bid, lev=Lev1, star=Star, quality=Quality, use_skin = UseSkin, end_time = EndTime, resonate_lev = Resonate_lev} <- PL],
    RoomPL = case lists:keyfind(?FORMATION_SYS_TYPE_ROLE_ROOM, #formation_sys.id, SysFormations) of
             false ->
                 #formation_sys{pos_info = PosInfo} = formation:get_sys_formation(Role, ?FORMATION_SYS_TYPE_CHAPTER),
                 [{partner_lib:get_partner(Role, IdT), Pos}|| #formation_pos{pos = Pos, id = IdT} <- PosInfo ];
             #formation_sys{pos_info = PosInfo} ->
                 [{partner_lib:get_partner(Role, IdT), Pos}|| #formation_pos{pos = Pos, id = IdT} <- PosInfo ]
         end,
    RoomPList = [{Id,Bid,Lev1,Star,Quality,0, UseSkin, Pos, util:if_true(EndTime > 0, 1, 0), Resonate_lev} || {#partner{id = Id, bid=Bid, lev=Lev1, star=Star, quality=Quality, use_skin = UseSkin, end_time = EndTime, resonate_lev = Resonate_lev}, Pos} <- RoomPL],
    Cache = #{power => Power, max_dun_id => MaxDunId, partner_num => length(PatrtnerList), max_tower => MaxTower},
    HonorList = get_honor([power, dungeon, star_tower], {Rid, SrvId}, Cache, []),
%%    IsShowVip = var:get_var(Role, other, ?var_other_is_show_vip, 0),
%%    NewIsShowVip = util:if_true(Lev >= vip_data:get_const(vip_hide_lev), IsShowVip, 0),
    IsFans = maps:get(is_fans, Maps, ?false),
    IsFriend = maps:get(is_friend, Maps, ?false),
    WatchRoleId = maps:get(role_id, Maps, {0, <<>>}),
    IsBeFans = util:if_true(lists:member(WatchRoleId, FanseList), ?true, ?false),
    FansNum = role_room_mgr:get_fans_num(RoleId),
    FansRank = role_room_mgr:get_role_rank(RoleId),
    NewIsShowVip = 0,

    Fun = fun({Pos, Id}, Acc) ->
        BadgesTime =
            case lists:keyfind(Id, #room_honor_badges.id, Honors) of
                #room_honor_badges{time = Temp} -> Temp;
                _ -> date:unixtime()
            end,
        [{Pos, Id, BadgesTime}|Acc]
          end,
    PushUseBadges = lists:foldl(Fun, [], UseBadges),
    IsOpenHome = util:if_true(home:check_open(Role), ?true, ?false),

    {SpriteLev, Sprites} = sprite_tree:get_sprite_lev(Role),
    {_, FaceFile, FaceUpdateTime} = role_face:face_info(Role),

    sys_conn:pack_send(ConnPid, 10315, {Rid,SrvId,Name,Gname,Lev,util:if_true(holiday_return_new:is_return(RoleId) =:= ?true, FaceId * 10000, FaceId),Power,EliteLev,PList, RoomPList, Gid, GSrvid, AvatarBaseId, Sex, City,
        VipLev, NewIsShowVip, HonorList, IsFriend, IsFans, IsBeFans, FansNum, FansRank, CityId, Honor, PushUseBadges, BbsSet, BackdropId, IsOpenHome,
        SpriteLev, Sprites, FaceFile, FaceUpdateTime}),
    ok;
pack(Role = #role_robot{id = RoleId = {Rid, SrvId}, vip_lev = VipLev, city = City, max_dun_id = MaxDunId, max_star_tower = MaxTower, name = Name,
    lev = Lev, face_id = FaceId, avatar_bid = AvatarBaseId, power = Power, gname = Gname, pos_info = PIds, partners = PL,room_bbs_set = BbsSet, m_formation = #m_formation{sys_formations = SysFormations},
    gid = {Gid, Gsrvid}, sex = Sex, elite_lev = EliteLev, city_id = CityId, honor = Honor, use_badges = UseBadges, honor_badges = Honors, fanse_list = FanseList,
    backdrop_id = BackdropId, is_open_home = IsOpenHome}, ConnPid, base_info, Maps) ->
    PList = [{Id,Bid,Lev1,Star,Quality,0, UseSkin, util:if_true(EndTime > 0, 1, 0), Resonate_lev} || #partner{id = Id, bid=Bid, lev=Lev1, star=Star, quality=Quality, use_skin = UseSkin, end_time = EndTime, resonate_lev = Resonate_lev} <- PL, lists:member(Id, PIds)],
    RoomPL = case lists:keyfind(?FORMATION_SYS_TYPE_ROLE_ROOM, #formation_sys.id, SysFormations) of
                 false ->
                     #formation_sys{pos_info = PosInfo} = formation:get_sys_formation(Role, ?FORMATION_SYS_TYPE_CHAPTER),
                     [{partner_lib:get_partner(Role, IdT), Pos}|| #formation_pos{pos = Pos, id = IdT} <- PosInfo ];
                 #formation_sys{pos_info = PosInfo} ->
                     [{partner_lib:get_partner(Role, IdT), Pos}|| #formation_pos{pos = Pos, id = IdT} <- PosInfo ]
             end,
    RoomPList = [{Id,Bid,Lev1,Star,Quality,0, UseSkin, Pos, util:if_true(EndTime > 0, 1, 0), Resonate_lev} || {#partner{id = Id, bid=Bid, lev=Lev1, star=Star, quality=Quality, use_skin = UseSkin, end_time = EndTime, resonate_lev = Resonate_lev}, Pos} <- RoomPL],
    Cache = #{power => Power, max_dun_id => MaxDunId, partner_num => length(PL), max_tower => MaxTower},
    HonorList = get_honor([power, dungeon, star_tower], {Rid, SrvId}, Cache, []),
%%    NewIsShowVip = util:if_true(Lev >= vip_data:get_const(vip_hide_lev), IsShowVip, 0),
    IsFans = maps:get(is_fans, Maps, ?false),
    IsFriend = maps:get(is_friend, Maps, ?false),
    WatchRoleId = maps:get(role_id, Maps, {0, <<>>}),
    IsBeFans = util:if_true(lists:member(WatchRoleId, FanseList), ?true, ?false),
%%    FansNum = role_room_mgr:get_fans_num(RoleId),
%%    FansRank = role_room_mgr:get_role_rank(RoleId),
    FansNum = cluster_lib:call(SrvId, role_room_mgr, get_fans_num, [RoleId]),
    FansRank = cluster_lib:call(SrvId, role_room_mgr, get_role_rank, [RoleId]),

    Fun = fun({Pos, Id}, Acc) ->
        BadgesTime =
        case lists:keyfind(Id, #room_honor_badges.id, Honors) of
            #room_honor_badges{time = Temp} -> Temp;
            _ -> date:unixtime()
        end,
        [{Pos, Id, BadgesTime}|Acc]
    end,
    PushUseBadges = lists:foldl(Fun, [], UseBadges),

    {SpriteLev, Sprites} = sprite_tree:get_sprite_lev(Role),

    NewIsShowVip = 0,
    {_, FaceFile, FaceUpdateTime} = role_face:face_info(Role),
    sys_conn:pack_send(ConnPid, 10315, {Rid,SrvId,Name,Gname,Lev,util:if_true(holiday_return_new:is_return(RoleId) =:= ?true, FaceId * 10000, FaceId),Power,EliteLev,PList, RoomPList, Gid, Gsrvid, AvatarBaseId, Sex, City,
        VipLev, NewIsShowVip, HonorList, IsFriend, IsFans, IsBeFans, FansNum, FansRank, CityId, Honor, PushUseBadges, BbsSet, BackdropId, IsOpenHome,
        SpriteLev, Sprites, FaceFile, FaceUpdateTime}),
    ok;
pack(Role = #role{m_hallows = #m_hallows{hallows_list = HallowsList}}, ConnPid, {hallows, Type}, _Maps) ->
    case formation:get_sys_formation(Role, Type) of
        #formation_sys{hallows_id = HallowsId} when HallowsId > 0 ->
            case lists:keyfind(HallowsId, #hallows.id, HallowsList) of
                Hallow = #hallows{base_attr = BaseAttr, add_attr = AddAttr, skill = Skills} ->
                    NewHallow = Hallow#hallows{add_attr = to_cli_add_attr(list_util:mix_key_val(BaseAttr, AddAttr)), skill = to_cli_skill(Skills)},
                    sys_conn:pack_send(ConnPid, 24136, {NewHallow});
                _ ->
                    sys_conn:pack_send(ConnPid, 12741, {?T("神器不存在")})
            end;
        _ ->
            sys_conn:pack_send(ConnPid, 12741, {?T("神器不存在")})
    end,
    ok;
pack(Role = #role_robot{m_hallows = #m_hallows{hallows_list = HallowsList}}, ConnPid, {hallows, Type}, _Maps) ->
    case formation:get_sys_formation(Role, Type) of
        #formation_sys{hallows_id = HallowsId} when HallowsId > 0 ->
            case lists:keyfind(HallowsId, #hallows.id, HallowsList) of
                Hallow = #hallows{base_attr = BaseAttr, add_attr = AddAttr, skill = Skills} ->
                    NewHallow = Hallow#hallows{add_attr = to_cli_add_attr(list_util:mix_key_val(BaseAttr, AddAttr)), skill = to_cli_skill(Skills)},
                    sys_conn:pack_send(ConnPid, 24136, {NewHallow});
                _ ->
                    sys_conn:pack_send(ConnPid, 12741, {?T("神器不存在")})
            end;
        _ ->
            sys_conn:pack_send(ConnPid, 12741, {?T("神器不存在")})
    end,
    ok;
pack(_Role, _ConnPid, _Type, _Maps) ->
    ?ERR("没有定义相关的查看类型:~w, type:~w", [_ConnPid, _Type]),
    ok.

get_honor([], _RoleId, _Cache, L) ->
    L;
get_honor([power|Other], RoleId, Cache = #{power := Power}, L) ->
    Rank = rank:idx(?rank_role_power, RoleId),
    get_honor(Other, RoleId, Cache, [{?role_honor_power, Power, Rank}|L]);
get_honor([dungeon|Other], RoleId, Cache = #{max_dun_id := MaxDunId}, L) ->
    Rank = rank:idx(?rank_dungeon, RoleId),
    get_honor(Other, RoleId, Cache, [{?role_honor_dungeon, MaxDunId, Rank}|L]);
get_honor([arena|Other], RoleId, Cache, L) ->
    {Rank, Score} =
    case arena_lib:get_role(RoleId) of
        {ok, #arena_role{rank = Rank0, score = Score0}} ->
            {Rank0, Score0};
        _ ->
            {0, arena_data:get_const(init_score)}
    end,
    get_honor(Other, RoleId, Cache, [{?role_honor_arena, Score, Rank}|L]);
get_honor([partner|Other], RoleId, Cache = #{partner_num := Num}, L) ->
    Rank = 0,
    get_honor(Other, RoleId, Cache, [{?role_honor_partner_num, Num, Rank}|L]);
get_honor([star_tower|Other], RoleId, Cache = #{max_tower := MaxTower}, L) ->
    Rank = rank:idx(?rank_star_tower, RoleId),
    get_honor(Other, RoleId, Cache, [{?role_honor_star_tower, MaxTower, Rank}|L]).

to_attr_ext_data([], _Role, _P, L) ->
    L;
to_attr_ext_data([guild_skill| Other], Role = #role{m_guild_skill = #m_guild_skill{groups = Groups}}, P = #partner{type = Career}, L) ->
    GSLev = case lists:keyfind(Career, #guild_skill_group.career, Groups) of
              #guild_skill_group{skill_ids = SkillIds, group_ids = GroupIds} -> length(GroupIds) * 6 + length(SkillIds);
              _ -> 0
          end,
    to_attr_ext_data(Other, Role, P, [{?partner_ext_attr_guild_skill, GSLev} | L]);
to_attr_ext_data([halidom| Other], Role = #role{m_halidom = #m_halidom{list = Halidoms}}, P = #partner{camp_type = CampType}, L) ->
    {HStep, HLev} = case lists:keyfind(CampType, #halidom.id, Halidoms) of
                #halidom{step = StepT, lev = LevT} -> {StepT, LevT};
                _ -> {0, 0}
            end,
    to_attr_ext_data(Other, Role, P, [{?partner_ext_attr_halidom_lev, HLev}, {?partner_ext_attr_halidom_step, HStep} | L]);
to_attr_ext_data([resonate_lev| Other], Role = #role{lev = RoleLev, m_resonate = #m_resonate{lev = Lev}}, P, L) ->
    CliLev = util:if_true(RoleLev >= resonate_data:get_const(open_lev), Lev, 0),
    to_attr_ext_data(Other, Role, P, [{?partner_ext_attr_resonate_lev, CliLev} | L]);
to_attr_ext_data([guild_break_attr | Other], Role = #role{m_guild_skill = #m_guild_skill{break_groups = BreakGroups}}, P = #partner{type = Career}, L) ->
    GSLev = case lists:keyfind(Career, #guild_skill_break_group.career, BreakGroups) of
                #guild_skill_break_group{attr_formation = AttrFormation} ->
                    AllLev = lists:sum([Lev || {_Id, Lev} <- AttrFormation]),
                    AllLev;
                _ ->
                    0
            end,
    to_attr_ext_data(Other, Role, P, [{?partner_ext_attr_guild_break_attr, GSLev} | L]);
to_attr_ext_data([guild_break_skill | Other], Role = #role{m_guild_skill = #m_guild_skill{break_groups = BreakGroups}}, P = #partner{type = Career}, L) ->
    GSLev = case lists:keyfind(Career, #guild_skill_break_group.career, BreakGroups) of
                #guild_skill_break_group{skill_formation = {_Id, Lev}} ->
                    Lev;
                _ ->
                    0
            end,
    to_attr_ext_data(Other, Role, P, [{?partner_ext_attr_guild_break_skill, GSLev} | L]);
to_attr_ext_data([guild_skill| Other], Role = #role_robot{m_guild_skill = #m_guild_skill{groups = Groups}}, P = #partner{type = Career}, L) ->
    GSLev = case lists:keyfind(Career, #guild_skill_group.career, Groups) of
                #guild_skill_group{skill_ids = SkillIds, group_ids = GroupIds} -> length(GroupIds) * 6 + length(SkillIds);
                _ -> 0
            end,
    to_attr_ext_data(Other, Role, P, [{?partner_ext_attr_guild_skill, GSLev} | L]);
to_attr_ext_data([halidom| Other], Role = #role_robot{m_halidom = #m_halidom{list = Halidoms}}, P = #partner{camp_type = CampType}, L) ->
    {HStep, HLev} = case lists:keyfind(CampType, #halidom.id, Halidoms) of
                        #halidom{step = StepT, lev = LevT} -> {StepT, LevT};
                        _ -> {0, 0}
                    end,
    to_attr_ext_data(Other, Role, P, [{?partner_ext_attr_halidom_lev, HLev}, {?partner_ext_attr_halidom_step, HStep} | L]);
to_attr_ext_data([resonate_lev| Other], Role = #role_robot{lev = RoleLev, m_resonate_lev = Lev}, P, L) ->
    CliLev = util:if_true(RoleLev >= resonate_data:get_const(open_lev), Lev, 0),
    to_attr_ext_data(Other, Role, P, [{?partner_ext_attr_resonate_lev, CliLev} | L]);
to_attr_ext_data([guild_break_attr | Other], Role = #role_robot{m_guild_skill = #m_guild_skill{break_groups = BreakGroups}}, P = #partner{type = Career}, L) ->
    GSLev = case lists:keyfind(Career, #guild_skill_break_group.career, BreakGroups) of
                #guild_skill_break_group{attr_formation = AttrFormation} ->
                    AllLev = lists:sum([Lev || {_Id, Lev} <- AttrFormation]),
                    AllLev;
                _ ->
                    0
            end,
    to_attr_ext_data(Other, Role, P, [{?partner_ext_attr_guild_break_attr, GSLev} | L]);
to_attr_ext_data([guild_break_skill | Other], Role = #role_robot{m_guild_skill = #m_guild_skill{break_groups = BreakGroups}}, P = #partner{type = Career}, L) ->
    GSLev = case lists:keyfind(Career, #guild_skill_break_group.career, BreakGroups) of
                #guild_skill_break_group{skill_formation = {_Id, Lev}} ->
                    Lev;
                _ ->
                    0
            end,
    to_attr_ext_data(Other, Role, P, [{?partner_ext_attr_guild_break_skill, GSLev} | L]).

%% 统合圣器各属性，用于客户端显示
to_cli_add_attr(AddAttr) ->
    [{attr_data:atom_to_int(K), V}||{K, V} <- AddAttr].
to_cli_skill(Skills) ->
    case Skills of
        [_ | _] ->  [Sk#hallows_skill{skill_bid = 0}  || Sk = #hallows_skill{} <- Skills];
        _ ->
            [#hallows_skill{pos = 1}]
    end.
