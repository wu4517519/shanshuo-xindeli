%%----------------------------------------------------
%% 位面改版
%%
%% @author linguohui
%%----------------------------------------------------
-module(planes_evt).
-export([
    click/5
    ,click_tile_combat/5
    ,load_partner_back/3
    ,guard_match_back/3
    ,init_guard/5
    ,match_next_line/3
    ,click_tile_combat_false/5
]).
-include("common.hrl").
-include("role.hrl").
-include("planes.hrl").
-include("partner.hrl").
-include("combat.hrl").
-include("sprite.hrl").
-include("formation.hrl").
-include("item.hrl").
-include("trigger.hrl").
-include("partner_rand.hrl").
-include("formation_role.hrl").

%% @doc 位面事件点击
-spec click(#role{}, pos_integer(), pos_integer(), pos_integer(), list()) -> {false, string()} | {ok, #role{}} | ok.
click(#role{m_planes = #m_planes{floor = 0}}, _Line, _Index, _Action, _Ext) ->
    {false, ?T("无法操作")};
click(Role = #role{m_planes = Planes = #m_planes{floor_list = FloorList, floor = NowFloor}}, Line, Index, Action, Ext) ->
    case lists:keyfind(NowFloor, #planes_floor.floor, FloorList) of
        PlanesFloor = #planes_floor{line = NowLine, index = NowIndex, tile_list = TileList, is_treasure = IsTreasure} ->
            case check_click(NowLine, Line, NowIndex, Index, TileList, Action) of
                #planes_tile{is_hide = ?true} ->
                    {false, ?T("该格子不能操作")};
                PlanesTile = #planes_tile{evt_id = EvtId} ->
                    case planes_data:get_event_type(EvtId) of
                        ?planes_event_select_buff ->
                            do_click(Role, Planes, PlanesFloor, PlanesTile, Action, Ext, planes_data:get_evt(EvtId));
                        _ when IsTreasure =:= ?true ->
                            {false, ?T("拾取前方遗物后才可继续前进哦~")};
                        _ ->
                            do_click(Role, Planes, PlanesFloor, PlanesTile, Action, Ext, planes_data:get_evt(EvtId))
                    end;
                {false, Reason} ->
                    {false, Reason};
                _ ->
                    {false, ?T("事件距离太远")}
            end;
        _ ->
            {false, ?T("没有该层的信息")}
    end.

%% @doc 操作触发战斗事件和商人事件后统一的处理 奖励 转换id 行走
-spec click_tile_combat(#role{}, #m_planes{}, #planes_floor{}, #planes_tile{}, #planes_evt_data{}) -> #role{}.
click_tile_combat(Role, Planes = #m_planes{floor_list = FloorList}, PlanesFloor, PlanesTile = #planes_tile{evt_id = EvtId},
    #planes_evt_data{type = Type, exchange_id = ExchangeId, reward_list = RewardList}) ->

    %%奖励
    Role1 = planes_evt_lib:do_reward(Role, RewardList, Type),
    %%转换id
    {PlanesFloor1, PlanesTile1} = planes_evt_lib:exchange_tile(PlanesFloor, PlanesTile, ExchangeId),
    %%行走
    {PlanesFloor2, PlanesTile2 = #planes_tile{label = Label}, PushList}
        = planes_evt_lib:walk_floor(PlanesFloor1, PlanesTile1, Role1),

    %%判断是否可领取通关奖励 和加占令进度值 和加触发器
    {Role2, PlanesFloor3 = #planes_floor{tile_list = TileList, floor = Floor, difficulty = Difficulty, line = Line}} = reward_floor(Role1, PlanesFloor2, PlanesTile2, Type),

    NewTileList = lists:keyreplace(Label, #planes_tile.label, TileList, PlanesTile2),
    NewPlanesFloor = PlanesFloor3#planes_floor{tile_list = NewTileList},
    NewFloorList = lists:keyreplace(Floor, #planes_floor.floor, FloorList, NewPlanesFloor),
    NewPlanes = Planes#m_planes{floor_list = NewFloorList},
    NewRole = Role2#role{m_planes = NewPlanes},
    %%初始化自身开始第两行的守卫事件
    planes_evt:match_next_line(NewRole, Floor, Line + 2),
    planes:push(NewRole, 28606, [PlanesTile2 | PushList]),
    log_join_event(Type, TileList, Label, Floor, Difficulty, NewRole),
    LogName = planes_evt_lib:get_name(Type),
    log:save(task, {NewRole, 0, EvtId, util:fbin(?LS("类型~ts-层数~w-难度~w"), [LogName, Floor, Difficulty]), 107, ?LS("新版位面事件"), ?LS("新版位面事件")}),
    log:save(task, {NewRole, 1, EvtId, util:fbin(?LS("类型~ts-层数~w-难度~w"), [LogName, Floor, Difficulty]), 107, ?LS("新版位面事件"), ?LS("新版位面事件")}),
    NewRole.

%% @doc 处理只有一次挑战机会的战斗事件失败 转换id 行走
-spec click_tile_combat_false(#role{}, #m_planes{}, #planes_floor{}, #planes_tile{}, #planes_evt_data{}) -> #role{}.
click_tile_combat_false(Role, Planes = #m_planes{floor_list = FloorList}, PlanesFloor, PlanesTile,
    #planes_evt_data{type = Type, exchange_id = ExchangeId}) ->
    %%转换id
    {PlanesFloor1, PlanesTile1} = planes_evt_lib:exchange_tile(PlanesFloor, PlanesTile, ExchangeId),
    %%行走
    {PlanesFloor2, PlanesTile2 = #planes_tile{label = Label}, PushList}
        = planes_evt_lib:walk_floor(PlanesFloor1, PlanesTile1, Role),

    %%判断是否可领取通关奖励 和加占令进度值 不会触发任务完成
    {Role1, PlanesFloor3 = #planes_floor{tile_list = TileList, floor = Floor, difficulty = Difficulty, line = Line}}
        = reward_floor_false(Role, PlanesFloor2, PlanesTile2, Type),

    NewTileList = lists:keyreplace(Label, #planes_tile.label, TileList, PlanesTile2),
    NewPlanesFloor = PlanesFloor3#planes_floor{tile_list = NewTileList},
    NewFloorList = lists:keyreplace(Floor, #planes_floor.floor, FloorList, NewPlanesFloor),
    NewPlanes = Planes#m_planes{floor_list = NewFloorList},
    NewRole = Role1#role{m_planes = NewPlanes},
    %%初始化自身开始第两行的守卫事件
    planes_evt:match_next_line(NewRole, Floor, Line + 2),
    planes:push(NewRole, 28606, [PlanesTile2 | PushList]),
    log_join_event(Type, TileList, Label, Floor, Difficulty, NewRole),
    NewRole.

%% @doc 租借英雄回调函数
-spec load_partner_back(#role{}, list(), list()) -> {ok, #role{}}.
load_partner_back(Role = #role{m_planes = Planes = #m_planes{floor_list = FloorList}}, MatchList1,
    [Floor, PlanesTile = #planes_tile{label = Label, ext = []}, #planes_evt_data{ext = DataExt}]) ->
    ?DEBUG("匹配到~w个英雄", [length(MatchList1)]),
    PartnerNum =
    case lists:keyfind(num, 1, DataExt) of
        {num, Num} ->
            Num;
        _ ->
            4
    end,
    GroupId =
        case lists:keyfind(group, 1, DataExt) of
            {group, Group} ->
                Group;
            _ ->
                1
        end,
    case lists:keyfind(Floor, #planes_floor.floor, FloorList) of
        PlanesFloor = #planes_floor{tile_list = TileList} ->
            case length(MatchList1) >= PartnerNum of
                true ->
                    NewMatchList = lists:sublist(MatchList1, PartnerNum),
                    NewPlanesTile = PlanesTile#planes_tile{ext = NewMatchList},
                    NewTileList = lists:keyreplace(Label, #planes_tile.label, TileList, NewPlanesTile),
                    NewPlanesFloor = PlanesFloor#planes_floor{tile_list = NewTileList},
                    NewFloorList = lists:keyreplace(Floor, #planes_floor.floor, FloorList, NewPlanesFloor),
                    NewPlanes = Planes#m_planes{floor_list = NewFloorList},
                    NewRole = Role#role{m_planes = NewPlanes},
                    planes:push(NewRole, 28622, {Label, NewMatchList}),
                    {ok, NewRole};
                _ ->
                    AllPosList = lists:seq(1, PartnerNum),
                    MatchList = partner_rand_lib:match_self_partner(Role, AllPosList -- [Pos || #planes_load_partner{pos = Pos} <- MatchList1]) ++ MatchList1,

                    PosList = [Pos || #planes_load_partner{pos = Pos} <- MatchList],
                    LastPosList = AllPosList -- PosList,
                    %%得到租借机器人
                    BidList = [MatchBid || #planes_load_partner{bid = MatchBid} <- MatchList],
                    AddLoadPartnerList = get_loan_robot(LastPosList, Role, BidList, GroupId, []),

                    %%将匹配到的和机器人相加
                    AllLoadPartnerList = AddLoadPartnerList ++ MatchList,

                    NewPlanesTile = PlanesTile#planes_tile{ext = AllLoadPartnerList},
                    NewTileList = lists:keyreplace(Label, #planes_tile.label, TileList, NewPlanesTile),
                    NewPlanesFloor = PlanesFloor#planes_floor{tile_list = NewTileList},
                    NewFloorList = lists:keyreplace(Floor, #planes_floor.floor, FloorList, NewPlanesFloor),
                    NewPlanes = Planes#m_planes{floor_list = NewFloorList},
                    NewRole = Role#role{m_planes = NewPlanes},
                    planes:push(NewRole, 28622, {Label, AllLoadPartnerList}),
                    {ok, NewRole}

            end;
        _ ->
            notice:alert(?T("数据錯誤")),
            {ok, Role}
    end;
load_partner_back(Role, _MatchList, _Ext) ->
    ?DEBUG("格式匹配不上~w", [_Ext]),
    notice:alert(?T("你已經触发了该事件")),
    {ok, Role}.

%% @doc 初始化这一行的守卫事件
-spec init_guard(#role{}, pos_integer(), list(), list(), pos_integer()) -> ok.
init_guard(Role = #role{lev = RoleLev, m_planes = #m_planes{dun_power = MaxPower}}, Floor, LabelPowerList, ExcludeRoleIds, NextLine) ->
    CalculatingCoefficient = ?planes_calculating_coefficient,
    MinimumEffect = ?planes_minimum_effectiveness,
    MathArgs = round(RoleLev / 5 * CalculatingCoefficient),
    RealPower = MinimumEffect + round((MaxPower - MinimumEffect) / MathArgs) * MathArgs,
    {LabelList, PowerList} = filter_label_power(RealPower, LabelPowerList, [], []),
    formation_role_lib:match(Role, PowerList, ExcludeRoleIds, {planes_evt, guard_match_back, [{Floor, LabelList, NextLine}]}),
    ok.

%% @doc 守卫事件匹配回调函数
-spec guard_match_back(#role{}, #formation_role{}, list()) -> {ok, #role{}}.
guard_match_back(Role = #role{m_planes = Planes = #m_planes{floor_list = FloorList}},
    FormationRoleList, {Floor, LabelList, NextLine}) ->
    NewRole1 =
        case lists:keyfind(Floor, #planes_floor.floor, FloorList) of
            PlanesFloor = #planes_floor{tile_list = TileList, fight_ids = OldFightIds, difficulty = Difficulty} ->
                {NewTileList, ExchangeTileList, FightIds} =
                    do_guard_match_back(Role, Floor, Difficulty, FormationRoleList, LabelList, TileList, [], []),
                NewPlanesFloor = PlanesFloor#planes_floor{tile_list = NewTileList, fight_ids = OldFightIds ++ FightIds},
                NewFloorList = lists:keyreplace(Floor, #planes_floor.floor, FloorList, NewPlanesFloor),
                NewPlanes = Planes#m_planes{floor_list = NewFloorList},
                NewRole = Role#role{m_planes = NewPlanes},
                planes:push(NewRole, 28606, ExchangeTileList),
                NewRole;
            _ ->
                notice:alert(?T("数据錯誤")),
                Role
        end,
    case NextLine > 0 of
        true ->
            match_next_line(NewRole1, Floor, NextLine);
        _ ->
            skip
    end,
    {ok, NewRole1};
guard_match_back(Role, _FormationRoleList, _Args) ->
    ?ERR("回调守卫匹配错误"),
    {ok, Role}.

%% @doc 匹配下一行的守卫事件
-spec match_next_line(#role{}, pos_integer(), pos_integer()) -> ok.
match_next_line(Role = #role{m_planes = #m_planes{floor_list = FloorList, dun_power = MaxPower}}, Floor, NextLine) ->
    case lists:keyfind(Floor, #planes_floor.floor, FloorList) of
        #planes_floor{tile_list = TileList, fight_ids = FightIds} ->
            put(planes_guard_init_power_list, []),
            init_next_guard_event(TileList, NextLine, MaxPower),
            case get(planes_guard_init_power_list) of
                [] ->
                    ok;
                LabelPowerList ->
                    planes_evt:init_guard(Role, Floor, LabelPowerList, FightIds, 0)
            end;
        _ ->
            ok
    end.
%%%===================================================================
%%% Internal functions
%%%===================================================================
%%检测是否可以点击此事件
check_click(_NowLine, Line, _NowIndex, Index, TileList, ?planes_action_lookup) ->
    case lists:keyfind({Line, Index}, #planes_tile.label, TileList) of
        PlanesTile = #planes_tile{} ->
            PlanesTile;
        _ ->
            {false, ?T("没有事件")}
    end;
check_click(NowLine, Line, NowIndex, Index, TileList, ?planes_action_do) ->
    case NowLine + 1 =:= Line of
        true ->
            case lists:member(Index, [NowIndex - 1, NowIndex, NowIndex + 1]) of
                true ->
                    case lists:keyfind({Line, Index}, #planes_tile.label, TileList) of
                        PlanesTile = #planes_tile{} ->
                            PlanesTile;
                        _ ->
                            {false, ?T("没有事件")}
                    end;
                _ ->
                    {false, ?T("不能触发该事件")}
            end;
        _ ->
            {false, ?T("不能触发该事件")}
    end;
check_click(_NowLine, _Line, _NowIndex, _Index, _TileList, _Action) ->
    {false, ?T("参数错误")}.

%%空事件
do_click(Role, _Planes, _PlanesFloor, _PlanesTile, ?planes_action_lookup, _Ext, #planes_evt_data{type = ?planes_event_blank}) ->
    {ok, Role};
do_click(Role, Planes, PlanesFloor, PlanesTile, ?planes_action_do, _Ext, EvtData = #planes_evt_data{type = ?planes_event_blank}) ->
    NewRole = click_tile(Role, Planes, PlanesFloor, PlanesTile, EvtData),
    {ok, NewRole};

%%怪物
do_click(Role = #role{lev = RoleLev}, Planes = #m_planes{dun_power = MaxPower, floor_list = FloorList}, PlanesFloor = #planes_floor{tile_list = TileList, floor = Floor},
    PlanesTile = #planes_tile{ext = RoleExt, defend_radio = DefendRadio, label = Label, combat_power = CombatPower, evt_id = EvtId},
    ?planes_action_lookup, _Ext, #planes_evt_data{type = ?planes_event_monster, ext = DataExt}) ->
    %%获得比例系数
    NewStrengthRadio =
        case lists:keyfind(strength, 1, DataExt) of
            {strength, StrengthRadio} ->
                StrengthRadio;
            {strength, StrengthRadio, _, _} ->
                StrengthRadio;
            _ ->
                1000
        end,
    case RoleExt of
        %%之前已经看过怪物数据 已有旧数据
        [{FightId, Name, FormationType, PosInfo, {HallowsId, HallowsStep, HallowsSkill}, Partners, SpriteLev, SpriteBreakLev, Sprites}] ->
            #{lev := Lev, face := Face} = robot:get(Role, FightId, #{max_num => 5}),
            %%英雄数据要先版本转换
            NewPartners = [partner_ver:do_partner_ver(P) || P <- Partners],
            Fun = fun(#partner{power = Power, id = Pid, bid = Bid, use_skin = UseSkin, lev = PLev, star = Star, all_attr = #attr{atk = Atk, hp_max = HpMax}}) ->
                HpPer =
                    case lists:keyfind(Pid, 1, DefendRadio) of
                        {_, Radio} ->
                            Radio;
                        _ ->
                            100
                    end,
                {Pid, Pid, Bid, PLev, Star, [{?FIGHT_OBJECT_EXTRA_SKIN, UseSkin}], HpPer, HpMax, Atk, Power}
                  end,
            PList = [Fun(I) || I <- NewPartners],
            planes:push(Role, 28607, {FightId, <<>>, Name, Face, Lev, CombatPower, PList, FormationType, Sprites, HallowsId, SpriteLev, NewStrengthRadio, 0, <<>>}),

            NewPlanesTile = PlanesTile#planes_tile{ext = [{FightId, Name, FormationType, PosInfo, {HallowsId, HallowsStep, HallowsSkill}, NewPartners, SpriteLev, SpriteBreakLev, Sprites}]},
            NewTileList = lists:keyreplace(Label, #planes_tile.label, TileList, NewPlanesTile),
            NewPlanesFloor = PlanesFloor#planes_floor{tile_list = NewTileList},
            NewFloorList = lists:keyreplace(Floor, #planes_floor.floor, FloorList, NewPlanesFloor),
            NewPlanes = Planes#m_planes{floor_list = NewFloorList},
            NewRole = Role#role{m_planes = NewPlanes},
            {ok, NewRole};
        %%之前没看过怪物数据，需要去匹配
        _ ->
            CalculatingCoefficient = ?planes_calculating_coefficient,
            MinimumEffect = ?planes_minimum_effectiveness,
            MathArgs = round(RoleLev / 5 * CalculatingCoefficient),
            RealPower = MinimumEffect + round((MaxPower - MinimumEffect) / MathArgs) * MathArgs,
            RealPower1 = trunc(RealPower),
            Return =
                case lists:keyfind(group, 1, DataExt) of
                    {group, GroupId} ->
                        case lists:keyfind(radio, 1, DataExt) of
                            {radio, Radio} ->
                                RealPower2 = round(RealPower1 * Radio / 1000),
                                case planes_data:get_robot_ids({GroupId, RealPower2}) of
                                    IdList when is_list(IdList) ->
                                        {?true, IdList, RealPower2};
                                    _ ->
                                        false
                                end;
                            _ ->
                                false
                        end;
                    _ ->
                        false
                end,
            case Return of
                {?true, IdList1, NewPower} ->
                    case util:rand_list(IdList1, 2) of
                        {FightId, _} ->
                            Name1 =
                            case planes_data:get_event_name(EvtId) of
                                undefined ->
                                    ?T("首领怪物");
                                Name0 ->
                                    Name0
                            end,
                            Name = <<Name1/binary>>,
                            #{partners := Partners, lev := Lev, face := Face, formation := FormationType, hallows := {HallowsId, HallowsStep, HallowsSkill}, sprite_info := {SpriteLev, SpriteBreakLev, Sprites}}
                                = robot:get(Role#role{max_power = NewPower}, FightId, #{max_num => 5}),
                            ExpendPower = planes:get_monster_real_power(DataExt, Partners),
                            Fun = fun(#partner{id = Pid, bid = Bid, use_skin = UseSkin, lev = PLev, star = Star,
                                all_attr = #attr{atk = Atk, hp_max = HpMax}, power = Power}) ->
                                HpPer =
                                    case lists:keyfind(Pid, 1, DefendRadio) of
                                        {_, Radio1} ->
                                            Radio1;
                                        _ ->
                                            100
                                    end,
                                {Pid, Pid, Bid, PLev, Star, [{?FIGHT_OBJECT_EXTRA_SKIN, UseSkin}], HpPer, HpMax, Atk, Power}
                                  end,
                            PList = [Fun(I) || I <- Partners],
                            planes:push(Role, 28607, {FightId, <<>>, Name, Face, Lev, ExpendPower, PList, FormationType, Sprites, HallowsId, SpriteLev, NewStrengthRadio, 0, <<>>}),
                            PosInfo = [{Pid1, Pid1} || #partner{id = Pid1} <- Partners],

                            NewPlanesTile = PlanesTile#planes_tile{combat_power = ExpendPower, ext = [{FightId, Name, FormationType, PosInfo, {HallowsId, HallowsStep, HallowsSkill}, Partners, SpriteLev, SpriteBreakLev, Sprites}]},
                            NewTileList = lists:keyreplace(Label, #planes_tile.label, TileList, NewPlanesTile),
                            NewPlanesFloor = PlanesFloor#planes_floor{tile_list = NewTileList},
                            NewFloorList = lists:keyreplace(Floor, #planes_floor.floor, FloorList, NewPlanesFloor),
                            NewPlanes = Planes#m_planes{floor_list = NewFloorList},
                            NewRole = Role#role{m_planes = NewPlanes},
                            {ok, NewRole};
                        _ ->
                            {false, ?T("没有对应的怪物")}
                    end;
                _ ->
                    {false, ?T("没有对应的怪物")}
            end
    end;
do_click(Role, Planes, PlanesFloor, PlanesTile, ?planes_action_do, Ext,
    EvtData = #planes_evt_data{type = ?planes_event_monster, group_id = GroupId}) ->
    case planes_evt_lib:combat(Role, Planes, PlanesFloor, PlanesTile, Ext, EvtData) of
        {ok, CombatRole, CombatPlanes = #m_planes{floor_list = FloorList},
            CombatPlanesFloor, CombatPlanesTile = #planes_tile{label = Label}} ->
            {HidePlanesFloor = #planes_floor{floor = Floor, tile_list = TileList}, ChangeTileList} = planes_evt_lib:hide(CombatPlanesFloor, GroupId, Label),
            NewTileList = lists:keyreplace(Label, #planes_tile.label, TileList, CombatPlanesTile),
            NewPlanesFloor = HidePlanesFloor#planes_floor{tile_list = NewTileList},
            NewFloorList = lists:keyreplace(Floor, #planes_floor.floor, FloorList, NewPlanesFloor),
            NewPlanes = CombatPlanes#m_planes{floor_list = NewFloorList},
            NewRole = CombatRole#role{m_planes = NewPlanes},
            planes:push(NewRole, 28606, ChangeTileList),
            {ok, NewRole};
        {false, Reason} ->
            {false, Reason}
    end;

%%守卫
do_click(Role, Planes = #m_planes{dun_power = MaxPower, floor_list = FloorList},
    PlanesFloor = #planes_floor{floor = Floor, tile_list = TileList},
    PlanesTile = #planes_tile{ext = RoleExt, defend_radio = DefendRadio, label = Label = {Line, _}, combat_power = CombatPower},
    ?planes_action_lookup, _Ext, #planes_evt_data{type = ?planes_event_guard, ext = EventExt}) ->
    StrengthRadio = get_strength_radio(EventExt, MaxPower),
    case RoleExt of
        %%自定义头像改版后匹配到玩家的格式
        [{FightId = {Rid, SrvId}, Name, Face, Lev, FormationType, PosInfo,
            {HallowsId, HallowsLev, HallowsSkillLev, HallowsLookId, AllLooksIds, HallowsLucky, HallowsSeal, HallowRefine},
            Partners, SpriteLev, SpriteBreakLev, Sprites, FaceUpdateTime, FaceFile}] ->
            %%英雄数据要先版本转换
            NewPartners = [partner_ver:do_partner_ver(P) || P <- Partners],
            Fun = fun({Pos, PId}) ->
                #partner{bid = Bid, use_skin = UseSkin, lev = PLev, star = Star, all_attr = #attr{atk = Atk, hp_max = HpMax}, power = Power}
                    = lists:keyfind(PId, #partner.id, NewPartners),
                HpPer =
                    case lists:keyfind(PId, 1, DefendRadio) of
                        {_, Radio} ->
                            Radio;
                        _ ->
                            100
                    end,
                {PId, Pos, Bid, PLev, Star, [{?FIGHT_OBJECT_EXTRA_SKIN, UseSkin}], HpPer, HpMax, Atk, Power}
                  end,
            PList = [Fun(I) || I <- PosInfo],
            planes:push(Role, 28607, {Rid, SrvId, Name, Face, Lev, CombatPower, PList, FormationType, Sprites, HallowsId, SpriteLev, StrengthRadio, FaceUpdateTime, FaceFile}),
            NewPlanesTile = PlanesTile#planes_tile{ext = [{FightId = {Rid, SrvId}, Name, Face, Lev, FormationType, PosInfo,
                {HallowsId, HallowsLev, HallowsSkillLev, HallowsLookId, AllLooksIds, HallowsLucky, HallowsSeal, HallowRefine},
                NewPartners, SpriteLev, SpriteBreakLev, Sprites, FaceUpdateTime, FaceFile}]},
            NewTileList = lists:keyreplace(Label, #planes_tile.label, TileList, NewPlanesTile),
            NewPlanesFloor = PlanesFloor#planes_floor{tile_list = NewTileList},
            NewFloorList = lists:keyreplace(Floor, #planes_floor.floor, FloorList, NewPlanesFloor),
            NewPlanes = Planes#m_planes{floor_list = NewFloorList},
            NewRole = Role#role{m_planes = NewPlanes},
            {ok, NewRole};
        %%改版前匹配到玩家的格式
        [{FightId = {Rid, SrvId}, Name, Face, Lev, FormationType, PosInfo,
            {HallowsId, HallowsLev, HallowsSkillLev, HallowsLookId, AllLooksIds, HallowsLucky, HallowsSeal, HallowRefine},
            Partners, SpriteLev, SpriteBreakLev, Sprites}] ->
            %%英雄数据要先版本转换
            NewPartners = [partner_ver:do_partner_ver(P) || P <- Partners],
            Fun = fun({Pos, PId}) ->
                #partner{bid = Bid, use_skin = UseSkin, lev = PLev, star = Star, all_attr = #attr{atk = Atk, hp_max = HpMax}, power = Power}
                    = lists:keyfind(PId, #partner.id, NewPartners),
                HpPer =
                    case lists:keyfind(PId, 1, DefendRadio) of
                        {_, Radio} ->
                            Radio;
                        _ ->
                            100
                    end,
                {PId, Pos, Bid, PLev, Star, [{?FIGHT_OBJECT_EXTRA_SKIN, UseSkin}], HpPer, HpMax, Atk, Power}
                  end,
            PList = [Fun(I) || I <- PosInfo],
            planes:push(Role, 28607, {Rid, SrvId, Name, Face, Lev, CombatPower, PList, FormationType, Sprites, HallowsId, SpriteLev, StrengthRadio, 0, <<>>}),
            NewPlanesTile = PlanesTile#planes_tile{ext = [{FightId = {Rid, SrvId}, Name, Face, Lev, FormationType, PosInfo,
                {HallowsId, HallowsLev, HallowsSkillLev, HallowsLookId, AllLooksIds, HallowsLucky, HallowsSeal, HallowRefine},
                NewPartners, SpriteLev, SpriteBreakLev, Sprites}]},
            NewTileList = lists:keyreplace(Label, #planes_tile.label, TileList, NewPlanesTile),
            NewPlanesFloor = PlanesFloor#planes_floor{tile_list = NewTileList},
            NewFloorList = lists:keyreplace(Floor, #planes_floor.floor, FloorList, NewPlanesFloor),
            NewPlanes = Planes#m_planes{floor_list = NewFloorList},
            NewRole = Role#role{m_planes = NewPlanes},
            {ok, NewRole};
        %%机器人的格式
        [{FightId, Name, FormationType, PosInfo, {HallowsId, HallowsStep, HallowsSkill}, Partners, SpriteLev, SpriteBreakLev, Sprites}] ->
            %%英雄数据要先版本转换
            NewPartners = [partner_ver:do_partner_ver(P) || P <- Partners],
            #{lev := Lev, face := Face} = robot:get(Role, FightId, #{max_num => 5}),
            Fun = fun(#partner{id = Pid, bid = Bid, use_skin = UseSkin, lev = PLev, star = Star, all_attr = #attr{atk = Atk, hp_max = HpMax}, power = Power}) ->
                HpPer =
                    case lists:keyfind(Pid, 1, DefendRadio) of
                        {_, Radio} ->
                            Radio;
                        _ ->
                            100
                    end,
                {Pid, Pid, Bid, PLev, Star, [{?FIGHT_OBJECT_EXTRA_SKIN, UseSkin}], HpPer, HpMax, Atk, Power}
                  end,
            PList = [Fun(I) || I <- NewPartners],

            planes:push(Role, 28607, {FightId, <<>>, Name, Face, Lev, CombatPower, PList, FormationType, Sprites, HallowsId, SpriteLev, StrengthRadio, 0, <<>>}),
            NewPlanesTile = PlanesTile#planes_tile{ext = [{FightId, Name, FormationType, PosInfo, {HallowsId, HallowsStep, HallowsSkill}, NewPartners, SpriteLev, SpriteBreakLev, Sprites}]},
            NewTileList = lists:keyreplace(Label, #planes_tile.label, TileList, NewPlanesTile),
            NewPlanesFloor = PlanesFloor#planes_floor{tile_list = NewTileList},
            NewFloorList = lists:keyreplace(Floor, #planes_floor.floor, FloorList, NewPlanesFloor),
            NewPlanes = Planes#m_planes{floor_list = NewFloorList},
            NewRole = Role#role{m_planes = NewPlanes},
            {ok, NewRole};
        _ ->
            notice:alert(?T("数据加载中,请稍等")),
            planes_evt:match_next_line(Role, Floor, Line),
            {ok, Role}
%%            get_arena_defend(Role, Planes, PlanesFloor, PlanesTile, Ext, DataExt)
    end;
do_click(Role, Planes, PlanesFloor, PlanesTile, ?planes_action_do, Ext,
    EvtData = #planes_evt_data{type = ?planes_event_guard, group_id = GroupId}) ->
    case planes_evt_lib:combat(Role, Planes, PlanesFloor, PlanesTile, Ext, EvtData) of
        {ok, CombatRole, CombatPlanes = #m_planes{floor_list = FloorList},
            CombatPlanesFloor, CombatPlanesTile = #planes_tile{label = Label}} ->
            {HidePlanesFloor = #planes_floor{tile_list = TileList, floor = Floor}, ChangeTileList} = planes_evt_lib:hide(CombatPlanesFloor, GroupId, Label),
            NewTileList = lists:keyreplace(Label, #planes_tile.label, TileList, CombatPlanesTile),
            NewPlanesFloor = HidePlanesFloor#planes_floor{tile_list = NewTileList},
            NewFloorList = lists:keyreplace(Floor, #planes_floor.floor, FloorList, NewPlanesFloor),
            NewPlanes = CombatPlanes#m_planes{floor_list = NewFloorList},
            NewRole = CombatRole#role{m_planes = NewPlanes},
            planes:push(NewRole, 28606, ChangeTileList),
            {ok, NewRole};
        {false, Reason} ->
            {false, Reason}
    end;

%%英雄恢复 （回复泉水）
do_click(Role, _Planes, _PlanesFloor, _PlanesTile, ?planes_action_lookup, _Ext, #planes_evt_data{type = ?planes_event_collective_reply}) ->
    {ok, Role};
do_click(Role, Planes = #m_planes{partners_hp_radio = PartnerHpList}, PlanesFloor, PlanesTile, ?planes_action_do, _Ext,
    EvtData = #planes_evt_data{type = ?planes_event_collective_reply, ext = ReplyList}) ->
    case planes_evt_lib:collective_reply(ReplyList, PartnerHpList, []) of
        {NewPartnerHpList, PushList} when is_list(NewPartnerHpList) ->
            NewPlanes = Planes#m_planes{partners_hp_radio = NewPartnerHpList},
            notice:alert(?T("使用成功，泉水从眼前消失...")),
            planes:push(Role, 28609, PushList),
            NewRole = click_tile(Role, NewPlanes, PlanesFloor, PlanesTile, EvtData),
            {ok, NewRole};
        {false, Reason} ->
            {false, Reason}
    end;

%%英雄恢复 （复活十字架）
do_click(Role, _Planes, _PlanesFloor, _PlanesTile, ?planes_action_lookup, _Ext, #planes_evt_data{type = ?planes_event_collective_reply2}) ->
    {ok, Role};
do_click(Role, Planes = #m_planes{partners_hp_radio = PartnerHpList}, PlanesFloor, PlanesTile, ?planes_action_do, _Ext,
    EvtData = #planes_evt_data{type = ?planes_event_collective_reply2, ext = ReplyList}) ->
    case planes_evt_lib:collective_reply(ReplyList, PartnerHpList, []) of
        {NewPartnerHpList, PushList} when is_list(NewPartnerHpList) ->
            NewPlanes = Planes#m_planes{partners_hp_radio = NewPartnerHpList},
            notice:alert(?T("使用成功，十字架从眼前消失...")),
            planes:push(Role, 28609, PushList),
            NewRole = click_tile(Role, NewPlanes, PlanesFloor, PlanesTile, EvtData),
            {ok, NewRole};
        {false, Reason} ->
            {false, Reason}
    end;

%%英雄租借
do_click(Role, Planes = #m_planes{floor_list = FloorList}, PlanesFloor = #planes_floor{floor = Floor, tile_list = TileList},
    PlanesTile = #planes_tile{label = Label, ext = LoadPartners},
    ?planes_action_lookup, _Ext,
    EvtData = #planes_evt_data{type = ?planes_event_loan_partner, ext = Ext}) ->
    case LoadPartners of
        [] ->
            case role_misc:check_cd(planes_load, 2000) of
                true ->
                    GroupId =
                        case lists:keyfind(group, 1, Ext) of
                            {group, Group} ->
                                Group;
                            _ ->
                                1
                        end,
%%                    load_partner_back(Role, [], [Floor, PlanesTile, EvtData]);
                    partner_rand_lib:match(Role, {planes_evt, load_partner_back, [Floor, PlanesTile, EvtData]}, #{group_id => GroupId}),
                    {ok, Role};
                _ ->
                    {false, ?T("请稍等几秒")}
            end;
        _ ->
            %%预防做了版本转换  旧数据要做版本转换
            NewLoadPartners = [planes_ver:do_load_partner_ver(LoadPartner) || LoadPartner <- LoadPartners],
            NewPlanesTile = PlanesTile#planes_tile{ext = NewLoadPartners},
            NewTileList = lists:keyreplace(Label, #planes_tile.label, TileList, NewPlanesTile),
            NewPlanesFloor = PlanesFloor#planes_floor{tile_list = NewTileList},
            NewFloorList = lists:keyreplace(Floor, #planes_floor.floor, FloorList, NewPlanesFloor),
            NewPlanes = Planes#m_planes{floor_list = NewFloorList},
            NewRole = Role#role{m_planes = NewPlanes},
            planes:push(NewRole, 28622, {Label, LoadPartners}),
            {ok, NewRole}
    end;
do_click(Role = #role{item_next_id = NextId}, Planes = #m_planes{load_partners = OldLoadPartners}, PlanesFloor,
    PlanesTile = #planes_tile{ext = LoadPartners}, ?planes_action_do, Ext, EvtData = #planes_evt_data{type = ?planes_event_loan_partner}) ->
    case lists:keyfind(?planes_proto28600_9, 1, Ext) of
        {_, SelectId, _} ->
            case lists:keyfind(SelectId, #planes_load_partner.pos, LoadPartners) of
                LoadPartner = #planes_load_partner{name = Name} ->
                    NewLoadPartner = LoadPartner#planes_load_partner{pos = NextId},
                    NewNextId = NextId + 1,
                    NewPlanes = Planes#m_planes{load_partners = [NewLoadPartner | OldLoadPartners]},
                    Role1 = Role#role{item_next_id = NewNextId},
                    notice:alert(util:fbin(?T("~ts加入我方队伍，可在英雄列表查看！"), [color:format({yellow, Name})])),
                    NewRole = click_tile(Role1, NewPlanes, PlanesFloor, PlanesTile, EvtData),
                    planes:push(NewRole, 28613),
                    {ok, NewRole};
                _ ->
                    {false, ?T("没有对应的英雄")}
            end;
        _ ->
            {false, ?T("参数错误")}
    end;

%%遗物
do_click(Role = #role{partner_bag = #partner_bag{partner_list = PartnerList}},
    Planes = #m_planes{buffs = Buffs, floor = Floor, floor_list = FloorList, load_partners = LoadPartners},
    PlanesFloor = #planes_floor{floor = Floor, tile_list = TileList},
    PlanesTile = #planes_tile{label = Label, ext = BuffList},
    ?planes_action_lookup, _Ext, #planes_evt_data{type = ?planes_event_select_buff, ext = GroupList}) ->
    case BuffList of
        [] ->
            case get_valid_partner(PartnerList, LoadPartners) of
                ValidPartner when is_list(ValidPartner) ->
                    case get_buff(Buffs, GroupList, ValidPartner, []) of
                        {ok, AddBuffs} ->
                            PushList = [{?planes_proto28614_1, BuffId, 0} || BuffId <- AddBuffs],
                            planes:push(Role, 28614, {Floor, Label, PushList}),
                            NewPlanesTile = PlanesTile#planes_tile{ext = AddBuffs},
                            NewTileList = lists:keyreplace(Label, #planes_tile.label, TileList, NewPlanesTile),
                            NewPlanesFloor = PlanesFloor#planes_floor{tile_list = NewTileList},
                            NewFloorList = lists:keyreplace(Floor, #planes_floor.floor, FloorList, NewPlanesFloor),
                            NewPlanes = Planes#m_planes{floor_list = NewFloorList},
                            NewRole = Role#role{m_planes = NewPlanes},
                            {ok, NewRole};
                        {false, Reason} ->
                            {false, Reason}
                    end;
                _ ->
                    {false, ?T("没有有效英雄")}
            end;
        _ ->
            PushList = [{?planes_proto28614_1, BuffId, 0} || BuffId <- BuffList],
            planes:push(Role, 28614, {Floor, Label, PushList}),
            {ok, Role}
    end;
do_click(Role, Planes = #m_planes{buffs = Buffs}, PlanesFloor = #planes_floor{floor = Floor, difficulty = Difficulty}, PlanesTile = #planes_tile{ext = BuffList},
    ?planes_action_do, Ext, EvtData = #planes_evt_data{type = ?planes_event_select_buff}) ->
    case lists:keyfind(?planes_proto28600_5, 1, Ext) of
        {_, SelectBuffId, _} ->
            case lists:member(SelectBuffId, BuffList) of
                true ->
                    NewPlanesFloor = PlanesFloor#planes_floor{is_treasure = ?false},
                    NewBuffs = [SelectBuffId | Buffs],
                    NewPlanes = Planes#m_planes{buffs = NewBuffs},
                    NewRole = click_tile(Role, NewPlanes, NewPlanesFloor, PlanesTile, EvtData),
                    [log:save(join, {NewRole, ?LS("新版位面buff选择"), util:fbin(?LS("~w生成层数~w难度~w"), [BuffId, Floor, Difficulty])}) ||
                        BuffId <- BuffList],
                    log:save(join, {NewRole, ?LS("新版位面buff选择"), util:fbin(?LS("~w完成层数~w难度~w"), [SelectBuffId, Floor, Difficulty])}),
                    {ok, NewRole};
                _ ->
                    {false, ?T("没有该Buff")}
            end;
        _ ->
            {false, ?T("选择Buff参数错误")}
    end;

%%商人
do_click(Role = #role{lev = Lev}, Planes = #m_planes{floor_list = FloorList}, PlanesFloor = #planes_floor{tile_list = TileList, floor = Floor},
    PlanesTile = #planes_tile{label = Label, ext = IdsList, is_business = IsFlag}, ?planes_action_lookup, _Ext, #planes_evt_data{type = ?planes_event_businessman}) ->
    case IdsList of
        [] ->
            NewIdsList = get_businessman_item(Lev),
            NewPlanesTile = PlanesTile#planes_tile{ext = NewIdsList},
            NewTileList = lists:keyreplace(Label, #planes_tile.label, TileList, NewPlanesTile),
            NewPlanesFloor = PlanesFloor#planes_floor{tile_list = NewTileList},
            NewFloorList = lists:keyreplace(Floor, #planes_floor.floor, FloorList, NewPlanesFloor),
            NewPlanes = Planes#m_planes{floor_list = NewFloorList},
            NewRole = Role#role{m_planes = NewPlanes},
            planes:push(NewRole, 28621, {NewIdsList, IsFlag, Label}),
            {ok, NewRole};
        _ ->
            planes:push(Role, 28621, {IdsList, IsFlag, Label}),
            {ok, Role}
    end;
do_click(Role, Planes, PlanesFloor, PlanesTile, ?planes_action_do, Ext, EvtData = #planes_evt_data{type = ?planes_event_businessman, group_id = GroupId}) ->
    case Ext of
        [{?planes_proto28600_6, _, _}] ->
            select_business(Role, Planes, PlanesFloor, PlanesTile, GroupId);
        [{?planes_proto28600_7, Pos, _}] ->
            select_business_item(Role, Planes, PlanesFloor, PlanesTile, Pos);
        [{?planes_proto28600_8, _, _}] ->
            go_business(Role, Planes, PlanesFloor, PlanesTile, EvtData);
        _ ->
            {false, ?T("参数错误")}
    end;

do_click(_Role, _Planes, _PlanesFloor, _PlanesTile, _Action, _Ext, _EvtData) ->
    ?ERR("角色[~ts]操作格子:~w 失败 action=~w ext=~w, evt_data=~w", [_Role#role.name, _PlanesTile, _Action, _Ext, _EvtData]),
    {false, ?T("操作失败")}.

%% 操作格子事件后统一的处理 先隐藏同组id的格子 奖励 转换id 向前行走
click_tile(Role, Planes = #m_planes{floor_list = FloorList}, PlanesFloor, PlanesTile = #planes_tile{label = Label, evt_id = EvtId}, #planes_evt_data{type = Type,
    group_id = GroupId, exchange_id = ExchangeId, reward_list = RewardList}) ->
    %%隐藏相同组id的事件
    {PlanesFloor1, ChangeTileList} = planes_evt_lib:hide(PlanesFloor, GroupId, Label),
    %%奖励
    Role1 = planes_evt_lib:do_reward(Role, RewardList, Type),
    %%转换id
    {PlanesFloor2, PlanesTile1} = planes_evt_lib:exchange_tile(PlanesFloor1, PlanesTile, ExchangeId),
    %%行走
    {PlanesFloor3 = #planes_floor{tile_list = TileList}, PlanesTile2 = #planes_tile{label = Label2}, ShowCombatPushList} =
        planes_evt_lib:walk_floor(PlanesFloor2, PlanesTile1, Role1),

    NewTileList = lists:keyreplace(Label2, #planes_tile.label, TileList, PlanesTile2),
    NewPlanesFloor = #planes_floor{floor = Floor, difficulty = Difficulty, line = Line} = PlanesFloor3#planes_floor{tile_list = NewTileList},
    NewFloorList = lists:keyreplace(Floor, #planes_floor.floor, FloorList, NewPlanesFloor),
    NewPlanes = Planes#m_planes{floor_list = NewFloorList},
    NewRole = Role1#role{m_planes = NewPlanes},
    %%初始化自身开始第两行的守卫事件
    planes_evt:match_next_line(NewRole, Floor, Line + 2),
    NewChangeTileList = [PlanesTile2 | ChangeTileList],
    NewChangeTileList1 = NewChangeTileList ++ ShowCombatPushList,
    planes:push(NewRole, 28606, NewChangeTileList1),
    LogName = planes_evt_lib:get_name(Type),
    log_join_event(Type, TileList, Label, Floor, Difficulty, NewRole),
    log:save(task, {NewRole, 0, EvtId, util:fbin(?LS("类型~ts-层数~w-难度~w"), [LogName, Floor, Difficulty]), 107, ?LS("新版位面事件"), ?LS("新版位面事件")}),
    log:save(task, {NewRole, 1, EvtId, util:fbin(?LS("类型~ts-层数~w-难度~w"), [LogName, Floor, Difficulty]), 107, ?LS("新版位面事件"), ?LS("新版位面事件")}),
    NewRole.

%%得到守卫比例系数
get_strength_radio(DataExt, MaxPower) ->
    case lists:keyfind(group, 1, DataExt) of
        {group, GroupId} ->
            case planes_data:get_guard_ext({GroupId, MaxPower}) of
                NewDataExt when is_list(NewDataExt) ->
                    case lists:keyfind(strength, 1, NewDataExt) of
                        {strength, StrengthRadio} ->
                            StrengthRadio;
                        {strength, StrengthRadio, _, _} ->
                            StrengthRadio;
                        _ ->
                            1000
                    end;
                _ ->
                    1000
            end;
        _ ->
            1000
    end.

%%获得Buff
get_buff(_Buffs, [], _ValidPartner, SelectIdList) ->
    {ok, SelectIdList};
get_buff(Buffs, [GroupId | Rest], ValidPartner, SelectIdList) ->
    AllBuffs = planes_data:get_buffs(),
    Fun = fun({DataGroupId, BuffId, Weight, IsReturn, ExtWeightList}) ->
        case DataGroupId =:= GroupId of
            true when IsReturn =:= ?true ->
                AddWeight = add_weight(ExtWeightList, ValidPartner, 0),
                {true, {BuffId, Weight + AddWeight}};
            true ->
                case lists:member(BuffId, Buffs) of
                    true ->
                        false;
                    _ ->
                        AddWeight = add_weight(ExtWeightList, ValidPartner, 0),
                        {true, {BuffId, Weight + AddWeight}}
                end;
            _ ->
                false
        end
          end,
    FilterBuffList = lists:filtermap(Fun, AllBuffs),
    case util:rand_list(FilterBuffList, 2) of
        {SelectId, _} ->
            get_buff([SelectId | Buffs], Rest, ValidPartner, [SelectId | SelectIdList]);
        _ ->
            get_buff(Buffs, Rest, ValidPartner, SelectIdList)
    end;
get_buff(_Buffs, _, _ValidPartner, _SelectIdList) ->
    {false, ?T("选择Buff参数错误")}.

%%计算权重加成
add_weight([], _ValidPartner, AddWeight) ->
    AddWeight;
add_weight(_ExtWeightList, [], AddWeight) ->
    AddWeight;
add_weight([{partner, BaseId, Weight, Time} | Rest], ValidPartner, AddWeight) ->
    case length([1 || {PartnerId, _CampId, _CareerId} <- ValidPartner, PartnerId =:= BaseId]) of
        RealTime when RealTime > Time ->
            add_weight(Rest, ValidPartner, Weight * Time + AddWeight);
        RealTime ->
            add_weight(Rest, ValidPartner, Weight * RealTime + AddWeight)
    end;
add_weight([{camp_type, CampType, Weight, Time} | Rest], ValidPartner, AddWeight) ->
    case length([1 || {_PartnerId, CampId, _CareerId} <- ValidPartner, CampId =:= CampType]) of
        RealTime when RealTime > Time ->
            add_weight(Rest, ValidPartner, Weight * Time + AddWeight);
        RealTime ->
            add_weight(Rest, ValidPartner, Weight * RealTime + AddWeight)
    end;
add_weight([{career_type, CareerType, Weight, Time} | Rest], ValidPartner, AddWeight) ->
    case length([1 || {_PartnerId, _CampId, CareerId} <- ValidPartner, CareerId =:= CareerType]) of
        RealTime when RealTime > Time ->
            add_weight(Rest, ValidPartner, Weight * Time + AddWeight);
        RealTime ->
            add_weight(Rest, ValidPartner, Weight * RealTime + AddWeight)
    end;
add_weight(_, _ValidPartner, AddWeight) ->
    AddWeight.

%%得到有效英雄
get_valid_partner([], _LoadPartners) ->
    {false, ?T("没有有效英雄")};
get_valid_partner(PartnerList, LoadPartners) ->
    PartnerIds = get_own_partner_ids(PartnerList),
    LoadPartnerIds = [LoadId || #planes_load_partner{bid = LoadId} <- LoadPartners],
    ValidPartner = get_valid_partner1(PartnerIds ++ LoadPartnerIds, []),
    ValidPartner.

%%得到自己的有效英雄的基础id
get_own_partner_ids(PartnerList) ->
    PowerNum = ?planes_buff_partner_num,
    Coefficient = ?planes_buff_coefficient,
    VailPartner = lists:sublist(lists:reverse(lists:keysort(#partner.power, PartnerList)), PowerNum),
    AllPower = lists:sum([Power || #partner{power = Power} <- VailPartner]),
    VailNum = length(VailPartner),
    VailPower = AllPower / VailNum * Coefficient / 1000,
    PartnerIds = [PartnerId|| #partner{bid = PartnerId, power = Power1} <- PartnerList, Power1 > VailPower],
    PartnerIds.

%%转化有效英雄的数据
get_valid_partner1([], ValidPartner) ->
    ValidPartner;
get_valid_partner1([BaseId | Rest], ValidPartner) ->
    case partner_data:get_base(BaseId) of
        #partner_base_data{type = Type, camp_type = CampType} ->
            get_valid_partner1(Rest, [{BaseId, CampType, Type} | ValidPartner]);
        _ ->
            get_valid_partner1(Rest, ValidPartner)
    end;
get_valid_partner1(_AllIds, ValidPartner) ->
    ValidPartner.

%%获得商人事件信息
get_businessman_item(Lev) ->
    AllItems = planes_data:get_businessman(),
    PosItems = get_pos_item(AllItems, Lev, []),
    IdsList = get_pos_id(PosItems, []),
    IdsList.

%%获得商品列表 {pos, id, 是否已经购买}
get_pos_id([], IdsList) ->
    IdsList;
get_pos_id([{Pos, PosList} | Rest], IdsList) ->
    case util:rand_list(PosList, 2) of
        {Id, _Weight} ->
            get_pos_id(Rest, [{Pos, Id, ?false} | IdsList]);
        _ ->
            get_pos_id(Rest, IdsList)
    end;
get_pos_id(_, IdsList) ->
    IdsList.


%%获得各个位置全部的商品
get_pos_item([], _Lev, PosItems) ->
    PosItems;
get_pos_item([{MinLev, MaxLev, Pos, Id, Weight} | Rest], Lev, PosItems) when Lev >= MinLev andalso Lev =< MaxLev ->
    case lists:keyfind(Pos, 1, PosItems) of
        {Pos, PosList} ->
            NewPosList = [{Id, Weight} | PosList],
            NewPosItems = lists:keyreplace(Pos, 1, PosItems, {Pos, NewPosList}),
            get_pos_item(Rest, Lev, NewPosItems);
        _ ->
            get_pos_item(Rest, Lev, [{Pos, [{Id, Weight}]} | PosItems])
    end;
get_pos_item([{_MinLev, _MaxLev, _Pos, _Id, _Weight} | Rest], Lev, PosItems) ->
    get_pos_item(Rest, Lev, PosItems);
get_pos_item(_, _Lev, PosItems) ->
    PosItems.

%%选中商人事件
select_business(Role, Planes = #m_planes{floor_list = FloorList}, PlanesFloor,
    PlanesTile = #planes_tile{label = Label, ext = IdsList, is_business = Flag}, GroupId) ->
    case IdsList of
        [] ->
            {false, ?T("请先查看事件")};
        _ when Flag =:= ?true ->
            {false, ?T("你已经选择了此事件")};
        _ ->
            {HidePlanesFloor = #planes_floor{floor = Floor, tile_list = TileList}, ChangeTileList} = planes_evt_lib:hide(PlanesFloor, GroupId, Label),
            NewPlanesTile = PlanesTile#planes_tile{is_business = ?true},
            NewTileList = lists:keyreplace(Label, #planes_tile.label, TileList, NewPlanesTile),
            NewPlanesFloor = HidePlanesFloor#planes_floor{tile_list = NewTileList},
            NewFloorList = lists:keyreplace(Floor, #planes_floor.floor, FloorList, NewPlanesFloor),
            NewPlanes = Planes#m_planes{floor_list = NewFloorList},
            NewRole = Role#role{m_planes = NewPlanes},
            planes:push(NewRole, 28621, {IdsList, ?true, Label}),
            planes:push(NewRole, 28606, ChangeTileList),
            {ok, NewRole}
        end.

%%商人事件购买物品
select_business_item(Role, Planes = #m_planes{floor_list = FloorList}, PlanesFloor = #planes_floor{floor = Floor, tile_list = TileList},
    PlanesTile = #planes_tile{label = Label, ext = IdsList, is_business = ?true}, Pos) ->
    case lists:keyfind(Pos, 1, IdsList) of
        {Pos, _Id, ?true} ->
            {false, ?T("该物品已经卖完了")};
        {Pos, Id, ?false} ->
            case planes_data:get_businessman_item(Id) of
                {BaseId, Num, Price, CostType} ->
                    PayType = item_data:assets_atom2code(CostType),
                    Loss = [{PayType, Price}],
                    Gain = [{BaseId, Num}],
                    NewLoss = format:val_to_loss(Loss, planes),
                    NewGain = format:val_to_gain(Gain, planes),
                    CollectionList = NewLoss ++ NewGain,
                    case role_gain:do_notice(Role, CollectionList) of
                        {ok, GainRole} ->
                            NewIdsList = lists:keyreplace(Pos, 1, IdsList, {Pos, Id, ?true}),
                            NewPlanesTile = PlanesTile#planes_tile{ext = NewIdsList},
                            NewTileList = lists:keyreplace(Label, #planes_tile.label, TileList, NewPlanesTile),
                            NewPlanesFloor = PlanesFloor#planes_floor{tile_list = NewTileList},
                            NewFloorList = lists:keyreplace(Floor, #planes_floor.floor, FloorList, NewPlanesFloor),
                            NewPlanes = Planes#m_planes{floor_list = NewFloorList},
                            NewRole = GainRole#role{m_planes = NewPlanes},
                            log:log_gain(CollectionList, Role, GainRole, ?LS("位面"), ?LS("位面商人事件")),
                            planes:push(NewRole, 28621, {NewIdsList, ?true, Label}),
                            {ok, NewRole};
                        _ ->
                            {false, ?T("兑换失败")}
                    end;
                _ ->
                    {false, ?T("没有商品数据")}
            end;
        _ ->
            {false, ?T("没有该物品")}
    end;
select_business_item(_Role, _Planes, _PlanesFloor, _PlanesTile, _Pos) ->
    {false, ?T("请先选择该事件")}.

%%商人事件点击离开
go_business(_Role, _Planes, _PlanesFloor, _PlanesTile = #planes_tile{is_business = ?false}, _EvtData) ->
    {false, ?T("请先选择该事件")};
go_business(Role, Planes, PlanesFloor, PlanesTile, EvtData) ->
    NewRole = click_tile_combat(Role, Planes, PlanesFloor, PlanesTile, EvtData),
    {ok, NewRole}.

%%判断是否可领取通关奖励 和加占令进度值 和加触发器
reward_floor(Role, PlanesFloor = #planes_floor{is_can_reward = ?false, map_id = MapId, is_reward = IsReward, floor = Floor, difficulty = Difficult},
    #planes_tile{label = {Line, _}}, ?planes_event_monster) ->
    Role1 = role_trigger:fire(#evt_planes_kill_guard{}, Role),
    case is_max_line(MapId, Line) of
        true ->
            Role2 = planes_war_order:add_score(Role1, Floor, Difficult),
            NewPlanesFloor = PlanesFloor#planes_floor{is_can_reward = ?true},
            NewRole =
                case Floor >= 3 of
                true ->
                    role_trigger:fire(#evt_planes_pass{}, Role2);
                _ ->
                    Role2
            end,
            log:save(join, {NewRole, ?LS("新版位面"), util:fbin(?LS("通关新版位面~w层数难度~w"), [Floor, Difficult])}),
            planes:push(NewRole, 28624, {?true, IsReward}),
            {NewRole, NewPlanesFloor};
        _ ->
            {Role1, PlanesFloor}
    end;
reward_floor(Role, PlanesFloor, _PlanesTile, ?planes_event_guard) ->
    NewRole = role_trigger:fire(#evt_planes_kill_guard{}, Role),
    {NewRole, PlanesFloor};
reward_floor(Role, PlanesFloor, _PlanesTile, _Type) ->
    {Role, PlanesFloor}.

%%判断是否可领取通关奖励 和加占令进度值 不会触发任务完成
reward_floor_false(Role, PlanesFloor = #planes_floor{is_can_reward = ?false, map_id = MapId, is_reward = IsReward, floor = Floor, difficulty = Difficult},
    #planes_tile{label = {Line, _}}, ?planes_event_monster) ->
    case is_max_line(MapId, Line) of
        true ->
            Role2 = planes_war_order:add_score(Role, Floor, Difficult),
            NewPlanesFloor = PlanesFloor#planes_floor{is_can_reward = ?true},
            NewRole =
                case Floor >= 3 of
                    true ->
                        role_trigger:fire(#evt_planes_pass{}, Role2);
                    _ ->
                        Role2
                end,
            log:save(join, {NewRole, ?LS("新版位面"), util:fbin(?LS("通关新版位面~w层数难度~w"), [Floor, Difficult])}),
            planes:push(NewRole, 28624, {?true, IsReward}),
            {NewRole, NewPlanesFloor};
        _ ->
            {Role, PlanesFloor}
    end;
reward_floor_false(Role, PlanesFloor, _PlanesTile, _Type) ->
    {Role, PlanesFloor}.

%%判断是不是该层最大的行数
is_max_line(MapId, Line) ->
    AllLineList = [DataLine || {DataMapId, DataLine, _DataTile1, _DataTile2, _DataTile3, _DataTile4, _DataTile5}
            <- planes_data:get_event_id(), DataMapId =:= MapId],
    case AllLineList of
        [] ->
            false;
        _ ->
            case lists:max(AllLineList) =:= Line of
                true ->
                    true;
                _ ->
                    false
            end
    end.

%%上报事件参与日志
log_join_event(?planes_event_select_buff, _TileList, _Label, _Floor, _Difficulty, _Role) ->
    ok;
log_join_event(Type, TileList, {Line, _}, Floor, Difficulty, Role) ->
    log_same_line(Line, TileList, Floor, Difficulty, Role),
    LogName = planes_evt_lib:get_name(Type),
    log:save(join, {Role, ?LS("新版位面事件参与"), util:fbin(?LS("类型~ts完成层数~w难度~w"), [LogName, Floor, Difficulty])});
log_join_event(_Type, _TileList, _Label, _Floor, _Difficulty, _Role) ->
    ok.

%%上报同一行的日志
log_same_line(_Line, [], _Floor, _Difficulty, _Role) ->
    ok;
log_same_line(Line, [#planes_tile{label = {Line, _}, evt_id = EvtId} | Rest], Floor, Difficulty, Role) ->
    case planes_data:get_evt(EvtId) of
        #planes_evt_data{type = Type} ->
            LogName = planes_evt_lib:get_name(Type),
            log:save(join, {Role, ?LS("新版位面事件参与"), util:fbin(?LS("类型~ts生成层数~w难度~w"), [LogName, Floor, Difficulty])}),
            log_same_line(Line, Rest, Floor, Difficulty, Role);
        _ ->
            log_same_line(Line, Rest, Floor, Difficulty, Role)
    end;
log_same_line(Line, [#planes_tile{} | Rest], Floor, Difficulty, Role) ->
    log_same_line(Line, Rest, Floor, Difficulty, Role);
log_same_line(_Line, _Rest, _Floor, _Difficulty, _Role) ->
    ok.

%%得到对应位置租借机器人
get_loan_robot([], _Role, _BidList, _GroupId, AddLoadPartnerList) ->
    AddLoadPartnerList;
get_loan_robot([Pos | Rest], Role, BidList, GroupId, AddLoadPartnerList) ->
    case partner_rand_lib:planes_match(Role, Pos, BidList, GroupId) of
        LoadPartnerRand = #planes_load_partner{bid = Bid} ->
            get_loan_robot(Rest, Role, [Bid | BidList], GroupId, [LoadPartnerRand | AddLoadPartnerList]);
        _ ->
            get_loan_robot(Rest, Role, BidList, GroupId, AddLoadPartnerList)
    end;
get_loan_robot(_Rest, _Role, _BidList, _GroupId, AddLoadPartnerList) ->
    AddLoadPartnerList.

%%得到守卫匹配不到 匹配怪物时所需要的数据
get_match_guard_monster_information(EvtId, MaxPower, RoleLev) ->
    case planes_data:get_evt(EvtId) of
        #planes_evt_data{ext = DataExt} ->
            case lists:keyfind(group, 1, DataExt) of
                {group, GroupId} ->
                    case planes_data:get_guard_ext({GroupId, MaxPower}) of
                        NewDataExt when is_list(NewDataExt) ->
                            case lists:keyfind(power, 1, NewDataExt) of
                                {power, PowerList} ->
                                    MinRadio1 =
                                        case PowerList of
                                            [{MinRadio, _MaxRadio} | _Rest] ->
                                                MinRadio;
                                            _ ->
                                                1000
                                        end,
                                    CalculatingCoefficient = ?planes_calculating_coefficient,
                                    MinimumEffect = ?planes_minimum_effectiveness,
                                    MathArgs = round(RoleLev / 5 * CalculatingCoefficient),
                                    RealPower = MinimumEffect + round((MaxPower - MinimumEffect) / MathArgs) * MathArgs,
                                    RealPower1 = round(RealPower * MinRadio1 / 1000),
                                    {RealPower1, NewDataExt};
                                _ ->
                                    false
                            end;
                        _ ->
                            false
                    end;
                _ ->
                    false
            end;
        _ ->
            false
    end.

%%转换formation_partner格式 和给守卫加属性加成算加成后的战力
get_partner_information([], _StrengthRadio, Partners, PosInfo, AllPower) ->
    {Partners, PosInfo, AllPower};
get_partner_information([P = #formation_partner{id = Id, pos = Pos}| Rest], StrengthRadio, Partners, PosInfo, AllPower) ->
    P1 = #partner{all_attr = AllAttr} = formation_role_lib:to_partner(P),
    NAttr = base_ratio(StrengthRadio, AllAttr),
    P2 = P1#partner{all_attr = NAttr},
    NewP = #partner{power = Power} = partner_lib:calc_power(P2),
    get_partner_information(Rest, StrengthRadio, [NewP | Partners], [{Pos, Id} | PosInfo], Power + AllPower).

%%%%获得租借机器人
%%get_loan_robot(LastNum, _, _, OldLoadPartnerList) when LastNum < 1 ->
%%    OldLoadPartnerList;
%%get_loan_robot(LastNum, RobotGroup, ShowBaseId, OldLoadPartnerList) ->
%%    case util:rand_list(RobotGroup, 2) of
%%        NowSelect = {LoadId, _} ->
%%            case planes_data:get_loan_partner(LoadId) of
%%                {PartnerBid, Lev, Star, BreakLev, Skills, Attr} ->
%%                    case lists:member(PartnerBid, ShowBaseId) of
%%                        true ->
%%                            get_loan_robot(LastNum, RobotGroup -- [NowSelect], ShowBaseId, OldLoadPartnerList);
%%                        _ ->
%%                            BaseData = #partner_base_data{} = partner_data:get_base(PartnerBid),
%%                            Role = role_data:first_init(#role{id = {1, sys_env:get(server_id)}, type = robot}),
%%                            P0 = partner:init_partner(Role, BaseData, 1),
%%                            P1 = #partner{set_skills = OldSetSkills, all_attr = OldAllAttr} = partner_lib:calc_attr(Role, P0#partner{lev = Lev, star = Star, break_lev = BreakLev, use_skin = 0}),
%%                            {ok, #attr_calc{attr = AttrAdd, ratio = Ratio}} = attr_data:do_sub_list(Attr, ?attr_calc_val, ?attr_calc_ratio, #attr_calc{}),
%%                            BaseAttrT1 =
%%                                case Attr of
%%                                    [] ->
%%                                        attr_data:mix_attr_and_attr(OldAllAttr, AttrAdd);
%%                                    _ ->
%%                                        attr_data:mix_attr_and_attr(#attr{}, AttrAdd)
%%                                end,
%%                            BaseAttrT2 = attr_data:mix_attr_and_ratio(BaseAttrT1, Ratio),
%%                            BaseAttr2 = attr_data:mix_attr_and_attr(BaseAttrT1, BaseAttrT2),
%%                            P2 = P1#partner{set_skills = Skills ++ OldSetSkills, all_attr = BaseAttr2, base_attr = BaseAttr2},
%%                            P3 = partner_lib:calc_power(P2),
%%                            get_loan_robot(LastNum - 1, RobotGroup -- [NowSelect], [PartnerBid | ShowBaseId], [P3 | OldLoadPartnerList])
%%                    end;
%%                _ ->
%%                    get_loan_robot(LastNum, RobotGroup -- [NowSelect], ShowBaseId, OldLoadPartnerList)
%%            end;
%%        _ ->
%%            OldLoadPartnerList
%%    end.

%%%% @doc 守卫事件匹配回调函数
%%-spec guard_match_back(#role{}, #formation_role{}, list()) -> {ok, #role{}}.
%%%%正常匹配守卫数据
%%guard_match_back(Role = #role{m_planes = Planes = #m_planes{floor_list = FloorList}},
%%    #formation_role{id = ArenaId, name =  Name, face_id = Face, lev = Lev, formation_type = FormationType,
%%        partners = FormationPartners, sprite_lev = SpriteLev, sprite_break_lev = SpriteBreakLev, sprites = Sprites, hallows_id = HallowsId,
%%        hallows_lev = HallowsLev, hallows_skill_lev = HallowsSkillLev, hallows_look_id = HallowsLookId, hallows_all_look_ids = AllLooksIds,
%%        hallows_lucky = HallowsLucky, hallows_seal = HallowsSeal, hallows_refine = HallowRefine},
%%    [Floor, PlanesTile = #planes_tile{label = Label, ext = []}]) ->
%%    case lists:keyfind(Floor, #planes_floor.floor, FloorList) of
%%        PlanesFloor = #planes_floor{tile_list = TileList, fight_ids = FightIds} ->
%%            {Partners, PosInfo, ExpendPower} = get_partner_information(FormationPartners, [], [], 0),
%%            NewPlanesTile = PlanesTile#planes_tile{combat_power = ExpendPower,
%%                ext = [{ArenaId, Name, Face, Lev, FormationType, PosInfo,
%%                    {HallowsId, HallowsLev, HallowsSkillLev, HallowsLookId, AllLooksIds, HallowsLucky, HallowsSeal, HallowRefine},
%%                    Partners, SpriteLev, SpriteBreakLev, Sprites}]},
%%%%            planes:push(Role, 28607, {Rid, SrvId, Name, Face, Lev, ExpendPower, PList, FormationType, Sprites, HallowsId, SpriteLev, StrengthRadio}),
%%            NewTileList = lists:keyreplace(Label, #planes_tile.label, TileList, NewPlanesTile),
%%            NewPlanesFloor = PlanesFloor#planes_floor{fight_ids = [ArenaId | FightIds], tile_list = NewTileList},
%%            NewFloorList = lists:keyreplace(Floor, #planes_floor.floor, FloorList, NewPlanesFloor),
%%            NewPlanes = Planes#m_planes{floor_list = NewFloorList},
%%            NewRole = Role#role{m_planes = NewPlanes},
%%            planes:push(NewRole, 28606, [NewPlanesTile]),
%%            {ok, NewRole};
%%        _ ->
%%            notice:alert(?T("数据錯誤")),
%%            {ok, Role}
%%    end;
%%%%匹配不到玩家 匹配怪物
%%guard_match_back(Role = #role{lev = RoleLev, m_planes = Planes = #m_planes{floor_list = FloorList, dun_power = MaxPower}}, false,
%%    [Floor, PlanesTile = #planes_tile{label = Label, ext = [], evt_id = EvtId}]) ->
%%    case get_match_guard_monster_information(EvtId, MaxPower, RoleLev) of
%%        {RealPower, DataExt} ->
%%            case lists:keyfind(Floor, #planes_floor.floor, FloorList) of
%%                PlanesFloor = #planes_floor{tile_list = TileList, difficulty = Difficulty} ->
%%                    case planes_data:get_monster_ids({Floor, Difficulty, RealPower}) of
%%                        IdList when is_list(IdList) ->
%%                            case util:rand_list(IdList, 2) of
%%                                {FightId, _} ->
%%                                    Name1 = util:rand_list(random_name_data:arena_list(1)),
%%                                    Name2 = util:rand_list(random_name_data:arena_list(2)),
%%                                    Name3 = util:rand_list(random_name_data:arena_list(3)),
%%                                    Name = <<Name1/binary, Name2/binary, Name3/binary>>,
%%                                    #{partners := Partners, formation := FormationType, hallows := {HallowsId, HallowsStep, HallowsSkill},
%%                                        sprite_info := {SpriteLev, SpriteBreakLev, Sprites}}
%%                                        = robot:get(Role#role{max_power = RealPower}, FightId, #{max_num => 5}),
%%                                    ExpendPower = planes:get_monster_real_power(DataExt, Partners),
%%                                    PosInfo = [{Pid1, Pid1} || #partner{id = Pid1} <- Partners],
%%                                    NewPlanesTile = PlanesTile#planes_tile{combat_power = ExpendPower,
%%                                        ext = [{FightId, Name, FormationType, PosInfo, {HallowsId, HallowsStep, HallowsSkill}, Partners, SpriteLev, SpriteBreakLev, Sprites}]},
%%                                    NewTileList = lists:keyreplace(Label, #planes_tile.label, TileList, NewPlanesTile),
%%                                    NewPlanesFloor = PlanesFloor#planes_floor{tile_list = NewTileList},
%%                                    NewFloorList = lists:keyreplace(Floor, #planes_floor.floor, FloorList, NewPlanesFloor),
%%                                    NewPlanes = Planes#m_planes{floor_list = NewFloorList},
%%                                    NewRole = Role#role{m_planes = NewPlanes},
%%                                    planes:push(NewRole, 28606, [NewPlanesTile]),
%%                                    {ok, NewRole};
%%                                _ ->
%%                                    notice:alert(?T("没有对应的守卫数据")),
%%                                    {ok, Role}
%%                            end;
%%                        _ ->
%%                            notice:alert(?T("没有对应的守卫数据")),
%%                            {ok, Role}
%%                    end;
%%                _ ->
%%                    notice:alert(?T("数据錯誤")),
%%                    {ok, Role}
%%            end;
%%        _ ->
%%            notice:alert(?T("数据錯誤")),
%%            {ok, Role}
%%    end;
%%guard_match_back(Role, _Match, _Ext) ->
%%    ?DEBUG("格式匹配不上~w", [_Ext]),
%%    notice:alert(?T("你已經触发了该事件")),
%%    {ok, Role}.

%%分解 格子表示和战力区间
filter_label_power(_RealPower, [], LabelList, AllPowerList) ->
    {LabelList, AllPowerList};
filter_label_power(RealPower, [{Label, PowerList} | Rest], LabelList, AllPowerList) ->
    NewPowerList  = [{round(MinRadio * RealPower / 1000), round(MaxRadio * RealPower / 1000)} || {MinRadio, MaxRadio} <- PowerList],
    filter_label_power(RealPower, Rest, [Label | LabelList], [NewPowerList | AllPowerList]).

%%回调处理守卫匹配
do_guard_match_back(_Role, _Floor, _Difficulty, [], _LabelRest, TileList, ExchangeTileList, FightIds) ->
    {TileList, ExchangeTileList, FightIds};
do_guard_match_back(_Role, _Floor, _Difficulty, _FormationRole, [], TileList, ExchangeTileList, FightIds) ->
    {TileList, ExchangeTileList, FightIds};
%%匹配到正常玩家
do_guard_match_back(Role = #role{m_planes = #m_planes{dun_power = MaxPower}}, Floor, Difficulty, [#formation_role{id = ArenaId, name =  Name, face_id = Face, lev = Lev, formation_type = FormationType,
    partners = FormationPartners, sprite_lev = SpriteLev, sprite_break_lev = SpriteBreakLev, sprites = Sprites, hallows_id = HallowsId,
    hallows_lev = HallowsLev, hallows_skill_lev = HallowsSkillLev, hallows_look_id = HallowsLookId, hallows_all_look_ids = AllLooksIds,
    hallows_lucky = HallowsLucky, hallows_seal = HallowsSeal, hallows_refine = HallowRefine, face_file = FaceFile, ext = FormationRoleExt} | RoleRest],
    [Label | LabelRest], TileList, ExchangeTileList, FightIds) ->
    case lists:keyfind(Label, #planes_tile.label, TileList) of
        PlanesTile = #planes_tile{ext = [], evt_id = EvtId} ->
            StrengthRadio = get_real_strength_radio(EvtId, MaxPower),
            {Partners, PosInfo, ExpendPower} = get_partner_information(FormationPartners, StrengthRadio, [], [], 0),
            FaceUpdateTime = list_util:keyfind(?formation_role_ext_face_update_time, FormationRoleExt, 0),
            NewPlanesTile = PlanesTile#planes_tile{combat_power = ExpendPower,
                ext = [{ArenaId, Name, Face, Lev, FormationType, PosInfo,
                    {HallowsId, HallowsLev, HallowsSkillLev, HallowsLookId, AllLooksIds, HallowsLucky, HallowsSeal, HallowRefine},
                    Partners, SpriteLev, SpriteBreakLev, Sprites, FaceUpdateTime, FaceFile}]},
            NewTileList = lists:keyreplace(Label, #planes_tile.label, TileList, NewPlanesTile),
            do_guard_match_back(Role, Floor, Difficulty, RoleRest, LabelRest, NewTileList, [NewPlanesTile | ExchangeTileList], [ArenaId |FightIds]);
        _ ->
            do_guard_match_back(Role, Floor, Difficulty, RoleRest, LabelRest, TileList, ExchangeTileList, FightIds)
    end;
%%匹配不到正常玩家 改成匹配机器人
do_guard_match_back(Role = #role{lev = RoleLev, m_planes = #m_planes{dun_power = MaxPower}}, Floor, Difficulty,
    [false | RoleRest], [Label | LabelRest], TileList, ExchangeTileList, FightIds) ->
    case lists:keyfind(Label, #planes_tile.label, TileList) of
        PlanesTile = #planes_tile{ext = [], evt_id = EvtId} ->
            case get_match_guard_monster_information(EvtId, MaxPower, RoleLev) of
                {RealPower, DataExt} ->
                    case planes_data:get_monster_ids({Floor, Difficulty, RealPower}) of
                        IdList when is_list(IdList) ->
                            case util:rand_list(IdList, 2) of
                                {FightId, _} ->
                                    Name1 = util:rand_list(random_name_data:arena_list(1)),
                                    Name2 = util:rand_list(random_name_data:arena_list(2)),
                                    Name3 = util:rand_list(random_name_data:arena_list(3)),
                                    Name = <<Name1/binary, Name2/binary, Name3/binary>>,
                                    #{partners := Partners, formation := FormationType, hallows := {HallowsId, HallowsStep, HallowsSkill},
                                        sprite_info := {SpriteLev, SpriteBreakLev, Sprites}}
                                        = robot:get(Role#role{max_power = RealPower}, FightId, #{max_num => 5}),
                                    ExpendPower = planes:get_monster_real_power(DataExt, Partners),
                                    PosInfo = [{Pid1, Pid1} || #partner{id = Pid1} <- Partners],
                                    NewPlanesTile = PlanesTile#planes_tile{combat_power = ExpendPower,
                                        ext = [{FightId, Name, FormationType, PosInfo, {HallowsId, HallowsStep, HallowsSkill}, Partners, SpriteLev, SpriteBreakLev, Sprites}]},
                                    NewTileList = lists:keyreplace(Label, #planes_tile.label, TileList, NewPlanesTile),
                                    do_guard_match_back(Role, Floor, Difficulty, RoleRest, LabelRest, NewTileList, [NewPlanesTile | ExchangeTileList], FightIds);
                                _ ->
                                    do_guard_match_back(Role, Floor, Difficulty, RoleRest, LabelRest, TileList, ExchangeTileList, FightIds)
                            end;
                        _ ->
                            do_guard_match_back(Role, Floor, Difficulty, RoleRest, LabelRest, TileList, ExchangeTileList, FightIds)
                    end;
                _ ->
                    do_guard_match_back(Role, Floor, Difficulty, RoleRest, LabelRest, TileList, ExchangeTileList, FightIds)
            end;
        _ ->
            do_guard_match_back(Role, Floor, Difficulty, RoleRest, LabelRest, TileList, ExchangeTileList, FightIds)
    end;
do_guard_match_back(_Role, _Floor, _Difficulty, _FormationRole, _LabelRest, TileList, ExchangeTileList, FightIds) ->
    {TileList, ExchangeTileList, FightIds}.

%%获得下一行需要匹配的守卫事件信息
init_next_guard_event([], _Line, _MaxPower) ->
    skip;
init_next_guard_event([#planes_tile{label = Label = {Line, _}, evt_id = EvtId, ext = []} | Rest], Line, MaxPower) ->
    case planes_data:get_evt(EvtId) of
        #planes_evt_data{type = ?planes_event_guard, ext = DataExt} ->
            planes:put_planes_guard_init_power_list(DataExt, MaxPower, Label);
        _ ->
            skip
    end,
    init_next_guard_event(Rest, Line, MaxPower);
init_next_guard_event([#planes_tile{} | Rest], Line, MaxPower) ->
    init_next_guard_event(Rest, Line, MaxPower);
init_next_guard_event(_Rest, _Line, _MaxPower) ->
    skip.


%%得到守卫攻血加成比例
get_real_strength_radio(EvtId, MaxPower) ->
    case planes_data:get_evt(EvtId) of
        #planes_evt_data{ext = DataExt} ->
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
            end;
        _ ->
            {1000, 1000}
    end.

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


