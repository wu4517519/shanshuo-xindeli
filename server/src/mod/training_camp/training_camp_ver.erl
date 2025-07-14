%%----------------------------------------------------
%%  新手训练营数据转换
%%
%% @author linguohui
%%----------------------------------------------------
-module(training_camp_ver).
-export([
    do/1
]).
-include("common.hrl").
-include("role.hrl").
-include("training_camp.hrl").

do({m_training_camp, Ver = 1, FinishId, FirstId}) ->
    FormationId = [],
    do({m_training_camp, Ver + 1, FinishId, FirstId, FormationId});
do(Data = #m_training_camp{ver = ?TRAINING_CAMP_VER}) ->
    {ok, Data};
do(MStar) ->
    ?ERR("未知的旧数据:~w", [MStar]),
    {ok, MStar}.
