%%----------------------------------------------------
%% 奇遇冒险版本转换
%%
%% @author linguohui
%%----------------------------------------------------
-module(encounter_ver).
-export([
    do/1
]).
-include("common.hrl").
-include("role.hrl").
-include("encounter.hrl").

%%版本转换
do({m_encounter, Ver = 1, Id, Page, UpdateTime, LastId, HadList, MustId, MaxPower}) ->
    Choice = 0,
    do({m_encounter, Ver + 1, Id, Page, UpdateTime, LastId, HadList, MustId, MaxPower, Choice});
do(Data = #m_encounter{ver = ?ENCOUNTER_VER}) ->
    {ok, Data};
do(Data) ->
    ?ERR("奇遇冒险数据版本转换未知旧数据"),
    {ok, Data}.