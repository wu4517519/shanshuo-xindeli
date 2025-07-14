%%%-------------------------------------------------------------------
%%% @author yanziqiao <cfjtrcs@163.com>
%%% @copyright (C) 2017, yanziqiao
%%% @doc
%%% charge版本转换
%%% @end
%%% Created : 2018.2.28 by yanziqiao
%%%-------------------------------------------------------------------
-module(charge_ver).
-export([
         do/1
         ]).

-include("common.hrl").
-include("charge.hrl").

do({m_charge, Ver = 5, ChargeList, FirstGift, TripleRebateList, MergeCount, MergeChargeList, DayGift, WeekRefresh, WeekGift, MonthRefresh, MonthGift}) ->
    DayFirstGift = {0, 0},
    do({m_charge, Ver + 1, ChargeList, FirstGift, TripleRebateList, MergeCount, MergeChargeList, DayGift, WeekRefresh, WeekGift, MonthRefresh, MonthGift, DayFirstGift});
do({m_charge, Ver = 6, ChargeList, FirstGift, TripleRebateList, MergeCount, MergeChargeList, DayGift, WeekRefresh, WeekGift, MonthRefresh, MonthGift, DayFirstGift}) ->
    FirstGiftVer = 0,
    IsChooseFirstGift = 0,
    do({m_charge, Ver + 1, ChargeList, FirstGift, TripleRebateList, MergeCount, MergeChargeList, DayGift, WeekRefresh, WeekGift, MonthRefresh, MonthGift, DayFirstGift, FirstGiftVer, IsChooseFirstGift});
do({m_charge, Ver = 7, ChargeList, FirstGift, TripleRebateList, MergeCount, MergeChargeList, DayGift, WeekRefresh, WeekGift, MonthRefresh, MonthGift, DayFirstGift, FirstGiftVer, IsChooseFirstGift}) ->
    ResetChargeList = [],
    do({m_charge, Ver + 1, ChargeList, FirstGift, TripleRebateList, MergeCount, MergeChargeList, DayGift, WeekRefresh, WeekGift, MonthRefresh, MonthGift, DayFirstGift, FirstGiftVer, IsChooseFirstGift, ResetChargeList});
do({m_charge, Ver = 8, ChargeList, FirstGift, TripleRebateList, MergeCount, MergeChargeList, DayGift, WeekRefresh, WeekGift, MonthRefresh, MonthGift, DayFirstGift, FirstGiftVer, IsChooseFirstGift, ResetChargeList}) ->
    WareHouseChargeList = [],
    do({m_charge, Ver + 1, ChargeList, FirstGift, TripleRebateList, MergeCount, MergeChargeList, DayGift, WeekRefresh, WeekGift, MonthRefresh, MonthGift, DayFirstGift, FirstGiftVer, IsChooseFirstGift, ResetChargeList, WareHouseChargeList});
do(MCharge = #m_charge{ver = ?charge_ver}) ->
    {ok, MCharge};
do(MCharge) ->
    ?ERR("未知的旧数据:~w", [MCharge]),
    {ok, MCharge}.
