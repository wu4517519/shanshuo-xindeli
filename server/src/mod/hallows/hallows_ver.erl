%%----------------------------------------------------
%% 圣器数据转换
%%
%% @author yzq
%%----------------------------------------------------
-module(hallows_ver).
-export([
    do/1
]).
-include("common.hrl").
-include("role.hrl").
-include("hallows.hrl").
-include("item.hrl").

do({m_hallows, Ver = 1, HallowsList, AllLv, AttrList}) ->
    QuestList = [],
    do({m_hallows, Ver + 1, HallowsList, AllLv, AttrList, QuestList});
do({m_hallows, Ver = 2, HallowsList, AllLv, AttrList, QuestList}) ->
    do({m_hallows, Ver + 1, HallowsList, AllLv, AttrList, QuestList, [], []});
do(MHallows = #m_hallows{hallows_list = List}) ->
    NList2 = [do_hallows_ver(HallowsT) || HallowsT <- List],
    {ok, MHallows#m_hallows{hallows_list = NList2}};
do(MHallows) ->
    ?ERR("未知的旧数据:~w", [MHallows]),
    {ok, MHallows}.

do_hallows_ver({hallows, Ver = 1, Id, Step, Lucky, LuckyEndTime, Power, BaseAttr, AddAttr, Eqm, Skill, Seal, Reward}) ->
    do_hallows_ver({hallows, Ver + 1, Id, Step, Lucky, LuckyEndTime, Power, BaseAttr, AddAttr, Eqm, Skill, Seal, Reward, 0});
do_hallows_ver({hallows, Ver = 2, Id, Step, Lucky, LuckyEndTime, Power, BaseAttr, AddAttr, Eqm, Skill, Seal, Reward, RebirthLoss, IsNotice}) ->
    do_hallows_ver({hallows, Ver + 1, Id, Step, Lucky, LuckyEndTime, Power, BaseAttr, AddAttr, Eqm, Skill, Seal, Reward, RebirthLoss, IsNotice, 0});
do_hallows_ver({hallows, Ver = 3, Id, Step, Lucky, LuckyEndTime, Power, BaseAttr, AddAttr, Eqm, Skill, Seal, Reward, RebirthLoss, IsNotice, LookId}) ->
    do_hallows_ver({hallows, Ver + 1, Id, Step, Lucky, LuckyEndTime, Power, BaseAttr, AddAttr, Eqm, Skill, Seal, Reward, RebirthLoss, IsNotice, LookId, 0});
do_hallows_ver(Hallows = #hallows{ver = ?HALLOWS_VER}) ->
    Hallows;
do_hallows_ver(Hallows) ->
    ?ERR("错误的圣器数据:~w", [Hallows]),
    Hallows.
