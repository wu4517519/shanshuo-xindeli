%%----------------------------------------------------
%% 元旦充值返利版本兼容
%%
%% @author
%%----------------------------------------------------
-module(holiday_charge_rebate_ver).
-export([
    do/1
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday_charge_rebate.hrl").

%% @doc 元旦充值返利版本处理
do({m_holiday_charge_rebate, Ver = 1, RebateGold, FirstClick, FirstPoint, IsStart, Ext}) ->
    CampId = 0,
    do({m_holiday_charge_rebate, Ver + 1, RebateGold, FirstClick, FirstPoint, IsStart, Ext, CampId});
do(MHolidayChargeRebate = #m_holiday_charge_rebate{ver = ?M_HOLIDAY_CHARGE_REBATE_VER}) ->
    {ok, MHolidayChargeRebate};
do(MHolidayPetard) ->
    ?ERR("未知的旧数据:~w", [MHolidayPetard]),
    {ok, MHolidayPetard}.
