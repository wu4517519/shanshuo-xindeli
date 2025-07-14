%%%-------------------------------------------------------------------
%%% @author liufenglin(240039421@qq.com)
%%% @copyright (C) 2018
%%% @doc
%%%
%%% @end
%%% Created : 19. 六月 2018 10:13
%%%-------------------------------------------------------------------
-module(exchange_lib).
-include("common.hrl").
-include("role.hrl").
-include("var.hrl").

%% API
-export([
    get_val/2
    ,set_val/3
    ,set_one_week/3
    ,get_tmp_week/2
    ,set_one_month/3
    ,get_tmp_month/2
    ,set_tmp_other/3
    ,get_tmp_other/2
]).

%% @doc 获取0点清变量列表
get_val(Role) ->
    case var:get_var(Role, day, ?var_day_exchange, 0) of
        List when is_list(List) -> List;
        _ -> []
    end.

%% @doc 获取单个兑换商品兑换数量
-spec get_val(#role{}, pos_integer()) -> pos_integer().
get_val(Role=#role{}, EId) ->
    List = get_val(Role),
    get_val(List, EId);
get_val(List, EId) when is_list(List) ->
    case lists:keyfind(EId, 1, List) of
        {_, XNum} -> XNum;
        _ -> 0
    end.

%% @doc 设置0点清变量列表
set_val(Role, List) ->
    var:set_var(Role, day, ?var_day_exchange, List).
%% @doc 设置单个兑换商品每日数量
-spec set_val(#role{}, pos_integer(), pos_integer()) -> #role{}.
set_val(Role, EId, Val) ->
    List = get_val(Role),
    List2 = lists:keystore(EId, 1, List, {EId, Val}),
    set_val(Role, List2).

%% 设置周购买数量
set_tmp_week(Role, List) ->
    var:set_var(Role, week, ?var_week_exchange, List).
%% @doc 设置单个兑换商品每周数量
-spec set_one_week(#role{}, pos_integer(), pos_integer()) -> #role{}.
set_one_week(Role, EId, Val) ->
    List = get_tmp_week(Role),
    List2 = lists:keystore(EId, 1, List, {EId, Val}),
    set_tmp_week(Role, List2).

%% 周商店 临时变量
get_tmp_week(Role) ->
    case var:get_var(Role, week, ?var_week_exchange, 0) of
        List when is_list(List) -> List;
        _ -> []
    end.
%% 获取周购买数量
-spec get_tmp_week(#role{}, pos_integer()) -> pos_integer().
get_tmp_week(Role=#role{}, EId) ->
    List = get_tmp_week(Role),
    get_tmp_week(List, EId);
get_tmp_week(List, EId) when is_list(List)->
    list_util:keyfind(EId, List, 0).

%% 设置月购买数量
set_tmp_month(Role, List) ->
    var:set_var(Role, month, ?var_month_exchange, List).
%% @doc 设置单个兑换商品每月数量
-spec set_one_month(#role{}, pos_integer(), pos_integer()) -> #role{}.
set_one_month(Role, EId, Val) ->
    List = get_tmp_month(Role),
    List2 = lists:keystore(EId, 1, List, {EId, Val}),
    set_tmp_month(Role, List2).

%% 月商店 临时变量
get_tmp_month(Role) ->
    case var:get_var(Role, month, ?var_month_exchange, 0) of
        List when is_list(List) -> List;
        _ -> []
    end.
%% 获取月购买数量
-spec get_tmp_month(#role{}, pos_integer()) -> pos_integer().
get_tmp_month(Role=#role{}, EId) ->
    List = get_tmp_month(Role),
    get_tmp_month(List, EId);
get_tmp_month(List, EId) when is_list(List)->
    list_util:keyfind(EId, List, 0).

%% 获取玩家购买数量
get_tmp_other(Role) ->
    var:get_var(Role, other, ?var_exchange, []).
%% 获取单个物品玩家购买数量
-spec get_tmp_other(#role{}, pos_integer()) -> pos_integer().
get_tmp_other(Role=#role{}, EId) ->
    List = var:get_var(Role, other, ?var_exchange, []),
    list_util:keyfind(EId, List, 0);
get_tmp_other(List, EId) when is_list(List)->
    list_util:keyfind(EId, List, 0).
%% 设置玩家购买数量
set_tmp_other(Role, List) ->
    var:set_var(Role, other, ?var_exchange, List).
%% @doc 设置单个兑换商品玩家永久数量
-spec set_tmp_other(#role{}, pos_integer(), pos_integer()) -> #role{}.
set_tmp_other(Role, EId, Val) ->
    List = get_tmp_other(Role),
    List2 = lists:keystore(EId, 1, List, {EId, Val}),
    set_tmp_other(Role, List2).
