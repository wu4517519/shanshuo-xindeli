%%----------------------------------------------------
%% 个人推送礼包
%%
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(holiday_personal_gift).
-export([
    init/0
    ,check_open/1
    ,login/1
    ,logout/1
    ,zero_flush/1
    ,push_base_info/1
    ,is_pop/1
    ,buy/2
]).
-export([
    gm_zero_flush/0
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday_personal_gift.hrl").
-include("activity.hrl").
-include("log.hrl").
-include("trigger.hrl").

%% gm执行一次计算个推礼包
gm_zero_flush() ->
    role_group:apply(world, {holiday_personal_gift, zero_flush, []}).


%% @doc 初始化
-spec init() -> #m_holiday_personal_gift{}.
init() -> #m_holiday_personal_gift{}.

%% @doc 登陆处理
-spec login(#role{}) -> {ok, #role{}}.
login(Role = #role{m_holiday_personal_gift = MHolidayPersonalGift = #m_holiday_personal_gift{end_time = OldEndTime, period = OldPeriod, count = OldCount, limit_count = OldLimitCount}}) ->
    {Period, _, _} = calc_period(Role),
    if
        Period =:= 0 ->
            %% 未在活动周期内
            holiday_personal_gift_lib:ref_center_max_score(Role),   %% 活动未开启时取玩家数据
            activity_self:set_activity(?activity_icon_holiday_personal, ?activity_status_end, []),
            {ok, Role};
        OldPeriod =/= Period ->
            %% 期数不相等，开始新一期，开始结束时间按激活该活动时的时间来算
            HolidayDay = holiday_personal_gift_data:get_holiday_day(Period),
            StartTime = date:unixtime(zero),
            EndTime = StartTime + ?day_s(HolidayDay),
            %% 换期初始化
            {Flag, AwardId, LimitCount, Lable1, Diff} = holiday_personal_gift_lib:calculate(Role),  %% 是否匹配得到礼包
            NRole = case Flag of
                        true ->
                            activity_self:set_activity(?activity_icon_holiday_personal, ?activity_status_start, [EndTime]),
                            log:save(join, {Role, ?LS("个推礼包"), util:fbin(?T("礼包id:~w"), [AwardId])}),
                            log:save(personal_gift_cyb, {Role, util:fbin(?T("礼包id:~w, Lable1:~w, 差异比:~w"), [AwardId, Lable1, Diff])}),
%%                            log:save(personal_gift, {Role, util:fbin(?T("礼包id:~w"), [AwardId])}),
                            Role#role{m_holiday_personal_gift = MHolidayPersonalGift#m_holiday_personal_gift{period = Period, start_time = StartTime, end_time = EndTime, award_id = AwardId, count = 0, limit_count = LimitCount}};
                        _ ->
                            activity_self:set_activity(?activity_icon_holiday_personal, ?activity_status_end, []),
                            Role#role{m_holiday_personal_gift = MHolidayPersonalGift#m_holiday_personal_gift{period = Period, start_time = StartTime, end_time = EndTime, award_id = 0, count = 0, limit_count = 0}}
                    end,
            {ok, NRole};
        true ->
            %% 本期活动正在开启中
            if
                OldCount >= OldLimitCount->   %% 礼包已购买或者本期未匹配到礼包,关闭图标
                    activity_self:set_activity(?activity_icon_holiday_personal, ?activity_status_end, []);
                true ->
                    activity_self:set_activity(?activity_icon_holiday_personal, ?activity_status_start, [OldEndTime])
            end,
            {ok, Role}
    end.

%% @doc 登出处理
-spec logout(#role{}) -> {ok, #role{}}.
logout(Role) ->
    {Period, _, _} = calc_period(Role),
    if
        Period =:= 0 ->
            %% 未在活动周期内
            holiday_personal_gift_lib:ref_center_max_score(Role),   %% 活动未开启时取玩家数据
            {ok, Role};
        true ->
            %% 本期活动正在开启中
            {ok, Role}
    end.

%% @doc 零点刷新
-spec zero_flush(#role{}) -> {ok, #role{}}.
zero_flush(Role = #role{m_holiday_personal_gift = MHolidayPersonalGift = #m_holiday_personal_gift{end_time = OldEndTime, period = OldPeriod, count = OldCount, limit_count = OldLimitCount, ext = Ext}}) ->
    {Period, _, _} = calc_period(Role),
    if
        Period =:= 0 ->
            %% 未在活动周期内
            holiday_personal_gift_lib:ref_center_max_score(Role),   %% 活动未开启时取玩家数据
            activity_self:set_activity(?activity_icon_holiday_personal, ?activity_status_end, []),

            {Flag, AwardId, LimitCount, Lable1, Diff} = holiday_personal_gift_lib:calculate(Role),  %% 是否匹配得到礼包
            OpenSrvDay = date:open_srv_day(),
            case Flag of
                true when OpenSrvDay >= 60 ->
                    log:save(join, {Role, ?LS("测试个推礼包"), util:fbin(?T("礼包id:~w"), [AwardId])}),
                    log:save(personal_gift_cyb_test, {Role, util:fbin(?T("礼包id:~w, Lable1:~w, 差异比:~w"), [AwardId, Lable1, Diff])});
%%                    log:save(join, {Role, util:fbin(?T("礼包id:~w"), [AwardId])});      %% 上报测试数据
                _ ->
                    skip
            end,
            {ok, Role};
        OldPeriod =/= Period ->
            %% 期数不相等，开始新一期，开始结束时间按激活该活动时的时间来算
            HolidayDay = holiday_personal_gift_data:get_holiday_day(Period),
            StartTime = date:unixtime(zero),
            EndTime = StartTime + ?day_s(HolidayDay),
            %% 换期初始化
            {Flag, AwardId, LimitCount, Lable1, Diff} = holiday_personal_gift_lib:calculate(Role),  %% 是否匹配得到礼包
            NRole = case Flag of
                        true ->
                            activity_self:set_activity(?activity_icon_holiday_personal, ?activity_status_start, [EndTime]),
                            log:save(join, {Role, ?LS("个推礼包"), util:fbin(?T("礼包id:~w"), [AwardId])}),
                            log:save(personal_gift_cyb, {Role, util:fbin(?T("礼包id:~w, Lable1:~w, 差异比:~w"), [AwardId, Lable1, Diff])}),
                            NewExt = lists:keystore(?holiday_personal_gift_pop, 1, Ext, {?holiday_personal_gift_pop, ?true}),   %% 活动开启期间且匹配到礼包时首次登录，会有前往礼包的弹窗
                            Role#role{m_holiday_personal_gift = MHolidayPersonalGift#m_holiday_personal_gift{period = Period, start_time = StartTime, end_time = EndTime, award_id = AwardId, count = 0, limit_count = LimitCount, ext = NewExt}};
                        _ ->
                            activity_self:set_activity(?activity_icon_holiday_personal, ?activity_status_end, []),
                            Role#role{m_holiday_personal_gift = MHolidayPersonalGift#m_holiday_personal_gift{period = Period, start_time = StartTime, end_time = EndTime, award_id = 0, count = 0, limit_count = 0}}
                    end,
            {ok, NRole};
        true ->
            %% 本期活动正在开启中
            if
                OldCount >= OldLimitCount->   %% 礼包已购买或者本期未匹配到礼包,关闭图标
                    activity_self:set_activity(?activity_icon_holiday_personal, ?activity_status_end, []);
                true ->
                    activity_self:set_activity(?activity_icon_holiday_personal, ?activity_status_start, [OldEndTime])
            end,
            {ok, Role}
    end.

%% 活动基础数据
-spec push_base_info(#role{}) -> ok | {ok, #role{}}.
push_base_info(#role{m_holiday_personal_gift = #m_holiday_personal_gift{end_time = EndTime, award_id = AwardId, count = Count}}) ->
    sys_conn:pack_send(26300, {EndTime, Count, AwardId}).

%% 是否有弹窗
-spec is_pop(#role{}) -> ok | {ok, #role{}}.
is_pop(Role = #role{m_holiday_personal_gift = MHolidayPersonalGift = #m_holiday_personal_gift{ext = Ext}}) ->
    case list_util:keyfind(?holiday_personal_gift_pop, Ext, ?false) of
        ?true ->   %% 活动开启期间且匹配到礼包时首次登录，会有前往礼包的弹窗
            NewExt = lists:keystore(?holiday_personal_gift_pop, 1, Ext, {?holiday_personal_gift_pop, ?false}),
            NewRole = Role#role{m_holiday_personal_gift = MHolidayPersonalGift#m_holiday_personal_gift{ext = NewExt}},
            {ok, NewRole, true};
        _ ->
            {ok, Role, false}
    end.

%% @doc 购买推送礼包
-spec buy(#role{}, map()) -> {ok, #role{}}.
buy(Role = #role{m_holiday_personal_gift = MHolidayPersonalGift = #m_holiday_personal_gift{award_id = AwardId, count = Count}}, Opt = #{package_id := PackageId, sn:=Sn, money:=Money, currency_type := CurrencyType}) ->
    case check_open(Role) of
        {ok, _} ->
            case holiday_personal_gift_data:get_price(PackageId) of
                Price when Price =/= undefined->
                    case holiday_personal_gift_data:get_award({AwardId, Price}) of
                        {Award, LimitCount} ->
                            case Count < LimitCount of
                                true ->
                                    GL = format:val_to_gain(Award, holiday_personal_gift),
                                    case role_gain:do_notice(Role, GL) of
                                        {ok, NRole} ->
                                            NRole1 = NRole#role{m_holiday_personal_gift = MHolidayPersonalGift#m_holiday_personal_gift{count = Count+1}},
                                            Gold = charge_lib:currency_to_gold(CurrencyType, Money),
                                            Evts = [#evt_pay{gold = Gold, info = #{gold => Gold, package_id => 0, currency_type => rmb, money => 0, sn => <<>>, data_mod => charge_data}}, #evt_pay_acc{gold = Gold}],
                                            NewRole = role_trigger:fire(Evts, NRole1),
                                            push_base_info(NewRole),
                                            case Count+1 < LimitCount of
                                                false ->
                                                    activity_self:set_activity(?activity_icon_holiday_personal, ?activity_status_end, []);
                                                _ ->
                                                    activity_self:set_activity(?activity_icon_holiday_personal, ?activity_status_start, [])
                                            end,
                                            log:log_gain(GL, Role, NewRole, ?LS("个人推送礼包"), util:fbin("礼包ID: ~w", [AwardId])),
                                            {ok, NewRole};
                                        _ ->
                                            ?ERR("【~ts】玩家购买个人推送礼包【~w】时失败", [Role#role.name, AwardId]),
                                            {ok, Role}
                                    end;
                                _ ->
                                    {ok, NRole, _} = charge_lib:to_gold(Role, Opt),
                                    log:log_assets(gold, Role, NRole, ?log_charge, util:fbin("个人推送礼包无法购买，改为充值:money=~w,sn=~ts award_id=~w", [Money, Sn, AwardId])),
                                    {ok, NRole}
                            end;
                        _ ->
                            {ok, Role}
                    end;
                _ ->
                    {ok, Role}
            end;
        _ ->
            {ok, Role}
    end.

%% 检查是否开启
-spec check_open(#role{}) -> {ok, pos_integer()} | false.
check_open(Role = #role{m_holiday_personal_gift = #m_holiday_personal_gift{period = OldPeriod, end_time = EndTime}}) ->
    Now = date:unixtime(),
    {Period, _, _} = calc_period(Role),
    case Period =:= OldPeriod andalso EndTime > Now of
        true ->
            {ok, Period};
        _ ->
            false
    end.

%% 计算活动周期
calc_period(Role) ->
    Now = date:unixtime(),
    OpenTime = holiday_personal_gift_data:period_list(),
    case is_open_time(OpenTime, Now, Role) of
        {true, Period, StartTime, EndTime} ->
            {Period, StartTime, EndTime};
        _ ->
            {0, 0, 0}
    end.

%% 判断是否为开启时间
is_open_time([], _Now, _Role) ->
    false;
is_open_time([{Period, StartTime, EndTime, OpenCond} | Other], Now, Role) ->
    case role_misc:check_open_cond(OpenCond, Role) of
        true ->
            Time1 = holiday_role:parse_time(StartTime, Role),
            Time2 = holiday_role:parse_time(EndTime, Role),
            case Now >= Time1 andalso Now =< Time2  of
                true -> {true, Period, Time1, Time2};
                _ ->
                    is_open_time(Other, Now, Role)
            end;
        _ ->
            is_open_time(Other, Now, Role)
    end.