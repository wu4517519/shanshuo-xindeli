%%----------------------------------------------------
%% 精灵版本处理
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(sprite_ver).
-export([
    do/1
    ,do_tree/1
]).
-include("common.hrl").
-include("role.hrl").
-include("sprite.hrl").

do({m_sprite_hatch, Ver = 1, List, DayBuyEgg, DayBuyEggItem}) ->
    DayPrivilegeMail = ?false,
    do({m_sprite_hatch, Ver + 1, List, DayBuyEgg, DayBuyEggItem, DayPrivilegeMail});
do({m_sprite_hatch, Ver = 2, List, _DayBuyEgg, _DayBuyEggItem, DayPrivilegeMail}) ->
    DayBuyList = [],
    do({m_sprite_hatch, Ver + 1, List, DayPrivilegeMail, DayBuyList});
do({m_sprite_hatch, Ver = 3, List, DayPrivilegeMail, DayBuyList}) ->
    HandBook = [],
    do({m_sprite_hatch, Ver + 1, List, DayPrivilegeMail, DayBuyList, HandBook});
do({m_sprite_hatch, Ver = 4, List, DayPrivilegeMail, DayBuyList, HandBook}) ->
    BaodiInfo = [],
    do({m_sprite_hatch, Ver + 1, List, DayPrivilegeMail, DayBuyList, HandBook, BaodiInfo});
do(MS = #m_sprite_hatch{ver = ?m_sprite_hatch_ver, list = List}) ->
    NewList = [do_sprite_hatch_ver(Data) || Data<- List],
    {ok, MS#m_sprite_hatch{list = NewList}};
do(MS) ->
    ?ERR("未知的旧数据:~w", [MS]),
    {false, ?T("精灵孵化版本转换失败")}.

do_tree({m_sprite_tree, Ver = 1, Lev, BreakLev, AllAttr, Sorites}) ->
    Power = 0,
    MaxPower = 0,
    do_tree({m_sprite_tree, Ver + 1, Lev, BreakLev, AllAttr, Sorites, Power, MaxPower});
do_tree({m_sprite_tree, Ver = 2, Lev, BreakLev, AllAttr, Sorites, Power, MaxPower}) ->
    FormationList = sprite_formation:init_formation_list(Sorites),
    PlanList = sprite_formation:init_plan_list(),
    do_tree({m_sprite_tree, Ver + 1, Lev, BreakLev, AllAttr, Sorites, Power, MaxPower, FormationList, PlanList});
do_tree(MS = #m_sprite_tree{ver = ?m_sprite_tree_ver}) ->
    {ok, MS};
do_tree(MS) ->
    ?ERR("未知的旧数据:~w", [MS]),
    {false, ?T("精灵古树版本转换失败")}.

do_sprite_hatch_ver({sprite_hatch, Ver = 1, Id, IsOpen, Lev, DoId, NeedPoint, DoPoint, State, EndTime}) ->
    AllEndTime = 0,
    do_sprite_hatch_ver({sprite_hatch, Ver + 1, Id, IsOpen, Lev, DoId, NeedPoint, DoPoint, State, EndTime, AllEndTime});
do_sprite_hatch_ver(Data = #sprite_hatch{ver = ?sprite_hatch_ver}) ->
    Data;
do_sprite_hatch_ver(Data) ->
    ?ERR("未知的旧数据:~w", [Data]),
    Data.