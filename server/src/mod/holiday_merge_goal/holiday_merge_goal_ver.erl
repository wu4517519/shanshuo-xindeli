%%----------------------------------------------------
%% 合服目标版本转换
%%
%% @author linguohui
%%----------------------------------------------------
-module(holiday_merge_goal_ver).
-export([
    do/1
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday_merge_goal.hrl").

%%版本转换
do(Data = #m_merge_goal{ver = ?MERGE_GOAL_VER}) ->
    {ok, Data};
do(Data) ->
    ?ERR("合服目标数据版本转换未知旧数据"),
    {ok, Data}.