%%----------------------------------------------------
%% 打怪获得材料，材料制作道具
%%
%% @author yzq<741287960@qq.com>
%%----------------------------------------------------
-module(holiday_rule_make).
-export([
    push_base/1,
    push_lev_reward/1,
    make/2,
    take_lev_reward/2,
    buy_count/1,
    combat/1,
    combat_over/4
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday.hrl").
-include("gain.hrl").
-include("var.hrl").
-include("combat.hrl").
-include("trigger.hrl").

%% 主界面展示数据
-define(show_make_num, 1).   %% 制作次数
-define(show_open_num, 2).   %% 解锁菜单
-define(show_combat_num, 3). %% 挑战次数

%% 推送基础数据
-spec push_base(#role{}) -> ok.
push_base(Role) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3016_func_make, ?hd_93016_func_make, ?hd_993016_func_make]) of
        #holiday{camp_id = CampId, bid = Bid, start_time = StartTime, end_time = EndTime} ->
            {Lev, Exp, ShowList, _LevReward, GetAimList} = holiday_lib:get_tv_val(CampId, Bid, Role),
            GroupId = get_group_id(CampId),
            Count = var:get_var(Role, day, ?var_day_holiday_make_combat_count, holiday_make_data:combat_num(CampId)),
            Tags = [?show_make_num, ?show_open_num, ?show_combat_num],
            OpenNum = calc_open_num(CampId, Lev),
            NewShowList = [list_util:keyfind(TagId, 1, ShowList, util:if_true(TagId =:= ?show_open_num, {TagId, OpenNum}, {TagId, 0})) ||TagId <- Tags],
            sys_conn:pack_send(24804, {Lev, Exp, CampId, GroupId, Count, StartTime, EndTime, NewShowList, GetAimList}),
            ok;
        _ -> ok
    end.

%% 推送等级奖励
-spec push_lev_reward(#role{}) -> ok.
push_lev_reward(Role) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3016_func_make, ?hd_93016_func_make, ?hd_993016_func_make]) of
        #holiday{camp_id = CampId, bid = Bid} ->
            {Lev, _Exp, _ShowList, LevReward, _GetAimList} = holiday_lib:get_tv_val(CampId, Bid, Role),
            sys_conn:pack_send(24805, {Lev, LevReward}),
            ok;
        _ -> ok
    end.

%% @doc 制作材料
-spec make(#role{}, pos_integer()) -> {false, bitstring()} | {ok, #role{}}.
make(Role, Aim) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3016_func_make, ?hd_93016_func_make, ?hd_993016_func_make]) of
        Holiday = #holiday{camp_id = CampId, bid = Bid, title = Name} ->
            {Lev, Exp, ShowList, LevReward, GetAimList} = holiday_lib:get_tv_val(CampId, Bid, Role),
            {NeedLev, Limit, LossCfg, AddExp} = holiday_make_data:make({CampId, Aim}),
            case Lev >= NeedLev of
                false ->
                    {false, ?T("未达到制作等级")};
                _ ->
                    case get_group_id(CampId) of
                        GroupId when is_integer(GroupId) ->
                            case list_util:keyfind(Aim, 1, GetAimList, {Aim, 0}) of
                                {Aim, Num} when Num >= Limit ->
                                    {false, ?T("达到了制作上限")};
                                {Aim, Num} ->
                                    Reward = holiday_make_data:reward({GroupId, Aim}),
                                    Loss = format:val_to_loss(LossCfg, holiday_make),
                                    Gain = format:val_to_gain(Reward, holiday_make),
                                    GL = Loss ++ Gain,
                                    case role_gain:do_notice(Role, GL) of
                                        {false, #gain{msg = Msg}} ->
                                            {false, Msg};
                                        {false, #loss{msg = Msg}} ->
                                            {false, Msg};
                                        {ok, NRole} ->
                                            log:log_gain(GL, Role, NRole, util:fbin(?T("运营活动_~ts"), [Name]), util:fbin("制作礼包，活动:~w:~w:~w", [Bid, CampId, Aim])),
                                            NewGetAimList = lists:keystore(Aim, 1, GetAimList, {Aim, Num + 1}),
                                            NewExp = Exp + AddExp,
                                            NewLev = calc_lev(CampId, Lev, NewExp),
                                            {_, MakeNum} = list_util:keyfind(?show_make_num, 1, ShowList, {?show_make_num, 0}),
                                            ShowListT = lists:keystore(?show_make_num, 1, ShowList, {?show_make_num, MakeNum + 1}),
                                            OpenNum = calc_open_num(CampId, NewLev),
                                            NewShowList = lists:keystore(?show_open_num, 1, ShowListT, {?show_open_num, OpenNum}),
                                            ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                                            NewRole = holiday_lib:set_tv_val(CampId, NRole, {NewLev, NewExp, NewShowList, LevReward, NewGetAimList}, ExpireSec),
                                            push_base(NewRole),
                                            NewRole2 = role_trigger:fire([#evt_holiday_make_dumplings{count = 1}], NewRole),
                                            {ok, NewRole2}
                                    end;
                                _ ->
                                    {false, ?T("无法制作该物品")}
                            end;
                        _ ->
                            {false, ?T("无法获取物品组")}
                    end
            end;
        _ -> {false, ?T("活动不存在")}
    end.

%% @doc 领取等级奖励
-spec take_lev_reward(#role{}, pos_integer()) -> {false, bitstring()} | {ok, #role{}}.
take_lev_reward(Role, Aim) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3016_func_make, ?hd_93016_func_make, ?hd_993016_func_make]) of
        Holiday = #holiday{camp_id = CampId, bid = Bid, title = Name} ->
            {Lev, Exp, ShowList, LevReward, GetAimList} = holiday_lib:get_tv_val(CampId, Bid, Role),
            case holiday_make_data:lev_reward({CampId, Aim}) of
                Reward when is_list(Reward) ->
                    case Lev >= Aim of
                        false ->
                            {false, ?T("未达到领取等级")};
                        _ ->
                            case lists:member(Aim, LevReward) of
                                true ->
                                    {false, ?T("奖励已领取")};
                                _ ->
                                    Gain = format:val_to_gain(Reward, holiday_make),
                                    case role_gain:do_notice(Role, Gain) of
                                        {false, #gain{msg = Msg}} ->
                                            {false, Msg};
                                        {ok, NRole} ->
                                            log:log_gain(Gain, Role, NRole, util:fbin(?T("运营活动_~ts"), [Name]), util:fbin("领取等级奖励，活动:~w:~w:~w", [Bid, CampId, Aim])),
                                            NewLevReward = [Aim|LevReward],
                                            ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                                            NewRole = holiday_lib:set_tv_val(CampId, NRole, {Lev, Exp, ShowList, NewLevReward, GetAimList}, ExpireSec),
                                            push_lev_reward(NewRole),
                                            {ok, NewRole}
                                    end
                            end
                    end;
                _ ->
                    {false, ?T("奖励不存在")}
            end;
        _ ->
            {false, ?T("活动不存在")}
    end.

%% 挑战怪物
-spec combat(#role{}) -> {ok, #role{}} | {false, bitstring()}.
combat(Role = #role{power = Power, max_power = MaxPower}) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3016_func_make, ?hd_93016_func_make, ?hd_993016_func_make]) of
        Holiday = #holiday{camp_id = CampId, bid = Bid, title = Name} ->
            case holiday_make_data:get_unit({CampId, MaxPower}) of
                {UnitId, DefPower} ->
                    case holiday_make_data:unit_reward(CampId) of
                        {Award, DropIds} ->
                            FreeCombatNum = holiday_make_data:combat_num(CampId),
                            Count = var:get_var(Role, day, ?var_day_holiday_make_combat_count, FreeCombatNum),
                            case is_integer(Count) andalso Count > 0 of
                                true ->
                                    StartTime = date:unixtime(),
                                    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                                    Args = #{on_role_combat_end => {?MODULE, combat_over, [{CampId, Bid, Name, Award, DropIds, ExpireSec, StartTime}]}, attack_power => Power, defend_power => DefPower},
                                    case combat_lib:start_mon_combat(Role, ?COMBAT_TYPE_HOLIDAY_MAKE, UnitId, Args) of
                                        {false, Reason} ->
                                            {false, Reason};
                                        {ok, _ComPid} ->
                                            {ok, Role}
                                    end;
                                _ -> {false, ?T("挑战次数不足")}
                            end;
                        _ -> {false, ?T("奖励不存在")}
                    end;
                _ ->
                    {false, ?T("怪物不存在")}
            end;
        _ -> {false, ?T("活动不存在")}
    end.

%% @doc 购买挑战次数
-spec buy_count(#role{}) -> {false, binary()} | {ok, #role{}, pos_integer()}.
buy_count(Role) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3016_func_make, ?hd_93016_func_make, ?hd_993016_func_make]) of
        #holiday{camp_id = CampId, title = Name} ->
            Count = var:get_var(Role, day, ?var_day_holiday_make_combat_count, holiday_make_data:combat_num(CampId)),
            BuyCount = var:get_var(Role, day, ?var_day_holiday_make_buy_count, 0),
            case holiday_make_data:buy_limit(CampId) of
                {CanBuy, Expend} ->
                    if
                        BuyCount >= CanBuy -> {false, ?T("购买次数已用完")};
                        true ->
                            GL = format:val_to_loss(Expend, holiday_make_boss),
                            case role_gain:do(Role, GL) of
                                {ok, NRole} ->
                                    log:log_gain(GL, Role, NRole, util:fbin(?T("运营活动_~ts"), [Name]), util:fbin("第~w次购买材料制作副本次数,剩余~w次", [BuyCount+1, Count+1])),
                                    NRole1 = var:set_var(NRole, day, ?var_day_holiday_make_combat_count, Count + 1),
                                    NRole2 = var:set_var(NRole1, day, ?var_day_holiday_make_buy_count, BuyCount + 1),
                                    {ok, NRole2, Count + 1};
                                _ ->
                                    {false, ?T("资产不足")}
                            end
                    end;
                _ ->
                    {false, ?T("暂时无法购买")}
            end;
        _ -> {false, ?T("活动未开放")}
    end.

%% @doc 战斗结束处理
-spec combat_over(#role{}, #combat_result{}, #combat{}, tuple()) -> {ok, #role{}, list()}.
combat_over(Role, #combat_result{result = ?COMBAT_RESULT_WIN}, Combat, {CampId, Bid, Name, Award, DropIds, ExpireSec, StartTime}) ->
    Now = date:unixtime(),
    {DropItems, _NoticeItems, _NoticeMsg} = drop_lib:common_drop_items(Role, DropIds),
    AllItems = item_lib:merge(DropItems, Award),
    {ok, DropRole, RewardItems} = drop_lib:gain_combat_drop(Role, Combat, ?COMBAT_RESULT_WIN, AllItems, util:fbin(?T("运营活动_~ts"), [Name]), util:fbin("活动ID:~w", [CampId])),
    NRole = case date:day_diff(Now, StartTime) of
                0 ->
                    Count = var:get_var(DropRole, day, ?var_day_holiday_make_combat_count, holiday_make_data:combat_num(CampId)),
                    var:set_var(DropRole, day, ?var_day_holiday_make_combat_count, Count - 1);
                _ ->  %% 刚好跨零点，就不扣次数了
                    DropRole
            end,
    {Lev, Exp, ShowList, LevReward, GetAimList} = holiday_lib:get_tv_val(CampId, Bid, NRole),
    {_, CombatNum} = list_util:keyfind(?show_combat_num, 1, ShowList, {?show_combat_num, 0}),
    NewShowList = lists:keystore(?show_combat_num, 1, ShowList, {?show_combat_num, CombatNum + 1}),
    NewRole = holiday_lib:set_tv_val(CampId, NRole, {Lev, Exp, NewShowList, LevReward, GetAimList}, ExpireSec),
    push_base(NewRole),
    {ok, NewRole, RewardItems};
combat_over(_Role, _CombatResult, _Combat, _Args) ->
    ok.

%% 计算开放菜单数量
calc_open_num(CampId, Lev) ->
    length([1 || {_, MakeLev} <- holiday_make_data:lev_list(CampId), Lev >= MakeLev]).

%% 计算等级
calc_lev(CampId, Lev, Exp) ->
    case holiday_make_data:lev_exp({CampId, Lev + 1}) of
        NeedExp when is_integer(NeedExp) andalso Exp >= NeedExp ->
            calc_lev(CampId, Lev + 1, Exp);
        _ -> Lev
    end.

%% 获取当前奖励组
get_group_id(CampId) ->
    case sys_env:get(holiday_rule_make, []) of
        List when is_list(List) ->
            case lists:keyfind(CampId, 1, List) of
                {CampId, _, GroupId} -> GroupId;
                _ERR ->
                    ?ERR("无法获取【~w】的奖励组", [_ERR]),
                    undefined
            end;
        _ERR ->
            ?ERR("材料制作活动取到奇怪的数据【~w】", [_ERR]),
            undefined
    end.