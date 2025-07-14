%%----------------------------------------------------
% 物品接口
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(item_lib).
-export([
    merge/2
    ,to_cli_items/1
    ,to_cli_items2/1
    ,to_cli_items3/1
    ,calc_need_pos/1
    ,ratio_items/2
]).
-include("common.hrl").
-include("role.hrl").
-include("item.hrl").

%% @doc 合并物品
-spec merge(list(), list()) -> list().
merge([], L) ->
    L;
merge([{Bid,Num} | T], L) ->
    case [{B,N}||{B,N} <- L, B =:= Bid] of 
        [I = {Bid,N} | _] ->
            merge(T, [{Bid,N+Num} | (L -- [I])]);
        _ ->
            merge(T, [{Bid,Num} | L])
    end;
merge([{Bid,Bind,Num} | T], L) ->
    case [{B,D,N}||{B,D,N} <- L, B =:= Bid, D =:= Bind] of 
        [I = {Bid,Bind,N} | _] ->
            merge(T, [{Bid,Bind,N+Num} | (L -- [I])]);
        _ ->
            merge(T, [{Bid,Bind,Num} | L])
    end.

%% @doc 转换成客户端格式
-spec to_cli_items(list()) -> list().
to_cli_items(List) ->
    do_to_cli_items(List, []).
do_to_cli_items([], L) ->
    L;
do_to_cli_items([{Bid, Val} | T], L) ->
    do_to_cli_items(T, [{Bid, 1, Val} | L]);
do_to_cli_items([{Bid, Bind, Val} | T], L) ->
    do_to_cli_items(T, [{Bid, Bind, Val} | L]);
do_to_cli_items([_ | T], L) ->
    do_to_cli_items(T, L).

%% @doc 转换成客户端格式
-spec to_cli_items2(list()) -> list().
to_cli_items2(List) ->
    do_to_cli_items2(List, []).
do_to_cli_items2([], L) ->
    L;
do_to_cli_items2([{Bid, Val} | T], L) ->
    do_to_cli_items2(T, [{Bid, Val} | L]);
do_to_cli_items2([{Bid, _Bind, Val} | T], L) ->
    do_to_cli_items2(T, [{Bid, Val} | L]);
do_to_cli_items2([_ | T], L) ->
    do_to_cli_items2(T, L).

%% @doc 转换成客户端格式 (处理属性字段转换)
-spec to_cli_items3(list()) -> list().
to_cli_items3(Items) when is_list(Items) ->
    [to_cli_items3(I)||I<-Items];
to_cli_items3(I = #item{main_attr = MainAttr, attr = Attr, extra_attr = ExtraAttr, holy_eqm_attr = HolyEqmAttr}) ->
    CliMainAttr = [{attr_data:atom_to_int(AttrType), Val} || {AttrType, Val} <- MainAttr],
    CliAttr = [{attr_data:atom_to_int(AttrType), util:uceil(Val*1000)} || {AttrType, Val} <- Attr],
    CliExtraAttr = [{attr_data:atom_to_int(AttrType), util:uceil(Val*1000)} || {AttrType, Val} <- ExtraAttr],
    CliHolyEqmAttr = [{Pos, attr_data:atom_to_int(AttrType), util:uceil(Val)} || {Pos, AttrType, Val} <- HolyEqmAttr],
    I#item{main_attr = CliMainAttr, attr = CliAttr, extra_attr = CliExtraAttr, holy_eqm_attr = CliHolyEqmAttr};
to_cli_items3(I) ->
    I.

%% @doc 计算需要格子数量
-spec calc_need_pos(tuple() | list()) -> non_neg_integer().
calc_need_pos(Items) when is_list(Items) ->
    lists:sum([calc_need_pos(I) || I <- Items]);
calc_need_pos({Bid,_,Num}) ->
    calc_need_pos({Bid,Num});
calc_need_pos({Bid,_Num}) when ?item_is_assets(Bid) -> 0;
calc_need_pos({Bid,Num}) ->
    case item_data:get(Bid) of
        #item_base{overlap = Overlap} -> util:ceil(Num / Overlap);
        _ -> Num 
    end.

%% @doc 奖励比例(千分比)
-spec ratio_items(list(), Ratio::non_neg_integer()) -> list().
ratio_items(Items, Ratio) ->
    Items1 = [{Bid, util:ceil(Val * Ratio / 1000)} || {Bid, Val} <- Items],
    [{Bid, Val} || {Bid, Val} <- Items1, Val > 0].

