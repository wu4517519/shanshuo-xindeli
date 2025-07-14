%%----------------------------------------------------
%% 地图管理器
%% 
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(map_mgr).
-behaviour(gen_server).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-export([
        start_link/0
        ,pid/1
        ,pid/3
        ,info/1
        ,info/2
        ,path/4
        ,paths/4
        ,is_blocked/4
        ,is_base_blocked/3
        ,is_base_blocked_xy/3
        ,create/1
        ,get_map_tile/1
        ,get_map_size/1
        ,rand_point/2
        ,rand_base_point/2
        ,clean_ets/0
    ]
).
-include("common.hrl").
-include("map.hrl").
-record(state, {
        next_id = 100000    %% 下个动态地图ID，小于100000的为普通地图
    }
).

%% ----------------------------------------------------
%% 外部接口
%% ----------------------------------------------------

clean_ets() ->
    ?MODULE ! clean_ets.

%% @doc 启动
-spec start_link() -> {ok, pid()} | ignore | {error, term()}.
start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

%% @doc 动态创建地图
-spec create(pos_integer()) -> {ok, pid(), pos_integer()} | {error, term()}.
create(BaseId) ->
    NormalMap = map_data:ids(start),
    case lists:member(BaseId, NormalMap) of
        true -> {error, map_type_error};
        false ->
            case map_data:get(BaseId) of
                undefined -> {error, map_data_not_found};
                #map_data{condition = Cond, width = W, height = H, name = Name, max_pre_layer = MaxPreLayer} ->
                    Map = #map{srv_id = sys_env:get(server_id), base_id = BaseId, name = Name, condition = Cond, width = W, height = H, max_pre_layer = MaxPreLayer},
                    do_create(0, Map)
            end
    end.
do_create(N, Map) ->
    Id = gen_server:call(?MODULE, fetch_id),
    case catch map:start_link(Map#map{id = Id}) of
        {ok, MapPid} -> {ok, MapPid, Id};
        _Err when N < 3 ->
            do_create(N + 1, Map);
        _Err ->
            ?ERR("创建地图进程失败:~w", [_Err]),
            {error, map_create_error}
    end.

%% @doc 获取本服地图进程pid
-spec pid(MapId::pos_integer()) -> {ok, pid()} | {error, not_found}.
pid(MapId) ->
    case catch ets:lookup_element(map_info, MapId, #map.pid) of
        Pid when is_pid(Pid) -> {ok, Pid};
        _Err ->
            ?ERR("未发现地图进程[~w:~w]",[MapId, _Err]),
            {error, not_found}
    end.

%% @doc 获取跨节点地图进程pid
-spec pid(Platform::bitstring(), ZoneId::non_neg_integer(), MapId::pos_integer()) -> {ok, pid()} | {error, not_found} | {error, term()}.
pid(Platform, ZoneId, MapId) ->
    cluster_lib:call(game_lib:pz_to_srvid(Platform, ZoneId), map_mgr, pid, [MapId]).

%% @doc 获取本节点地图信息
-spec info(pos_integer()) -> {ok, #map{}} | {error, not_found}.
info(MapId) ->
    case catch ets:lookup(map_info, MapId) of
        [Map] -> {ok, Map};
        _ -> {error, not_found}
    end.

%% @doc 获取跨节点地图信息
-spec info(SrvId::bitstring(), MapId::pos_integer()) -> {ok, #map{}} | {error, term()}.
info(<<>>, MapId) ->
    cluster_lib:call(map_mgr, info, [MapId]);
info(SrvId, MapId) ->
    case sys_env:get(server_type) of
        center ->
            cluster_lib:call(map_mgr, info, [MapId]);
        _ ->
            cluster_lib:call(SrvId, map_mgr, info, [MapId])
    end.

%% @doc 判断指定地图的指定坐标否被阻挡
-spec is_blocked(MapId::pos_integer(), BaseId::pos_integer(), TileX::pos_integer(), TileY::pos_integer()) -> boolean().
is_blocked(_MapId, BaseId, TileX, TileY) ->
    case catch ets:lookup(map_info_walkable, {BaseId, TileX, TileY}) of
        [] -> true;
        [{_, _Type}] -> true;
        _ -> true
    end.

%% 是否指定地图阻挡区 (边缘及动态区视为阻挡)
-spec is_base_blocked(BaseId::pos_integer(), TileX::pos_integer(), TileY::pos_integer()) -> boolean().
is_base_blocked(BaseId, TileX, TileY) -> 
    case catch ets:lookup(map_base_walkable, {BaseId, TileX, TileY}) of 
        [_] -> false;
        _ -> true
    end.

%% 是否指定地图阻挡区 (边缘及动态区视为阻挡) (像素)
-spec is_base_blocked_xy(BaseId::pos_integer(), X::pos_integer(), Y::pos_integer()) -> boolean().
is_base_blocked_xy(BaseId, X, Y) -> 
    #map_data{grid_x = GridX, grid_y = GridY} = map_data:get(BaseId),
    is_base_blocked(BaseId, X div GridX, Y div GridY).

%% @doc 随机产生一个可行走坐标点
-spec rand_point(MapId::pos_integer(), #map_data{} | pos_integer()) -> {MapId::pos_integer(), X::pos_integer(), Y::pos_integer()}.
rand_point(0, 0) -> %% 所有开机启动地图
    MapId = util:rand_list(map_data:startup()),
    rand_point(MapId, MapId);
rand_point(map, MapList) -> %% 指定部分开机启动地图
    MapId = util:rand_list(MapList),
    rand_point(MapId, MapId);
rand_point(MapId, MapBaseId) when is_integer(MapBaseId) ->
    MapData = map_data:get(MapBaseId),
    rand_point(MapId, MapData);
rand_point(MapId, MapData = #map_data{bid = MapBaseId, grid_x = GridX, grid_y = GridY, width = W, height = H}) ->
    X = util:rand(30, W - 30), Y = util:rand(30, H - 30),
    case map_mgr:is_blocked(MapId, MapBaseId, X div GridX, Y div GridY) of 
         false -> {MapId, X, Y};
         _ -> rand_point(MapId, MapData)
     end.

%% 随机产生一个可行走坐标点 (不在边缘上也不会在动态区域内)
-spec rand_base_point(MapId::pos_integer(), MapBaseId::pos_integer()) -> {MapBaseId::pos_integer(), X::pos_integer(), Y::pos_integer()}.
rand_base_point(0, 0) -> %% 所有开机启动地图
    MapId = util:rand_list(map_data:ids(start)),
    rand_base_point(MapId, MapId);
rand_base_point(map, MapList) -> %% 指定部分开机启动地图
    MapId = util:rand_list(MapList),
    rand_base_point(MapId, MapId);
rand_base_point(MapId, MapBaseId) ->
    #map_data{grid_x = GridX, grid_y = GridY} = map_data:get(MapBaseId),
    Num = map_data_walkable:num(MapBaseId),
    N = util:rand(1, Num),
    case catch ets:lookup(map_base_walkable_n, {MapBaseId, N}) of 
        [{_, {Gx, Gy}}] ->
            {MapId, Gx * GridX + util:rand(1, GridX - 1), Gy * GridY + util:rand(1, GridY - 1)};
        _ when Num > 0 -> 
            rand_base_point(MapId, MapBaseId);
        _ -> 
            {MapId, 0, 0}
    end.

%% @doc 取得一个最接近终点的坐标, 如果一格也动不了则返回:blocked
-spec path(MapId::pos_integer(), BaseId::pos_integer(), Point1::{pos_integer(), pos_integer()}, Point2::{pos_integer(), pos_integer()}) -> blocked | {pos_integer(), pos_integer()}.
path(MapId, BaseId, {X1, Y1}, {X2, Y2}) ->
    {TileWidth, TileHeight} = get_map_tile(BaseId),
    Fx = X1 div TileWidth,
    Fy = Y1 div TileHeight,
    Tx = X2 div TileWidth,
    Ty = Y2 div TileHeight,
    case path(MapId, BaseId, {Fx, Fy}, {Fx, Fy}, {Tx, Ty}) of
        blocked -> blocked;
        {Tx, Ty} -> {X2, Y2};
        {X, Y} -> {X * TileWidth, Y * TileHeight}
    end.
path(MapId, BaseId, From, S = {X1, Y1}, D = {X2, Y2}) ->
    %% 计算下一个行进点
    X = if X1 < X2 -> X1 + 1; X1 > X2 -> X1 - 1; true -> X1 end,
    Y = if Y1 < Y2 -> Y1 + 1; Y1 > Y2 -> Y1 - 1; true -> Y1 end,
    %% 检查是否可到达
    case is_blocked(MapId, BaseId, X, Y) of
        %% 还在原点，说明一格也动不了
        true when S =:= From -> blocked;
        %% 无法再往前了，这就是距离最近的点
        true -> {X1, Y1};
        %% 已到达终点
        false when X =:= X2 andalso Y =:= Y2 -> {X, Y};
        %% 继续前行
        false -> path(MapId, BaseId, From, {X, Y}, D)
    end.

%% @doc 取得一个前往终点的最小移动间距的坐标列表, 如果一格也动不了则返回[]
-spec paths(pos_integer(), pos_integer(), tuple(), tuple()) -> blocked | list().
%% <div> 2点间阻挡、环形、梳形等复杂障碍的情况，不在服务端的寻路算法考虑内 </div>
paths(MapId, BaseId, {X1, Y1}, {X2, Y2}) ->
    {TileWidth, TileHeight} = get_map_tile(BaseId),
    Fx = X1 div TileWidth,
    Fy = Y1 div TileHeight,
    Tx = X2 div TileWidth,
    Ty = Y2 div TileHeight,
    case paths(MapId, BaseId, {Fx, Fy}, {Fx, Fy}, {Tx, Ty}, []) of
        {{Tx, Ty}, Path} ->
            %% 最后一个点用实际像素
            lists:reverse([{X2, Y2} | [{Xx * TileWidth, Yy * TileHeight} || {Xx, Yy} <- Path]]);
        {{Dx, Dy}, Path} ->
            lists:reverse([{Xx * TileWidth, Yy * TileHeight} || {Xx, Yy} <- [{Dx, Dy} | Path]]);
        blocked -> blocked
    end.
paths(MapId, BaseId, From, S = {X1, Y1}, D = {X2, Y2}, Path) ->
    %% 计算下一个行进点
    X = if X1 < X2 -> X1 + 1; X1 > X2 -> X1 - 1; true -> X1 end,
    Y = if Y1 < Y2 -> Y1 + 1; Y1 > Y2 -> Y1 - 1; true -> Y1 end,
    %% 检查是否可到达
    case is_blocked(MapId, BaseId, X, Y) of
        %% 还在原点，说明一格也动不了
        true when S =:= From -> blocked;
        %% 无法再往前了，这就是距离最近的点
        true ->
            {{X1, Y1}, Path};
        %% 已到达终点
        false when X =:= X2 andalso Y =:= Y2 ->
            {{X, Y}, Path};
        %% 继续前行
        false ->
            paths(MapId, BaseId, From, {X, Y}, D, [{X, Y} | Path])
    end.

%% ----------------------------------------------------
%% 内部处理
%% ----------------------------------------------------

init([]) ->
    ?INFO("[~w] 正在启动...", [?MODULE]),
    process_flag(trap_exit, true),
    sys_env:set(battle_id, 100),
    ets:new(map_info, [set, named_table, public, {keypos, #map.id}]),
    ets:new(map_info_walkable, [set, named_table, protected]),
    ets:new(map_dynamic_block, [set, named_table, public]),
    ets:new(map_base_walkable, [set, named_table, protected]),
    ets:new(map_base_walkable_n, [set, named_table, protected]),
    %% load_walkable(map_data:ids(all)),
    %% create_startup(map_data:ids(start)),
    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

%% 申请一个地图ID
handle_call(fetch_id, _From, State = #state{next_id = Id}) ->
    {reply, Id, State#state{next_id = Id + 1}};

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(clean_ets, State) ->
    ets:delete_all_objects(map_info_walkable),
    ets:delete_all_objects(map_dynamic_block),
    ets:delete_all_objects(map_base_walkable),
    ets:delete_all_objects(map_base_walkable_n),
    {noreply, State};

%% 处理地图进程正常退出
handle_info({'EXIT', _Pid, normal}, State) ->
    ?DEBUG("连接的进程[~w]已经正常退出", [_Pid]),
    {noreply, State};

%% 处理地图进程异常退出
handle_info({'EXIT', Pid, Why}, State) ->
    ?ERR("连接的进程[~w]异常退出: ~w", [Pid, Why]),
    {noreply, State};

handle_info(_Info, State) ->
    ?ERR("收到未知消息: ~w", [_Info]),
    {noreply, State}.

terminate(_Reason, _State) ->
    ?INFO("[~w] 正在关闭...", [?MODULE]),
    ?INFO("[~w] 关闭完成", [?MODULE]),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% ----------------------------------------------------
%% 私有函数
%% ----------------------------------------------------

get_map_tile(BaseId) ->
    case map_data:get(BaseId) of
        #map_data{grid_x = GridX, grid_y = GridY} ->
            {GridX, GridY};
        _ -> 
            ?ERR("地图[~w]数据无法找到",[BaseId]),
            {30, 30}
    end.

get_map_size(BaseId) ->
    W = case map_data:get(BaseId) of
        #map_data{width = Width} -> Width;
        _ -> 1500
    end,
    H = case map_data:get(BaseId) of
        #map_data{height = Height} -> Height;
        _ -> 720
    end,
    {W, H}.

%% 启动固定地图
create_startup([]) -> ok;
create_startup([BaseId | T]) when BaseId < 100000 ->
    case map_data:get(BaseId) of
        undefined -> ?ERR("创建地图失败:不存在的地图[~w]", [BaseId]);
        #map_data{bid = BaseId, name = Name, condition = Cond, width = W, height = H, max_pre_layer = MaxPreLayer} ->
            Map = #map{id = BaseId, srv_id = sys_env:get(server_id), name = Name, base_id = BaseId, condition = Cond, width = W, height = H, max_pre_layer = MaxPreLayer},
            case catch map:start_link(Map) of
                {ok, _Pid} -> ok;
                _Err -> ?ERR("创建地图失败:~w", [_Err])
            end
    end,
    create_startup(T);
create_startup([BaseId | T]) ->
    ?ERR("创建地图失败:固定地图的ID[~w]不能大于100000", [BaseId]),
    create_startup(T).

%% 加载可行走区块信息
load_walkable([]) -> ok;
load_walkable([BaseId | T]) ->
    load_walkable(BaseId),
    load_walkable(T);
load_walkable(Bid) ->
    do_load_walkable_y(Bid, map_data_walkable:get(Bid), 1, 0).
do_load_walkable_y(_Bid, [], _Y, _N) ->
    ok;
do_load_walkable_y(Bid, [Xl | T], Y, N) ->
    NewN = do_load_walkable_x(Bid, Xl, 1, Y, N),
    do_load_walkable_y(Bid, T, Y + 1, NewN).
do_load_walkable_x(_Bid, [], _X, _Y, N) ->
    N;
do_load_walkable_x(Bid, [1 | T], X, Y, N) ->
    do_load_walkable_x(Bid, T, X + 1, Y, N);
do_load_walkable_x(Bid, [Type = 0 | T], X, Y, N) ->
    ets:insert(map_info_walkable, {{Bid, X, Y}, Type}),
    ets:insert(map_base_walkable, {{Bid, X, Y}, Type}),
    ets:insert(map_base_walkable_n, {{Bid, N}, {X, Y}}),
    do_load_walkable_x(Bid, T, X + 1, Y, N + 1);
do_load_walkable_x(Bid, [Type = 2 | T], X, Y, N) -> %% 遮挡
    ets:insert(map_info_walkable, {{Bid, X, Y}, Type}),
    ets:insert(map_base_walkable, {{Bid, X, Y}, Type}),
    do_load_walkable_x(Bid, T, X + 1, Y, N + 1);
do_load_walkable_x(Bid, [Type = 3 | T], X, Y, N) -> %% 水
    ets:insert(map_info_walkable, {{Bid, X, Y}, Type}),
    ets:insert(map_base_walkable, {{Bid, X, Y}, Type}),
    do_load_walkable_x(Bid, T, X + 1, Y, N + 1);
do_load_walkable_x(Bid, [Type = 4 | T], X, Y, N) -> %% 雪地
    ets:insert(map_info_walkable, {{Bid, X, Y}, Type}),
    ets:insert(map_base_walkable, {{Bid, X, Y}, Type}),
    do_load_walkable_x(Bid, T, X + 1, Y, N + 1);
do_load_walkable_x(Bid, [Type = 5 | T], X, Y, N) -> %% 草地
    ets:insert(map_info_walkable, {{Bid, X, Y}, Type}),
    ets:insert(map_base_walkable, {{Bid, X, Y}, Type}),
    do_load_walkable_x(Bid, T, X + 1, Y, N + 1);
do_load_walkable_x(Bid, [Type = 6 | T], X, Y, N) -> %% 沙漠
    ets:insert(map_info_walkable, {{Bid, X, Y}, Type}),
    ets:insert(map_base_walkable, {{Bid, X, Y}, Type}),
    do_load_walkable_x(Bid, T, X + 1, Y, N + 1);
do_load_walkable_x(Bid, [Type | T], X, Y, N) ->
    ets:insert(map_base_walkable, {{Bid, X, Y}, Type}),
    do_load_walkable_x(Bid, T, X+1, Y, N).
