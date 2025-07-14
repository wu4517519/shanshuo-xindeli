%%----------------------------------------------------
%% 回归活动
%%
%% @author 
%%----------------------------------------------------
-module(holiday_return).
-export([
    login/1
    ,ready/1
    ,zero_flush/1
    ,init/0
    ,push/1
    ,push_gift/1
    ,push_return_code/1
    ,fire_gift/2
    ,check_open/1
    ,check_exchange_open/1
    ,get_exchange_info/1
    ,take_exchange/2
    ,return_discount/2
    ,return_discount_zero/2
    ,push_loop_gift/1
    ,point/2
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday_return.hrl").
-include("log.hrl").
-include("gain.hrl").
-include("trigger.hrl").
-include("activity.hrl").
-include("var.hrl").

%% 初始化
init() -> #m_holiday_return{}.

%% 登陆处理
-spec login(#role{}) -> {ok, #role{}}.
login(Role = #role{m_holiday_return = MHolidayReturn = #m_holiday_return{period = OldPeriod, bind_code = BindCode, bind_end_time = BindEndTime}}) ->
    {Period, _, _} = calc_period(Role),
    Now = date:unixtime(),
    Flag = check_exchange_open(Role),  %% 额外开启两天作为兑换时间
    if
        Period =:= 0 andalso Flag =/= true ->
            %% 不满足开启条件，或者当前活动已结束
            NewRole = case holiday_return_sign:is_all_gain(Role) of
                    true ->
                        Role;
                    false ->
                        holiday_return_sign:finish_reward(Role)
                end,
            {ok, NewRole};
        Flag == true ->
            %% 当前正在开启中
            activity_self:set_activity(?activity_icon_holiday_return, ?activity_status_start, []),
            {ok, Role};
        OldPeriod =/= Period ->
            %% 期数不相等，开始新一期，开始结束时间按激活该活动时的时间来算
            HolidayDay = holiday_return_data:get_holiday_day(Period),
            StartTime = date:unixtime(zero),
            EndTime = StartTime + ?day_s(HolidayDay),
            NewBindEndTime = if
                                 BindCode == 0 ->
                                     put(pop_return_bind, 1),
                                     Now + ?minu_s(30);
                                 true ->
                                     BindEndTime
                             end,
            %% 换期初始化在这里操作
            NRole = Role#role{m_holiday_return = MHolidayReturn#m_holiday_return{period = Period, start_time = StartTime, end_time = EndTime, is_buy = ?false, exchange_buy_list = [], return_discount_buy_list = [], bind_end_time = NewBindEndTime}},
            activity_self:set_activity(?activity_icon_holiday_return, ?activity_status_start, []),
            {ok, NRole};
        true ->
            %% 当前正在开启中
            activity_self:set_activity(?activity_icon_holiday_return, ?activity_status_start, []),
            {ok, Role}
    end.

-spec ready(#role{}) -> ok.
ready(#role{m_holiday_return = #m_holiday_return{bind_end_time = OldEndTime}}) ->
    IsPop = util:get(pop_return_bind, 0),
    case IsPop of
        ?true ->
            put(pop_return_bind, 0),
            sys_conn:pack_send(25921, {OldEndTime}),  %% 弹出填写回归码的界面
            ok;
        _ ->
            ok
    end,
    ok.

%% @doc 零点刷新
-spec zero_flush(#role{}) -> #role{}.
zero_flush(Role = #role{m_holiday_return = HolidayReturn = #m_holiday_return{period = OldPeriod, return_discount_buy_list = DiscountBuyList}}) ->
    Flag = check_exchange_open(Role),  %% 额外开启两天作为兑换时间
    if
        Flag == false ->
            %% 关闭活动
            activity_self:set_activity(?activity_icon_holiday_return, ?activity_status_end, []),
            {ok, Role};
        true ->
            case check_open(Role) of
                {ok, _} ->
                    PackageId = 0,
                    case holiday_return_data:discount_info({PackageId, OldPeriod}) of
                        {LimitCount, _Reward} ->
                            NewDiscountBuyList = lists:keystore(PackageId, 1, DiscountBuyList, {PackageId, 0, LimitCount}),
                            NRole = Role#role{m_holiday_return = HolidayReturn#m_holiday_return{return_discount_buy_list = NewDiscountBuyList, exchange_day_list = []}},
                            push_loop_gift(NRole),
                            {ok, NRole};
                        _ ->
                            {ok, Role}
                    end;
                _ ->
                    {ok, Role}
            end
    end.


%% 检查是否开启
-spec check_open(#role{}) -> {ok, pos_integer()} | false.
check_open(#role{m_holiday_return = #m_holiday_return{period = Period, end_time = EndTime}}) ->
    Now = date:unixtime(),
    case Period =/= 0 andalso EndTime > Now of
        true ->
            {ok, Period};
        _ ->
            false
    end.

%% 检查商店是否开启（兑换商店额外开放两天）
check_exchange_open(#role{m_holiday_return = #m_holiday_return{period = Period, end_time = EndTime}}) ->
    Now = date:unixtime(),
    Period =/= 0 andalso EndTime + ?day_s(2) > Now.

%% @doc 超值特惠（0元除外）
-spec return_discount(#role{}, map()) -> {ok, #role{}}.
return_discount(Role = #role{m_holiday_return = HolidayReturn = #m_holiday_return{period = Period, return_discount_buy_list = DiscountBuyList}}, Opt = #{package_id := PackageId, sn:=Sn, money:=Money, currency_type := CurrencyType}) ->
    case check_open(Role) of
        {ok, _} ->
            case holiday_return_data:discount_info({PackageId, Period}) of
                {LimitCount, Reward} when PackageId > 0 ->
                    {_, BuyCount, _} = list_util:keyfind(PackageId, 1, DiscountBuyList, {PackageId, 0, LimitCount}),
                    if
                        BuyCount < LimitCount  ->
                            GL = format:val_to_gain(Reward, return_discount_buy_list),
                            case role_gain:do_notice(Role, GL) of
                                {ok, NRole} ->
                                    NewDiscountBuyList = lists:keystore(PackageId, 1, DiscountBuyList, {PackageId, BuyCount + 1, LimitCount}),
                                    NRole1 = NRole#role{m_holiday_return = HolidayReturn#m_holiday_return{return_discount_buy_list = NewDiscountBuyList}},
                                    Gold = charge_lib:currency_to_gold(CurrencyType, Money),
                                    Evts = [#evt_pay{gold = Gold, info = #{gold => Gold, package_id => 0, currency_type => rmb, money => 0, sn => <<>>, data_mod => charge_data}}, #evt_pay_acc{gold = Gold}],
                                    NewRole = role_trigger:fire(Evts, NRole1),
                                    push_loop_gift(NewRole),
                                    log:log_gain(GL, Role, NewRole, ?LS("回归活动_超值特惠"), util:fbin("礼包ID: ~w", [PackageId])),
                                    {ok, NewRole};
                                _ ->
                                    ?ERR("【~ts】玩家购买回归活动_超值特惠【~w】时失败", [Role#role.name, PackageId]),
                                    {ok, Role}
                            end;
                        true ->
                            {ok, NRole, _} = charge_lib:to_gold(Role, Opt),
                            log:log_assets(gold, Role, NRole, ?log_charge, util:fbin("回归活动_超值特惠无法购买，改为充值:money=~w,sn=~ts package_id=~w", [Money, Sn, PackageId])),
                            {ok, NRole}
                    end;
                _ ->
                    {ok, Role}
            end;
        _ ->
            {ok, Role}
    end.

%% @doc 超值特惠0元购买
-spec return_discount_zero(#role{}, map()) -> {ok, #role{}}.
return_discount_zero(Role = #role{m_holiday_return = HolidayReturn = #m_holiday_return{period = Period, return_discount_buy_list = DiscountBuyList}}, PackageId) ->
    case check_open(Role) of
        {ok, _} ->
            case holiday_return_data:discount_info({PackageId, Period}) of
                {LimitCount, Reward} ->
                    {_, BuyCount, _} = list_util:keyfind(PackageId, 1, DiscountBuyList, {PackageId, 0, LimitCount}),
                    if
                        BuyCount < LimitCount  ->
                            GL = format:val_to_gain(Reward, return_discount_buy_list),
                            case role_gain:do_notice(Role, GL) of
                                {ok, NRole} ->
                                    NewDiscountBuyList = lists:keystore(PackageId, 1, DiscountBuyList, {PackageId, BuyCount + 1, LimitCount}),
                                    NRole1 = NRole#role{m_holiday_return = HolidayReturn#m_holiday_return{return_discount_buy_list = NewDiscountBuyList}},
                                    push_loop_gift(NRole1),
                                    log:log_gain(GL, Role, NRole1, ?LS("回归活动_超值特惠"), util:fbin("礼包ID: ~w", [PackageId])),
                                    {ok, <<>>, NRole1};
                                {false, #gain{msg = Msg}} ->
                                    {false, Msg};
                                _ ->
                                    ?ERR("【~ts】玩家购买回归活动_超值特惠【~w】时失败", [Role#role.name, PackageId]),
                                    {false, ?T("购买失败")}
                            end;
                        true ->
                            {false, ?T("购买次数已用完")}
                    end;
                _ ->
                    {false, ?T("没有可以领取的天数奖励")}
            end;
        _ ->
            {false, ?T("活动未开启")}
    end.

%% 推送超值特惠购买次数
push_loop_gift(#role{m_holiday_return = #m_holiday_return{return_discount_buy_list = DiscountBuyList, end_time = EndTime}}) ->
    sys_conn:pack_send(25917, {EndTime, DiscountBuyList}),
    ok.

%% 推送基础数据
-spec push(#role{}) -> ok.
push(Role = #role{m_holiday_return = #m_holiday_return{period = Period, start_time = StartTime}}) ->
    OpenDay = date:day_diff(date:unixtime(), StartTime) + 1,
    IsFlag = util:if_true(check_open(Role) =/= false, ?true, ?false),
    sys_conn:pack_send(25900, {Period, OpenDay, IsFlag}),
    ok.

%% 推送礼包数据
-spec push_gift(#role{}) -> ok.
push_gift(#role{m_holiday_return = #m_holiday_return{end_time = EndTime, is_buy = IsBuy}}) ->
    sys_conn:pack_send(25901, {EndTime, IsBuy}),
    ok.

%% 推送邀请码剩余时间
push_return_code(#role{m_holiday_return = #m_holiday_return{bind_end_time = EndTime}}) ->
    sys_conn:pack_send(25920, {EndTime}),
    ok.

%% 充值礼包
-spec fire_gift(#role{}, map()) -> {ok, #role{}}.
fire_gift(Role = #role{m_holiday_return = MHolidayReturn = #m_holiday_return{period = Period, is_buy = IsBuy}}, Opt = #{package_id := PackageId, sn:=Sn, money:=Money, currency_type := CurrencyType}) ->
    case holiday_return_data:get_charge(Period) of
        {PackageId, Reward} when IsBuy == ?false ->
            GL = format:val_to_gain(Reward, return_privilege),
            case role_gain:do_notice(Role, GL) of
                {ok, NRole} ->
                    NRole1 = NRole#role{m_holiday_return = MHolidayReturn#m_holiday_return{is_buy = ?true}},
                    Gold = charge_lib:currency_to_gold(CurrencyType, Money),
                    Evts = [#evt_pay{gold = Gold, info = #{gold => Gold, package_id => 0, currency_type => rmb, money => 0, sn => <<>>, data_mod => charge_data}}, #evt_pay_acc{gold = Gold}],
                    NewRole = role_trigger:fire(Evts, NRole1),
                    push_gift(NewRole),
                    log:log_gain(GL, Role, NewRole, ?LS("回归活动_特权礼包"), util:fbin("礼包ID: ~w", [PackageId])),
                    {ok, NewRole};
                _ ->
                    ?ERR("【~ts】玩家购买回归活动_特权礼包【~w】时失败", [Role#role.name, PackageId]),
                    {ok, Role}
            end;
        {PackageId, _} ->
            {ok, NRole, _} = charge_lib:to_gold(Role, Opt),
            log:log_assets(gold, Role, NRole, ?LS("运营活动_回归活动"), util:fbin("回归活动_特权礼包无法购买，改为充值:money=~w,sn=~ts package_id=~w", [Money, Sn, PackageId])),
            {ok, NRole};
        _ ->
            {ok, Role}
    end.

%% 获取杂货铺基本信息
-spec get_exchange_info(#role{}) -> ok.
get_exchange_info(Role = #role{m_holiday_return = #m_holiday_return{exchange_day_list = DayList, exchange_buy_list = BuyList, end_time = EndTime}}) ->
    case check_exchange_open(Role) of
        true ->
            Fun = fun(Id, Acc) ->
                Val1 = list_util:keyfind(Id, DayList, 0),
                Val2 = list_util:keyfind(Id, BuyList, 0),
                [{Id, Val1, Val2} | Acc]
                  end,
            PushList = lists:foldl(Fun, [], holiday_return_data:list()),
            sys_conn:pack_send(25913, {EndTime + ?day_s(2), PushList}),
            ok;
        _ ->
            ok
    end.

%% 杂货铺 兑换
-spec take_exchange(#role{}, pos_integer()) -> {ok, #role{}} | {false, binary()}.
take_exchange(Role = #role{m_holiday_return = MHolidayReturn = #m_holiday_return{exchange_day_list = DayList, exchange_buy_list = BuyList}}, Id) ->
    case check_exchange_open(Role) of
        true ->
            case holiday_return_data:get_buy_info(Id) of
                {Expend, Award} ->
                    case holiday_return_data:get_limit_info(Id) of
                        {Limit1, Limit2} ->
                            Val1 = list_util:keyfind(Id, DayList, 0),
                            Val2 = list_util:keyfind(Id, BuyList, 0),

                            if
                                Limit1 > 0, Val1 >= Limit1-> {false, ?T("今日购买已达上限")};
                                Limit2 > 0, Val2 >= Limit2-> {false, ?T("商品购买已达上限")};
                                true ->
                                    Loss = format:val_to_loss(Expend, holiday_item),
                                    Gain = format:val_to_gain(Award, hd_return_buy),
                                    case role_gain:do_notice(Role, Loss ++ Gain) of
                                        {ok, NRole} ->
                                            log:log_gain(Loss ++ Gain, Role, NRole, ?LS("回归活动_兑换商店"), util:fbin(?T("兑换id:~w"), [Id])),
                                            NDayList = util:if_true(Limit1 == 0, DayList, lists:keystore(Id, 1, DayList, {Id, Val1 + 1})),
                                            NBuyList = util:if_true(Limit2 == 0, BuyList, lists:keystore(Id, 1, BuyList, {Id, Val2 + 1})),
                                            NewRole = NRole#role{m_holiday_return = MHolidayReturn#m_holiday_return{exchange_day_list = NDayList, exchange_buy_list = NBuyList}},
                                            get_exchange_info(NewRole),
                                            {ok, NewRole};
                                        {false, #loss{msg = Msg}} ->
                                            {false, Msg};
                                        {false, #gain{msg = Msg}} ->
                                            {false, Msg}
                                    end

                            end;
                        _ ->
                            {false, ?T("参数错误")}
                    end;
                _ ->
                    {false, ?T("没有该奖励")}
            end;
        _ ->
            {false, ?T("活动未开启")}
    end.

%% @doc 签到红点
point(Role = #role{m_holiday_return_sign = #m_holiday_return_sign{login_day = LoginDay}}, 102) -> %% 回归签到
    case check_open(Role) of
        {ok, _} ->
            MaxDay = holiday_return_data:max_day(),
            Val = case LoginDay >= MaxDay of
                      true ->
                          var:get_var(Role, day, ?var_day_hd_return_sign, ?false);
                      false ->
                          var:get_var(Role, day, ?var_day_hd_return_sign, ?true)
                  end,
            sys_conn:pack_send(25919, {102, Val}),
            var:set_var(Role, day, ?var_day_hd_return_sign, ?false);
        _ ->
            Role
    end;
point(Role = #role{m_holiday_return = #m_holiday_return{start_time = StartTime}}, 105) -> %% 超值特惠
    Now = date:unixtime(),
    MaxDay = holiday_return_data:get_max_day(105),
    OpenDay = date:day_diff(StartTime, Now) + 1,
    case check_open(Role) of
        {ok, _} ->
            Val = case OpenDay > MaxDay of
                        true ->
                            var:get_var(Role, day, ?var_day_hd_return_sign_buy, ?false);
                        false ->
                            var:get_var(Role, day, ?var_day_hd_return_sign_buy, ?true)
                  end,
            sys_conn:pack_send(25919, {105, Val}),
            var:set_var(Role, day, ?var_day_hd_return_sign_buy, ?false);
        _ ->
            Role
    end;
point(Role, _) ->
    Role.

%% 计算活动开启天数
calc_period(Role) ->
    Now = date:unixtime(),
    OpenTime = holiday_return_data:period_list(),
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