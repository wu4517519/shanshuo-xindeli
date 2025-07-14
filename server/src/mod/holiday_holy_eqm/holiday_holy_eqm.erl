%%----------------------------------------------------
%% 神装常驻运营礼包
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(holiday_holy_eqm).
-export([
    init/0
    ,get_info/1
    ,login/1
    ,fire/1
    ,zero_flush/1
    ,buy/2
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday_holy.hrl").
-include("log.hrl").
-include("holiday.hrl").

%% @doc 初始化
-spec init() -> #m_holiday_holy{}.
init() -> #m_holiday_holy{}.

%% @doc 登录
-spec login(#role{}) -> {ok, #role{}}.
login(Role = #role{m_holiday_holy = #m_holiday_holy{period = Period}}) ->
    NewPeriod = do_ref(Role),
    if
        NewPeriod =/= Period ->
            NewRole = init_new_period(Role, NewPeriod),
            {ok, NewRole};
        true -> {ok, Role}
    end.

init_new_period(Role = #role{m_holiday_holy = M}, NewPeriod) ->
    Now = date:unixtime(),
    WeekTime = calc_time(Now, week),
    MonthTime = calc_time(Now, month),
    NewM = M#m_holiday_holy{
        period = NewPeriod,
        open_time = Now,
        week_time = WeekTime,
        month_time = MonthTime,
        limit_day = [],
        limit_week = [],
        limit_month = [],
        limit_all = []
    },
    Role#role{m_holiday_holy = NewM}.

%% @doc 0点更新
-spec zero_flush(#role{}) -> {ok, #role{}}.
zero_flush(Role = #role{m_holiday_holy = M = #m_holiday_holy{week_time = WeekTime, month_time = MonthTime, limit_week = LimitWeek, limit_month = LimitMonth}}) ->
    Now = date:unixtime(),
    {NewMongthTime, NewLimitMonth} =
    case Now >= MonthTime of
        true -> {calc_time(Now, month),  []};
        _ -> {MonthTime, LimitMonth}
    end,
    {NewWeekTime, NewLimitWeek} =
    case Now >= WeekTime of
        true -> {calc_time(Now, week),  []};
        _ -> {WeekTime, LimitWeek}
    end,
    NewM = M#m_holiday_holy{
        week_time = NewWeekTime,
        month_time = NewMongthTime,
        limit_day = [],
        limit_week = NewLimitWeek,
        limit_month = NewLimitMonth
    },
    NewRole = Role#role{m_holiday_holy = NewM},
    {ok, NewRole}.

%% @doc 获取商品信息
-spec get_info(#role{}) -> ok.
get_info(Role = #role{m_holiday_holy = #m_holiday_holy{period = Period, week_time = WeekTime, month_time = MonthTime,
    limit_day = LimitDay, limit_week = LimitWeek, limit_month = LimitMonth, limit_all = LimitAll}}) ->
    ExpendLists = holiday_holy_eqm_data:get_expends(Period),
    CliInfo = to_cli_info(Role, ExpendLists, Period, LimitDay, LimitWeek, LimitMonth, LimitAll, []),
    DayTime = date:unixtime() + date:next_diff({0,0,0}),
    sys_conn:pack_send(16606, {?hd_991031_charge_holy_eqm, 0}),
    sys_conn:pack_send(25500, {Period, DayTime, WeekTime, MonthTime, CliInfo}),
    ok.
to_cli_info(_Role, [], _Period, _LimitDay, _LimitWeek, _LimitMonth, _LimitAll, L) -> L;
to_cli_info(Role, [Id | ExpendLists], Period, LimitDay, LimitWeek, LimitMonth, LimitAll, L) ->
    Cond = holiday_holy_eqm_data:get_cond({Period, Id}),
    case check_cond(Role, Cond) of
        true ->
            LimitCfg = holiday_holy_eqm_data:get_limit({Period, Id}),
            {_, LimitNum, BuyNum} = get_buy_limit(Id, LimitCfg, Role),
            {AwardList, Price, ChargeId, LimitType, OriginalPrice, ResName, Rank, Icon} = holiday_holy_eqm_data:get_info({Period, Id}),
            to_cli_info(Role, ExpendLists, Period, LimitDay, LimitWeek, LimitMonth, LimitAll, [{Id, Price, ChargeId, LimitType, BuyNum, LimitNum, OriginalPrice, ResName, Rank, Icon, AwardList} | L]);
        _ ->
            to_cli_info(Role, ExpendLists, Period, LimitDay, LimitWeek, LimitMonth, LimitAll, L)
    end.

%% 条件判断，增加了新条件后要在这里匹配
check_cond(_Role, _Cond) ->
    true.

%% @doc 通关副本后触发
fire(Role = #role{m_holiday_holy = #m_holiday_holy{period = Period}}) ->
    MaxDunId = dungeon_heaven_lib:get_max_dun_id(Role),
    NewPeriod = do_ref(Role),
    if
        MaxDunId == 10001 ->
            put(holiday_holy_eqm_point, 1),
            role:redirect(Role, 16601, {}),
            holiday_lib:push_can_get_rewrd(Role),
            ok;
        true -> pass
    end,
    if
        NewPeriod =/= Period ->
            sys_conn:pack_send(16606, {?hd_991031_charge_holy_eqm, 1}),
            NewRole = init_new_period(Role, NewPeriod),
            NewRole;
        true -> Role
    end.

%% @doc 购买神装礼包
-spec buy(#role{}, map()) -> {ok, #role{}}.
buy(Role= #role{m_holiday_holy = #m_holiday_holy{period = Period}}, Opt = #{package_id := PackageId, sn:=Sn, money:=Money}) ->
    case holiday_holy_eqm_data:get_gift({Period, PackageId}) of
        undefined -> {ok, Role};
        {GiftId, Award} ->
            LimitCfg = holiday_holy_eqm_data:get_limit({Period, GiftId}),
            {LimitType, LimitNum, BuyNum} = get_buy_limit(GiftId, LimitCfg, Role),
            case LimitType =:= none orelse LimitNum > BuyNum of
                true ->
                    Gain = format:val_to_gain(Award, holiday_holy_eqm),
                    case role_gain:do_notice(Role, Gain) of
                        {ok, Role1} ->
                            NewRole = set_buy_limit(LimitType, GiftId, BuyNum + 1, Role1),
                            log:log_gain(Gain, Role, NewRole, ?LS("运营活动_神装商店"), util:fbin(?T("神装礼包直购,礼包id:~w 充值id:~w"), [GiftId, PackageId])),
                            get_info(NewRole),
                            {ok, NewRole};
                        _ ->
                            ?ERR("【~ts】因未知原因领取神装礼包道具失败~w ~w ~w ~w", [Role#role.name, PackageId, Period, GiftId, Award]),
                            {ok, Role}
                    end;
                _ ->
                    {ok, NRole, _} = charge_lib:to_gold(Role, Opt),
                    log:log_assets(gold, Role, NRole, ?log_charge, util:fbin("神装礼包超过限购条件无法激活，改为充值:money=~w,sn=~ts package_id=~w", [Money, Sn, PackageId])),
                    {ok, NRole}
            end
    end.

%% 计算时间
calc_time(Now, week) -> Now + date:now_diff(6, {23,59,59});
calc_time(Now, month) -> Now + date:now_diff(29, {23,59,59}).

%% 获取限购类型
get_buy_limit(GiftId, {LimitDay, _, _, _},   #role{m_holiday_holy = #m_holiday_holy{limit_day = LimitDayList}}) when LimitDay > 0 ->       {day, LimitDay, list_util:keyfind(GiftId, LimitDayList, 0)};
get_buy_limit(GiftId, {_, LimitWeek, _, _},  #role{m_holiday_holy = #m_holiday_holy{limit_week = LimitWeekList}}) when LimitWeek > 0 ->    {week, LimitWeek, list_util:keyfind(GiftId, LimitWeekList, 0)};
get_buy_limit(GiftId, {_, _, LimitMonth, _}, #role{m_holiday_holy = #m_holiday_holy{limit_month = LimitMonthList}}) when LimitMonth > 0 -> {month, LimitMonth, list_util:keyfind(GiftId, LimitMonthList, 0)};
get_buy_limit(GiftId, {_, _, _, LimitAll},   #role{m_holiday_holy = #m_holiday_holy{limit_all = LimitAllList}}) when LimitAll > 0 ->       {all, LimitAll, list_util:keyfind(GiftId, LimitAllList, 0)};
get_buy_limit(GiftId, _, #role{m_holiday_holy = #m_holiday_holy{limit_all = LimitAllList}}) -> {none, 0, list_util:keyfind(GiftId, LimitAllList, 0)}.  %% 若无配置限购，则记录到永久限购里以防万一

%% 设置限购数量
set_buy_limit(day, GiftId, NewBuyNum,   Role = #role{m_holiday_holy = MHolidayHoly = #m_holiday_holy{limit_day = LimitDayList}}) -> Role#role{m_holiday_holy = MHolidayHoly#m_holiday_holy{limit_day = lists:keystore(GiftId, 1, LimitDayList, {GiftId, NewBuyNum})}};
set_buy_limit(week, GiftId, NewBuyNum,  Role = #role{m_holiday_holy = MHolidayHoly = #m_holiday_holy{limit_week = LimitWeekist}}) -> Role#role{m_holiday_holy = MHolidayHoly#m_holiday_holy{limit_week = lists:keystore(GiftId, 1, LimitWeekist, {GiftId, NewBuyNum})}};
set_buy_limit(month, GiftId, NewBuyNum, Role = #role{m_holiday_holy = MHolidayHoly = #m_holiday_holy{limit_month = LimitMonthList}}) -> Role#role{m_holiday_holy = MHolidayHoly#m_holiday_holy{limit_month = lists:keystore(GiftId, 1, LimitMonthList, {GiftId, NewBuyNum})}};
set_buy_limit(_, GiftId, NewBuyNum, Role = #role{m_holiday_holy = MHolidayHoly = #m_holiday_holy{limit_all = LimitAllList}}) -> Role#role{m_holiday_holy = MHolidayHoly#m_holiday_holy{limit_all = lists:keystore(GiftId, 1, LimitAllList, {GiftId, NewBuyNum})}}.

%% 计算新的周期id
do_ref(Role = #role{m_holiday_holy = #m_holiday_holy{period = OldPeriod}}) ->
    MaxDunId = dungeon_heaven_lib:get_max_dun_id(Role),
    Periods = holiday_holy_eqm_data:get_periods(),
    case [PeriodT || {PeriodT, Min, Max} <- Periods, MaxDunId >= Min andalso MaxDunId =< Max] of
        [Period | _] -> Period;
        _ -> util:if_true(OldPeriod =:= 0, 1, OldPeriod)
    end.


