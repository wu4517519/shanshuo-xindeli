%%----------------------------------------------------
%% 运营活动_女神试炼版本转换
%%
%% @author linguohui
%%----------------------------------------------------
-module(holiday_valentine_boss_ver).
-export([
    do/1
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday_valentine_boss.hrl").

%%版本转换
do(Data = #m_holiday_valentine_boss{ver = ?M_HOLIDAY_VALENTINE_BOSS_VER}) ->
    {ok, Data};
do(Data) ->
    ?ERR("运营活动_女神试炼数据版本转换未知旧数据"),
    {ok, Data}.



