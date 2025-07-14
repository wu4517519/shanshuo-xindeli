%%----------------------------------------------------
%% 新春限购重置
%%
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(holiday_charge_reset).
-export([
    init/0
    ,zero_flush/1
    ,apply_timer/1
    ,check_open/1
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday_charge_reset.hrl").
-include("log.hrl").
-include("var.hrl").
-include("charge.hrl").
-include("holiday_fire_gift.hrl").
-include("privilege.hrl").
-include("holiday.hrl").
-include("timer.hrl").

%% @doc 初始化
-spec init() -> #m_holiday_charge_reset{}.
init() -> #m_holiday_charge_reset{}.

%% @doc 0点更新
-spec zero_flush(#role{}) -> {ok, #role{}}.
zero_flush(Role = #role{m_holiday_charge_reset = #m_holiday_charge_reset{period = OldPeriod}}) ->
    NewRole = case check_open(Role) of
                  {ok, _} ->
                      Role;
                  _ ->
                      {Period, _, EndTime, NRole1} = calc_period(Role),
                      if
                          Period =:= 0 -> %% 活动未开启
                              NRole1;
                          OldPeriod =/= Period -> %% 换期
                              NRole2 = charge_reset(NRole1, Period, EndTime),
                              Timer1 = #timer{id = holiday_charge_reset, timeout = 2000, times = 1, m = ?MODULE, f = apply_timer, a = []},  %% 推送弹窗
                              NRole3 = role_timer:set(Timer1, NRole2),
                              NRole3;
                          true -> %% 当前正在开启中
                              NRole1
                      end
              end,
    {ok, NewRole}.

apply_timer(Role) ->
    sys_conn:pack_send(16696, {?true}),
    {ok, Role}.

%% @doc 重置次数
-spec charge_reset(#role{}, pos_integer(), pos_integer()) -> #role{}.
charge_reset(Role = #role{m_charge = MCharge = #m_charge{week_gift = WeekGift, month_gift = MonthGift, charge_list = ChargeList, reset_charge_list = ResetChargeList},
    m_holiday_fire_gift = MHolidayFireGift = #m_holiday_fire_gift{gift_list = GiftList}, m_privilege = MPrivilege = #m_privilege{gift = GiftL},
    m_holiday_charge_reset = MHolidayChargeReset = #m_holiday_charge_reset{old_data_list = OldDataList}}, Period, EndTime) ->
    
    GoldIdList = holiday_charge_reset_data:get_const(gold_mall_id_list),
    PrivilegeIdList = holiday_charge_reset_data:get_const(privilege_id_list),
    {NewChargeList, NewResetChargeList} = transter_charge_list(ChargeList, ResetChargeList, GoldIdList),      %% 将ChargeList中需要重置首充的id转移到ResetChargeList
    NewGiftList = [F#fire_gift_info{buy_count = 0} || F <- GiftList],       %% 将成长自选商城购买次数清空
    Fun = fun(Id, Acc) ->
        lists:keydelete(Id, #privilege_gift.id, Acc)
        end,
    NewGiftL = lists:foldl(Fun, GiftL, PrivilegeIdList),        %% 删除指定特权id
    {NRole1, GetAimList1} = case holiday_lib:get_open_holiday(Role, [?hd_1006_charge_sale,?hd_91006_charge_sale,?hd_991006_charge_sale]) of
                 Holiday = #holiday{camp_id = CampId, bid = Bid} ->
                     GetAimList = holiday_lib:get_tv_val(CampId, Bid, Role),
                     ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                     NRole2 = holiday_lib:set_tv_val(CampId, Role, [], ExpireSec),
                     holiday:push_bid_can_reward(NRole2, Bid),
                     holiday_lib:push_holiday_one(NRole2, Bid),
                     {NRole2, GetAimList};
                 _ ->
                     {Role, []}
             end,
    DayGift = util:get(charge_reset_day_gift, []),
    NewData = {Period, [{day_gift, DayGift}, {week_gift, WeekGift}, {month_gift, MonthGift}, {charge_list, ChargeList}, {reset_charge_list, ResetChargeList}, {gift_list, GiftList}, {privilege, GiftL}, {1006, GetAimList1}]},
    NewOldDataList = lists:keystore(Period, 1, OldDataList, NewData),
    NRole3 = NRole1#role{m_charge = MCharge#m_charge{day_gift = [], week_gift = [], month_gift = [], charge_list = NewChargeList, reset_charge_list = NewResetChargeList},
        m_holiday_fire_gift = MHolidayFireGift#m_holiday_fire_gift{gift_list = NewGiftList}, m_privilege = MPrivilege#m_privilege{gift = NewGiftL},
        m_holiday_charge_reset = MHolidayChargeReset#m_holiday_charge_reset{period = Period, old_data_list = NewOldDataList, end_time = EndTime, ext = []}},
    charge_mall:push_point(NRole3),     %% 推送商业区红点
    privilege:push_gift(NRole3),          %% 推送特权礼包
    NRole3.

transter_charge_list(ChargeList, ResetChargeList, GoldIdList) ->
    Fun = fun(Id, {Acc1, Acc2}) ->
        case lists:keyfind(Id, 1, Acc1) of
            false ->
                {Acc1, Acc2};
            T ->
                {Acc1 -- [T], list_util:mix_key_val(Acc2, [T])}
        end
    end,
    {NewChargeList, NewResetChargeList} = lists:foldl(Fun, {ChargeList, ResetChargeList}, GoldIdList),
    {NewChargeList, NewResetChargeList}.

%% @doc 检查是否开启
-spec check_open(#role{}) -> {ok, pos_integer()} | false.
check_open(#role{m_holiday_charge_reset = #m_holiday_charge_reset{period = Period, end_time = EndTime}}) ->
    Now = date:unixtime(),
    case Period =/= 0 andalso EndTime > Now of
        true ->
            {ok, Period};
        _ ->
            false
    end.

%% 计算活动开启天数
calc_period(Role) ->
    Now = date:unixtime(),
    OpenTime = holiday_charge_reset_data:period_list(),
    case is_open_time(OpenTime, Now, Role) of
        {true, Period, StartTime, EndTime, NRole} ->
            {Period, StartTime, EndTime, NRole};
        {false, NRole1} ->
            {0, 0, 0, NRole1}
    end.

%% 判断是否为开启时间
%% 活动第一天满足开服天数条件的区服，周期内第一次登录时满足条件的玩家开启活动
is_open_time([], _Now, Role) ->
    {false, Role};
is_open_time([{Period, StartTime, EndTime, OpenCond} | Other], Now, Role) ->
    Time1 = holiday_role:parse_time(StartTime, Role),
    Time2 = holiday_role:parse_time(EndTime, Role),
    case Now >= Time1 andalso Now =< Time2  of
        true ->
            case var:get_var(Role, acc, ?var_holiday_charge_reset_flag, {?false, 0}) of
                {_, Time} when Time < Time2 ->
                   NRole1 = var:set_var(Role, acc, ?var_holiday_charge_reset_flag, {?false, Time2}),
                   case role_misc:check_open_cond(OpenCond, NRole1) of
                       true ->
                           NRole2 = var:set_var(NRole1, acc, ?var_holiday_charge_reset_flag, {?true, Time2}),
                           {true, Period, Time1, Time2, NRole2};
                       _ ->
                           {false, NRole1}
                   end;
                _ ->
                    {false, Role}
            end;
        _ ->
            is_open_time(Other, Now, Role)
    end.