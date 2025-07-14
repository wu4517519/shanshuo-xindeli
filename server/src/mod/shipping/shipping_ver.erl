%%----------------------------------------------------
%% 远航版本兼容
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(shipping_ver).
-export([
    do_ver/1
]).
-include("common.hrl").
-include("role.hrl").
-include("shipping.hrl").

%% @doc 远航版本处理
-spec do_ver(tuple()) -> {false, binary()} | {ok, #m_shipping{}}.
do_ver({m_shipping, Ver = 1, FreeTimes, CoinTimes, DayTimes, AllTimes, NextOrderId, FreeList, DoList}) ->
    ApearList = [],
    do_ver({m_shipping, Ver + 1, FreeTimes, CoinTimes, DayTimes, AllTimes, NextOrderId, FreeList, DoList, ApearList});
do_ver({m_shipping, Ver = 2, FreeTimes, CoinTimes, DayTimes, AllTimes, NextOrderId, FreeList, DoList, ApearList}) ->
    RandCounts = [],
    do_ver({m_shipping, Ver + 1, FreeTimes, CoinTimes, DayTimes, AllTimes, NextOrderId, FreeList, DoList, ApearList, RandCounts});
do_ver(MShipping = #m_shipping{ver = ?shipping_ver}) ->
    {ok, MShipping};
do_ver(_MShipping) ->
    ?ERR("远航版本转换失败:~w", [_MShipping]),
    {false, ?T("远航版本转换失败")}.