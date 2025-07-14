%%----------------------------------------------------
%% 宝石副本
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(dungeon_stone).
-export([
    init/0
    ,zero_flush/1
    ,push/1
    ,hook/2
    ,combat/2
    ,combat_over/4
]).
-include("common.hrl").
-include("role.hrl").
-include("dungeon_stone.hrl").
-include("log.hrl").
-include("gain.hrl").
-include("vip.hrl").
-include("game_assets.hrl").
-include("combat.hrl").
-include("trigger.hrl").

%% @doc 副本初始化
-spec init() -> #m_dun_stone{}.
init() -> #m_dun_stone{can_num = 0}.

%% @doc 0点更新处理
-spec zero_flush(#role{}) -> {ok, #role{}}.
zero_flush(Role = #role{m_dun_stone = MDunStone = #m_dun_stone{list = List}}) ->
    NewList = [{Id, 0} || {Id, _} <- List],
    NRole = Role#role{m_dun_stone = MDunStone#m_dun_stone{had_num = 0, buy_num = 0, can_num = 0, list = NewList}},
    push(NRole),
    {ok, NRole}.

%% @doc 推送副本信息数据 
-spec push(#role{}) -> ok.
push(#role{m_dun_stone = #m_dun_stone{list = List, pass_dun = PassDun}}) ->
    TypeList = dungeon_stone_data:get_const(dungeon_type),
    Fun = fun(Id, Acc) ->
        case lists:keyfind(Id, 1, List) of
            {Id, N} -> [{Id, N}|Acc];
            _ -> [{Id, 0}|Acc]
        end
    end,
    CliL = lists:foldl(Fun, [], TypeList),
    sys_conn:pack_send(13030, {CliL, PassDun}),
    ok.

%% @doc 扫荡副本
-spec hook(#role{}, Id::pos_integer()) -> {ok, #role{}} | {false, binary()}.
hook(Role = #role{m_dun_stone = MDunStone = #m_dun_stone{list = List}}, Id) ->
    DunData = dungeon_stone_data:get(Id),
    case check_can_combat([pass, num], Role, DunData) of
        {false, Msg} ->
            {false , Msg};
        #{id := Id, loss := Loss, dun_type := DunType} ->
            {_, N} = list_util:keyfind(DunType, 1, List, {DunType, 0}),
            do_hook(Role#role{m_dun_stone = MDunStone#m_dun_stone{list = lists:keyreplace(DunType, 1, List, {DunType, N + 1})}}, Id, Loss);
        _ ->
            {false, ?T("副本扫荡数据出错")}
    end.
do_hook(Role = #role{}, Id, Loss) ->
    case dungeon_stone_data:get(Id) of 
        Data = #{name := DunName, dun_type := DunType} -> %% 免费
            BaseItems = maps:get(base_items, Data, []),
            DropIds = maps:get(drop_ids, Data, []),
            {DropItems, _NoticeItems, NoticeMsg} = drop_lib:common_drop_items(Role, DropIds),
            AllItems = item_lib:merge(DropItems, BaseItems),
            LossGL = format:val_to_loss(Loss, dun_stone_auto),
            GL = format:val_to_gain(AllItems, dun_stone_auto),
            AllGL = LossGL ++ GL,
            case role_gain:do_notice(Role, AllGL) of
                {false, #loss{msg = Msg}} ->
                    {false, Msg};
                {false, #gain{msg = Msg}} ->
                    {false, Msg};
                {ok, Role1} ->
                    Evts =
                        if
                            trunc(Id/100) =:= 3 ->
                                [#evt_dungeon_stone_fight{type = DunType}, #evt_partner_dungeon_stone_win{}];
                            true ->
                                [#evt_dungeon_stone_fight{type = DunType}]
                        end,
                    NRole = role_trigger:fire(Evts, Role1),
                    {ok, NRole1} = holiday_lucky_dog_lib:fire(NRole, evt_dungeon_stone_fight, 0),
                    log:log_gain(AllGL, Role, NRole1, DunName, util:fbin("扫荡材料副本:~w", [Id])),
                    push(NRole1),
                    log:save(join, {NRole1, DunName, DunName}),
                    drop_lib:drop_notice(NoticeMsg),
                    {ok, NRole1}
            end;
        _ ->
            {false, ?T("副本数据不存在")}
    end.

%% @doc 挑战宝石副本
-spec combat(#role{}, Id::pos_integer()) -> {ok, #role{}} | {false, binary()}.
combat(Role = #role{m_dun_stone = #m_dun_stone{pass_dun = PassDun}}, Id) ->
    DunData = dungeon_stone_data:get(Id),
    DunName = maps:get(name, DunData, <<>>),
    case check_can_combat([lev, power, pre, num, combat_type], Role, DunData) of
        {false, Msg} ->
            {false, Msg};
        #{unit_id := UnitId, dun_type := DunType, loss := Loss} ->
            case lists:member(Id, PassDun) of
                true ->
                    hook(Role, Id);
                _ ->
                    GL = format:val_to_loss(Loss, dun_stone_combat),
                    case role_gain:do(Role, GL, #gain_loss_opts{}) of
                        {false, #loss{msg = Msg}} ->
                            {false, Msg};
                        {ok, Role1, #gain_loss_opts{return_gl = ReturnGL}} ->
                            Args = #{on_role_combat_end => {?MODULE, combat_over, [{Id, ReturnGL}]}, ext_args => []},
                            case combat_lib:start_mon_combat(Role1, ?COMBAT_TYPE_DUN_STONE, UnitId, Args) of
                                {false, Reason} ->
                                    {false, Reason};
                                {ok, _ComPid} ->
                                    log:log_gain(GL, Role, Role1, DunName, util:fbin("挑战材料副本消耗:~w", [Id])),
                                    Evts =
                                    if
                                        trunc(Id/100) =:= 3 ->
                                            [#evt_dungeon_stone_fight{type = DunType}, #evt_partner_dungeon_stone_win{}];
                                        true ->
                                            [#evt_dungeon_stone_fight{type = DunType}]
                                    end,
                                    NewRole = role_trigger:fire(Evts, Role1),
                                    {ok, NewRole1} = holiday_lucky_dog_lib:fire(NewRole, evt_dungeon_stone_fight, 0),
                                    {ok, NewRole1}
                            end
                    end
            end;
        _ ->
            {false, ?T("副本数据不存在")}
    end.
check_can_combat([open|Other], Role, Cache = #{dun_type := DunType}) ->
    OpenCond = dungeon_stone_data:type_open(DunType),
    case role_misc:check_open_cond(OpenCond, Role) of
        {false, Msg} ->
            {false, Msg};
        _ ->
            check_can_combat(Other, Role, Cache)
    end;
check_can_combat([lev|Other], Role = #role{lev = Lev}, Cache = #{lev_limit := LevLimit}) ->
    case LevLimit > Lev of
        true ->
            {false, util:fbin(?T("等级达到~w级后开启"), [LevLimit])};
        _ ->
            check_can_combat(Other, Role, Cache)
    end;
check_can_combat([power|Other], Role = #role{max_power = MaxPower}, Cache = #{power := Power}) ->
    case Power > MaxPower of
        true ->
            {false, util:fbin(?T("战力达到~w后开启"), [Power])};
        _ ->
            check_can_combat(Other, Role, Cache)
    end;
check_can_combat([pre|Other], Role = #role{m_dun_stone = #m_dun_stone{pass_dun = PassDun}}, Cache) ->
    PreId = maps:get(pre_id, Cache, 0),
    case lists:member(PreId, PassDun) orelse PreId =:= 0 of
        false ->
            {false, ?T("通关前置难度后开启")};
        _ ->
            check_can_combat(Other, Role, Cache)
    end;
check_can_combat([num|Other], Role = #role{m_vip = #m_vip{lev = VipLev}, m_dun_stone = #m_dun_stone{list = List}}, Cache = #{dun_type := DunType}) ->
    {_, N} = list_util:keyfind(DunType, 1, List, {DunType, 0}),
    case dungeon_stone_data:buy_num({DunType, N + 1}) of
        #{vip := LimitVip} when LimitVip > VipLev ->
            {false, util:fbin(?T("需要vip等级达~w级后可购买"), [LimitVip])};
        #{cost := 0} ->
            check_can_combat(Other, Role, Cache#{loss => []});
        #{cost := Cost} ->
            check_can_combat(Other, Role, Cache#{loss => [{?assets_gold, Cost}]});
        _ ->
            {false, ?T("次数不足")}
    end;
check_can_combat([pass|Other], Role = #role{m_dun_stone = #m_dun_stone{pass_dun = PassDun}}, Cache = #{id := Id}) ->
    case lists:member(Id, PassDun) of
        false ->
            {false, ?T("副本尚未通关")};
        _ ->
            check_can_combat(Other, Role, Cache)
    end;
check_can_combat([combat_type|Other], Role, Cache) ->
    case combat_lib:in_type_combat(Role, ?COMBAT_TYPE_DUN_STONE) of
        true ->
            {false, ?T("相关挑战正在进行中")};
        _ ->
            check_can_combat(Other, Role, Cache)
    end;
check_can_combat([], _Role, Cache) ->
    Cache;
check_can_combat(_, _, _) ->
    {false, ?T("副本数据不存在")}.

%% @doc 战斗结束处理
-spec combat_over(#role{}, #combat_result{}, #combat{}, tuple()) -> {ok, #role{}}.
combat_over(Role = #role{m_dun_stone = MDunStone = #m_dun_stone{list = List, pass_dun = PassDun}}, #combat_result{result = ?COMBAT_RESULT_WIN}, Combat, {Id, _Opts}) ->
    Data = dungeon_stone_data:get(Id),
    DunType = maps:get(dun_type, Data, 0),
    DunName = maps:get(name, Data, <<>>),
    {DunType, N} = list_util:keyfind(DunType, 1, List, {DunType, 0}),
    BaseItems = maps:get(base_items, Data, []),
    DropIds = maps:get(drop_ids, Data, []),
    FirstItems = util:if_true(lists:member(Id, PassDun), [], maps:get(first_items, Data, [])),
    {DropItems, _NoticeItems, NoticeMsg} = drop_lib:common_drop_items(Role, DropIds),
    AllItems = item_lib:merge(FirstItems ++ DropItems, BaseItems),
    Role1 = Role#role{m_dun_stone = MDunStone#m_dun_stone{list = lists:keystore(DunType, 1, List, {DunType, N + 1}), pass_dun = [Id | PassDun]}},
    {ok, NRole, RewardItems} = drop_lib:gain_combat_drop(Role1, Combat, ?COMBAT_RESULT_WIN, AllItems, DunName, util:fbin("材料副本dun_id=~w", [Id])),
    log:save(join, {NRole, DunName, maps:get(name, Data, <<>>)}),
    drop_lib:drop_notice(NoticeMsg),
    push(NRole),
    {ok, NRole, RewardItems};
combat_over(Role, _CombatResult, _Combat, {Id, ReturnGL}) ->
    NewGain = [{Label, Val} || #loss{label = Label, val = Val} <- ReturnGL],
    GL = format:val_to_gain(NewGain, dun_stone_combat),   %% 挑战失败的话购买挑战次数的钻石返还
    Data = dungeon_stone_data:get(Id),
    DunName = maps:get(name, Data, <<>>),
    NRole = case role_gain:do(Role, GL) of
            {false, Msg} ->
                ?ERR("材料副本挑战失败返还钻石出错[~w]", [Msg]),
                Role;
            {ok, RoleT} ->RoleT
        end,
    log:log_gain(GL, Role, NRole, DunName, util:fbin("挑战材料副本失败:~w", [Id])),
    {ok, NRole}.
