%%----------------------------------------------------
%% 格子表格管理
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(home_table).
-export([
    init/0
    ,lock_tile/4
    ,find_first_can_lock_tile/3
    ,rand_can_lock_tile/3
]).
-include("common.hrl").
-include("role.hrl").
-include("home.hrl").

%% @doc 初始化处理
-spec init() -> ok.
init() ->
    init_tile_y(map_data_walkable:get(?home_map), 1).
init_tile_y([], _Y) ->
    ok;
init_tile_y([Xl | T], Y) ->
    init_tile_x(Xl, 1, Y),
    init_tile_y(T, Y + 1).
init_tile_x([], _X, _Y) ->
    ok;
init_tile_x([Type | T], X, Y) ->
    case Type of 
        ?home_tile_type_land ->
            ets:insert(home_tile_land, {home_tile:tileIndex({X, Y})});
        ?home_tile_type_l_wall ->
            ets:insert(home_tile_l_wall, {home_tile:tileIndex({X, Y})});
        ?home_tile_type_r_wall ->
            ets:insert(home_tile_r_wall, {home_tile:tileIndex({X, Y})});
        _ -> skip 
    end,
    init_tile_x(T, X + 1, Y).

tile_tab(?home_tile_type_l_wall) -> home_tile_l_wall;
tile_tab(?home_tile_type_r_wall) -> home_tile_r_wall;
tile_tab(_) -> home_tile_land.

%% @doc 格子锁定
-spec lock_tile(pos_integer(), pos_integer(), list(), #{}) -> true | #{}.
lock_tile(_TileType, _Index, [], LockMap) ->
    LockMap;
lock_tile(TileType, Index, [{X,Y} | T], LockMap) ->
    NextIndex = home_tile:index_offset(Index, {X, Y}),
    case maps:get(NextIndex, LockMap, undefined) of 
        undefined ->
            case ets:member(tile_tab(TileType), NextIndex) of
                true ->
                    lock_tile(TileType, Index, T, maps:put(NextIndex, 1, LockMap));
                _ ->
                    false 
            end;
        _ ->
            false 
    end.

%% @doc 指定第一个可使用格子索引
-spec find_first_can_lock_tile(pos_integer(), list(), #{}) -> false | {ok, pos_integer(), #{}}.
find_first_can_lock_tile(TileType, Tiles, LockMap) ->
    IndexList = ets:tab2list(tile_tab(TileType)),
    do_find_can_lock_tile(IndexList, TileType, Tiles, LockMap).
do_find_can_lock_tile([], _TileType, _Tiles, _LockMap) ->
    false;
do_find_can_lock_tile([{Index} | T], TileType, Tiles, LockMap) ->
    case lock_tile(TileType, Index, Tiles, LockMap) of 
        false ->
            do_find_can_lock_tile(T, TileType, Tiles, LockMap);
        NewLockMap ->
            {ok, Index, NewLockMap}
    end.

%% @doc 随机定位一个可用格子
-spec rand_can_lock_tile(pos_integer(), list(),  #{}) -> false | {ok, pos_integer(), #{}}.
rand_can_lock_tile(TileType, Tiles, LockMap) ->
    IndexList = ets:tab2list(tile_tab(TileType)),
    IndexList1 = [Index || Index <- IndexList, maps:get(Index, LockMap, undefined) =:= undefined],
    IndexList2 = util:shuffle(IndexList1),
    do_find_can_lock_tile(IndexList2, TileType, Tiles, LockMap).
