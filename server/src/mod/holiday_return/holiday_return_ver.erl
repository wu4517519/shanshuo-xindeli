%%----------------------------------------------------
%% 版本兼容
%%
%% @author
%%----------------------------------------------------
-module(holiday_return_ver).
-export([
    do_ver/1
    ,do_sign_ver/1
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday_return.hrl").

%% @doc 回归签到版本处理
-spec do_ver(tuple()) -> {false, binary()} | {ok, #m_holiday_return_sign{}}.
do_ver({m_holiday_return, Ver = 1, Period, StartTime, EndTime, IsBuy, ExchangeDayList, ExchangeBuyList, ReturnDiscountButList, BindCode, BindEndTime, BindRoleId, RewardList, OldData}) ->
    BindPower = 0,
    BindCharge = 0,
    do_ver({m_holiday_return, Ver + 1, Period, StartTime, EndTime, IsBuy, ExchangeDayList, ExchangeBuyList, ReturnDiscountButList, BindCode, BindEndTime, BindRoleId, RewardList, OldData, BindPower, BindCharge});
do_ver({m_holiday_return, Ver = 2, Period, StartTime, EndTime, IsBuy, ExchangeDayList, ExchangeBuyList, ReturnDiscountButList, BindCode, BindEndTime, BindRoleId, RewardList, OldData, BindPower, BindCharge}) ->
    PartnerHalf = [],
    do_ver({m_holiday_return, Ver + 1, Period, StartTime, EndTime, IsBuy, ExchangeDayList, ExchangeBuyList, ReturnDiscountButList, BindCode, BindEndTime, BindRoleId, RewardList, OldData, BindPower, BindCharge, PartnerHalf});
do_ver(MHolidayReturn = #m_holiday_return{ver = ?M_HOLIDAY_RETURN}) ->
    {ok, MHolidayReturn};
do_ver(MHolidayReturn) ->
    ?ERR("回归版本转换失败:~w", [MHolidayReturn]),
    {false, ?T("回归版本转换失败")}.

%% @doc 回归签到版本处理
-spec do_sign_ver(tuple()) -> {false, binary()} | {ok, #m_holiday_return_sign{}}.
do_sign_ver({m_holiday_return_sign, Ver = 1, StatusList}) ->
    LoginDay = 0,
    do_sign_ver({m_holiday_return_sign, Ver + 1, StatusList, LoginDay});
do_sign_ver(MHolidayReturnSign = #m_holiday_return_sign{ver = ?M_HOLIDAY_RETURN_SIGN_VER}) ->
    {ok, MHolidayReturnSign};
do_sign_ver(MHolidayReturnSign) ->
    ?ERR("回归签到版本转换失败:~w", [MHolidayReturnSign]),
    {false, ?T("回归签到版本转换失败")}.