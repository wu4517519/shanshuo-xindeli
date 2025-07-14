%%----------------------------------------------------
%% 段位赛战令兼容
%%
%% @author
%%----------------------------------------------------
-module(arena_elite_war_order_ver).
-export([
    do/1
]).
-include("common.hrl").
-include("role.hrl").
-include("arena_elite.hrl").

%% @doc 段位赛战令版本处理
do({m_arena_elite_war_order, Ver = 1, Period, PeriodDay, EndTime, WinCount, RmbStatus, Card, LevReward}) ->
    Now = date:unixtime(),
    Ext = [],
    StartTime1 = Now - ?day_s(PeriodDay - 1),
    StartTime = date:unixtime({zero, StartTime1}),
    do({m_arena_elite_war_order, Ver + 1, Period, PeriodDay, EndTime, WinCount, RmbStatus, Card, LevReward, StartTime, Ext});
do(MArenaEliteWarOrder = #m_arena_elite_war_order{ver = ?M_ARENA_ELITE_WAR_ORDER}) ->
    {ok, MArenaEliteWarOrder};
do(MArenaEliteWarOrder) ->
    ?ERR("未知的旧数据:~w", [MArenaEliteWarOrder]),
    {ok, MArenaEliteWarOrder}.
