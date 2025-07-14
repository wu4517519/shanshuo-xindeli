%%----------------------------------------------------
%% 共鸣水晶兼容
%%
%% @author
%%----------------------------------------------------
-module(resonate_ver).
-export([
    do/1
]).
-include("common.hrl").
-include("role.hrl").
-include("resonate.hrl").

%% @doc 共鸣水晶版本处理
do({m_resonate, Ver = 1, Lev, List, AllAttr}) ->
    CystalLev = 1,
    ItemCount = 0,
    GoldCount = 0,
    ResList = [{1,0,0}],
    Ext = [],
    do({m_resonate, Ver + 1, Lev, List, AllAttr, CystalLev, ItemCount, GoldCount, ResList, Ext});
do(MResonate = #m_resonate{ver = ?m_resonate_ver}) ->
    {ok, MResonate};
do(MResonate) ->
    ?ERR("未知的旧数据:~w", [MResonate]),
    {ok, MResonate}.
