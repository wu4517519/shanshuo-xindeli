%%----------------------------------------------------
%% 单人地图处理 与多人地图网格对应
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(map_single).
-export([
        start_link/1
        ,stop/1
        ,enter/2
        ,repush/2
        ,move/2
        ,transmit/11
        ,leave/6
        ,update/2
        ,update_looks/2
        ,update_conn_pid/6
        ,in_9grid/3
        ,distance/2
    ]
).
-include("common.hrl").
-include("map.hrl").
-include("role.hrl").
-include("pos.hrl").

%% @doc 启动
-spec start_link(#map_grid{}) -> {ok, pid()}.
start_link(MapGrid) ->
    put(map_grid, MapGrid),
    {ok, 0}.

%% @doc 关闭
-spec stop(pid()) -> ok.
stop(_Pid) ->
    ok.

%% @doc 进入网格(此处不检查是否重复)
-spec enter(pid(), #map_role{}) -> ok.
enter(_Pid, R = #map_role{conn_pid = ConnPid}) ->
    sys_conn:pack_send(ConnPid, 10222, {[R]}),
    ok.

%% @doc 重新推送角色信息
-spec repush(pid(), #map_role{}) -> ok.
repush(_Pid, R = #map_role{conn_pid = ConnPid}) ->
    sys_conn:pack_send(ConnPid, 10222, {[R]}),
    ok.

%% @doc 在网格内移动
-spec move(pid(), tuple()) -> ok.
move(_Pid, _Data) ->
    ok.

%% @doc 在网格内传送
-spec transmit(pid(), pos_integer(), pos_integer(), pos_integer(), pid(), non_neg_integer(), non_neg_integer(), non_neg_integer(), non_neg_integer(), list(), list()) -> ok.
transmit(_Pid, _BaseId, Mode, Speed, RolePid, _SrcX, _SrcY, DestX, DestY, _DestList, _Looks) ->
    #map_role{conn_pid = ConnPid, rid = Rid, srv_id = SrvId, dir = Dir} = get({role, RolePid}),
    {ok, Bin} = proto_102:pack(10218, srv, {Rid, SrvId, Mode, Speed, Dir, DestX, DestY}),
    ConnPid ! {send_data, Bin},
    ok.

%% @doc 离开网格
-spec leave(pid(), pid(), non_neg_integer(), non_neg_integer(), pos_integer(), bitstring()) -> ok.
leave(_Pid, _RolePid, _X, _Y, _Rid, _SrvId) ->
    ok.

%% @doc 更新网格内的对象信息
-spec update(pid(), #map_role{}) -> ok.
update(_Pid, MapRole = #map_role{conn_pid = ConnPid}) ->
    ?DEBUG("角色[~ts]更新了场景信息:[SPEED:~w, EVENT:~w]", [MapRole#map_role.name, MapRole#map_role.speed, MapRole#map_role.event]),
    {ok, Bin} = proto_102:pack(10217, srv, MapRole),
    ConnPid ! {send_data, Bin},
    ok.

%% @doc 更新角色外观
-spec update_looks(pid(), tuple()) -> ok.
update_looks(_Pid, {#map_role{rid = Rid, srv_id = SrvId}, Looks, Type}) ->
    sys_conn:pack_send(10219, {{Rid,SrvId}, Type, Looks}),
    ok.

%% @doc 更新网格内的对象连接信息
-spec update_conn_pid(pid(), pid(), non_neg_integer(), non_neg_integer(), pid(), pid()) -> ok.
update_conn_pid(_Pid, _RolePid, _X, _Y, _ConnPid, _NewConnPid) ->
    ok.

%% @doc 获取指定点9格内的角色列表
-spec in_9grid(pid(), non_neg_integer(), non_neg_integer()) -> [tuple()].
in_9grid(_Pid, _X, _Y) ->
    [].

%% @doc 计算两个位置的距离，不在同场景的返回false
-spec distance(#pos{}, #pos{}) -> {ok, {integer(), integer()}} | false.
distance(#pos{map_pid = MapPid, x = X1, y = Y1}, #pos{map_pid = MapPid, x = X2, y = Y2}) ->
    Dx = erlang:abs(?GX(X1) - ?GX(X2)),
    Dy = erlang:abs(?GY(Y1) - ?GY(Y2)),
    {ok, {Dx, Dy}};
distance(_, _) ->
    false.
