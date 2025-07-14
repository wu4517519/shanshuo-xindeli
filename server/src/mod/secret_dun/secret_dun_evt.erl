%%----------------------------------------------------
%% 位面事件操作点击
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(secret_dun_evt).
-export([
     click/4
    ,action/8
]).
-include("common.hrl").
-include("role.hrl").
-include("secret_dun.hrl").
-include("partner.hrl").
-include("combat.hrl").
-include("formation.hrl").
-include("arena.hrl").
-include("role_match.hrl").
-include("item.hrl").
-include("trigger.hrl").
-include("holiday.hrl").
-include("game_assets.hrl").
-include("sprite.hrl").

%% @doc 位面事件点击
-spec click(#role{}, Index::pos_integer(), Action::non_neg_integer(), Ext::list()) -> {false, binary()} | {ok, #role{}} | ok.
click(#role{m_secret_dun = #m_secret_dun{dun_id = 0}}, _, _, _) ->
    {false, ?T("无法操作")};
click(Role = #role{m_secret_dun = SecretDun = #m_secret_dun{floor_list = FloorList, dun_floor = NowFloor}}, Index, Action, Ext) ->
    case lists:keyfind(NowFloor, #secret_floor.floor, FloorList) of
        SecretFloor = #secret_floor{index = NowIndex, tile_list = TileList} ->
            case secret_dun_tile:check_click(NowIndex, Index) of
                true ->
                    case lists:keyfind(Index, #secret_tile.index, TileList) of
                        false ->
                            {false, ?T("格子事件不存在")};
                        #secret_tile{is_hide = ?true} ->
                            {false, ?T("该格子不能操作")};
                        #secret_tile{status = Status} when Status =:= ?secret_tile_status_finish orelse Status =:= ?secret_tile_status_blank ->
                            {false, ?T("该格子不能操作")};
                        SecretTile = #secret_tile{evtid = EvtId, status = ?secret_tile_status_doing} ->
                            do_click(Role, SecretDun, SecretFloor, SecretTile, Action, Ext, secret_dun_data:get_evt(EvtId));
                        _ ->
                            {false, ?T("格子状态异常")}
                    end;
                _ ->
                    {false, ?T("事件距离太远")}
            end;
        _ ->
            {false, ?T("没有该层的信息")}
    end.

%% @doc %%执行操作格子
-spec action(#role{}, #m_secret_dun{}, #secret_floor{}, #secret_tile{}, list(), #evt_data{}, list(), tuple()) -> {ok, #role{}} | {false, string()}.
action(Role = #role{}, SecretDun = #m_secret_dun{floor_list = FloorList, dun_id = DunId, dun_floor = NowFloor}, SecretFloor = #secret_floor{floor = Floor, tile_list = TileList}, SecretTile = #secret_tile{index = Index, evtid = EvtId}, _, #evt_data{type = Type, group_id = GroupId, id = LogId}, [], Args) ->
    NewTileList = lists:keyreplace(Index, #secret_tile.index, TileList, SecretTile),
    NewSecretFloor = SecretFloor#secret_floor{tile_list = NewTileList},
    NewFloorList = lists:keyreplace(Floor, #secret_floor.floor, FloorList, NewSecretFloor),
    NewSecretDun = SecretDun#m_secret_dun{floor_list = NewFloorList},
    NewRole = Role#role{m_secret_dun = NewSecretDun},
    NewRole1 = secret_dun:session(NewRole, EvtId),
    ChangeTileList = maps:get(change_tile_list, Args, []),
    NewChangeTileList = [SecretTile | ChangeTileList],
    secret_dun:push(NewRole1, 23102, {Floor, NewChangeTileList}),
    secret_dun:push(NewRole1, 23100),

    NewRole3 =
        case Type of
            ?secret_dun_event_treasure ->
                role_trigger:fire(#evt_enter_secret_treasure{}, NewRole1);
            ?secret_dun_event_guard ->
                case maps:get(combat, Args, ?false) of
                    ?false ->
                        case maps:get(flag, Args, ?false) of
                            ?true ->
                                role_trigger:fire([#evt_enter_secret_kill_monster{}, #evt_enter_secret_kill_monster2{}], NewRole1);
                            _ ->
                                NewRole1
                        end;
                    _ ->
                        NewRole1
                end;
            ?secret_dun_event_collective_reply2 ->
                role_trigger:fire(#evt_enter_secret_reply{}, NewRole1);
            ?secret_dun_event_loan_partner ->
                secret_dun:push(NewRole1, 23115),
                role_trigger:fire(#evt_enter_secret_loan{}, NewRole1);
            ?secret_dun_event_gateway ->
                case lists:keyfind(NowFloor, #secret_floor.floor, NewFloorList) of
                    #secret_floor{walk_tile = WalkTile} ->
                        case length(WalkTile) > 1 of
                            true ->
                                ok;
                            _ ->
                                LogName =
                                    case secret_dun_data:get_dun_name({DunId, NowFloor}) of
                                        undefined ->
                                            ?T("极冰雪原");
                                        Name ->
                                            Name
                                    end,
                                log:save(join, {NewRole1, ?LS("位面探险"), util:fbin(?LS("~ts-~w"), [LogName, NowFloor])}),
                                log:save(task, {NewRole1, 0, DunId, util:fbin(?LS("进入位面探险副本-~w"), [NowFloor]), 101, ?LS("位面探险通关"), util:fbin(?LS("任务对应层数-~w"), [NowFloor])}),
                                log:save(task, {NewRole1, 1, DunId, util:fbin(?LS("进入位面探险副本-~w"), [Floor]), 101, ?LS("位面探险通关"), util:fbin(?LS("任务对应层数-~w"), [Floor])})
                        end
                end,
                NewRole1;
            _ ->
                NewRole1
        end,
    IsPass = maps:get(is_pass, Args, ?false),
    NewRole4 =
        case IsPass =:= ?true of
            true ->
                log:save(task, {NewRole3, 1, DunId, util:fbin(?LS("进入位面探险副本-~w"), [DunId]), 101, ?LS("位面探险通关"), ?LS("位面探险通关")}),
                log:save(task, {NewRole3, 1, DunId, util:fbin(?LS("进入位面探险副本-~w"), [Floor]), 101, ?LS("位面探险通关"), util:fbin(?LS("任务对应层数-~w"), [Floor])}),
                log:save(task, {NewRole3, 0, LogId, util:fbin(?LS("位面探险通关100%副本Id-~w"), [DunId]), 105, ?LS("位面探险"), ?LS("位面探险")}),
                log:save(task, {NewRole3, 1, LogId, util:fbin(?LS("位面探险通关100%副本Id-~w"), [DunId]), 105, ?LS("位面探险"), ?LS("位面探险")}),
                role_trigger:fire(#evt_enter_secret_pass{dun_id = DunId}, NewRole3);
            _ ->
                NewRole3
        end,
    case lists:member(Type, secret_dun_evt_lib:get_no_log_event()) of
        true ->
            ok;
        _ ->
            IsCombatLog = maps:get(combat, Args, ?false),
            case (Type =:= ?secret_dun_event_monster orelse Type =:= ?secret_dun_event_guard) andalso IsCombatLog =:= ?true of
                true ->
                    ok;
                _ ->
                    TypeLogName = secret_dun_evt_lib:get_name(Type),
                    log:save(join, {NewRole4, ?LS("位面探险事件参与"), util:fbin(?LS("~ts-~w-~w"), [TypeLogName, DunId, Floor])}),
                    log:save(task, {NewRole4, 0, LogId, util:fbin(?LS("~w-~w-~ts"), [DunId, Floor, TypeLogName]), 102, ?LS("位面探险事件"), ?LS("位面探险事件")}),
                    log:save(task, {NewRole4, 1, LogId, util:fbin(?LS("~w-~w-~ts"), [DunId, Floor, TypeLogName]), 102, ?LS("位面探险事件"), ?LS("位面探险事件")}),
                    case GroupId > 0 of
                        true ->
                            log:save(task, {NewRole4, 0, DunId * 1000000 + Floor * 1000 + GroupId, util:fbin(?LS("~w-~w-~w"), [DunId, Floor, GroupId]), 104, ?LS("位面探险事件"), ?LS("位面探险事件")}),
                            log:save(task, {NewRole4, 1, DunId * 1000000 + Floor * 1000 + GroupId, util:fbin(?LS("~w-~w-~w"), [DunId, Floor, GroupId]), 104, ?LS("位面探险事件"), ?LS("位面探险事件")});
                        _ ->
                            ok
                    end
            end
    end,
    {ok, NewRole4};
%%执行操作格子 操作事件
action(Role, SecretDun, SecretFloor, SecretTile, Ext, EvtData, [do | Rest], Args) ->
    case do_action(Role, SecretDun, SecretFloor, SecretTile, Ext, EvtData, Args) of
        ok ->
            action(Role, SecretDun, SecretFloor, SecretTile, Ext, EvtData, Rest, Args#{flag => ?true});
        {ok, NewRole, NewSecretDun, NewSecretFloor, NewSecretTile, NewArgs} ->
            action(NewRole, NewSecretDun, NewSecretFloor, NewSecretTile, Ext, EvtData, Rest, NewArgs);
        {ok, NewRole, NewSecretDun, NewSecretFloor, NewSecretTile, NewArgs, combat} ->
            action(NewRole, NewSecretDun, NewSecretFloor, NewSecretTile, Ext, EvtData, [hide], NewArgs#{combat => ?true});
        {false, Reason} ->
            {false, Reason};
        _ ->
            {false, ?T("参数错误")}
    end;
%%执行操作格子 判断是否让事件变成已完成
action(Role, SecretDun, SecretFloor, SecretTile = #secret_tile{status = Status}, Ext, EvtData = #evt_data{win_delete = WinFlag, false_delete = LoseFlag, type = Type}, [delete | Rest], Args = #{flag := Flag}) ->
    {NewSecretTile, FlagExchage} =
        case Type =:= ?secret_dun_event_rand_reward of
            true ->
                {SecretTile#secret_tile{status = ?secret_tile_status_finish}, ?true};
            _ ->
                case (Flag =:= ?true andalso WinFlag =:= ?true) orelse (Flag =:= ?false andalso LoseFlag =:= ?true)  of
                    true ->
                        case Status =:= ?secret_tile_status_doing of
                            true ->
                                {SecretTile#secret_tile{status = ?secret_tile_status_finish}, ?true};
                            _ ->
                                {SecretTile, ?true}
                        end;
                    _ ->
                        {SecretTile, ?false}
                end
        end,
    action(Role, SecretDun, SecretFloor, NewSecretTile, Ext, EvtData, Rest, Args#{exchange => FlagExchage});
%%执行操作格子 执行奖励
action(Role, SecretDun, SecretFloor, SecretTile = #secret_tile{win_reward_time = WinRewardTime, false_reward_time = FalseRewardTime}, Ext,
    EvtData = #evt_data{win_reward_time = WinDataTime, win_reward_list = WinRewardList, false_reward_time = FalseDataTime, false_reward_list = FalseRewardList, type = Type}, [reward | Rest], Args = #{flag := Flag}) ->
    Return =
        case Flag of
            ?secret_dun_reward_type ->
                RewardList = maps:get(reward, Args, []),
                reward(Role, SecretDun, SecretFloor, SecretTile, Flag, RewardList, Type);
            ?true when WinDataTime > WinRewardTime ->
                reward(Role, SecretDun, SecretFloor, SecretTile, Flag, WinRewardList, Type);
            ?false when FalseDataTime > FalseRewardTime ->
                reward(Role, SecretDun, SecretFloor, SecretTile, Flag, FalseRewardList, Type);
            _ ->
                {Role, SecretDun, SecretFloor, SecretTile}
        end,
    case Return of
        {NewRole, NewSecretDun, NewSecretFloor, NewSecretTile} ->
            action(NewRole, NewSecretDun, NewSecretFloor, NewSecretTile, Ext, EvtData, Rest, Args);
        {false, Reason} ->
            {false, Reason};
        _ ->
            {false, ?T("获得奖励失败")}
    end;
%%执行转换格子id
action(Role, SecretDun, SecretFloor, SecretTile = #secret_tile{}, Ext, EvtData = #evt_data{exchange_id = ExchangeId}, [exchange | Rest], Args = #{exchange := Exchange}) ->
    NewSecretTile =
        case Exchange =:= ?true of
            true when ExchangeId < 0 ->
                SecretTile;
            true when ExchangeId =:= 0 ->
                SecretTile#secret_tile{status = ?secret_tile_status_blank, evtid = 0, win_reward_time = 0, false_reward_time = 0, ext = [], defend_radio = [], platform = ?false, switch = ?false, is_hide = ?false};
            true ->
                SecretTile#secret_tile{status = ?secret_tile_status_doing, evtid = ExchangeId, win_reward_time = 0, false_reward_time = 0, ext = [], defend_radio = [], platform = ?false, switch = ?false, is_hide = ?false};
            _ ->
                SecretTile
        end,
    action(Role, SecretDun, SecretFloor, NewSecretTile, Ext, EvtData, Rest, Args);
%%执行隐藏格子id
action(Role, SecretDun, SecretFloor, SecretTile = #secret_tile{index = Index}, Ext, EvtData = #evt_data{group_id = GroupId}, [hide | Rest], Args) ->
    case GroupId =:= 0 of
        true ->
            action(Role, SecretDun, SecretFloor, SecretTile, Ext, EvtData, Rest, Args);
        _ ->
            {NewSecretFloor, AddChangeTileList} = secret_dun_evt_lib:hide(SecretFloor, GroupId, Index),
            ChangeTileList = maps:get(change_tile_list, Args, []),
            NewChangeTileList = ChangeTileList ++ AddChangeTileList,
            action(Role, SecretDun, NewSecretFloor, SecretTile, Ext, EvtData, Rest, Args#{change_tile_list => NewChangeTileList})
    end;
%%增加进度值
action(Role, SecretDun = #m_secret_dun{val = Val, max_val = MaxVal, dun_ids = DunIds, dun_id = DunId}, SecretFloor, SecretTile = #secret_tile{evtid = EvTid}, Ext, EvtData, [add_val | Rest], Args) ->
    AddVal = secret_dun_data:get_event_val(EvTid),
    NewVal = AddVal + Val,
    NewDunIds =
        case NewVal >= MaxVal of
            true ->
                case lists:member(DunId, DunIds) of
                    true ->
                        DunIds;
                    _ ->
                        [DunId | DunIds]
                end;
            _ ->
                DunIds
        end,
    IsPass =
        case Val < MaxVal andalso NewVal >= MaxVal of
            true ->
                ?true;
            _ ->
                ?false
        end,
    NewSecretDun = SecretDun#m_secret_dun{val = NewVal, dun_ids = NewDunIds},
    action(Role, NewSecretDun, SecretFloor, SecretTile, Ext, EvtData, Rest, Args#{is_pass => IsPass});
action(_, _, _, _, _, _, _, _) ->
    {false, ?T("参数错误")}.
%%%===================================================================
%%% Internal functions
%%%===================================================================
%% 事件点击处理 根据操作类型 和 配置信息匹配不同的事件作相应的操作处理
%%请求数据
do_click(Role, SecretDun, SecretFloor, SecretTile, ?secret_dun_action_lookup, Ext, EvtData) ->
    case observer(Role, SecretDun, SecretFloor, SecretTile, Ext, EvtData) of
        ok ->
            {ok, Role};
        {ok, NewRole, NewSecretDun = #m_secret_dun{floor_list = FloorList}, NewSecretFloor = #secret_floor{floor = Floor, tile_list = TileList}, NewSecretTile = #secret_tile{index = Index}} ->
            NewTileList = lists:keyreplace(Index, #secret_tile.index, TileList, NewSecretTile),
            NewSecretFloor1 = NewSecretFloor#secret_floor{tile_list = NewTileList},
            NewFloorList = lists:keyreplace(Floor, #secret_floor.floor, FloorList, NewSecretFloor1),
            NewSecretDun1 = NewSecretDun#m_secret_dun{floor_list = NewFloorList},
            NewRole1 = NewRole#role{m_secret_dun = NewSecretDun1},
            {ok, NewRole1};
        {false, Reason} ->
            {false, Reason}
    end;
%%操作格子
do_click(Role, SecretDun, SecretFloor, SecretTile, ?secret_dun_action_do, Ext, EvtData) ->
    action(Role, SecretDun, SecretFloor, SecretTile, Ext, EvtData, [do, delete, reward, add_val, exchange, hide], #{});
do_click(_Role, _SecretDun, _SecretFloor, _SecretTile, _Action, _Ext, _EvtData) ->
    ?ERR("角色[~ts]操作格子:~w 失败 action=~w ext=~w, evt_data=~w", [_Role#role.name, _SecretTile, _Action, _Ext, _EvtData]),
    {false, ?T("操作失败")}.

%%执行操作观察事件
observer(_Role, _SecretDun, _SecretFloor, _SecretTile, _Ext, #evt_data{type = ?secret_dun_event_blank}) ->
    ok;
observer(_Role, _SecretDun, _SecretFloor, _SecretTile, _Ext, #evt_data{type = ?secret_dun_event_treasure}) ->
    ok;
observer(Role = #role{lev = RoleLev}, SecretDun = #m_secret_dun{dun_id = DunId, dun_power = MaxPower}, SecretFloor, SecretTile = #secret_tile{ext = RoleExt, defend_radio = DefendRadio}, _Ext,
    #evt_data{type = ?secret_dun_event_monster, ext = DataExt}) ->
    NewStrengthRadio =
        case lists:keyfind(strength, 1, DataExt) of
            {strength, StrengthRadio} ->
                StrengthRadio;
            _ ->
                1000
        end,
    case RoleExt of
        [{FightId, Name}] ->
            #{partners := Partners, lev := Lev, face := Face, formation := FormationType, hallows := {HallowsId, _, _}} = robot:get(Role, FightId, #{max_num => 5}),
            ExpendPower = lists:sum([PPower || #partner{power = PPower} <- Partners]),
            Fun = fun(#partner{id = Pid, bid = Bid, use_skin = UseSkin, lev = PLev, star = Star}) ->
                HpPer =
                case lists:keyfind(Pid, 1, DefendRadio) of
                    {_, Radio} ->
                        Radio;
                    _ ->
                        100
                end,
                {Pid, Pid, Bid, PLev, Star, [{?FIGHT_OBJECT_EXTRA_SKIN, UseSkin}], HpPer}
                  end,
            PList = [Fun(I) || I <- Partners],
%%            PList = [{Pid, Bid, PLev, Star, [{?FIGHT_OBJECT_EXTRA_SKIN, UseSkin}, HpPer]} || #partner{id = Pid, bid = Bid, use_skin = UseSkin, lev = PLev, star = Star} <- Partners],
            secret_dun:push(Role, 23109, {FightId, <<>>, Name, Face, Lev, ExpendPower, PList, FormationType, [], HallowsId, 0, NewStrengthRadio}),
            ok;
        [{FightId, Name, FormationType, _PosInfo, {HallowsId, _HallowsStep, _HallowsSkill}, Partners, SpriteLev, _SpriteBreakLev, Sprites}] ->
            #{lev := Lev, face := Face} = robot:get(Role, FightId, #{max_num => 5}),
            ExpendPower = lists:sum([PPower || #partner{power = PPower} <- Partners]),
            Fun = fun(#partner{id = Pid, bid = Bid, use_skin = UseSkin, lev = PLev, star = Star}) ->
                HpPer =
                    case lists:keyfind(Pid, 1, DefendRadio) of
                        {_, Radio} ->
                            Radio;
                        _ ->
                            100
                    end,
                {Pid, Pid, Bid, PLev, Star, [{?FIGHT_OBJECT_EXTRA_SKIN, UseSkin}], HpPer}
                  end,
            PList = [Fun(I) || I <- Partners],
%%            PList = [{Pid, Bid, PLev, Star, [{?FIGHT_OBJECT_EXTRA_SKIN, UseSkin}]} || #partner{id = Pid, bid = Bid, use_skin = UseSkin, lev = PLev, star = Star} <- Partners],
            secret_dun:push(Role, 23109, {FightId, <<>>, Name, Face, Lev, ExpendPower, PList, FormationType, Sprites, HallowsId, SpriteLev, NewStrengthRadio}),
            ok;
        _ ->
            CalculatingCoefficient = ?calculating_coefficient,
            MinPowerLimit1 =
            case secret_dun_data:get_limit_power(DunId) of
                MinPowerLimit when is_integer(MinPowerLimit) ->
                    MinPowerLimit;
                _ ->
                    100000
            end,
            RealPower = (MinPowerLimit1 + round(MaxPower - MinPowerLimit1)) / (round(RoleLev / 5) * CalculatingCoefficient) * (round(RoleLev / 5) * CalculatingCoefficient),
            RealPower1 = trunc(RealPower),
            Return =
                case lists:keyfind(group, 1, DataExt) of
                    {group, GroupId} ->
                        case secret_dun_data:get_robot_ids({GroupId, RealPower1}) of
                            IdList when is_list(IdList) ->
                                {?true, IdList};
                            _ ->
                                false
                        end;
                    _ ->
                        false
                end,
            case Return of
                {?true, IdList1} ->
                    case util:rand_list(IdList1, 2) of
                        {FightId, _} ->
%%                            Name1 = util:rand_list(random_name_data:arena_list(1)),
%%                            Name2 = util:rand_list(random_name_data:arena_list(2)),
%%                            Name3 = util:rand_list(random_name_data:arena_list(3)),
                            Name1 = ?T("首领怪物"),
                            Name = <<Name1/binary>>,
                            #{partners := Partners, lev := Lev, face := Face, formation := FormationType, hallows := {HallowsId, HallowsStep, HallowsSkill}, sprite_info := {SpriteLev, SpriteBreakLev, Sprites}} = robot:get(Role#role{max_power = RealPower1}, FightId, #{max_num => 5}),
                            ExpendPower = lists:sum([PPower || #partner{power = PPower} <- Partners]),
                            Fun = fun(#partner{id = Pid, bid = Bid, use_skin = UseSkin, lev = PLev, star = Star}) ->
                                HpPer =
                                    case lists:keyfind(Pid, 1, DefendRadio) of
                                        {_, Radio1} ->
                                            Radio1;
                                        _ ->
                                            100
                                    end,
                                {Pid, Pid, Bid, PLev, Star, [{?FIGHT_OBJECT_EXTRA_SKIN, UseSkin}], HpPer}
                                  end,
                            PList = [Fun(I) || I <- Partners],
%%                            PList = [{Pid, Bid, PLev, Star, [{?FIGHT_OBJECT_EXTRA_SKIN, UseSkin}]} || #partner{id = Pid, bid = Bid, use_skin = UseSkin, lev = PLev, star = Star} <- Partners],
                            secret_dun:push(Role, 23109, {FightId, <<>>, Name, Face, Lev, ExpendPower, PList, FormationType, Sprites, HallowsId, SpriteLev, NewStrengthRadio}),
                            PosInfo = [{Pid1, Pid1} || #partner{id = Pid1} <- Partners],
                            NewSecretTile = SecretTile#secret_tile{ext = [{FightId, Name, FormationType, PosInfo, {HallowsId, HallowsStep, HallowsSkill}, Partners, SpriteLev, SpriteBreakLev, Sprites}]},
                            {ok, Role, SecretDun, SecretFloor, NewSecretTile};
                        _ ->
                            {false, ?T("没有对应的怪物")}
                    end;
                _ ->
                    {false, ?T("没有对应的怪物")}
            end
    end;
observer(Role, SecretDun = #m_secret_dun{dun_power = MaxPower}, SecretFloor, SecretTile = #secret_tile{ext = RoleExt, defend_radio = DefendRadio}, Ext, DataExt = #evt_data{type = ?secret_dun_event_guard, ext = EventExt}) ->
    NewStrengthRadio =
    case lists:keyfind(group, 1, EventExt) of
        {group, GroupId} ->
            case secret_dun_data:get_guard_ext({GroupId, MaxPower}) of
                NewDataExt when is_list(NewDataExt) ->
                    case lists:keyfind(strength, 1, NewDataExt) of
                        {strength, StrengthRadio} ->
                            StrengthRadio;
                        _ ->
                            1000
                    end;
                _ ->
                    1000
            end;
        _ ->
            1000
    end,
    case RoleExt of
        [{FightId = {Rid, SrvId}, Name}] ->
            case role_robot:get_role(FightId) of
                {ok, Robot = #role_robot{face_id = Face, lev = Lev, partners = Partners, m_sprite_tree = #m_sprite_tree{sprites = Sprites}}} ->
                    #formation_sys{pos_info = PosInfo, type = FormationType, hallows_id = HallowsId} = formation:get_sys_formation(Robot, ?FORMATION_SYS_TYPE_ARENA),
                    {PushList, AllPower} = get_push_and_power(PosInfo, Partners, DefendRadio, [], 0),
                    secret_dun:push(Role, 23109, {Rid, SrvId, Name, Face, Lev, AllPower, PushList, FormationType, Sprites, HallowsId, 0, NewStrengthRadio}),
                    ok;
                _ ->
                    get_arena_defend(Role, SecretDun, SecretFloor, SecretTile, Ext, DataExt)
            end;
        [{FightId = {Rid, SrvId}, Name, FormationType, PosInfo, HallowsId, Partners, SpriteLev, _SpriteBreakLev, Sprites}] ->
            case role_robot:get_role(FightId) of
                {ok, #role_robot{face_id = Face, lev = Lev}} ->
                    Fun = fun({Pos, PId}) ->
                        #partner{bid = Bid, use_skin = UseSkin, lev = PLev, star = Star} = lists:keyfind(PId, #partner.id, Partners),
                        HpPer =
                            case lists:keyfind(PId, 1, DefendRadio) of
                                {_, Radio} ->
                                    Radio;
                                _ ->
                                    100
                            end,
                        {PId, Pos, Bid, PLev, Star, [{?FIGHT_OBJECT_EXTRA_SKIN, UseSkin}], HpPer}
                          end,
                    PList = [Fun(I) || I <- PosInfo],
                    ExpendPower = lists:sum([PPower || #partner{power = PPower} <- Partners]),
                    secret_dun:push(Role, 23109, {Rid, SrvId, Name, Face, Lev, ExpendPower, PList, FormationType, Sprites, HallowsId, SpriteLev, NewStrengthRadio}),
                    ok;
                _ ->
                    get_arena_defend(Role, SecretDun, SecretFloor, SecretTile, Ext, DataExt)
            end;
        [{FightId, Name}] ->
            #{partners := Partners, lev := Lev, face := Face, formation := FormationType, hallows := {HallowsId, _, _}} = robot:get(Role, FightId, #{max_num => 5}),
            ExpendPower = lists:sum([PPower || #partner{power = PPower} <- Partners]),
            Fun = fun(#partner{id = Pid, bid = Bid, use_skin = UseSkin, lev = PLev, star = Star}) ->
                HpPer =
                    case lists:keyfind(Pid, 1, DefendRadio) of
                        {_, Radio} ->
                            Radio;
                        _ ->
                            100
                    end,
                {Pid, Pid, Bid, PLev, Star, [{?FIGHT_OBJECT_EXTRA_SKIN, UseSkin}], HpPer}
                  end,
            PList = [Fun(I) || I <- Partners],
%%            PList = [{Pid, Bid, PLev, Star, [{?FIGHT_OBJECT_EXTRA_SKIN, UseSkin}]} || #partner{id = Pid, bid = Bid, use_skin = UseSkin, lev = PLev, star = Star} <- Partners],
            secret_dun:push(Role, 23109, {FightId, <<>>, Name, Face, Lev, ExpendPower, PList, FormationType, [], HallowsId, 0, NewStrengthRadio}),
            ok;
        [{FightId, Name, FormationType, _PosInfo, {HallowsId, _HallowsStep, _HallowsSkill}, Partners, SpriteLev, _SpriteBreakLev, Sprites}] ->
            #{lev := Lev, face := Face} = robot:get(Role, FightId, #{max_num => 5}),
            ExpendPower = lists:sum([PPower || #partner{power = PPower} <- Partners]),
            Fun = fun(#partner{id = Pid, bid = Bid, use_skin = UseSkin, lev = PLev, star = Star}) ->
                HpPer =
                    case lists:keyfind(Pid, 1, DefendRadio) of
                        {_, Radio} ->
                            Radio;
                        _ ->
                            100
                    end,
                {Pid, Pid, Bid, PLev, Star, [{?FIGHT_OBJECT_EXTRA_SKIN, UseSkin}], HpPer}
                  end,
            PList = [Fun(I) || I <- Partners],
%%            PList = [{Pid, Bid, PLev, Star, [{?FIGHT_OBJECT_EXTRA_SKIN, UseSkin}]} || #partner{id = Pid, bid = Bid, use_skin = UseSkin, lev = PLev, star = Star} <- Partners],
            secret_dun:push(Role, 23109, {FightId, <<>>, Name, Face, Lev, ExpendPower, PList, FormationType, Sprites, HallowsId, SpriteLev, NewStrengthRadio}),
            ok;
        _ ->
            get_arena_defend(Role, SecretDun, SecretFloor, SecretTile, Ext, DataExt)
    end;
%%observer(Role, SecretDun, SecretFloor, SecretTile, Ext, #evt_data{type = ?secret_dun_event_key_treasure}) ->
%%    ok;
observer(_Role, _SecretDun, _SecretFloor, _SecretTile, _Ext, #evt_data{type = ?secret_dun_event_born}) ->
    ok;
observer(Role, _SecretDun = #m_secret_dun{dun_id = DunId}, _SecretFloor = #secret_floor{floor = Floor}, _SecretTile = #secret_tile{index = Index}, _Ext, #evt_data{type = ?secret_dun_event_billboard, ext = BillBoardId}) ->
    case BillBoardId of
        [Id | _] ->
            secret_dun:push(Role, 23108, {DunId, Floor, Index, [{?secret_dun_proto23108_8, Id, 0}]}),
            ok;
        _ ->
            ok
    end;
observer(_Role, _SecretDun, _SecretFloor, _SecretTile, _Ext, #evt_data{type = ?secret_dun_event_gain}) ->
    ok;
observer(_Role, _SecretDun, _SecretFloor, _SecretTile, _Ext, #evt_data{type = Type}) when Type =:= ?secret_dun_event_collective_reply orelse Type =:= ?secret_dun_event_collective_reply2 ->
    ok;
observer(_Role, _SecretDun, _SecretFloor, _SecretTile, _Ext, #evt_data{type = ?secret_dun_event_gateway}) ->
    ok;
observer(Role = #role{id  = RoleId, partner_bag = #partner_bag{partner_list = PartnerList}}, SecretDun = #m_secret_dun{dun_power = MaxPower}, SecretFloor, SecretTile = #secret_tile{ext = ShowList}, _Ext, #evt_data{type = ?secret_dun_event_loan_partner, ext = DataExt}) ->
    case ShowList of
        [] ->
            PlayerNumber = ?number_player,
            CorrectionFactor = ?correction_factor,
            {MinPowerRadio, MaxPowerRadio} = ?combat_section,
            MinPlayerPower = round(MinPowerRadio * MaxPower / 1000),
            MaxPlayerPower = round(MaxPowerRadio * MaxPower / 1000),
            PartnerNum =
                case lists:keyfind(num, 1, DataExt) of
                    {num, Num} ->
                        Num;
                    _ ->
                        4
                end,
            PartnerPowerSection1 =
                case lists:keyfind(power, 1, DataExt) of
                    {power, PartnerPowerSection} ->
                        PartnerPowerSection;
                    _ ->
                        [{800, 1200}]
                end,
            MaxPartnerPower =
            case lists:reverse(lists:keysort(#partner.power, PartnerList)) of
                #partner{power = Power} ->
                    Power;
                _ ->
                    10000
            end,
            RealPower = MaxPower / 5 + max(MaxPartnerPower - (MaxPower / 5) * CorrectionFactor, 0),
            case role_match:search(#{num => PlayerNumber, conds => [#{type => power, min_lev => 0, max_lev => 200, min_power => MinPlayerPower, max_power => MaxPlayerPower, exclude => [RoleId]}]}) of
                {ok, _, L} ->
                    NewL = list_util:shuffle(L),
                    case get_load_partner(NewL, PartnerNum, PartnerPowerSection1, RealPower, [], MaxPower) of
                        {ok, NewShowList} ->
                            NewSecretTile = SecretTile#secret_tile{ext = NewShowList},
                            secret_dun:push(Role, 23107, {NewShowList}),
                            {ok, Role, SecretDun, SecretFloor, NewSecretTile};
                        {false, Reason} ->
                            {false, Reason}
                    end;
                _ ->
                    case secret_dun_data:get_loan_group(MaxPower) of
                        RobotGroup when is_integer(RobotGroup) ->
                            FilterRobotGroup = [{LoanId, LoanWeight} || {LoanId, GroupId, LoanWeight} <- secret_dun_data:get_all_loan_partner(), GroupId =:= RobotGroup],
                            AddLoanPartner = get_loan_robot(PartnerNum, FilterRobotGroup, [], []),
                            NewShowList = convert_load_partner(1, AddLoanPartner, []),
                            NewSecretTile = SecretTile#secret_tile{ext = NewShowList},
                            secret_dun:push(Role, 23107, {NewShowList}),
                            {ok, Role, SecretDun, SecretFloor, NewSecretTile};
                        _ ->
                            {false, ?T("没有符合条件的租借英雄")}
                    end
            end;
        _ ->
            secret_dun:push(Role, 23107, {ShowList}),
            ok
    end;

%%observer(Role, SecretDun = #m_secret_dun{dun_id = DunId}, SecretFloor = #secret_floor{floor = Floor}, SecretTile = #secret_tile{index = Index, ext = RoleExt}, Ext, #evt_data{type = ?secret_dun_event_question, ext = QuestionList}) ->
%%    case RoleExt of
%%        [] ->
%%            case util:rand_list(QuestionList, 2) of
%%                {QuestionId, _} ->
%%                    NewSecretTile = SecretTile#secret_tile{ext = [QuestionId]},
%%                    secret_dun:push(Role, 23108, {DunId, Floor, Index, [{?secret_dun_proto23108_1, QuestionId, 0}]}),
%%                    {ok, Role, SecretDun, SecretFloor, NewSecretTile};
%%                _ ->
%%                    {false, ?T("没有题目")}
%%            end;
%%        [QuestionId | _] ->
%%            secret_dun:push(Role, 23108, {DunId, Floor, Index, [{?secret_dun_proto23108_1, QuestionId, 0}]}),
%%            ok;
%%        _ ->
%%            {false, ?T("没有题目")}
%%    end;
%%observer(Role, SecretDun, SecretFloor, SecretTile, Ext, #evt_data{type = ?secret_dun_event_guess}) ->
%%    ok;
observer(Role, SecretDun = #m_secret_dun{dun_id = DunId}, SecretFloor = #secret_floor{floor = Floor}, SecretTile = #secret_tile{index = Index, ext = RoleExt}, _Ext, #evt_data{type = ?secret_dun_event_rand_reward, ext = QuestionList}) ->
    case RoleExt of
        [] ->
            case util:rand_list(QuestionList, 2) of
                {QuestionId, _} ->
                    NewSecretTile = SecretTile#secret_tile{ext = [QuestionId]},
                    secret_dun:push(Role, 23108, {DunId, Floor, Index, [{?secret_dun_proto23108_5, QuestionId, 0}]}),
                    {ok, Role, SecretDun, SecretFloor, NewSecretTile};
                _ ->
                    {false, ?T("没有题目")}
            end;
        [QuestionId | _] ->
            secret_dun:push(Role, 23108, {DunId, Floor, Index, [{?secret_dun_proto23108_5, QuestionId, 0}]}),
            ok;
        _ ->
            {false, ?T("没有题目")}
    end;
observer(Role, _SecretDun = #m_secret_dun{dun_id = DunId}, _SecretFloor = #secret_floor{floor = Floor}, _SecretTile = #secret_tile{index = Index}, _Ext, #evt_data{type = ?secret_dun_event_barrier, ext = IdList}) ->
    PushList = [{?secret_dun_proto23108_6, BaseId, Num} ||{BaseId, Num} <- IdList],
    secret_dun:push(Role, 23108, {DunId, Floor, Index, PushList}),
    ok;
observer(_Role, _SecretDun, _SecretFloor, _SecretTile, _Ext, #evt_data{type = ?secret_dun_event_switch}) ->
    ok;
observer(_Role, _SecretDun, _SecretFloor, _SecretTile, _Ext, #evt_data{type = ?secret_dun_event_platform}) ->
    ok;
observer(_Role, _SecretDun, _SecretFloor, _SecretTile, _Ext, #evt_data{type = ?secret_dun_event_forever_barrier}) ->
    ok;
observer(Role, SecretDun = #m_secret_dun{dun_id = DunId, buffs = Buffs}, SecretFloor = #secret_floor{floor = Floor}, SecretTile = #secret_tile{index = Index, ext = BuffList}, _Ext, #evt_data{type = ?secret_dun_event_select_buff, ext = GroupList}) ->
    case BuffList of
        [] ->
            case get_buff(Buffs, GroupList, []) of
                {ok, AddBuffs} ->
                    PushList = [{?secret_dun_proto23108_7, BuffId, 0} || BuffId <- AddBuffs],
                    secret_dun:push(Role, 23108, {DunId, Floor, Index, PushList}),
                    NewSecretTile = SecretTile#secret_tile{ext = AddBuffs},
                    {ok, Role, SecretDun, SecretFloor, NewSecretTile};
                {false, Reason} ->
                    {false, Reason}
            end;
        _ ->
            PushList = [{?secret_dun_proto23108_7, BuffId, 0} || BuffId <- BuffList],
            secret_dun:push(Role, 23108, {DunId, Floor, Index, PushList}),
            ok
    end;
observer(_, _, _, _, _, _) ->
    {false, ?T("参数错误")}.

%%操作具体事件
do_action(_Role, _SecretDun, _SecretFloor, _SecretTile, _Ext, #evt_data{type = ?secret_dun_event_blank}, _Args) ->
    ok;
do_action(Role, SecretDun, SecretFloor, SecretTile, Ext, EvtData = #evt_data{type = ?secret_dun_event_monster}, Args) ->
    case secret_dun_evt_lib:combat(Role, SecretDun, SecretFloor, SecretTile, Ext, EvtData, Args) of
        {ok, NewRole, NewSecretDun, NewSecretFloor, NewSecretTile} ->
            {ok, NewRole, NewSecretDun, NewSecretFloor, NewSecretTile, Args, combat};
        {false, Reason} ->
            {false, Reason}
    end;
do_action(Role, SecretDun, SecretFloor, SecretTile, Ext, EvtData = #evt_data{type = ?secret_dun_event_guard}, Args) ->
    case secret_dun_evt_lib:combat(Role, SecretDun, SecretFloor, SecretTile, Ext, EvtData, Args) of
        {ok, NewRole, NewSecretDun, NewSecretFloor, NewSecretTile} ->
            {ok, NewRole, NewSecretDun, NewSecretFloor, NewSecretTile, Args, combat};
        {false, Reason} ->
            {false, Reason}
    end;
do_action(Role = #role{}, SecretDun = #m_secret_dun{}, SecretFloor, SecretTile, _Ext, #evt_data{type = ?secret_dun_event_treasure}, Args) ->
%%    NewVal = Val + 1,
%%    NewDunIds =
%%        case NewVal >= MaxVal of
%%            true ->
%%                case lists:member(DunId, DunIds) of
%%                    true ->
%%                        DunIds;
%%                    _ ->
%%                        [DunId | DunIds]
%%                end;
%%            _ ->
%%                DunIds
%%        end,
%%    NewSecretDun = SecretDun#m_secret_dun{val = NewVal, dun_ids = NewDunIds},
    {ok, Role, SecretDun, SecretFloor, SecretTile, Args#{flag => ?true}};
%%do_action(Role = #role{}, SecretDun = #m_secret_dun{dun_id = DunId, val = Val,  max_val = MaxVal, dun_ids = DunIds}, SecretFloor, SecretTile, Ext, #evt_data{type = ?secret_dun_event_key_treasure, ext = LossList}, Args) ->
%%    case secret_dun_bag:loss(Role, LossList) of
%%        {ok, LossRole} ->
%%            NewVal = Val + 1,
%%            NewDunIds =
%%            case NewVal >= MaxVal of
%%                true ->
%%                    case lists:member(DunId, DunIds) of
%%                        true ->
%%                            DunIds;
%%                        _ ->
%%                            [DunId | DunIds]
%%                    end;
%%                _ ->
%%                    DunIds
%%            end,
%%            NewSecretDun = SecretDun#m_secret_dun{val = NewVal, dun_ids = NewDunIds},
%%            {ok, LossRole, NewSecretDun, SecretFloor, SecretTile, Args#{flag => ?true}};
%%        {false, Reason} ->
%%            {false, Reason}
%%    end;
do_action(_Role, _SecretDun, _SecretFloor, _SecretTile, _Ext, #evt_data{type = ?secret_dun_event_born}, _Args) ->
    ok;
do_action(_Role, _SecretDun, _SecretFloor, _SecretTile, _Ext, #evt_data{type = ?secret_dun_event_billboard}, _Args) ->
    ok;
do_action(_Role, _SecretDun, _SecretFloor, _SecretTile, _Ext, #evt_data{type = ?secret_dun_event_gain}, _Args) ->
    ok;
do_action(Role, SecretDun = #m_secret_dun{partners_hp_radio = PartnerList}, SecretFloor, SecretTile, _Ext, #evt_data{type = Type, ext = ReplyList}, Args)  when Type =:= ?secret_dun_event_collective_reply orelse Type =:= ?secret_dun_event_collective_reply2 ->
    case secret_dun_evt_lib:collective_reply(ReplyList, PartnerList, []) of
        {NewPartnerList, PushList} when is_list(NewPartnerList) ->
            NewSecretDun = SecretDun#m_secret_dun{partners_hp_radio = NewPartnerList},
            case Type =:= ?secret_dun_event_collective_reply of
                true ->
                    notice:alert(?T("使用成功，泉水从眼前消失..."));
                _ ->
                    notice:alert(?T("使用成功，十字架从眼前消失..."))
            end,
            secret_dun:push(Role, 23119, PushList),
            {ok, Role, NewSecretDun, SecretFloor, SecretTile, Args#{flag => ?true}};
        {false, Reason} ->
            {false, Reason}
    end;
do_action(Role, SecretDun = #m_secret_dun{floor_list = FloorList, dun_id = DunId}, SecretFloor, SecretTile, _Ext, #evt_data{type = ?secret_dun_event_gateway, ext = DataExt}, Args) ->
    case DataExt of
        [Floor | _Rest] ->
            case lists:keyfind(Floor, #secret_floor.floor, FloorList) of
                #secret_floor{} ->
                    NewSecretDun = SecretDun#m_secret_dun{dun_floor = Floor},
                    NewRole = Role#role{m_secret_dun = NewSecretDun},
                    secret_dun:push(NewRole, 23101),
                    NewRole1 = #role{m_secret_dun = NewSecretDun1} = secret_dun:session(NewRole, {DunId, Floor}),
                    {ok, NewRole1, NewSecretDun1, SecretFloor, SecretTile, Args#{flag => ?true}};
                _ ->
                    {false, ?T("没有该层的数据")}
            end
    end;
do_action(Role, SecretDun = #m_secret_dun{load_partners_next_id = NextId, load_partners = OldLoadPartners}, SecretFloor, SecretTile = #secret_tile{ext = LoadPartners}, Ext, #evt_data{type = ?secret_dun_event_loan_partner}, Args) ->
    case lists:keyfind(?secret_dun_proto23104_10, 1, Ext) of
        {_, SelectId, _} ->
            case lists:keyfind(SelectId, #load_partner.pos, LoadPartners) of
                LoadPartner = #load_partner{name = Name} ->
                    NewLoadPartner = LoadPartner#load_partner{pos = NextId},
                    NewNextId = NextId + 1,
                    NewSecretDun = SecretDun#m_secret_dun{load_partners_next_id = NewNextId, load_partners = [NewLoadPartner | OldLoadPartners]},
                    notice:alert(util:fbin(?T("~ts加入我方队伍，可在英雄列表查看！"), [color:format({yellow, Name})])),
                    {ok, Role, NewSecretDun, SecretFloor, SecretTile, Args#{flag => ?true}};
                _ ->
                    {false, ?T("没有对应的英雄")}
            end
    end;
%%do_action(Role, SecretDun, SecretFloor, SecretTile = #secret_tile{ext = TileExt}, Ext, #evt_data{type = ?secret_dun_event_question}, Args) ->
%%    case secret_dun_evt_lib:answer(TileExt, Ext) of
%%        RewardList when is_list(RewardList) ->
%%            {ok, Role, SecretDun, SecretFloor, SecretTile, Args#{flag => ?secret_dun_reward_type, reward => RewardList}};
%%        {false, Reason} ->
%%            {false, Reason}
%%    end;
%%do_action(Role, SecretDun = #m_secret_dun{dun_id = DunId}, SecretFloor = #secret_floor{floor = Floor}, SecretTile = #secret_tile{index = Index}, Ext, #evt_data{type = ?secret_dun_event_guess, ext = DataExt}, Args) ->
%%    case secret_dun_evt_lib:guess(Ext) of
%%        {Result, Choice, SystemChoice} ->
%%            case lists:keyfind(Result, 1, DataExt) of
%%                {_, RewardList} ->
%%                    secret_dun:push(Role, 23108, {DunId, Floor, Index, [{?secret_dun_proto23108_2, Result, 0}, {?secret_dun_proto23108_3, Choice, 0}, {?secret_dun_proto23108_4, SystemChoice, 0}]}),
%%                    {ok, Role, SecretDun, SecretFloor, SecretTile, Args#{flag => ?secret_dun_reward_type, reward => RewardList}};
%%                _ ->
%%                    {false, ?T("没有奖励")}
%%            end;
%%        {false, Reason} ->
%%            {false, Reason}
%%    end;
do_action(Role, SecretDun, SecretFloor, SecretTile = #secret_tile{ext = TileExt}, Ext, #evt_data{type = ?secret_dun_event_rand_reward}, Args) ->
    case secret_dun_evt_lib:conversation(TileExt, Ext) of
        RewardList when is_list(RewardList) ->
            {ok, Role, SecretDun, SecretFloor, SecretTile, Args#{flag => ?secret_dun_reward_type, reward => RewardList}};
        {false, Reason} ->
            {false, Reason}
    end;
do_action(Role = #role{}, SecretDun, SecretFloor, SecretTile, _Ext, #evt_data{type = ?secret_dun_event_barrier, ext = LossList}, Args) ->
    case secret_dun_bag:loss(SecretDun, LossList) of
        {ok, NewSecretDun} ->
            {ok, Role, NewSecretDun, SecretFloor, SecretTile, Args#{flag => ?true}};
        {false, Reason} ->
            {false, Reason}
    end;
do_action(Role, SecretDun, SecretFloor, SecretTile = #secret_tile{switch = Switch}, _Ext, #evt_data{type = ?secret_dun_event_switch, ext = PlatformIds}, Args) ->
    {NewSecretFloor, ChangeTileList} = secret_dun_evt_lib:change_platform(SecretFloor, PlatformIds),
    NewSwitch = secret_dun_evt_lib:change_status(Switch),
    NewSecretTile = SecretTile#secret_tile{switch = NewSwitch},
    {ok, Role, SecretDun, NewSecretFloor, NewSecretTile, Args#{flag => ?true, change_tile_list => ChangeTileList}};
do_action(_Role, _SecretDun, _SecretFloor, _SecretTile, _Ext, #evt_data{type = ?secret_dun_event_platform}, _Args) ->
    ok;
do_action(_Role, _SecretDun, _SecretFloor, _SecretTile, _Ext, #evt_data{type = ?secret_dun_event_forever_barrier}, _Args) ->
    ok;
do_action(Role, SecretDun = #m_secret_dun{buffs = Buffs, dun_id = DunId}, SecretFloor, SecretTile = #secret_tile{ext = BuffList}, Ext, #evt_data{type = ?secret_dun_event_select_buff}, Args) ->
    case lists:keyfind(?secret_dun_proto23104_9, 1, Ext) of
        {_, SelectBuffId, _} ->
            case lists:member(SelectBuffId, BuffList) of
                true ->
                    NewBuffs = [SelectBuffId | Buffs],
                    NewSecretDun = SecretDun#m_secret_dun{buffs = NewBuffs},
                    log:save(task, {Role, 0, SelectBuffId, util:fbin(?LS("~w-~w"), [DunId, SelectBuffId]), 103, ?LS("位面探险BUFF"), ?LS("位面探险BUFF")}),
                    log:save(task, {Role, 1, SelectBuffId, util:fbin(?LS("~w-~w"), [DunId, SelectBuffId]), 103, ?LS("位面探险BUFF"), ?LS("位面探险BUFF")}),
                    {ok, Role, NewSecretDun, SecretFloor, SecretTile, Args#{flag => ?true}};
                _ ->
                    {false, ?T("没有该Buff")}
            end;
        _ ->
            {false, ?T("选择Buff参数错误")}
    end;
do_action(_, _, _, _, _, _, _) ->
    {false, ?T("参数错误")}.


%%执行奖励
reward(Role, SecretDun, SecretFloor, SecretTile = #secret_tile{win_reward_time = WinTime, false_reward_time = FalseTime}, Flag, RewardList, Type) ->
    RewardSecretTile =
        case Flag of
            ?true ->
                SecretTile#secret_tile{win_reward_time = WinTime + 1};
            ?false ->
                SecretTile#secret_tile{false_reward_time = FalseTime + 1};
            _ ->
                SecretTile
        end,
    case do_reward(Role, SecretDun, SecretFloor, RewardSecretTile, RewardList, Type) of
        {NewRole, NewSecretDun, NewSecretFloor, NewSecretTile} ->
            {NewRole, NewSecretDun, NewSecretFloor, NewSecretTile};
        {false, Reason} ->
            {false, Reason}
    end.

%%执行奖励
do_reward(Role, SecretDun, SecretFloor, RewardSecretTile, [], _) ->
    {Role, SecretDun, SecretFloor, RewardSecretTile};
do_reward(Role, SecretDun = #m_secret_dun{dun_ids = DunIds, dun_id = DunId}, SecretFloor = #secret_floor{floor = Floor}, RewardSecretTile = #secret_tile{index = Index}, [Id | Rest], Type) ->
    case secret_dun_data:get_reward(Id) of
        {?secret_dun_reward_item, RewardList, IsAddFlag} when is_list(RewardList) ->
            AddRadio = get_add_radio(IsAddFlag, DunIds),
            NewRewardList = [{BaseId, round(Num * AddRadio)} || {BaseId, Num} <- RewardList],
            NewItems = case secret_dun:is_open_holiday(Role) of
                           1 ->
                               AddItems = [{ItemId1, util:ufloor(Num1 * 0.1)} ||{ItemId1, Num1} <- NewRewardList, ItemId1 =:= ?assets_expedition_medal],
                               item_lib:merge(AddItems, NewRewardList);
                           _ ->
                               NewRewardList
                       end,
            Gain = format:val_to_gain(NewItems, secret_dun),
            case Type =:= ?secret_dun_event_monster orelse Type =:= ?secret_dun_event_guard of
                true ->
                    case role_gain:do(Role, Gain) of
                        {ok, GainRole} ->
                            log:log_gain(Gain, Role, GainRole, ?LS("位面探险"), ?LS("获得奖励")),
                            do_reward(GainRole, SecretDun, SecretFloor, RewardSecretTile, Rest, Type);
                        _ ->
                            {false, ?T("获得物品奖励失败")}
                    end;
                _ ->
                    case role_gain:do_notice(Role, Gain) of
                        {ok, GainRole} ->
                            log:log_gain(Gain, Role, GainRole, ?LS("位面探险"), ?LS("获得奖励")),
                            do_reward(GainRole, SecretDun, SecretFloor, RewardSecretTile, Rest, Type);
                        _ ->
                            {false, ?T("获得物品奖励失败")}
                    end
            end;
        {?secret_dun_reward_prop, PropList, IsAddFlag} when is_list(PropList) ->
            AddRadio = get_add_radio(IsAddFlag, DunIds),
            NewPropList = [{BaseId, round(Num * AddRadio)} || {BaseId, Num} <- PropList] ,
            case secret_dun_bag:gain(SecretDun, NewPropList) of
                {ok, NewSecretDun} ->
                    ExtList = [{?secret_dun_proto23108_9, EBaseId, ENum} || {EBaseId, ENum} <- NewPropList],
                    secret_dun:push(Role, 23108, {DunId, Floor, Index, ExtList}),
                    do_reward(Role, NewSecretDun, SecretFloor, RewardSecretTile, Rest, Type);
                {false, Reason} ->
                    {false, Reason}
            end;
        {?secret_dun_reward_drop, DropList, IsAddFlag} when is_list(DropList) ->
            AddRadio = get_add_radio(IsAddFlag, DunIds),
            RewardList =
                case drop_lib:common_drop(Role, DropList) of
                    [{_, DropItems, _, _}] ->
                        [{Bid, round(Val * AddRadio)} || {Bid, _, Val} <- DropItems];
                    _ ->
                        []
                end,
            Gain = format:val_to_gain(RewardList, secret_dun),
            case role_gain:do_notice(Role, Gain) of
                {ok, GainRole} ->
                    log:log_gain(Gain, Role, GainRole, ?LS("位面探险"), ?LS("获得奖励")),
                    do_reward(GainRole, SecretDun, SecretFloor, RewardSecretTile, Rest, Type);
                _ ->
                    {false, ?T("获得掉落奖励失败")}
            end;
        _ ->
            {false, ?T("没有该类型的奖励")}
    end;
do_reward(_, _, _, _, _, _) ->
    {false, ?T("获得奖励参数错误")}.

%%获得Buff
get_buff(_, [], SelectIdList) ->
    {ok, SelectIdList};
get_buff(Buffs, [GroupId | Rest], SelectIdList) ->
    AllBuffs = secret_dun_data:get_buffs(),
    Fun = fun({DataGroupId, BuffId, Weight, IsReturn}) ->
        case DataGroupId =:= GroupId of
            true when IsReturn =:= ?true ->
                {true, {BuffId, Weight}};
            true ->
                case lists:member(BuffId, Buffs) of
                    true ->
                        false;
                    _ ->
                        {true, {BuffId, Weight}}
                end;
            _ ->
                false
        end
          end,
    FilterBuffList = lists:filtermap(Fun, AllBuffs),
    case util:rand_list(FilterBuffList, 2) of
        {SelectId, _} ->
            get_buff([SelectId | Buffs], Rest, [SelectId | SelectIdList]);
        _ ->
            get_buff(Buffs, Rest, SelectIdList)
    end;
get_buff(_, _, _) ->
    {false, ?T("选择Buff参数错误")}.

%%得到竞技场对手
get_arena_defend(Role = #role{lev = RoleLev}, SecretDun = #m_secret_dun{dun_id = DunId, dun_power = MaxPower}, SecretFloor, SecretTile = #secret_tile{}, _Ext, #evt_data{ext = DataExt}) ->
    CalculatingCoefficient = ?calculating_coefficient,
    MinPowerLimit1 =
        case secret_dun_data:get_limit_power(DunId) of
            MinPowerLimit when is_integer(MinPowerLimit) ->
                MinPowerLimit;
            _ ->
                100000
        end,
    RealPower = (MinPowerLimit1 + round(MaxPower - MinPowerLimit1)) / (round(RoleLev / 5) * CalculatingCoefficient) * (round(RoleLev / 5) * CalculatingCoefficient),
    case lists:keyfind(group, 1, DataExt) of
        {group, GroupId} ->
            case secret_dun_data:get_guard_ext({GroupId, MaxPower}) of
                NewDataExt when is_list(NewDataExt) ->
                    case lists:keyfind(power, 1, NewDataExt) of
                        {power, PowerList} ->
                            NewStrengthRadio =
                            case lists:keyfind(strength, 1, NewDataExt) of
                                {strength, StrengthRadio} ->
                                    StrengthRadio;
                                _ ->
                                    1000
                            end,
                            RealPower1 = trunc(RealPower),
                            get_get_arena_defend1(PowerList, RealPower1, Role, SecretDun, SecretFloor, SecretTile, NewDataExt, NewStrengthRadio);
                        _ ->
                            {false, ?T("战斗参数错误")}
                    end;
                _ ->
                    {false, ?T("战斗参数错误")}
            end;
        _ ->
            {false, ?T("战斗参数错误")}
    end.

%%执行得到竞技场对手
get_get_arena_defend1([], RealPower, Role, SecretDun = #m_secret_dun{dun_id = DunId}, SecretFloor = #secret_floor{floor = Floor}, SecretTile, _DataExt, NewStrengthRadio) ->
    case secret_dun_data:get_monster_ids({DunId, Floor, RealPower}) of
        IdList when is_list(IdList) ->
            case util:rand_list(IdList, 2) of
                {FightId, _} ->
                    Name1 = util:rand_list(random_name_data:arena_list(1)),
                    Name2 = util:rand_list(random_name_data:arena_list(2)),
                    Name3 = util:rand_list(random_name_data:arena_list(3)),
                    Name = <<Name1/binary, Name2/binary, Name3/binary>>,
                    #{partners := Partners, lev := Lev, face := Face, formation := FormationType, hallows := {HallowsId, HallowsStep, HallowsSkill}, sprite_info := {SpriteLev, SpriteBreakLev, Sprites}} = robot:get(Role#role{max_power = RealPower}, FightId, #{max_num => 5}),
                    ExpendPower = lists:sum([PPower || #partner{power = PPower} <- Partners]),
                    PList = [{Pid, Pid, Bid, PLev, Star, [{?FIGHT_OBJECT_EXTRA_SKIN, UseSkin}], 100} || #partner{id = Pid, bid = Bid, use_skin = UseSkin, lev = PLev, star = Star} <- Partners],
                    secret_dun:push(Role, 23109, {FightId, <<>>, Name, Face, Lev, ExpendPower, PList, FormationType, Sprites, HallowsId, SpriteLev, NewStrengthRadio}),
                    PosInfo = [{Pid1, Pid1} || #partner{id = Pid1} <- Partners],
                    NewSecretTile = SecretTile#secret_tile{ext = [{FightId, Name, FormationType, PosInfo, {HallowsId, HallowsStep, HallowsSkill}, Partners, SpriteLev, SpriteBreakLev, Sprites}]},
                    {ok, Role, SecretDun, SecretFloor, NewSecretTile};
                _ ->
                    {false, ?T("没有对应的怪物")}
            end;
        _ ->
            {false, ?T("没有对应的怪物")}
    end;
get_get_arena_defend1([{MinRadio, MaxRadio} | Rest], RealPower, Role = #role{id = RoleId, lev = RoleLev}, SecretDun, SecretFloor = #secret_floor{fight_ids = FightIds}, SecretTile, DataExt, NewStrengthRadio) ->
    MatchMinPower = round(MinRadio * RealPower / 1000),
    MatchMaxPower = round(MaxRadio * RealPower / 1000),
    case secret_dun_evt_lib:do_match_by_power(MatchMinPower, MatchMaxPower, [RoleId | FightIds], RoleLev) of
        {ok, ArenaId = {Rid, SrvId}, Name} ->
            case role_robot:get_role(ArenaId) of
                {ok, Robot = #role_robot{face_id = Face, lev = Lev, partners = Partners, power = ExpendPower, m_sprite_tree = #m_sprite_tree{lev = SpriteLev, break_lev = SpriteBreakLev, sprites = Sprites}}} ->
                    #formation_sys{pos_info = PosInfo, type = FormationType, hallows_id = HallowsId} = formation:get_sys_formation(Robot, ?FORMATION_SYS_TYPE_ARENA),
                    {PList, SaveList} = get_push_list(PosInfo, Partners, [], []),
                    NewPosInfo = [{Pos1, Pid1} || #formation_pos{pos = Pos1, id = Pid1} <- PosInfo],
                    secret_dun:push(Role, 23109, {Rid, SrvId, Name, Face, Lev, ExpendPower, PList, FormationType, Sprites, HallowsId, SpriteLev, NewStrengthRadio}),
                    NewSecretTile = SecretTile#secret_tile{ext = [{ArenaId, Name, FormationType, NewPosInfo, HallowsId, SaveList, SpriteLev, SpriteBreakLev, Sprites}]},
                    NewSecretFloor = SecretFloor#secret_floor{fight_ids = [ArenaId | FightIds]},
                    {ok, Role, SecretDun, NewSecretFloor, NewSecretTile};
                _ ->
                    get_get_arena_defend1(Rest, RealPower, Role, SecretDun, SecretFloor, SecretTile, DataExt, NewStrengthRadio)
            end;
        _ ->
            get_get_arena_defend1(Rest, RealPower, Role, SecretDun, SecretFloor, SecretTile, DataExt, NewStrengthRadio)
    end;
get_get_arena_defend1(_, _, _, _, _, _, _, _) ->
    {false, ?T("参数错误")}.

%%获得推送的英雄
get_push_list([], _Partners, PushList, SaveList) ->
    {PushList, SaveList};
get_push_list([#formation_pos{pos = Pos, id = PId} | Rest], Partners, PushList, SaveList) ->
    case lists:keyfind(PId, #partner.id, Partners) of
        Partner = #partner{bid = Bid, use_skin = UseSkin, lev = PLev, star = Star} ->
            get_push_list(Rest, Partners, [{PId, Pos, Bid, PLev, Star, [{?FIGHT_OBJECT_EXTRA_SKIN, UseSkin}], 100} | PushList], [Partner | SaveList]);
        _ ->
            get_push_list(Rest, Partners, PushList, SaveList)
    end;
get_push_list(_, _Partners, PushList, SaveList) ->
    {PushList, SaveList}.


%%获得玩家租借英雄
get_load_partner([], PartnerNum, _, _, OldPartnerList, MaxPower) ->
    ShowBaseId = [BaseId || #partner{bid = BaseId} <- OldPartnerList],
    NowNum = length(OldPartnerList),
    case NowNum >= PartnerNum of
        true ->
            ShowList = convert_load_partner(1, OldPartnerList, []),
            {ok, ShowList};
        _ ->
            LastNum = PartnerNum - NowNum,
            case secret_dun_data:get_loan_group(MaxPower) of
                RobotGroup when is_integer(RobotGroup) ->
                    FilterRobotGroup = [{LoanId, LoanWeight} || {LoanId, GroupId, LoanWeight} <- secret_dun_data:get_all_loan_partner(), GroupId =:= RobotGroup],
                    AddLoanPartner = get_loan_robot(LastNum, FilterRobotGroup, ShowBaseId, []),
                    NewPartnerList = OldPartnerList ++ AddLoanPartner,
                    ShowList = convert_load_partner(1, NewPartnerList, []),
                    {ok, ShowList};
                _ ->
                    ShowList = convert_load_partner(1, OldPartnerList, []),
                    {ok, ShowList}
            end
    end;
get_load_partner([#role_match{id = Id} | Rest], PartnerNum, PartnerPowerSection, RealPower, OldPartnerList, MaxPower) ->
    NowNum = length(OldPartnerList),
    case NowNum >= PartnerNum of
        true ->
            ShowList = convert_load_partner(1, OldPartnerList, []),
            {ok, ShowList};
        _ ->
            LastNum = PartnerNum - NowNum,
            ShowBaseId = [BaseId || #partner{bid = BaseId} <- OldPartnerList],
            case role_robot:get_role(Id) of
                {ok, #role_robot{partners = PartnerList}} ->
                    case get_partner(PartnerList, LastNum, PartnerPowerSection, RealPower, ShowBaseId) of
                        {ok, AddPartnerList} ->
                            NewShowList = AddPartnerList ++ OldPartnerList,
                            get_load_partner(Rest, PartnerNum, PartnerPowerSection, RealPower, NewShowList, MaxPower);
                        _ ->
                            get_load_partner(Rest, PartnerNum, PartnerPowerSection, RealPower, OldPartnerList, MaxPower)
                    end;
                _ ->
                    get_load_partner(Rest, PartnerNum, PartnerPowerSection, RealPower, OldPartnerList, MaxPower)
            end
    end;
get_load_partner(_, _, _, _, _, _) ->
    {false, ?T("没有符合的玩家")}.

get_partner(_, _, [], _, _) ->
    false;
get_partner(PartnerList, LastNum, [{MinRadio, MaxRadio} | Rest], RealPower, ShowBaseId) ->
    MinPower = round(MinRadio * RealPower / 1000),
    MaxPower = round(MaxRadio * RealPower / 1000),
    FilterPartnerList = filter_partner(PartnerList, MinPower, MaxPower, ShowBaseId, []),
    case length(FilterPartnerList) >= LastNum of
        true ->
            case util:rand_list_n(FilterPartnerList, LastNum) of
                NewFilterPartnerList when is_list(NewFilterPartnerList) ->
                    {ok, NewFilterPartnerList};
                _ ->
                    get_partner(PartnerList, LastNum, Rest, RealPower, ShowBaseId)
            end;
        _ ->
            case Rest of
                [] ->
                    {ok, FilterPartnerList};
                _ ->
                    get_partner(PartnerList, LastNum, Rest, RealPower, ShowBaseId)
            end
    end;
get_partner(_, _, _, _, _) ->
    false.

filter_partner([], _, _, _, PartnerList) ->
    PartnerList;
filter_partner([Partner = #partner{power = Power, bid = BaseId} | Rest], MinPower, MaxPower, ShowBaseId, PartnerList) when Power >= MinPower, Power =< MaxPower ->
    case lists:member(BaseId, ShowBaseId) of
        true ->
            filter_partner(Rest, MinPower, MaxPower, ShowBaseId, PartnerList);
        _ ->
            filter_partner(Rest, MinPower, MaxPower, [BaseId | ShowBaseId], [Partner | PartnerList])
    end;
filter_partner([_Partner | Rest], MinPower, MaxPower, ShowBaseId, PartnerList) ->
    filter_partner(Rest, MinPower, MaxPower, ShowBaseId, PartnerList).

%%获得租借机器人
get_loan_robot(LastNum, _, _, OldLoadPartnerList) when LastNum < 1 ->
    OldLoadPartnerList;
get_loan_robot(LastNum, RobotGroup, ShowBaseId, OldLoadPartnerList) ->
    case util:rand_list(RobotGroup, 2) of
        NowSelect = {LoadId, _} ->
            case secret_dun_data:get_loan_partner(LoadId) of
                {PartnerBid, Lev, Star, BreakLev, Skills, Attr} ->
                    case lists:member(PartnerBid, ShowBaseId) of
                        true ->
                            get_loan_robot(LastNum, RobotGroup -- [NowSelect], ShowBaseId, OldLoadPartnerList);
                        _ ->
                            BaseData = #partner_base_data{} = partner_data:get_base(PartnerBid),
                            Role = role_data:first_init(#role{id = {1, sys_env:get(server_id)}, type = robot}),
                            P0 = partner:init_partner(Role, BaseData, 1),
                            P1 = #partner{set_skills = OldSetSkills, all_attr = OldAllAttr} = partner_lib:calc_attr(Role, P0#partner{lev = Lev, star = Star, break_lev = BreakLev, use_skin = 0}),
                            {ok, #attr_calc{attr = AttrAdd, ratio = Ratio}} = attr_data:do_sub_list(Attr, ?attr_calc_val, ?attr_calc_ratio, #attr_calc{}),
                            BaseAttrT1 =
                            case Attr of
                                [] ->
                                    attr_data:mix_attr_and_attr(OldAllAttr, AttrAdd);
                                _ ->
                                    attr_data:mix_attr_and_attr(#attr{}, AttrAdd)
                            end,
                            BaseAttrT2 = attr_data:mix_attr_and_ratio(BaseAttrT1, Ratio),
                            BaseAttr2 = attr_data:mix_attr_and_attr(BaseAttrT1, BaseAttrT2),
                            P2 = P1#partner{set_skills = Skills ++ OldSetSkills, all_attr = BaseAttr2, base_attr = BaseAttr2},
                            P3 = partner_lib:calc_power(P2),
                            get_loan_robot(LastNum - 1, RobotGroup -- [NowSelect], [PartnerBid | ShowBaseId], [P3 | OldLoadPartnerList])
                    end;
                _ ->
                    get_loan_robot(LastNum, RobotGroup -- [NowSelect], ShowBaseId, OldLoadPartnerList)
            end;
        _ ->
            OldLoadPartnerList
    end.

%%转换record
convert_load_partner(_, [], ShowList) ->
    ShowList;
convert_load_partner(Pos, [#partner{bid = Bid, lev = Lev, name = Name, star = Star, break_lev = BreakLev, use_skin = UseSkin, all_attr = AllAttr, base_attr = BaseAttr, skills = Skills, break_skills = BreakSkills,
    set_skills = SetSkills, eqm = EqmData, artifacts = Artifacts, holy_eqm = HolyEqm, end_time = EndTime, dower_skill = DowerSkill, power = Power} | Rest], ShowList) ->
    Eqm = [{ItemId, ItemBid, ItemType} || #item{id = ItemId, base_id = ItemBid, type = ItemType} <- EqmData],
    LoadPartner = #load_partner{pos = Pos, bid = Bid, lev = Lev, name = Name, star = Star, break_lev = BreakLev, use_skin = UseSkin, all_attr = AllAttr, base_attr = BaseAttr, skills = Skills, break_skills = BreakSkills,
        set_skills = SetSkills, eqms = Eqm, artifacts = Artifacts, holy_eqm = HolyEqm, end_time = EndTime, dower_skill = DowerSkill, power = Power},
    convert_load_partner(Pos + 1, Rest, [LoadPartner | ShowList]);
convert_load_partner(_, _, ShowList) ->
    ShowList.

%%得到通关加成比例
get_add_radio(?true, DunIds) ->
    AllRadio = get_all_add_radio(DunIds, 0),
    (1000 + AllRadio) / 1000;
get_add_radio(_, _) ->
    1.

%%得到通关加成比例
get_all_add_radio([], AllRadio) ->
    AllRadio;
get_all_add_radio([Id | Rest], OldAllRadio) ->
    case secret_dun_data:get_pass_radio(Id) of
        AddRadio when is_integer(AddRadio) ->
            get_all_add_radio(Rest, AddRadio + OldAllRadio);
        _ ->
            get_all_add_radio(Rest, OldAllRadio)
    end;
get_all_add_radio(_, AllRadio) ->
    AllRadio.

%%得到推送的英雄和战力
get_push_and_power([], _, _, PushList, AllPower) ->
    {PushList, AllPower};
get_push_and_power([#formation_pos{pos = Pos, id = PId} | Rest], Partners, DefendRadio, PushList, AllPower) ->
    #partner{bid = Bid, use_skin = UseSkin, lev = PLev, star = Star, power = Power} = lists:keyfind(PId, #partner.id, Partners),
    HpPer =
        case lists:keyfind(PId, 1, DefendRadio) of
            {_, Radio} ->
                Radio;
            _ ->
                100
        end,
    get_push_and_power(Rest, Partners, DefendRadio, [{PId, Pos, Bid, PLev, Star, [{?FIGHT_OBJECT_EXTRA_SKIN, UseSkin}], HpPer} | PushList], Power + AllPower);
get_push_and_power(_, _, _, PushList, AllPower) ->
    {PushList, AllPower}.



