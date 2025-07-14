%%----------------------------------------------------
%% 无尽试炼版本转换
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(endless_ver).
-export([
    do/1
]).
-include("common.hrl").
-include("role.hrl").
-include("endless.hrl").

do({m_endless, Ver = 1, Rid, MaxId, ExtReward, DayBegin, DayPass, DayReward, Employ, Appoint}) ->
    Type = 0,
    SelectType = endless:get_type(),
    NewEndLessList = endless:get_new_end_less(SelectType, []),
    Ext = [],
    Flag = ?false,
    do({m_endless, Ver + 1, Rid, MaxId, ExtReward, DayBegin, DayPass, DayReward, Employ, Appoint, Type, SelectType, NewEndLessList, Ext, Flag});
do(MStar = #m_endless{employ = Employ, new_endless_list = NewEndLessList}) ->
    NList2 = [do_employ_ver(T) || T <- Employ],
    NewEndLessList1 = [do_new_endless_ver(EndLess) || EndLess <- NewEndLessList],
    {ok, MStar#m_endless{employ = NList2, new_endless_list = NewEndLessList1}};
do(MStar) ->
    ?ERR("未知的旧数据:~w", [MStar]),
    {ok, MStar}.

do_new_endless_ver(Data = #new_endless{ver = ?NEW_ENDLESS_VER}) ->
    Data;
do_new_endless_ver(Data) ->
    ?ERR("未知的旧数据:~w", [Data]),
    Data.

do_employ_ver({{{Rid,SrvId}, Id}, Name, Bid, PLev, Star, Temp, BreakLev, Power, Ext}) ->
    {{{Rid,SrvId}, Id}, Name, Bid, PLev, Star, Temp, BreakLev, Power, Ext};
do_employ_ver({{{Rid,SrvId}, Id}, Name, Bid, PLev, Star, Temp, BreakLev, Power}) ->
    {{{Rid,SrvId}, Id}, Name, Bid, PLev, Star, Temp, BreakLev, Power, []}.