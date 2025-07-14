%%----------------------------------------------------
%% 组队竞技场版本处理
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(arena_team_ver).
-export([
    do/1
]).
-include("common.hrl").
-include("role.hrl").
-include("arena_team.hrl").

%%版本转换
do({m_arena_team, Ver = 1, Period, TeamId}) ->
    CombatCount = 0,
    AwardList = [],
    do({m_arena_team, Ver + 1, Period, TeamId, CombatCount, AwardList});
do({m_arena_team, Ver = 2, Period, TeamId, CombatCount, AwardList}) ->
    OldData = [],
    do({m_arena_team, Ver + 1, Period, TeamId, CombatCount, AwardList, OldData});
do({m_arena_team, Ver = 3, Period, TeamId, CombatCount, AwardList, OldData}) ->
    PointInfo = [],
    do({m_arena_team, Ver + 1, Period, TeamId, CombatCount, AwardList, OldData, PointInfo});
do(Data = #m_arena_team{ver = ?M_ARENA_TEAM_VER}) ->
    {ok, Data};
do(Data) ->
    ?ERR("组队竞技场数据版本转换未知旧数据:~w", [Data]),
    {ok, Data}.