%%----------------------------------------------------
% maps数据结构应用扩展
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(maps_util).
-export([
    sort/2
    ,keyfind/3
    ,keyfind/4
    ,keydelete/3
    ,rand/2
]).
-include("common.hrl").


%% @doc 新的数据结构#{}排序处理
-spec sort([any()], [#{}]) -> [#{}].
sort([], List) ->
    lists:reverse(List);
sort([{asc, H} | T], List) -> %% 升序
    Fun = fun(M1, M2) -> maps:get(H, M1) > maps:get(H, M2) end,
    NewList = lists:sort(Fun, List),
    sort(T, NewList);
sort([H | T], List) ->
    Fun = fun(M1, M2) -> maps:get(H, M1) =< maps:get(H, M2) end,
    NewList = lists:sort(Fun, List),
    sort(T, NewList).

%% @doc 新数据结构#{}列表中查找
-spec keyfind([#{}], Key::any(), Val::any()) -> false | {ok, #{}}.
keyfind([], _Key, _Val) ->
    false;
keyfind([Map | T], Key, Val) ->
    case maps:get(Key, Map) of 
        Val -> {ok, Map};
        _ -> keyfind(T, Key, Val)
    end.

%% @doc 新数据结构#{}列表中查找 查找不到返回默认值
-spec keyfind([#{}], Key::any(), Val::any(), DefItem::#{}) -> #{}.
keyfind(MapList, Key, Val, DefItem) ->
    case keyfind(MapList, Key, Val) of 
        {ok, Map} -> Map;
        _ -> DefItem 
    end.

%% @doc 新数据结构#{}列表中查找
-spec keydelete([#{}], Key::any(), Val::any()) -> [#{}].
keydelete(L, Key, Val) ->
    [M || M <- L, maps:get(Key, M) =/= Val].

%% @doc 从一个list中按各项权重值随机取出一项 每项为新数据结构#{}
-spec rand(List::[tuple()], Pos::pos_integer()) -> undefined | tuple().
rand([], _Key) -> undefined;
rand([I], _Key) -> I;
rand(List, Key) ->
    Sum = lists:sum([maps:get(Key, Map) || Map <- List]),
    RandVal = util:rand(1, Sum),
    get_rand(List, Key, RandVal).
get_rand([H | T], Key, RandVal) ->
    Rand = maps:get(Key, H),
    case RandVal =< Rand of
        true -> H;
        false -> get_rand(T, Key, RandVal - Rand)
    end.
