%%%-------------------------------------------------------------------
%  副本版本转换
%% @author yzq<741287960@qq.com>
%%%-------------------------------------------------------------------
-module(element_temple_ver).
-export([
         do/1
         ]).

-include("common.hrl").
-include("element_temple.hrl").

do({m_element_temple, Ver = 1, CombatNum, BuyNum, RefreshNumTime, EndTime, CombatList}) ->
    MElementTemple = {m_element_temple, Ver + 1, CombatNum, BuyNum, RefreshNumTime, EndTime, CombatList, 0, 0},
    do(MElementTemple);
do(MElementTemple = #m_element_temple{ver = ?M_ELEMENT_TEMPLE_VER}) ->
    {ok, MElementTemple};
do(MElementTemple) ->
    ?ERR("未知的旧数据:~w", [MElementTemple]),
    {false, ?T("元素神殿数据转换失败")}.
