%%%-------------------------------------------------------------------
%  七日目标版本转换
%% @author yzq
%%%-------------------------------------------------------------------
-module(day_goals_ver).
-export([
         do/1
         ]).

-include("common.hrl").
-include("day_goals.hrl").

do({m_day_goals, Ver = 1, EndTime, Num, WelfareList, GrowList, PriceList, FinishList}) ->
    Period = 1,
    Charge = 0,
    OldData = [],
    do({m_day_goals, Ver + 1, EndTime, Num, WelfareList, GrowList, PriceList, FinishList, Period, Charge, OldData});
do({m_day_goals, Ver = 2, EndTime, Num, WelfareList, GrowList, PriceList, FinishList, Period, Charge, OldData}) ->
    PeriodDay = 0,
    NewGrowList = [],
    LevReward = [],
    OldData2 = [],
    do({m_day_goals, Ver + 1, EndTime, Num, WelfareList, GrowList, PriceList, FinishList, Period, Charge, OldData, PeriodDay, NewGrowList, LevReward, OldData2});
do(MDayGoals = #m_day_goals{period = Period, grow_list = GrowList, old_data = OldData}) when GrowList =/= [] andalso (Period == 2 orelse Period == 3) ->
    {ok, MDayGoals#m_day_goals{grow_list = [], old_data = [MDayGoals | OldData]}};
do(MDayGoals = #m_day_goals{grow_list = GrowList}) ->
    NGrowList = [do_grow_data_ver(GrowDataT) || GrowDataT <- GrowList],
    {ok, MDayGoals#m_day_goals{grow_list = NGrowList}};
do(MDayGoals) ->
    ?ERR("未知的旧数据:~w", [MDayGoals]),
    {ok, MDayGoals}.

do_grow_data_ver({grow_data, Ver = 1, Day, GoalId, Status, Condition, Lev, Progress}) ->
    do_grow_data_ver({grow_data, Ver + 1, Day, GoalId, Status, Condition, Lev, Progress, 1});
do_grow_data_ver(GrowData = #grow_data{ver = ?grow_data}) ->
    GrowData;
do_grow_data_ver(GrowData) ->
    ?ERR("错误的七日任务数据:~w", [GrowData]),
    GrowData.