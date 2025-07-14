%%----------------------------------------------------
% 家园 45度交错坐标处理
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(home_tile).
-export([
    tile_max/1
    ,indexTile/1
    ,tileIndex/1
    ,indexPixel/2
    ,to_pixel/2
    ,to_pixel_left/2
    ,to_pixel_right/2
    ,to_pixel_top/2
    ,to_pixel_bottom/2
    ,to_tile/1
    ,tile_offset/3
    ,tiles_offset/2
    ,index_offset/2
    ,get_offset/2
    ,tile_distance/2
    ,index_distance/2
    ,index_pixel_distance/3
    ,tile_range_pixel/4
    ,tile_range/3
    ,rhomb_tiles/2
    ,rhomb_indexs/2
    ,rect_tiles/3
    ,screen_points/1
    ,line_in_rect/3
]).
-include("common.hrl").
-include("home.hrl").
-include("map.hrl").
-define(W_INDEX, 1000).
-define(TILE_W, 30).           %% 格子大小
-define(TILE_H, 15).           %% 格子高度
-define(SCREEN_HALF_W, 4).     %% 半屏X格子数
-define(SCREEN_HALF_H, 8).     %% 半屏Y格子数

-type tile_type() :: ?home_tile_type_land | ?home_tile_type_l_wall | ?home_tile_type_r_wall.

%% @doc 指定世界最大格子
-spec tile_max(Bid::pos_integer()) -> tuple().
tile_max(Bid) ->
    #map_data{width = W, height = H, grid_x = X, grid_y = Y} = map_data:get(Bid),
    {W div (X*2) + 1, H div Y + 1}.

%% @doc 索引转格子坐标
-spec indexTile(pos_integer()) -> {pos_integer(), pos_integer()}.
indexTile(Index) ->
    {Index div ?W_INDEX, Index rem ?W_INDEX}.

%% @doc 格子坐标转索引
-spec tileIndex({pos_integer(), pos_integer()}) -> pos_integer().
tileIndex({X, Y}) ->
    X * ?W_INDEX + Y.

%% @doc 索引转像素
-spec indexPixel(tile_type(), Index::pos_integer()) -> {pos_integer(), pos_integer()}.
indexPixel(TileType, Index) ->
    to_pixel(TileType, indexTile(Index)).

%% @doc 格子转中点像素
-spec to_pixel(tile_type(), {X::pos_integer(), Y::pos_integer()}) -> {Px::pos_integer(), Py::pos_integer()}.
to_pixel(?home_tile_type_l_wall, {X, Y}) ->
    {round((X-1+Y rem 2/2)*?TILE_W*2 + ?TILE_W * 0.5), round((Y-1) * ?TILE_H + ?TILE_H * 0.5)};
to_pixel(?home_tile_type_r_wall, {X, Y}) ->
    {round((X-1+Y rem 2/2)*?TILE_W*2 + ?TILE_W * 0.5), round((Y-1) * ?TILE_H - ?TILE_H * 0.5)};
to_pixel(_, {X, Y}) ->
    {round((X-1+Y rem 2/2)*?TILE_W*2), (Y-1) * ?TILE_H}.

%% @doc 格子转左顶点像素
-spec to_pixel_left(tile_type(), {X::pos_integer(), Y::pos_integer()}) -> {Px::pos_integer(), Py::pos_integer()}.
to_pixel_left(?home_tile_type_l_wall, {X, Y}) ->
    {round((X-1+Y rem 2/2)*?TILE_W*2), Y * ?TILE_H};
to_pixel_left(?home_tile_type_r_wall, {X, Y}) ->
    {round((X-1+Y rem 2/2)*?TILE_W*2), Y * ?TILE_H};
to_pixel_left(_, {X, Y}) ->
    {round((X-1.5+Y rem 2/2)*?TILE_W*2), (Y-1) * ?TILE_H}.

%% @doc 格子转右顶点像素
-spec to_pixel_right(tile_type(), {X::pos_integer(), Y::pos_integer()}) -> {Px::pos_integer(), Py::pos_integer()}.
to_pixel_right(?home_tile_type_l_wall, {X, Y}) ->
    {round((X-0.5+Y rem 2/2)*?TILE_W*2), (Y-1) * ?TILE_H};
to_pixel_right(?home_tile_type_r_wall, {X, Y}) ->
    {round((X-0.5+Y rem 2/2)*?TILE_W*2), (Y-3) * ?TILE_H};
to_pixel_right(_, {X, Y}) ->
    {round((X-0.5+Y rem 2/2)*?TILE_W*2), (Y-1) * ?TILE_H}.

%% @doc 格子转上顶点像素
-spec to_pixel_top(tile_type(), {X::pos_integer(), Y::pos_integer()}) -> {Px::pos_integer(), Py::pos_integer()}.
to_pixel_top(?home_tile_type_l_wall, {X, Y}) ->
    {round((X-1+Y rem 2/2)*?TILE_W*2 + ?TILE_W), Y * ?TILE_H + ?TILE_H};
to_pixel_top(?home_tile_type_r_wall, {X, Y}) ->
    {round((X-0.5+Y rem 2/2)*?TILE_W*2), (Y-1) * ?TILE_H};
to_pixel_top(_, {X, Y}) ->
    {round((X-1+Y rem 2/2)*?TILE_W*2), Y * ?TILE_H}.

%% @doc 格子转下顶点像素
-spec to_pixel_bottom(tile_type(), {X::pos_integer(), Y::pos_integer()}) -> {Px::pos_integer(), Py::pos_integer()}.
to_pixel_bottom(?home_tile_type_l_wall, {X, Y}) ->
    {round((X-1+Y rem 2/2)*?TILE_W*2), (Y-2) * ?TILE_H};
to_pixel_bottom(?home_tile_type_r_wall, {X, Y}) ->
    {round((X-1+Y rem 2/2)*?TILE_W*2), (Y-2) * ?TILE_H};
to_pixel_bottom(_, {X, Y}) ->
    {round((X-1+Y rem 2/2)*?TILE_W*2), (Y-2) * ?TILE_H}.

%% @doc 任意像素转格子
-spec to_tile({X::pos_integer(), Y::pos_integer()}) -> {Px::pos_integer(), Py::pos_integer()}.
to_tile({X, Y}) ->
    Tx0 = util:ceil(X / ?TILE_W),
    Ty0 = util:ceil(Y / ?TILE_H),
    Tx1 = util:ceil((Tx0+(Ty0-1) rem 2)/2), 
    Tx2 = util:ceil((Tx0+Ty0 rem 2)/2), 
    Ty1 = Ty0,
    Ty2 = Ty0+1,
    {X1, Y1} = to_pixel(?home_tile_type_land, {Tx1, Ty1}),
    {X2, Y2} = to_pixel(?home_tile_type_land, {Tx2, Ty2}),
    case abs(X1-X) + abs(Y1-Y) < abs(X2-X) + abs(Y2-Y) of
        true -> {Tx1, Ty1};
        false -> {Tx2, Ty2}
    end.

%% @doc 格子偏移处理
-spec tile_offset({X::pos_integer(), Y::pos_integer()}, I::pos_integer(), J::pos_integer()) -> {Tx::pos_integer(), Ty::pos_integer()}.
tile_offset({X, Y}, 0, 0) -> {X, Y};
tile_offset({X, Y}, I, J) ->
    A = I - J,
    case A rem 2 of
        0 -> {X + util:floor(A / 2), Y + I + J};
        _ -> {X + util:floor(A / 2) + Y rem 2, Y + I + J}
    end.

%% @doc 批量格子偏移
-spec tiles_offset({X::pos_integer(), Y::pos_integer()}, list()) -> list().
tiles_offset({X, Y}, L) ->
    [tile_offset({X,Y}, I, J) || {I, J} <- L].

%% @doc 索引偏移处理
-spec index_offset(pos_integer(), tuple() | list()) -> pos_integer() | list().
index_offset(Index, {0, 0}) ->
    Index;
index_offset(Index, {X, Y}) ->
    {X1, Y1} = indexTile(Index),
    {X2, Y2} = tile_offset({X1, Y1}, X, Y),
    tileIndex({X2, Y2});
index_offset(_Index, []) -> [];
index_offset(Index, L) ->
    [index_offset(Index, {X, Y}) || {X, Y} <- L].

%% @doc 格子偏移值
-spec get_offset({X1::pos_integer(), Y1::pos_integer()}, {X2::pos_integer(), Y2::pos_integer()}) -> {X::pos_integer(), Y::pos_integer()}.
get_offset({X1, Y1}, {X1, Y1}) -> {0, 0};
get_offset({X1, Y1}, {X2, Y2}) ->
    X0 = X2 - X1,
    Y0 = Y2 - Y1,
    case Y0 rem 2 of 
        0 -> {util:ceil(X0 + Y0 / 2), util:floor(Y0 / 2) - X0};
        _ -> {util:ceil(X0 - Y1 rem 2 + Y0 / 2), util:floor(Y0 / 2) - X0}
    end.

%% @doc 格子距离
-spec tile_distance({X1::pos_integer(), Y1::pos_integer()}, {X2::pos_integer(), Y2::pos_integer()}) -> S::pos_integer().
tile_distance({X1, Y1}, {X1, Y1}) -> 0;
tile_distance({X1, Y1}, {X2, Y2}) ->
    {X0, Y0} = get_offset({X1, Y1}, {X2, Y2}),
    max(abs(X0), abs(Y0)).

%% @doc 格子索引距离
-spec index_distance(Index1::pos_integer(), Index2::pos_integer()) -> S::pos_integer().
index_distance(Index, Index) -> 0;
index_distance(Index1, Index2) ->
    tile_distance(indexTile(Index1), indexTile(Index2)).

%% @doc 格子索引象素距离
-spec index_pixel_distance(tile_type(), Index1::pos_integer(), Index2::pos_integer()) -> S::pos_integer().
index_pixel_distance(TileType, Index1, Index2) ->
    {Px1, Py1} = indexPixel(TileType, Index1),
    {Px2, Py2} = indexPixel(TileType, Index2),
    X = Px1 - Px2,
    Y = Py1 - Py2,
    round(math:sqrt(X * X + Y * Y)).

%% @doc 范围格子中心像素
-spec tile_range_pixel(tile_type(), {X::pos_integer(), Y::pos_integer()}, W::pos_integer(), H::pos_integer()) -> {Px::pos_integer(), Py::pos_integer()}.
tile_range_pixel(TileType, {X, Y}, 1, 1) ->
    to_pixel(TileType, {X, Y});
tile_range_pixel(TileType, {X, Y}, W0, H0) ->
    W = max(1, W0),
    H = max(1, H0),
    case {W rem 2, H rem 2} of 
        {0, 0} -> to_pixel_left(TileType, {X, Y});
        {1, 1} -> to_pixel(TileType, {X, Y});
        {0, 1} ->
            {X1, Y1} = to_pixel_left(TileType, {X, Y}),
            {X2, Y2} = to_pixel_bottom(TileType, {X, Y}),
            {round((X1+X2)/2), round((Y1+Y2)/2)};
        {1, 0} ->
            {X1, Y1} = to_pixel_right(TileType, {X, Y}),
            {X2, Y2} = to_pixel_bottom(TileType, {X, Y}),
            {round((X1+X2)/2), round((Y1+Y2)/2)} 
    end.

%% @doc 格子范围所有格子集
-spec tile_range({X::pos_integer(), Y::pos_integer()}, W::pos_integer(), H::pos_integer()) -> list().
tile_range({X, Y}, 1, 1) -> [{X, Y}];
tile_range({X, Y}, W0, H0) ->
    W = max(1, W0),
    H = max(1, H0),
    X1 = -W div 2,
    X2 = X1 + W - 1,
    Y1 = -H div 2,
    Y2 = Y1 + H - 1,
    Xl = lists:seq(X1, X2),
    Yl = lists:seq(Y1, Y2),
    [tile_offset({X, Y}, I,J) || J <- Yl, I <- Xl].

%% @doc 菱形格子集合
-spec rhomb_tiles({X::pos_integer(), Y::pos_integer()}, R::pos_integer()) -> list().
rhomb_tiles({X, Y}, R) ->
    L0 = lists:seq(-R, R),
    [tile_offset({X, Y}, I, J) || I <- L0, J <- L0].

%% @doc 菱形索引集合
-spec rhomb_indexs(Index::pos_integer(), R::pos_integer()) -> list().
rhomb_indexs(Index, R) ->
    L0 = lists:seq(-R, R),
    [index_offset(Index, {I, J}) || I <- L0, J <- L0].
    
%% @doc 格子范围所有格子集(方形)
-spec rect_tiles({X::pos_integer(), Y::pos_integer()}, W::pos_integer(), H::pos_integer()) -> list().
rect_tiles({X, Y}, 0, 0) -> [{X, Y}];
rect_tiles({X, Y}, W, H) ->
    [{X+I, Y+J} || I <- lists:seq(-W, W), J <- lists:seq(-H, H)].

%% @doc 获取屏幕4角顶点象素
-spec screen_points(pos_integer()) -> tuple().
screen_points(Index) ->
    {X, Y} = indexPixel(?home_tile_type_land, Index),
    PW = ?SCREEN_HALF_W * ?TILE_W * 2,
    PH = ?SCREEN_HALF_H * ?TILE_H,
    {{X-PW, Y-PH}, {X+PW, Y-PH}, {X+PW, Y+PH}, {X-PW, Y+PH}}.

%% @doc 判断线是否与多边形相交
-spec line_in_rect(pos_integer(), pos_integer(), tuple()) -> true | false.
line_in_rect(StartIndex, EndIndex, {{X1,Y1},{X2,Y2},{X3,Y3},{X4,Y4}}) ->
    {SX,SY} = indexPixel(?home_tile_type_land, StartIndex),
    {EX,EY} = indexPixel(?home_tile_type_land, EndIndex),
    point:check_rectangle({SX,SY}, {X1,Y1}, {X3,Y3}) 
    orelse point:seg_in_rect({SX,SY}, {EX, EY}, {X1, Y1}, {X2, Y2}) 
    orelse point:seg_in_rect({SX,SY}, {EX, EY}, {X2, Y2}, {X3, Y3}) 
    orelse point:seg_in_rect({SX,SY}, {EX, EY}, {X3, Y3}, {X4, Y4}) 
    orelse point:seg_in_rect({SX,SY}, {EX, EY}, {X1, Y1}, {X4, Y4}).
