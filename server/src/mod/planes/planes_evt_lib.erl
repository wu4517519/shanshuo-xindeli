%%----------------------------------------------------
%% 事件具体处理
%%
%% @author linguohui
%%----------------------------------------------------
-module(planes_evt_lib).
-export([
    collective_reply/3
    ,combat/6
    ,do_match_by_power/4
    ,combat_over/4
    ,hide/3
    ,do_reward/3
    ,exchange_tile/3
    ,walk_floor/3
    ,buff_special_ext/2
    ,get_name/1
    ,gen_objects/1
]).
-include("common.hrl").
-include("role.hrl").
-include("partner.hrl").
-include("planes.hrl").
-include("combat.hrl").
-include("formation.hrl").
-include("arena.hrl").
-include("item.hrl").
-include_lib("stdlib/include/ms_transform.hrl").
-include_lib("game_assets.hrl").

%%获得事件名字 用于日志上报
get_name(Type) ->
    case Type of
        ?planes_event_blank ->
            ?LS("空事件");
        ?planes_event_monster ->
            ?LS("怪物");
        ?planes_event_guard ->
            ?LS("守卫");
        ?planes_event_collective_reply ->
            ?LS("复活泉");
        ?planes_event_loan_partner ->
            ?LS("英雄租借");
        ?planes_event_businessman ->
            ?LS("商人");
        ?planes_event_select_buff ->
            ?LS("遗物");
        ?planes_event_collective_reply2 ->
            ?LS("复活祭坛");
        _ ->
            ?LS("未知事件")
    end.

%%隐藏格子
hide(PlanesFloor, 0, _Label) ->
    {PlanesFloor, []};
hide(PlanesFloor = #planes_floor{tile_list = TileList}, GroupId, Label) ->
    {NewTileList, ChangeTileList} = do_hide(TileList, GroupId, [], [], Label),
    NewPlanesFloor = PlanesFloor#planes_floor{tile_list = NewTileList},
    {NewPlanesFloor, ChangeTileList}.

%%执行奖励
do_reward(Role, [], _Type) ->
    Role;
do_reward(Role = #role{lev = Lev}, [Id | Rest], Type) ->
    case planes_data:get_reward({Id, Lev}) of
        {?planes_reward_item, RewardList} when is_list(RewardList) ->
            NewItems = case planes:is_open_holiday(Role) of
                           ?true ->
                               AddItems = [{ItemId1, util:ufloor(Num1 * 0.1)} ||{ItemId1, Num1} <- RewardList, ItemId1 =:= ?assets_expedition_medal],
                               item_lib:merge(AddItems, RewardList);
                           _ ->
                               RewardList
                       end,
            Gain = format:val_to_gain(NewItems, planes),
            case Type =:= ?planes_event_monster orelse Type =:= ?planes_event_guard of
                true ->
                    case role_gain:do(Role, Gain) of
                        {ok, GainRole} ->
                            log:log_gain(Gain, Role, GainRole, ?LS("位面探险"), ?LS("获得奖励")),
                            do_reward(GainRole, Rest, Type);
                        _ ->
                            ?INFO("奖励获得失败玩家~ts 事件类型~w, 奖励id~w",[Role#role.name, Type, Id]),
                            do_reward(Role, Rest, Type)
                    end;
                _ ->
                    case role_gain:do_notice(Role, Gain) of
                        {ok, GainRole} ->
                            log:log_gain(Gain, Role, GainRole, ?LS("位面探险"), ?LS("获得奖励")),
                            do_reward(GainRole, Rest, Type);
                        _ ->
                            ?INFO("奖励获得失败玩家~ts 事件类型~w, 奖励id~w",[Role#role.name, Type, Id]),
                            do_reward(Role, Rest, Type)
                    end
            end;
        {?planes_reward_drop, DropList} when is_list(DropList) ->
            RewardList =
                case drop_lib:common_drop(Role, DropList) of
                    [{_, DropItems, _, _}] ->
                        [{Bid, Val} || {Bid, _, Val} <- DropItems];
                    _ ->
                        []
                end,
            Gain = format:val_to_gain(RewardList, planes),
            case role_gain:do_notice(Role, Gain) of
                {ok, GainRole} ->
                    log:log_gain(Gain, Role, GainRole, ?LS("位面探险"), ?LS("获得奖励")),
                    do_reward(GainRole, Rest, Type);
                _ ->
                    ?INFO("奖励获得失败玩家~ts 事件类型~w, 奖励id~w",[Role#role.name, Type, Id]),
                    do_reward(Role, Rest, Type)
            end;
        _ ->
            ?INFO("奖励配置错误玩家~ts 事件类型~w, 奖励id~w",[Role#role.name, Type, Id]),
            do_reward(Role, Rest, Type)
    end;
do_reward(Role, _RewardList, _Type) ->
    ?INFO("奖励配置错误玩家~ts 事件类型~w",[Role#role.name, _Type]),
    Role.

%%转换id
exchange_tile(PlanesFloor, PlanesTile, ExchangeId) ->
    NewPlanesTile = PlanesTile#planes_tile{combat_power = 0, evt_id = ExchangeId, ext = [], defend_radio = [],
        is_walk = ?false, is_hide = ?false, is_business = ?false},
    case planes_data:get_event_type(ExchangeId) of
        ?planes_event_select_buff ->
            NewPlanesFloor = PlanesFloor#planes_floor{is_treasure = ?true},
            {NewPlanesFloor, NewPlanesTile};
        _ ->
            {PlanesFloor, NewPlanesTile}
    end.

%%行走
walk_floor(PlanesFloor = #planes_floor{tile_list = TileList, floor = Floor, difficulty = Difficulty, fight_ids = FightIds},
    PlanesTile = #planes_tile{evt_id = 0, label = {Line, Index}}, Role = #role{max_power = MaxPower}) ->
    ShowLine = ?planes_show_combat_line + Line,
    put(fight_ids, FightIds),
    {NewTileList, PushTileList} = show_combat_tile(TileList, ShowLine, [], [], Role, Floor, Difficulty),
    NewFightIds =
    case get(fight_ids) of
        FightIds1 when is_list(FightIds1) ->
            FightIds1;
        _ ->
            []
    end,
    NewPlanesFloor = PlanesFloor#planes_floor{line = Line, index = Index, tile_list = NewTileList, fight_ids = NewFightIds},
    NewPlanesTile = PlanesTile#planes_tile{is_walk = ?true},
    log:save(join, {Role, ?LS("新版位面"), util:fbin(?LS("完成~w层-~w行-~w"), [Floor, Line, Difficulty]), 1, MaxPower}),
    {NewPlanesFloor, NewPlanesTile, PushTileList};
walk_floor(PlanesFloor, PlanesTile, _Role) ->
    {PlanesFloor, PlanesTile, []}.

%%给比自身多两行的怪物事件初始化
show_combat_tile([], _ShowLine, TileList, PushList, _Role, _Floor, _Difficulty) ->
    {TileList, PushList};
show_combat_tile([Tile = #planes_tile{label = {TileLine, _}, ext = [], evt_id = EvtId} | Rest], ShowLine, TileList, PushList, Role, Floor, Difficulty)
    when TileLine + 1 =:= ShowLine orelse TileLine =:= ShowLine ->
    case planes_data:get_evt(EvtId) of
        #planes_evt_data{type = ?planes_event_monster} ->
            case planes:get_monster_tile(Tile, Role) of
                NewTile = #planes_tile{} ->
                    show_combat_tile(Rest, ShowLine, [NewTile | TileList], [NewTile | PushList], Role, Floor, Difficulty);
                _ ->
                    show_combat_tile(Rest, ShowLine, [Tile | TileList], PushList, Role, Floor, Difficulty)
            end;
%%        EvtData = #planes_evt_data{type = ?planes_event_guard} when TileLine =:= ShowLine ->
%%            case planes:get_guard_tile(Role, Tile, EvtData, Floor, Difficulty) of
%%                NewTile = #planes_tile{} ->
%%                    show_combat_tile(Rest, ShowLine, [NewTile | TileList], [NewTile | PushList], Role, Floor, Difficulty);
%%                _ ->
%%                    show_combat_tile(Rest, ShowLine, [Tile | TileList], PushList, Role, Floor, Difficulty)
%%            end;
        _ ->
            show_combat_tile(Rest, ShowLine, [Tile | TileList], PushList, Role, Floor, Difficulty)
    end;
show_combat_tile([Tile | Rest], ShowLine, TileList, PushList, Role, Floor, Difficulty) ->
    show_combat_tile(Rest, ShowLine, [Tile | TileList], PushList, Role, Floor, Difficulty);
show_combat_tile(Rest, _ShowLine, TileList, PushList, _Role, _Floor, _Difficulty) ->
    {Rest ++ TileList, PushList}.


%%执行英雄恢复事件
collective_reply(_, [], PushList) ->
    {[], PushList};
collective_reply([], PartnerList, PushList) ->
    {PartnerList, PushList};
collective_reply([{revive, ReviveRadio, AddRadio} | Rest], PartnerList, PushList) ->
    {_MaxHpPartnerList, HurtPartnerList, DiedPartnerList} = filter_partner(PartnerList, [], [], []),
    case DiedPartnerList of
        [] ->
            case HurtPartnerList of
                [] ->
                    collective_reply(Rest, PartnerList, PushList);
                _ ->
                    case  lists:keysort(2, HurtPartnerList) of
                        [{PartnerId, HpRadio}| _] ->
                            NewPartner = {PartnerId, min(100, HpRadio + AddRadio)},
                            NewPartnerList = lists:keyreplace(PartnerId, 1, PartnerList, NewPartner),
                            collective_reply(Rest, NewPartnerList, [NewPartner | PushList]);
                        _ ->
                            {false, ?T("没有英雄可选")}
                    end
            end;
        _ ->
            case util:rand_list(DiedPartnerList) of
                {PartnerId, HpRadio} ->
                    NewPartner = {PartnerId, min(100, HpRadio + ReviveRadio)},
                    NewPartnerList = lists:keyreplace(PartnerId, 1, PartnerList, NewPartner),
                    collective_reply(Rest, NewPartnerList, [NewPartner | PushList]);
                _ ->
                    {false, ?T("没有英雄可选")}
            end
    end;
collective_reply([{all_add_hp, Radio} | Rest], PartnerList, PushList) ->
    {_MaxHpPartnerList, HurtPartnerList, _DiedPartnerList} = filter_partner(PartnerList, [], [], []),
        case HurtPartnerList of
            [] ->
                collective_reply(Rest, PartnerList, PushList);
            _ ->
                {NewPartnerList, AddPushList} = add_hp(HurtPartnerList, PartnerList, Radio, []),
                collective_reply(Rest, NewPartnerList, AddPushList ++ PushList)
        end;
collective_reply([_ | _Rest], _PartnerList, _) ->
    {false, ?T("没有该类型的恢复")};
collective_reply(_, _PartnerList, _) ->
    {false, ?T("参数错误")}.

%%获得竞技场机器人数据
do_match_by_power(MinPower, MaxPower, FightIds, RoleLev) ->
    Fun = ets:fun2ms(fun(R = #arena_role{power = Power}) when Power >= MinPower andalso Power =< MaxPower -> R end),
    case ets:select(arena_role, Fun, 10) of
        {L1, _}  -> %% 根据条件搜索
            case [{ArenaId, ArenaName} || #arena_role{id = ArenaId, name = ArenaName} <- L1, not lists:member(ArenaId, FightIds)] of
                L2 = [_ | _] ->
                    filter_guard_max_arena_robot(L2, RoleLev);
                _ ->
                    false
            end;
        _ ->
            false
    end.

%%战斗接口
combat(Role, Planes, PlanesFloor = #planes_floor{floor = Floor}, PlanesTile = #planes_tile{label = Label}, Ext, EvtData = #planes_evt_data{ext = DataExt}) ->
    case check_combat([time, formation, partner, defend, fight], Role, Planes, PlanesFloor, PlanesTile, Ext, #{ext => DataExt}) of
        {ok, AtkGroup0, DefendList, BFormationType, TarName, NewFormationType, NewHallowsId, PosInfo, AllSkills} ->
            FormationLev = formation_lib:get_formation_lev(Role, NewFormationType),
            AtkGroup = sprite_tree:gen_fight_object_type(Role, ?FORMATION_SYS_TYPE_PLANES) ++ hallows_lib:gen_fight_object(Role, NewHallowsId) ++ AtkGroup0 ++ gen_objects({AllSkills}),
            CombatArgs = #{on_role_combat_end => {?MODULE, combat_over, [{Floor, Label, EvtData}]}
                ,formation => [{?COMBAT_GROUP_A, NewFormationType, FormationLev}, {?COMBAT_GROUP_B, BFormationType, 1}]
                ,target_role_name => TarName
                ,ext_args => [{is_show_panel, false}]},
            case combat_lib:start_combat(Role, ?COMBAT_TYPE_PLANES, AtkGroup, [DefendList], CombatArgs) of
                {ok, _CombatPid} ->
                    NewPlanes = Planes#m_planes{formation = {NewFormationType, PosInfo, NewHallowsId}},
                    {ok, Role, NewPlanes, PlanesFloor, PlanesTile};
                {false, Msg} ->
                    {false, Msg};
                _ ->
                    {false, ?T("无法发起战斗")}
            end;
        {false, Reason} ->
            {false, Reason}
    end.

%% @doc 战斗结束处理
-spec combat_over(#role{}, #combat_result{}, #combat{}, tuple()) -> {ok, #role{}}.
combat_over(Role = #role{m_planes = #m_planes{floor = 0}}, _, _, _) ->
    {ok, Role};
combat_over(Role = #role{id = RoleId, lev = RoleLev, partner_bag = #partner_bag{partner_list = PartnerList},
    m_planes = Planes = #m_planes{floor_list = FloorList, partners_hp_radio = PartnerRadio, load_partners = LoadPartners}},
    #combat_result{replay_id = ReplayId, result = Result = ?COMBAT_RESULT_WIN, a_stat_info = ARemainHp, b_stat_info = BRemainHp, total_hurt = Dps,
        hurt_statistics_a = PartnerDpsList, hurt_statistics = HurtStatistics},
    #combat{target_role_name = TargetName}, {Floor, Label, EvtData}) ->
    case lists:keyfind(Floor, #planes_floor.floor, FloorList) of
        PlanesFloor = #planes_floor{tile_list = TileList} ->
            case lists:keyfind(Label, #planes_tile.label, TileList) of
                PlanesTile = #planes_tile{defend_radio = DefendRadio} ->
                    PushRewardList = get_combat_reward_list(EvtData, RoleLev, Role),
                    NewDefendRadio = merge_target_hp(BRemainHp, DefendRadio),
                    NewPartnerRadio = merge_partner_hp(ARemainHp, RoleId, PartnerRadio),
                    NewPlanesTile = PlanesTile#planes_tile{defend_radio = NewDefendRadio},
                    BuffPlanes = #m_planes{reward_list = OldRewardList} = buff_special_ext(win , Planes),
                    NewRewardList = item_lib:merge(OldRewardList, PushRewardList),
                    NewPlanes = BuffPlanes#m_planes{partners_hp_radio = NewPartnerRadio, reward_list = NewRewardList, is_spar = ?false},
                    NewRole = planes_evt:click_tile_combat(Role, NewPlanes, PlanesFloor, NewPlanesTile, EvtData),
                    BestPartnerId =
                        case lists:reverse(lists:keysort(2, PartnerDpsList)) of
                            [{BestPartnerIdTemp, _}|_] -> BestPartnerIdTemp;
                            _ -> 0
                        end,
                    {BestPartnerId1, Bid1, Lev1, Star1, UseSkin1} =
                        case BestPartnerId >= 10000000 of
                            true ->
                                LoadId = BestPartnerId - 10000000,
                                case lists:keyfind(LoadId, #planes_load_partner.pos, LoadPartners) of
                                    #planes_load_partner{bid = Bid, lev = Lev, star = Star, use_skin = UseSkin} ->
                                        {0, Bid, Lev, Star, UseSkin};
                                    _ ->
                                        {0, 0, 0, 0, 0}
                                end;
                            _ ->
                                case lists:keyfind(BestPartnerId, #partner.id, PartnerList) of
                                    #partner{bid = Bid, lev = Lev, star = Star, use_skin = UseSkin} ->
                                        {BestPartnerId, Bid, Lev, Star, UseSkin};
                                    _ ->
                                        {BestPartnerId, 0, 0, 0, 0}
                                end
                        end,

                    planes:push(NewRole, 28608, {Result, Dps, BestPartnerId1, Bid1, Lev1, Star1, UseSkin1, TargetName, HurtStatistics, PushRewardList, Label, ReplayId}),
                    planes:push(NewRole, 28609, NewPartnerRadio),
                    planes:push(NewRole, 28625),
                    {ok, NewRole};
                _ ->
                    {ok, Role}
            end;
        _ ->
            {ok, Role}
    end;
combat_over(Role = #role{id = RoleId, lev = RoleLev, partner_bag = #partner_bag{partner_list = PartnerList},
    m_planes = Planes = #m_planes{floor = Floor, floor_list = FloorList, partners_hp_radio = PartnerRadio, load_partners = LoadPartners}},
    #combat_result{result = Result, replay_id = ReplayId, a_stat_info = ARemainHp, b_stat_info = BRemainHp, total_hurt = Dps, hurt_statistics_a = PartnerDpsList, hurt_statistics = HurtStatistics},
    #combat{target_role_name = TargetName}, {Floor, Label, EvtData = #planes_evt_data{type = Type, ext = Ext}}) ->
    case lists:keyfind(Floor, #planes_floor.floor, FloorList) of
        PlanesFloor = #planes_floor{tile_list = TileList, difficulty = Difficulty} ->
            case lists:keyfind(Label, #planes_tile.label, TileList) of
                PlanesTile = #planes_tile{defend_radio = DefendRadio, evt_id = EvtId} ->
                    NewDefendRadio = merge_target_hp(BRemainHp, DefendRadio),
                    NewPlanesTile = PlanesTile#planes_tile{defend_radio = NewDefendRadio},
                    NewPartnerRadio = merge_partner_hp(ARemainHp, RoleId, PartnerRadio),
                    NewPlanes = Planes#m_planes{partners_hp_radio = NewPartnerRadio, is_spar = ?false},

                    BestPartnerId =
                        case lists:reverse(lists:keysort(2, PartnerDpsList)) of
                            [{BestPartnerIdTemp, _}|_] -> BestPartnerIdTemp;
                            _ -> 0
                        end,
                    {BestPartnerId1, Bid1, Lev1, Star1, UseSkin1} =
                        case BestPartnerId >= 10000000 of
                            true ->
                                LoadId = BestPartnerId - 10000000,
                                case lists:keyfind(LoadId, #planes_load_partner.pos, LoadPartners) of
                                    #planes_load_partner{bid = Bid, lev = Lev, star = Star, use_skin = UseSkin} ->
                                        {0, Bid, Lev, Star, UseSkin};
                                    _ ->
                                        {0, 0, 0, 0, 0}
                                end;
                            _ ->
                                case lists:keyfind(BestPartnerId, #partner.id, PartnerList) of
                                    #partner{bid = Bid, lev = Lev, star = Star, use_skin = UseSkin} ->
                                        {BestPartnerId, Bid, Lev, Star, UseSkin};
                                    _ ->
                                        {BestPartnerId, 0, 0, 0, 0}
                                end
                        end,

                    case check_all_dead(BRemainHp) of
                        true ->
                            PushRewardList = get_combat_reward_list(EvtData, RoleLev, Role),
                            NewPlanes1 = #m_planes{reward_list = OldRewardList} = buff_special_ext(win, NewPlanes),
                            NewRewardList = item_lib:merge(OldRewardList, PushRewardList),
                            NewPlanes2 = NewPlanes1#m_planes{reward_list = NewRewardList},
                            NewRole = planes_evt:click_tile_combat(Role, NewPlanes2, PlanesFloor, NewPlanesTile, EvtData),

                            planes:push(NewRole, 28608, {Result, Dps, BestPartnerId1, Bid1, Lev1, Star1, UseSkin1, TargetName, HurtStatistics, PushRewardList, Label, ReplayId}),
                            planes:push(NewRole, 28609, NewPartnerRadio),
                            {ok, NewRole};
                        _ ->
                            NewRole1 =
                            case lists:keyfind(combat_time, 1, Ext) of
                                %%只有一次条件机会
                                {combat_time, _Time} ->
                                    NewRole = planes_evt:click_tile_combat_false(Role, NewPlanes, PlanesFloor, NewPlanesTile, EvtData),
                                    NewRole;
                                _ ->
                                    NewTileList = lists:keyreplace(Label, #planes_tile.label, TileList, NewPlanesTile),
                                    NewPlanesFloor = PlanesFloor#planes_floor{tile_list = NewTileList},
                                    NewFloorList = lists:keyreplace(Floor, #planes_floor.floor, FloorList, NewPlanesFloor),
                                    NewNewPlanes1 = NewPlanes#m_planes{floor_list = NewFloorList},
                                    NewRole = Role#role{m_planes = NewNewPlanes1},
                                    NewRole
                            end,
                            planes:push(NewRole1, 28609, NewPartnerRadio),
                            planes:push(NewRole1, 28608, {Result, Dps, BestPartnerId1, Bid1, Lev1, Star1, UseSkin1, TargetName, HurtStatistics, [], Label, ReplayId}),
                            LogName = get_name(Type),
                            log:save(task, {NewRole1, 0, EvtId, util:fbin(?LS("类型~ts-层数~w-难度~w"), [LogName, Floor, Difficulty]), 107, ?LS("新版位面事件"), ?LS("新版位面事件")}),
                            log:save(task, {NewRole1, 2, EvtId, util:fbin(?LS("类型~ts-层数~w-难度~w"), [LogName, Floor, Difficulty]), 107, ?LS("新版位面事件"), ?LS("新版位面事件")}),
                            {ok, NewRole1}
                    end;
                _ ->
                    {ok, Role}
            end;
        _ ->
            {ok, Role}
    end;
combat_over(Role, _, _, _) ->
    {ok, Role}.

%%新增遗物机制 使用眼泪和战斗胜利
buff_special_ext(item, Planes = #m_planes{buffs = Buffs, buffs_ext = BuffsExt}) ->
    NewBuffsExt = do_item_buff_ext(Buffs, BuffsExt),
    NewPlanes = Planes#m_planes{buffs_ext = NewBuffsExt},
    NewPlanes;
buff_special_ext(win, Planes = #m_planes{buffs = Buffs, buffs_ext = BuffsExt}) ->
    NewBuffsExt = do_win_buff_ext(Buffs, BuffsExt),
    NewPlanes = Planes#m_planes{buffs_ext = NewBuffsExt},
    NewPlanes;
buff_special_ext(_, Planes) ->
    Planes.

%%%===================================================================
%%% Internal functions
%%%===================================================================
%%给英雄加血量
add_hp([], PartnerList, _, AddPushList) ->
    {PartnerList, AddPushList};
add_hp([{PartnerId, HpRadio} | Rest], PartnerList, Radio, AddPushList) ->
    Partner = {PartnerId, min(100, HpRadio + Radio)},
    NewPartnerList = lists:keyreplace(PartnerId, 1, PartnerList, Partner),
    add_hp(Rest, NewPartnerList, Radio, [Partner | AddPushList]);
add_hp(_, PartnerList, _, AddPushList) ->
    {PartnerList, AddPushList}.

%%过滤英雄{满血英雄，受伤英雄，死亡英雄}
filter_partner([], MaxHpPartnerList, HurtPartnerList, DiedPartnerList) ->
    {MaxHpPartnerList, HurtPartnerList, DiedPartnerList};
filter_partner([Partner = {_, 0} | Rest], MaxHpPartnerList, HurtPartnerList, DiedPartnerList) ->
    filter_partner(Rest, MaxHpPartnerList, HurtPartnerList, [Partner | DiedPartnerList]);
filter_partner([Partner = {_, Radio} | Rest], MaxHpPartnerList, HurtPartnerList, DiedPartnerList) when Radio < 100 ->
    filter_partner(Rest,  MaxHpPartnerList, [Partner | HurtPartnerList], DiedPartnerList);
filter_partner([Partner = {_, _} | Rest], MaxHpPartnerList, HurtPartnerList, DiedPartnerList)->
    filter_partner(Rest, [Partner | MaxHpPartnerList], HurtPartnerList, DiedPartnerList);
filter_partner(_, MaxHpPartnerList, HurtPartnerList, DiedPartnerList) ->
    {MaxHpPartnerList, HurtPartnerList, DiedPartnerList}.

%%解析客户端战斗数据
get_pos_info([], OldPosInfo, OldFormationPos) ->
    {OldPosInfo, OldFormationPos};
get_pos_info([{?planes_proto28600_3, PartnerPos, PartnerId} | Rest], OldPosInfo,  OldFormationPos) ->
    get_pos_info(Rest, [{PartnerPos, PartnerId} | OldPosInfo], [{PartnerPos, PartnerId, ?planes_combat_partner_own} | OldFormationPos]);
get_pos_info([{?planes_proto28600_4, PartnerPos, PartnerId} | Rest], OldPosInfo, OldFormationPos) ->
    get_pos_info(Rest, [{PartnerPos, PartnerId} | OldPosInfo], [{PartnerPos, PartnerId, ?planes_combat_partner_loan} | OldFormationPos]);
get_pos_info([_ | Rest], OldPosInfo, OldFormationPos) ->
    get_pos_info(Rest, OldPosInfo, OldFormationPos);
get_pos_info(_, OldPosInfo, OldFormationPos) ->
    {OldPosInfo, OldFormationPos}.

%%检查战斗条件
check_combat([], _, _, _, _, _, #{atk_grop := AtkGroup, defend_list := DefendList, bformation_type := BFormationType, tarname := TarName,
    formation_type := NewFormationType, hallows_id := NewHallowsId, formation_pos := FormationPos, all_skills := AllSkills}) ->
    {ok, AtkGroup, DefendList, BFormationType, TarName, NewFormationType, NewHallowsId, FormationPos, AllSkills};
check_combat([time | Rest], Role, Planes, PlanesFloor, PlanesTile, Ext, Args) ->
    NextUpdateUnixtime = planes:get_next_update_unixtime(),
    Now = date:unixtime(),
    case Now =< (NextUpdateUnixtime - 600) of
        true ->
            check_combat(Rest, Role, Planes, PlanesFloor, PlanesTile, Ext, Args);
        _ ->
            {false, ?T("本轮位面征战已关闭，不能继续战斗，请等待下次重置")}
    end;
check_combat([formation | Rest], Role, Planes, PlanesFloor, PlanesTile, Ext, Args) ->
    %%战斗阵法
    NewFormationType =
        case lists:keyfind(?planes_proto28600_1, 1, Ext) of
            {_, FormationType, _} ->
                FormationType;
            _ ->
                1
        end,
    %%神器信息
    NewHallowsId =
        case lists:keyfind(?planes_proto28600_2, 1, Ext) of
            {_, HallowsId, _} ->
                HallowsId;
            _ ->
                0
        end,

    {PosInfo, FormationPos} = get_pos_info(Ext, [], []),
    FightPos = formation_lib:gen_fight_pos(PosInfo, NewFormationType),
    case planes:check_formation_pos_info(Role, NewFormationType, FormationPos, NewHallowsId) of
        {false, Reason} ->
            {false, Reason};
        {ok, []} ->
            {false, ?T("至少需要上阵一个英雄")};
        {ok, _NewPosInfo} ->
            check_combat(Rest, Role, Planes, PlanesFloor, PlanesTile, Ext, Args#{formation_type => NewFormationType,
                hallows_id => NewHallowsId, fight_pos => FightPos, formation_pos => FormationPos})
    end;
check_combat([partner | Rest], Role, Planes, PlanesFloor, PlanesTile, Ext, Args = #{formation_pos := FormationPos, fight_pos := FightPos}) ->
    case get_partner(Role, Planes, FormationPos, FightPos, [], []) of
        {ok, AtkGroup} ->
            check_combat(Rest, Role, Planes, PlanesFloor, PlanesTile, Ext, Args#{atk_grop => AtkGroup});
        {false, Reason} ->
            {false, Reason}
    end;
check_combat([defend | Rest], Role, Planes, PlanesFloor, PlanesTile = #planes_tile{ext = [DefendInformation], defend_radio = DefendRadio}, Ext, Args = #{ext := DataExt}) ->
    case get_fight_robot(Role, DefendInformation, DataExt) of
        {FormationType, Name, FOL0} ->
            DefendList = combat_lib:init_fight_object_hp(FOL0, DefendRadio),
            check_combat(Rest, Role, Planes, PlanesFloor, PlanesTile, Ext, Args#{defend_list => DefendList, bformation_type => FormationType, tarname => Name});
        {false, Reason} ->
            {false, Reason}
    end;
check_combat([fight | Rest], Role, Planes = #m_planes{buffs = Buffs, floor = Floor}, PlanesFloor, PlanesTile, Ext, Args) ->
    AllSkills = get_all_skills(Buffs, Floor, []),
    check_combat(Rest, Role, Planes, PlanesFloor, PlanesTile, Ext, Args#{all_skills => AllSkills});
check_combat(_, _, _, _, _, _, _) ->
    {false, ?T("战斗参数错误")}.

%%得到战斗怪物数据
%%自定义头像改版后守卫匹配到玩家的格式
get_fight_robot(_Role, {FightId, Name, _Face, _Lev, FormationType, PosInfo,
    {HallowsId, HallowsLev, HallowsSkillLev, HallowsLookId, AllLooksIds, HallowsLucky, HallowsSeal, HallowRefine},
    Partners, SpriteLev, SpriteBreakLev, Sprites, _FaceUpdateTime, _FaceFile}, _DataExt) when is_tuple(FightId) ->
    #formation_data{pos = FightPos} = formation_data:get_formation(FormationType),
    Fun = fun(FormationPos) ->
        to_formation_fight_info(FormationPos, FightPos)
          end,
    BFightPos = lists:filtermap(Fun, PosInfo),
    BFightPos1 = [{Pos, PId} || #formation_fight_info{fight_pos = Pos, id = PId} <- BFightPos, PId > 0],
    Fun1 =
        fun({Pos, Id}) ->
            case lists:keyfind(Id, #partner.id, Partners) of
                P = #partner{} ->
                    Obj = partner_lib:gen_fight_object({1, <<>>}, 0, P, combat_lib:is_leader(Pos), {1, <<>>}, ?true),
                    {true, Obj#fight_object{pos = Pos}};
                _ -> false
            end
        end,
    DefListTT =  lists:filtermap(Fun1, BFightPos1),
    {FormationType, Name, sprite_tree:gen_robot_fight_object(SpriteLev, SpriteBreakLev, Sprites) ++ hallows_lib:gen_def_fight_object(HallowsId, HallowsLev, HallowsSkillLev, HallowsLookId, AllLooksIds, HallowsLucky, HallowsSeal, HallowRefine) ++ DefListTT};
%%改版前守卫匹配到玩家的格式
get_fight_robot(_Role, {FightId, Name, _Face, _Lev, FormationType, PosInfo,
        {HallowsId, HallowsLev, HallowsSkillLev, HallowsLookId, AllLooksIds, HallowsLucky, HallowsSeal, HallowRefine},
        Partners, SpriteLev, SpriteBreakLev, Sprites}, _DataExt) when is_tuple(FightId) ->
    #formation_data{pos = FightPos} = formation_data:get_formation(FormationType),
    Fun = fun(FormationPos) ->
        to_formation_fight_info(FormationPos, FightPos)
          end,
    BFightPos = lists:filtermap(Fun, PosInfo),
    BFightPos1 = [{Pos, PId} || #formation_fight_info{fight_pos = Pos, id = PId} <- BFightPos, PId > 0],
    Fun1 =
        fun({Pos, Id}) ->
            case lists:keyfind(Id, #partner.id, Partners) of
                P = #partner{} ->
                    Obj = partner_lib:gen_fight_object({1, <<>>}, 0, P, combat_lib:is_leader(Pos), {1, <<>>}, ?true),
                    {true, Obj#fight_object{pos = Pos}};
                _ -> false
            end
        end,
    DefListTT =  lists:filtermap(Fun1, BFightPos1),
    {FormationType, Name, sprite_tree:gen_robot_fight_object(SpriteLev, SpriteBreakLev, Sprites) ++ hallows_lib:gen_def_fight_object(HallowsId, HallowsLev, HallowsSkillLev, HallowsLookId, AllLooksIds, HallowsLucky, HallowsSeal, HallowRefine) ++ DefListTT};
get_fight_robot(_Role = #role{m_planes = #m_planes{dun_power = MaxPower}},  {FightId, Name, FormationType, _PosInfo, {HallowsId, HallowsStep, HallowsSkill}, Partners, SpriteLev, SpriteBreakLev, Sprites}, DataExt) when is_integer(FightId) ->
    NewStrengthRadio =
        case lists:keyfind(strength, 1, DataExt) of
            {strength, _, {hp_max_per, HpRadio}, {atk_per, AtkRadio}} ->
                {HpRadio, AtkRadio};
            _ ->
                get_guard_radio(DataExt, MaxPower)
        end,
    #formation_data{pos = FightPosList} = formation_data:get_formation(FormationType),
    Fun = fun(P = #partner{id = PId, all_attr = AllAttr}) ->
        FightPos = list_util:keyfind(PId, FightPosList),
        NAttr = base_ratio(NewStrengthRadio, AllAttr),
        NewP = P#partner{all_attr = NAttr},
        FO = partner_lib:gen_fight_object({1, <<>>}, 0, NewP, combat_lib:is_leader(FightPos), {1, <<>>}, ?true),
        FO#fight_object{pos = FightPos}
          end,
    FOL0 = sprite_tree:gen_robot_fight_object(SpriteLev, SpriteBreakLev, Sprites) ++ hallows_lib:gen_def_fight_object(HallowsId, HallowsStep, HallowsSkill) ++ [Fun(P) || P <- Partners],
    {FormationType, Name, FOL0};
get_fight_robot(_, _, _) ->
    {false, ?T("没有战斗怪物")}.

%%得到伙伴战斗数据
get_partner(_, _, [], _, _, AtkGroup) ->
    {ok, AtkGroup};
get_partner(Role, Planes = #m_planes{partners_hp_radio = PartnerRadio, buffs = Buffs, floor = Floor, buffs_ext = BuffsExt, is_spar = IsSPar},
    [{Pos, PartnerId, ?planes_combat_partner_own} | Rest], FightPos, OldBids, OldAtkGroup) ->
    {LimitLev, LimitStar, LimitBreak} = ?planes_filter_condition,
    case partner_lib:get_partner(Role, PartnerId) of
        false ->
            get_partner(Role, Planes, Rest, FightPos, OldBids, OldAtkGroup);
        #partner{end_time = EndTime} when EndTime =/= 0 ->
            {false, ?T("赋能英雄无法参与战斗")};
        Partner = #partner{bid = Bid, lev = Lev, star = Star, break_lev = BreakLev, name = _PartnerName} when Lev >= LimitLev, Star >= LimitStar, BreakLev >= LimitBreak ->
            case lists:member(Bid, OldBids) of
                false ->
                    BuffSkillPartner = #partner{all_attr = AllAttr} = add_buff_skill(Partner, Buffs, Floor),
                    SparPartner =
                        case IsSPar of
                            ?true ->
                                SparRadio = ?planes_spar_atk_radio,
                                NewAllAttr = base_atk_ratio(SparRadio, AllAttr),
                                BuffSkillPartner#partner{all_attr = NewAllAttr};
                            _ ->
                                BuffSkillPartner

                        end,
                    FO1 = partner_lib:gen_fight_object(Role, SparPartner, combat_lib:is_leader(Pos)),
                    #formation_fight_info{fight_pos = PartnerFightPos} = lists:keyfind(Pos, #formation_fight_info.pos, FightPos),
                    FO2 = FO1#fight_object{pos = PartnerFightPos},
                    AttrList0 = add_buff_attr(FO2, Buffs, Floor, []),
                    AttrList1 = add_buff_ext_attr(FO2, BuffsExt, Floor, AttrList0),
                    FO4 = #fight_object{hp_max = HpMax} = combat_lib:add_base_attr(FO2, AttrList1),
                    case lists:keyfind(PartnerId, 1, PartnerRadio) of
                        {_, 0} ->
                            {false, ?T("上阵了已阵亡的英雄")};
                        {PartnerId, HpPer} ->
                            get_partner(Role, Planes, Rest, FightPos, [Bid | OldBids], [FO4#fight_object{hp = round(HpPer * HpMax / 100)} | OldAtkGroup]);
                        _ ->
                            get_partner(Role, Planes, Rest, FightPos, [Bid | OldBids], [FO4 | OldAtkGroup])
                    end;
                _ ->
                    {false, ?T("不能上阵重复英雄")}
            end;
        _ ->
            {false, ?T("大于50级的英雄才可参战该玩法")}
    end;
get_partner(Role, Planes = #m_planes{partners_hp_radio = PartnerRadio, load_partners = LoadPartnerList, buffs = Buffs, floor = Floor, buffs_ext = BuffsExt, is_spar = IsSPar},
    [{Pos, PartnerId, ?planes_combat_partner_loan} | Rest], FightPos, OldBids, OldAtkGroup) ->
    case lists:keyfind(PartnerId, #planes_load_partner.pos, LoadPartnerList) of
        false ->
            get_partner(Role, Planes, Rest, FightPos, OldBids, OldAtkGroup);
        #planes_load_partner{bid = Bid, lev = Lev, star = Star, break_lev = BreakLev, pos = LoadPos, use_skin = UseSkin, all_attr = AllAttr, base_attr = BaseAttr, skills = Skills, break_skills = BreakSkills,
            set_skills = SetSkills, eqms = EqmData, artifacts = Artifacts, holy_eqm = HolyEqm, end_time = EndTime, dower_skill = DowerSkill, name = _PartnerName} ->
            case lists:member(Bid, OldBids) of
                false ->
                    BaseData = #partner_base_data{} = partner_data:get_base(Bid),
                    P0 = partner:init_partner(Role, BaseData, LoadPos + 10000000),
                    P1 = partner_lib:calc_attr(Role, P0#partner{lev = Lev, star = Star, break_lev = BreakLev, use_skin = UseSkin}),
                    Eqm = [#item{id = ItemId, base_id = ItemBid, type = ItemType} || {ItemId, ItemBid, ItemType} <- EqmData],
                    NewArtifacts = [{APos, item_ver:do(I, #{})}  || {APos, I} <- Artifacts],
                    NewHolyEqm = [item_ver:do(I, #{}) || I <- HolyEqm],
                    NewAllAttr =
                        case IsSPar of
                            ?true ->
                                SparRadio = ?planes_spar_atk_radio,
                                base_atk_ratio(SparRadio, AllAttr);
                            _ ->
                                AllAttr
                        end,
                    BuffSkillPartner = P1#partner{all_attr = NewAllAttr, base_attr = BaseAttr, skills = Skills, break_skills = BreakSkills,
                        set_skills = SetSkills, eqm = Eqm, artifacts = NewArtifacts, holy_eqm = NewHolyEqm, end_time = EndTime, dower_skill = DowerSkill},
                    P2 = add_buff_skill(BuffSkillPartner, Buffs, Floor),
                    P3 = partner_lib:calc_power(P2),
                    FO1 = partner_lib:gen_fight_object({PartnerId, <<>>}, self(), P3, combat_lib:is_leader(Pos), {PartnerId, <<>>}, ?false),
                    #formation_fight_info{fight_pos = PartnerFightPos} = lists:keyfind(Pos, #formation_fight_info.pos, FightPos),
                    FO2 = FO1#fight_object{pos = PartnerFightPos},
                    AttrList0 = add_buff_attr(FO2, Buffs, Floor, []),
                    AttrList1  = add_buff_ext_attr(FO2, BuffsExt, Floor, AttrList0),
                    FO4 = #fight_object{hp_max = HpMax} = combat_lib:add_base_attr(FO2, AttrList1),
                    case lists:keyfind({PartnerId, <<>>}, 1, PartnerRadio) of
                        {_, 0} ->
                            {false, ?T("上阵了已阵亡的英雄")};
                        {{PartnerId, <<>>}, HpPer} ->
                            get_partner(Role, Planes, Rest, FightPos, [Bid | OldBids], [FO4#fight_object{hp = round(HpPer * HpMax / 100)} | OldAtkGroup]);
                        _ ->
                            get_partner(Role, Planes, Rest, FightPos, [Bid | OldBids], [FO4 | OldAtkGroup])
                    end;
                _ ->
                    {false, ?T("不能上阵重复英雄")}
            end;
        _ ->
            {false, ?T("大于50级的英雄才可参战该玩法")}
    end;
get_partner(_, _, _, _, _, _) ->
    {false, ?T("参数错误")}.

%%战斗之前给英雄加特殊Buff属性
add_buff_ext_attr(_FO,  [], _Floor, AttrList) ->
    AttrList;
add_buff_ext_attr(FO = #fight_object{camp_type = CampType, object_bid = BaseId, career = CareerType}, [{BuffId, Time} | Rest], Floor, AttrList) ->
    case planes_data:get_buff(BuffId) of
        {Range, Effect, FloorLimitList} ->
            Flag =
                case lists:member(Floor, FloorLimitList) of
                    true ->
                        case Range of
                            [] ->
                                ?true;
                            [{career_type, CareerType}] ->
                                ?true;
                            [{camp_type, CampType}] ->
                                ?true;
                            [{partner, BaseId}] ->
                                ?true;
                            _ ->
                                ?false
                        end;
                    _ ->
                        ?false
                end,
            case Flag of
                ?true ->
                    AttrIds = [AttrId || {_, AttrId, _} <- Effect],
                    NewAttrList = get_att_FO(AttrIds, Time, AttrList),
                    add_buff_ext_attr(FO, Rest, Floor, NewAttrList);
                _ ->
                    add_buff_ext_attr(FO, Rest, Floor, AttrList)
            end;
        _ ->
            add_buff_ext_attr(FO, Rest, Floor, AttrList)
    end;
add_buff_ext_attr(_FO,  _BuffsExt, _Floor, AttrList) ->
    AttrList.

%%战斗之前给英雄加Buff属性
add_buff_attr(_FO,  [], _Floor, AttrList) ->
    AttrList;
add_buff_attr(FO = #fight_object{camp_type = CampType, object_bid = BaseId, career = CareerType}, [BuffId | Rest], Floor, AttrList) ->
    case planes_data:get_buff(BuffId) of
        {Range, Effect, FloorLimitList} ->
            AttrIds = [AttrId || {attr, AttrId} <- Effect],
            case AttrIds of
                [] ->
                    add_buff_attr(FO, Rest, Floor, AttrList);
                _ ->
                    Flag =
                        case lists:member(Floor, FloorLimitList) of
                            true ->
                                case Range of
                                    [] ->
                                        ?true;
                                    [{career_type, CareerType}] ->
                                        ?true;
                                    [{camp_type, CampType}] ->
                                        ?true;
                                    [{partner, BaseId}] ->
                                        ?true;
                                    _ ->
                                        ?false
                                end;
                            _ ->
                                ?false
                        end,
                    case Flag of
                        ?true ->
                            NewAttrList = get_att_FO(AttrIds, 1, AttrList),
                            add_buff_attr(FO, Rest, Floor, NewAttrList);
                        _ ->
                            add_buff_attr(FO, Rest, Floor, AttrList)
                    end
            end;
        _ ->
            add_buff_attr(FO, Rest, Floor, AttrList)
    end;
add_buff_attr(_FO,  _, _Floor, AttrList) ->
    AttrList.

%%给战斗单位加buff属性
get_att_FO([], _Num, AttrList) ->
    AttrList;
get_att_FO([AttrId | Rest], Num, AllAttrList) ->
    case planes_data:get_buff_attr(AttrId) of
        AttrList0 when is_list(AttrList0) ->
            AttrList = [{Name, Val * Num} || {Name, Val} <- AttrList0],
            get_att_FO(Rest, Num, AttrList ++ AllAttrList);
        _ ->
            get_att_FO(Rest, Num, AllAttrList)
    end;
get_att_FO(_, _Num, AttrList) ->
    AttrList.


%%战斗之前给英雄加Buff被动技能
add_buff_skill(Partner, [], _Floor) ->
    Partner;
add_buff_skill(Partner = #partner{camp_type = CampType, bid = BaseId, type = CareerType, set_skills = SetSkills}, [BuffId | Rest], Floor) ->
    case planes_data:get_buff(BuffId) of
        {Range, Effect, FloorLimitList} ->
            SkillIds = [SkillId || {skill, SkillId} <- Effect],
            case SkillIds of
                [] ->
                    add_buff_skill(Partner, Rest, Floor);
                _ ->
                    Flag =
                        case lists:member(Floor, FloorLimitList) of
                            true ->
                                case Range of
                                    [] ->
                                        ?true;
                                    [{career_type, CareerType}] ->
                                        ?true;
                                    [{camp_type, CampType}] ->
                                        ?true;
                                    [{partner, BaseId}] ->
                                        ?true;
                                    _ ->
                                        ?false
                                end;
                            _ ->
                                ?false
                        end,
                    case Flag of
                        ?true ->
                            NewPartner = Partner#partner{set_skills = SkillIds ++ SetSkills},
                            add_buff_skill(NewPartner, Rest, Floor);
                        _ ->
                            add_buff_skill(Partner, Rest, Floor)
                    end
            end;
        _ ->
            add_buff_skill(Partner, Rest, Floor)
    end;
add_buff_skill(Partner, _, _Floor) ->
    Partner.



%%%% @doc 合并伙伴血量
merge_partner_hp([], _RoleId, PartnerRadio) ->
    PartnerRadio;
merge_partner_hp([#{master_id := RoleId, object_id := PId, hp := Hp, hp_max := HpMax} | T], RoleId, PartnerRadio) ->
    merge_partner_hp(T, RoleId, lists:keystore(PId, 1, PartnerRadio, {PId, util:ceil(Hp * 100 / HpMax)}));
merge_partner_hp([#{master_id := MasterId, hp := Hp, hp_max := HpMax} | T], RoleId, PList) ->
    merge_partner_hp(T, RoleId, lists:keystore(MasterId, 1, PList, {MasterId, util:ceil(Hp * 100 / HpMax)}));
merge_partner_hp([_ | T], RoleId, PList) ->
    merge_partner_hp(T, RoleId, PList);
merge_partner_hp(_, _, PList) ->
    PList.
%%
%% 合并对方血量
merge_target_hp([], PList) ->
    PList;
merge_target_hp([#{object_id := PId, hp := Hp, hp_max := HpMax} | T], PList) ->
    merge_target_hp(T, lists:keystore(PId, 1, PList, {PId, util:ceil(Hp * 100 / HpMax)})).

%% 检查是否都死了
check_all_dead([]) ->
    true;
check_all_dead([#{hp := 0} | T]) ->
    check_all_dead(T);
check_all_dead(_) ->
    false.


%%执行隐藏格子
do_hide([], _GroupId, OldTileList, ChangeTileList, _Label) ->
    {OldTileList, ChangeTileList};
do_hide([PlanesTile = #planes_tile{label = Label} | Rest], GroupId, OldTileList, ChangeTileList, Label) ->
    do_hide(Rest, GroupId, [PlanesTile | OldTileList], ChangeTileList, Label);
do_hide([PlanesTile = #planes_tile{evt_id = EvtId} | Rest], GroupId, OldTileList, ChangeTileList, Label) ->
    case planes_data:get_group(EvtId) of
        GroupId ->
            NewPlanesTile = PlanesTile#planes_tile{is_hide = ?true},
            do_hide(Rest, GroupId, [NewPlanesTile | OldTileList], [NewPlanesTile | ChangeTileList], Label);
        _ ->
            do_hide(Rest, GroupId, [PlanesTile | OldTileList], ChangeTileList, Label)
    end;
do_hide(TileList, _GroupId, OldTileList, ChangeTileList, _Label) ->
    {TileList ++ OldTileList, ChangeTileList}.

%%属性加成
base_ratio({HpRadio, AtkRadio}, Attr) ->
    Attr#attr{
        atk                      = util:round(Attr#attr.atk                  * AtkRadio / 1000),
        hp_max                   = util:round(Attr#attr.hp_max               * HpRadio / 1000)
    };
base_ratio(Radio, Attr) ->
    Attr#attr{
        atk                      = util:round(Attr#attr.atk                  * Radio / 1000),
        hp_max                   = util:round(Attr#attr.hp_max               * Radio / 1000)
    }.

%%攻击加成
base_atk_ratio(AtkRadio, Attr) ->
    Attr#attr{
        atk                      = util:round(Attr#attr.atk                  * AtkRadio / 1000)
    }.

%%获得战斗结束推送物品
get_combat_reward_list(#planes_evt_data{reward_list = RewardIds}, RoleLev, Role) ->
    ItemsList = do_get_combat_reward_list(RewardIds, [], RoleLev, Role),
    ItemsList.
do_get_combat_reward_list([], ItemsList, _RoleLev, _Role) ->
    ItemsList;
do_get_combat_reward_list([Id | Rest], ItemsList, RoleLev, Role) ->
    case planes_data:get_reward({Id, RoleLev}) of
        {?planes_reward_item, RewardList} when is_list(RewardList) ->
            NewItems = case secret_dun:is_open_holiday(Role) of
                           1 ->
                               AddItems = [{ItemId1, util:ufloor(Num1 * 0.1)} ||{ItemId1, Num1} <- RewardList, ItemId1 =:= ?assets_expedition_medal],
                               item_lib:merge(AddItems, RewardList);
                           _ ->
                               RewardList
                       end,
            do_get_combat_reward_list(Rest, NewItems ++ ItemsList, RoleLev, Role);
        _ ->
            do_get_combat_reward_list(Rest, ItemsList, RoleLev, Role)
    end;
do_get_combat_reward_list(_, ItemsList, _RoleLev, _Role) ->
    ItemsList.

%%转换成战斗位置
to_formation_fight_info({0, _PId}, _FightPos) ->
    false;
to_formation_fight_info({Pos, PId}, FightPos) ->
    Pos1 = list_util:keyfind(Pos, FightPos),
    {true, #formation_fight_info{
        pos = Pos
        ,fight_pos = Pos1
        ,id = PId
    }}.

%%过滤掉极限养成的玩家和筛选出等级相近的玩家
filter_guard_max_arena_robot(L2, RoleLev) ->
    case util:rand_list(L2) of
        Select = {ArenaId, Name} when is_tuple(ArenaId) ->
            UpperLev = ?planes_upper_limit_lev,
            LowLev = ?planes_lower_limit_lev,
            case role_robot:get_role(ArenaId) of
                {ok, Robot = #role_robot{partners = Partners, lev = RobotLev}}
                    when RobotLev >= (RoleLev - LowLev) andalso RoleLev =< (RoleLev + UpperLev) ->
                    #formation_sys{pos_info = PosInfo} = formation:get_sys_formation(Robot, ?FORMATION_SYS_TYPE_ARENA),
                    case length(PosInfo) >= 5 of
                        true ->
                            Fun = fun(#formation_pos{id = PId}) ->
                                Partner = #partner{} = lists:keyfind(PId, #partner.id, Partners),
                                Partner
                                  end,
                            PList = [Fun(I) || I <- PosInfo],
                            AllPower = lists:sum([Power || #partner{power = Power} <- PList]),
                            RadioAllPower = AllPower * 0.6,
                            case lists:reverse(lists:keysort(#partner.power, PList)) of
                                [#partner{power = MaxPower} | _] when MaxPower =< RadioAllPower ->
                                    {ok, ArenaId, Name};
                                _ ->
                                    NewL2 = L2 -- [Select],
                                    filter_guard_max_arena_robot(NewL2, RoleLev)
                            end;
                        _  ->
                            NewL2 = L2 -- [Select],
                            filter_guard_max_arena_robot(NewL2, RoleLev)
                    end;
                _ ->
                    NewL2 = L2 -- [Select],
                    filter_guard_max_arena_robot(NewL2, RoleLev)
            end;
        _ ->
            false
    end.

%%使用物品处理加成Buff
do_item_buff_ext([], BuffsExt) ->
    BuffsExt;
do_item_buff_ext([BuffId | Rest], BuffsExt) ->
    NewBuffsExt1 =
        case planes_data:get_buff(BuffId) of
            {_, Effect, _} ->
                case lists:keyfind(revive_item, 1, Effect) of
                    {revive_item, _, MaxTime} ->
                        case lists:keyfind(BuffId, 1, BuffsExt) of
                            {BuffId, Time} ->
                                NewBuffsExt = lists:keyreplace(BuffId, 1, BuffsExt, {BuffId, min(Time + 1, MaxTime)}),
                                NewBuffsExt;
                            _ ->
                                NewBuffsExt = [{BuffId, 1} | BuffsExt],
                                NewBuffsExt
                        end;
                    _ ->
                        BuffsExt
                end;
            _ ->
                BuffsExt
        end,
    do_item_buff_ext(Rest, NewBuffsExt1);
do_item_buff_ext(_, BuffsExt) ->
    BuffsExt.

%%战斗胜利处理加成Buff
do_win_buff_ext([], BuffsExt) ->
    BuffsExt;
do_win_buff_ext([BuffId | Rest], BuffsExt) ->
    NewBuffsExt1 =
    case planes_data:get_buff(BuffId) of
        {_, Effect, _} ->
            case lists:keyfind(battle_win, 1, Effect) of
                {battle_win, _, MaxTime} ->
                    case lists:keyfind(BuffId, 1, BuffsExt) of
                        {BuffId, Time} ->
                            NewBuffsExt = lists:keyreplace(BuffId, 1, BuffsExt, {BuffId, min(Time + 1, MaxTime)}),
                            NewBuffsExt;
                        _ ->
                            NewBuffsExt = [{BuffId, 1} | BuffsExt],
                            NewBuffsExt
                    end;
                _ ->
                    BuffsExt
            end;
        _ ->
            BuffsExt
    end,
    do_win_buff_ext(Rest, NewBuffsExt1);
do_win_buff_ext(_, BuffsExt) ->
    BuffsExt.

%%获得守卫攻血加成比例
get_guard_radio(DataExt, MaxPower) ->
    case lists:keyfind(group, 1, DataExt) of
        {group, GroupId} ->
            case planes_data:get_guard_ext({GroupId, MaxPower}) of
                NewDataExt when is_list(NewDataExt) ->
                    case lists:keyfind(strength, 1, NewDataExt) of
                        {strength, _Radio} ->
                            {1000, 1000};
                        {strength, _, {hp_max_per, HpRadio}, {atk_per, AtkRadio}} ->
                            {HpRadio, AtkRadio};
                        _ ->
                            {1000, 1000}
                    end;
                _ ->
                    {1000, 1000}
            end;
        _ ->
            {1000, 1000}
    end.

%%新加战斗单位
get_all_skills([], _Floor, AllSkills) ->
    AllSkills;
get_all_skills([BuffId | Rest], Floor, AllSkills) ->
    case planes_data:get_buff(BuffId) of
        {_Range, Effect, FloorLimitList} ->
            SkillIds = [SkillId || {fight_skill, SkillId} <- Effect],
            case SkillIds of
                [] ->
                    get_all_skills(Rest, Floor, AllSkills);
                _ ->
                    case lists:member(Floor, FloorLimitList) of
                        true ->
                            get_all_skills(Rest, Floor, SkillIds ++ AllSkills);
                        _ ->
                            get_all_skills(Rest, Floor, AllSkills)
                    end
            end;
        _ ->
            get_all_skills(Rest, Floor, AllSkills)
    end;
get_all_skills(_Buffs, _Floor, AllSkills) ->
    AllSkills.

%% 生成系统战斗单位
gen_objects({AllSkills = [_ | _]}) ->
    Attr = #attr{hp = 1, hp_max = 1},
    {ActiveSkillIds, PassiveSkillIds} = skill_lib:split_skills([AllSkills]),
    ActiveSkills = [skill_data:get_skill(SId) || SId <- ActiveSkillIds],
    PassiveSkills = [skill_data:get_skill(SId) || SId <- PassiveSkillIds],
    SkillOrder = [],
    ?DEBUG("机器人战斗单位信息 AllSkills=~w ActiveSkillIds=~w PassiveSkillIds=~w SkillOrder=~w", [AllSkills, ActiveSkillIds, PassiveSkillIds, SkillOrder]),
    [#fight_object{base_attr = Attr
        ,fight_attr = Attr
        ,hp = Attr#attr.hp_max
        ,hp_max = Attr#attr.hp_max
        ,object_id = 0
        ,object_bid = 0
        ,object_name = <<>>
        ,lev = 0
        ,object_type = ?FIGHT_TYPE_SYS
        ,active_skills = ActiveSkills
        ,passive_skills = PassiveSkills
        ,skill_order = SkillOrder
        ,initial_hp_max = Attr#attr.hp_max
        ,awaken_type = 0
    }];
gen_objects(_Info) ->
    ?DEBUG("位面不需要生成独立战斗单位信息:~w", [_Info]),
    [].
