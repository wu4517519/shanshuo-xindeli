%%----------------------------------------------------
%% 地图网格(将整个地图划分成N个网格，用于优化广播性能)
%% 
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(map_grid).
-behaviour(gen_server).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-export([
        start_link/1
        ,stop/1
        ,enter/2
        ,repush/2
        ,move/2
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

%% 9格广播
-define(CAST(Gx, Gy, Msg),
    L1 = [get(P) || P <- ?GRID9(Gx, Gy)],
    %% ?DEBUG("广播到列表:~w", [L1]),
    grid_cast(L1, Msg)
).

%% 离开格子和没离开格子不同广播
-define(CAST2(Gx, Gy, Leave, LeaveMsg, NormalMsg),
    AllGrid = ?GRID9(Gx, Gy),
    Normal = AllGrid -- Leave, 
    LeaveList = [get(P) || P <- Leave],
    NormalList = [get(P) || P <- Normal],
    grid_cast(LeaveList, LeaveMsg),
    grid_cast(NormalList, NormalMsg)
).

%% 取得附近9格
-define(GRID9(Gx, Gy),
    [
        {Gx - 1, Gy - 1},
        {Gx - 1, Gy},
        {Gx - 1, Gy + 1},
        {Gx, Gy + 1},
        {Gx + 1, Gy + 1},
        {Gx + 1, Gy},
        {Gx + 1, Gy - 1},
        {Gx, Gy - 1},
        {Gx, Gy}
    ]
).

%% 角色移动时的跨网格处理
%% Leave = [{Gx, Gy} | ...] 离开的网格
%% Enter = [{Gx, Gy} | ...] 新进入的网格
-define(CROSS_GRID(Leave, Enter), 
    %% ?DEBUG("角色[~w]移动到了[~w:~w](原位置:[~w:~w])(跨格移动)", [Rid, DestX, DestY, X, Y]),
    put({Gx1, Gy1}, lists:keydelete(Rpid, #map_role.pid, get({Gx1, Gy1}))), %% 离开原网格
    put({Gx2, Gy2}, [R | get({Gx2, Gy2})]), %% 加入新网格
    P10214 = {get(map_base_id), [{Rid, SrvId}]},
    {ok, LeaveMsg} = proto_102:pack(10214, srv, P10214),
    L = [get(P) || P <- Enter],
    L1 = [get(P) || P <- Leave],
    {ok, Bin} = proto_102:pack(10213, srv, R),
    case IsPush of 
        true ->
            P10215 = {Rid, SrvId, Dir, DestX, DestY},
            {ok, MoveMsg} = proto_102:pack(10215, srv, P10215),
            ?CAST2(Gx1, Gy1, Leave, LeaveMsg, MoveMsg), %% 广播移动消息到原网格
            grid_cast(L, [Bin, MoveMsg]); %% 广播角色进入消息/移动消息给新入网格内的角色
        _ ->
            LeaveList = [get(P) || P <- Leave],
            grid_cast(LeaveList, LeaveMsg),
            grid_cast(L, Bin) %% 广播角色进入消息/移动消息给新入网格内的角色
    end,
    send_role_list(R#map_role.conn_pid, L1, L) %% 发送新网格的角色列表
).

%% ----------------------------------------------------
%% 外部接口
%% ----------------------------------------------------

%% @doc 启动
-spec start_link(#map_grid{}) -> {ok, pid()} | ignore | {error, term()}.
start_link(MapGrid) ->
    gen_server:start_link(?MODULE, [MapGrid], []).

%% @doc 关闭
-spec stop(pid()) -> ok.
stop(Pid) ->
    Pid ! stop,
    ok.

%% @doc 进入网格(此处不检查是否重复)
-spec enter(pid(), #map_role{}) -> ok.
enter(Pid, MapRole) ->
    Pid ! {enter, MapRole},
    ok.

%% @doc 重新推送角色信息
-spec repush(pid(), #map_role{}) -> ok.
repush(Pid, R) ->
    Pid ! {repush, R},
    ok.

%% @doc 在网格内移动
-spec move(pid(), tuple()) -> ok.
move(Pid, Data) ->
    Pid ! {move, Data},
    ok.

%% @doc 离开网格
-spec leave(pid(), pid(), non_neg_integer(), non_neg_integer(), pos_integer(), bitstring()) -> ok.
leave(Pid, RolePid, X, Y, Rid, SrvId) ->
    Pid ! {leave, RolePid, X, Y, Rid, SrvId},
    ok.

%% @doc 更新网格内的对象信息
-spec update(pid(), #map_role{}) -> ok.
update(Pid, MapRole) when is_pid(Pid) ->
    Pid ! {update, MapRole},
    ok;
update(_Pid, _MapRole) ->
    ok.

%% @doc 更新网格内的对象外观
-spec update_looks(pid(), tuple()) -> ok.
update_looks(Pid, Info) when is_pid(Pid) ->
    Pid ! {update_looks, Info},
    ok;
update_looks(_Pid, _Info) ->
    ok.

%% @doc 更新网格内的对象连接信息
-spec update_conn_pid(pid(), pid(), non_neg_integer(), non_neg_integer(), pid(), pid()) -> ok.
update_conn_pid(Pid, RolePid, X, Y, ConnPid, NewConnPid) ->
    Pid ! {update_conn_pid, RolePid, X, Y, ConnPid, NewConnPid},
    ok.

%% @doc 获取指定点9格内的角色列表
-spec in_9grid(pid(), non_neg_integer(), non_neg_integer()) -> [tuple()].
in_9grid(Pid, X, Y) ->
    ?CALL(Pid, {in_9grid, X, Y}).

%% @doc 计算两个位置的距离，不在同场景的返回false
-spec distance(#pos{}, #pos{}) -> {ok, {integer(), integer()}} | false.
distance(#pos{map_pid = MapPid, x = X1, y = Y1}, #pos{map_pid = MapPid, x = X2, y = Y2}) ->
    Dx = erlang:abs(?GX(X1) - ?GX(X2)),
    Dy = erlang:abs(?GY(Y1) - ?GY(Y2)),
    {ok, {Dx, Dy}};
distance(_, _) ->
    false.

%% ----------------------------------------------------
%% 内部处理
%% ----------------------------------------------------

init([MapGrid = #map_grid{width = W, height = H, base_id = Bid}]) ->
    put(map_base_id, Bid),
    grid(?GX(W) + 1, ?GY(H) + 1),
    {ok, MapGrid}.

%% 获取指定点9格内的角色列表
handle_call({in_9grid, X, Y}, _From, State = #map_grid{width = W, height = H}) ->
    Dx = ?DX(X, W),
    Dy = ?DY(Y, H),
    {reply, get_in_9grid(?GX(Dx), ?GY(Dy)), State};

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(print, State = #map_grid{width = W, height = H}) ->
    [[?INFO("~w:~w==>~w", [X, Y, length(get({X,Y}))]) || X <- lists:seq(-1, (?GX(W) + 1))] || Y <- lists:seq(-1, (?GY(H) + 1))],
    {noreply, State};

%% 进入地图处理
handle_info({enter, MapRole = #map_role{name = _Name, conn_pid = ConnPid, x = X, y = Y}}, State = #map_grid{map_id = MapId, width = W, height = H}) ->
    Dx = ?DX(X, W),
    Dy = ?DY(Y, H),
    Gx = ?GX(Dx),
    Gy = ?GY(Dy),
    R = MapRole#map_role{map = MapId, gx = Gx, gy = Gy},
    %% 广播进入消息到附近
    {ok, Bin} = proto_102:pack(10213, srv, R),
    ?CAST(Gx, Gy, Bin),
    put({Gx, Gy}, [R | get({Gx, Gy})]),
    %% ?DEBUG("角色[~ts]进入了地图[Id:~w]，注册到了[~w:~w][Gx:~w Gy:~w][W:~w H:~w]", [_Name, MapId, Dx, Dy, Gx, Gy, W, H]),
    %% 推送9格内的角色列表到客户端
    sys_conn:pack_send(ConnPid, 10222, {get_in_9grid(Gx, Gy)}),
    %% ?DEBUG("当前地图角色数量: ~w", [length(get_in_9grid(Gx, Gy))]),
    {noreply, State};

%% 角色移动(由地图进程传入的坐标是可信的，无需做?DX和?DY处理)
handle_info({move, {RolePid, SrcX, SrcY, DestX, DestY, Dir, IsPush}}, State) ->
    Gx1 = ?GX(SrcX),
    Gy1 = ?GY(SrcY),
    case lists:keyfind(RolePid, #map_role.pid, get({Gx1, Gy1})) of
        false -> ?DEBUG("无效的移动操作");
        R ->
            do_move(R#map_role{x = DestX, y = DestY, gx = ?GX(DestX), gy = ?GY(DestY), dir = Dir}, SrcX, SrcY, Gx1, Gy1, IsPush)
    end,
    {noreply, State};

%% 更新conn_pid
handle_info({update_conn_pid, RolePid, X, Y, _ConnPid, NewConnPid}, State = #map_grid{width = W, height = H}) ->
    Dx = ?DX(X, W),
    Dy = ?DY(Y, H),
    Gx = ?GX(Dx),
    Gy = ?GY(Dy),
    ?DEBUG("更新角色连接PID： ~w", [NewConnPid]),
    case lists:keyfind(RolePid, #map_role.pid, get({Gx, Gy})) of
        false -> ignore;
        Mr ->
            put({Gx, Gy}, lists:keyreplace(RolePid, #map_role.pid, get({Gx, Gy}), Mr#map_role{conn_pid = NewConnPid}))
    end,
    {noreply, State};

%% 更新角色信息(注意:map, x, y, gx, gy不能通过非map接口进行更新，否则会出现错误)
handle_info({update, MapRole = #map_role{pid = RolePid, x = X, y = Y}}, State = #map_grid{width = W, height = H}) ->
    Dx = ?DX(X, W),
    Dy = ?DY(Y, H),
    Gx = ?GX(Dx),
    Gy = ?GY(Dy),
    Mr = MapRole#map_role{gx = Gx, gy = Gy},
    put({Gx, Gy}, lists:keyreplace(RolePid, #map_role.pid, get({Gx, Gy}), Mr)),
    ?DEBUG("角色[~ts]更新了场景信息:[SPEED:~w, EVENT:~w]", [MapRole#map_role.name, MapRole#map_role.speed, MapRole#map_role.event]),
    {ok, Bin} = proto_102:pack(10217, srv, Mr),
    ?CAST(Gx, Gy, Bin),
    {noreply, State};

%% 更新角色信息(注意:map, x, y, gx, gy不能通过非map接口进行更新，否则会出现错误)
handle_info({update_looks, {MapRole = #map_role{pid = RolePid, rid = Rid, srv_id = SrvId, x = X, y = Y}, Looks, Type}}, State = #map_grid{width = W, height = H}) ->
    Dx = ?DX(X, W),
    Dy = ?DY(Y, H),
    Gx = ?GX(Dx),
    Gy = ?GY(Dy),
    Mr = MapRole#map_role{gx = Gx, gy = Gy},
    put({Gx, Gy}, lists:keyreplace(RolePid, #map_role.pid, get({Gx, Gy}), Mr)),
    %% ?DEBUG("角色[~ts]更新了场景信息:[SPEED:~w, EVENT:~w]", [MapRole#map_role.name, MapRole#map_role.speed, MapRole#map_role.event]),
    {ok, Bin} = proto_102:pack(10219, srv, {{Rid,SrvId}, Type, Looks}),
    ?CAST(Gx, Gy, Bin),
    {noreply, State};

%% 角色离开地图处理
handle_info({leave, RolePid, X, Y, Rid, SrvId}, State = #map_grid{base_id = Bid, width = W, height = H}) ->
    Dx = ?DX(X, W),
    Dy = ?DY(Y, H),
    Gx = ?GX(Dx),
    Gy = ?GY(Dy),
    put({Gx, Gy}, lists:keydelete(RolePid, #map_role.pid, get({Gx, Gy}))), %% 离开网格
    {ok, LeaveMsg} = proto_102:pack(10214, srv, {Bid, [{Rid, SrvId}]}),
    %% ?DEBUG("当前地图角色: ~w", [get_in_9grid(Gx, Gy)]),
    ?CAST(Gx, Gy, LeaveMsg), %% 广播离开消息
    {noreply, State};

%% 重新推送地图数据
handle_info({repush, #map_role{x = X, y = Y, pid = RolePid, conn_pid = ConnPid}}, State = #map_grid{width = W, height = H}) ->
    Dx = ?DX(X, W),
    Dy = ?DY(Y, H),
    Gx = ?GX(Dx),
    Gy = ?GY(Dy),
    case lists:keyfind(RolePid, #map_role.pid, get({Gx, Gy})) of
        false -> ignore;
        Mr ->
            put({Gx, Gy}, lists:keyreplace(RolePid, #map_role.pid, get({Gx, Gy}), Mr#map_role{conn_pid = ConnPid}))
    end,
    sys_conn:pack_send(ConnPid, 10222, {get_in_9grid(Gx, Gy)}),
    {noreply, State};

%% 关闭
handle_info(stop, State) ->
    {stop, normal, State};

handle_info(_Info, State = #map_grid{base_id = BaseId}) ->
    ?ERR("地图九宫格[~w]接收到未知信息：~w", [BaseId, _Info]),
    {noreply, State}.

terminate(_Reason, _State) ->
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% ----------------------------------------------------
%% 私有函数
%% ----------------------------------------------------

%% 初始化分组
grid(-1, Gy) ->
    grid_y(-1, Gy);
grid(Gx, Gy) ->
    grid_y(Gx, Gy),
    grid(Gx - 1, Gy).
grid_y(Gx, - 1) ->
    put({Gx, -1}, []);
grid_y(Gx, Gy) ->
    put({Gx, Gy}, []),
    grid_y(Gx, Gy - 1).

%% 广播处理
grid_cast([], _Msg) -> ok;
grid_cast([H | T], Msg) ->
    do_cast(H, Msg),
    grid_cast(T, Msg).

%% 发送广播数据
do_cast([], _Bin) -> ok;
do_cast([#map_role{conn_pid = 0} | T], Bin) ->
    do_cast(T, Bin);
do_cast([#map_role{conn_pid = ConnPid} | T], Bin) ->
    ConnPid ! {send_data, Bin},
    do_cast(T, Bin).

%% 发送角色列表
send_role_list(ConnPid, LeaveRL, RL) ->
    case flatmap(LeaveRL, []) of 
        [] -> skip;
        L1 ->
            L2 = [{Rid, SrvId} || #map_role{rid = Rid, srv_id = SrvId} <- L1],
            {ok, B1} = proto_102:pack(10214, srv, {get(map_base_id), L2}),
            ConnPid ! {send_data, B1}
    end,
    case flatmap(RL, []) of 
        [] -> skip;
        L ->
            {ok, B} = proto_102:pack(10216, srv, {L}),
            ConnPid ! {send_data, B} 
    end.

%% 获取9格内的角色列表
get_in_9grid(Gx, Gy) ->
    L = [get(P) || P <- ?GRID9(Gx, Gy)],
    flatmap(L, []).

%% 平整化list
flatmap([], List) -> List;
flatmap([H | T], List) -> flatmap(T, H ++ List).

%% 在同一格内移动
do_move(R = #map_role{pid = Rpid, rid = Rid, srv_id = SrvId, x = DestX, y = DestY, dir = Dir, gx = Gx2, gy = Gy2}, _X, _Y, Gx1, Gy1, IsPush) when Gx1 =:= Gx2 andalso Gy1 =:= Gy2 ->
    put({Gx2, Gy2}, lists:keyreplace(Rpid, #map_role.pid, get({Gx2, Gy2}), R)), %% 更新位置
    case IsPush of 
        true ->
            P10215 = {Rid, SrvId, Dir, DestX, DestY},
            {ok, MoveMsg} = proto_102:pack(10215, srv, P10215),
            ?CAST(Gx1, Gy1, MoveMsg);
        _ -> skip 
    end;
%% 向上移动
do_move(R = #map_role{pid = Rpid, rid = Rid, srv_id = SrvId, x = DestX, y = DestY, dir = Dir, gx = Gx2, gy = Gy2}, _X, _Y, Gx1, Gy1, IsPush)
when Gx1 =:= Gx2 andalso Gy1 > Gy2 ->
    ?CROSS_GRID(
        [
            {Gx1-1, Gy1 + 1},
            {Gx1, Gy1 + 1},
            {Gx1 + 1, Gy1 + 1}
        ],
        [
            {Gx2 - 1, Gy2 - 1},
            {Gx2, Gy2 - 1},
            {Gx2 + 1, Gy2 - 1}
        ]
    );
%% 向下移动
do_move(R = #map_role{pid = Rpid, rid = Rid, srv_id = SrvId, x = DestX, y = DestY, dir = Dir, gx = Gx2, gy = Gy2}, _X, _Y, Gx1, Gy1, IsPush)
when Gx1 =:= Gx2 andalso Gy1 < Gy2 ->
    ?CROSS_GRID(
        [
            {Gx1 -1, Gy1 - 1},
            {Gx1, Gy1 - 1},
            {Gx1 + 1, Gy1 - 1}
        ],
        [
            {Gx2 - 1, Gy2 + 1},
            {Gx2, Gy2 + 1},
            {Gx2 + 1, Gy2 + 1}
        ]
    );

%% 向左移动
do_move(R = #map_role{pid = Rpid, rid = Rid, srv_id = SrvId, x = DestX, y = DestY, dir = Dir, gx = Gx2, gy = Gy2}, _X, _Y, Gx1, Gy1, IsPush)
when Gx1 > Gx2 andalso Gy1 =:= Gy2 ->
    ?CROSS_GRID(
        [
            {Gx1 + 1, Gy1 - 1},
            {Gx1 + 1, Gy1},
            {Gx1 + 1, Gy1 + 1}
        ],
        [
            {Gx2 - 1, Gy2 - 1},
            {Gx2 - 1, Gy2},
            {Gx2 - 1, Gy2 + 1}
        ]
    );
%% 向右移动
do_move(R = #map_role{pid = Rpid, rid = Rid, srv_id = SrvId, x = DestX, y = DestY, dir = Dir, gx = Gx2, gy = Gy2}, _X, _Y, Gx1, Gy1, IsPush)
when Gx1 < Gx2 andalso Gy1 =:= Gy2 ->
    ?CROSS_GRID(
        [
            {Gx1 - 1, Gy1 - 1},
            {Gx1 - 1, Gy1},
            {Gx1 - 1, Gy1 + 1}
        ],
        [
            {Gx2 + 1, Gy2 - 1},
            {Gx2 + 1, Gy2},
            {Gx2 + 1, Gy2 + 1}
        ]
    );
%% 向左上移动
do_move(R = #map_role{pid = Rpid, rid = Rid, srv_id = SrvId, x = DestX, y = DestY, dir = Dir, gx = Gx2, gy = Gy2}, _X, _Y, Gx1, Gy1, IsPush)
when Gx1 > Gx2 andalso Gy1 > Gy2 ->
    ?CROSS_GRID(
        [
            {Gx1 + 1, Gy1 - 1},
            {Gx1 + 1, Gy1},
            {Gx1 + 1, Gy1 + 1},
            {Gx1, Gy1 + 1},
            {Gx1 - 1, Gy1 + 1}
        ],
        [
            {Gx2 - 1, Gy2 + 1},
            {Gx2 - 1, Gy2},
            {Gx2 - 1, Gy2 - 1},
            {Gx2, Gy2 - 1},
            {Gx2 + 1, Gy2 - 1}
        ]
    );
%% 向左下移动
do_move(R = #map_role{pid = Rpid, rid = Rid, srv_id = SrvId, x = DestX, y = DestY, dir = Dir, gx = Gx2, gy = Gy2}, _X, _Y, Gx1, Gy1, IsPush)
when Gx1 > Gx2 andalso Gy1 < Gy2 ->
    ?CROSS_GRID(
        [
            {Gx1 - 1, Gy1 - 1},
            {Gx1, Gy1 - 1},
            {Gx1 + 1, Gy1 - 1},
            {Gx1 + 1, Gy1},
            {Gx1 + 1, Gy1 + 1}
        ],
        [
            {Gx2 - 1, Gy2 - 1},
            {Gx2 - 1, Gy2},
            {Gx2 - 1, Gy2 + 1},
            {Gx2, Gy2 + 1},
            {Gx2 + 1, Gy2 + 1}
        ]
    );
%% 向右上移动
do_move(R = #map_role{pid = Rpid, rid = Rid, srv_id = SrvId, x = DestX, y = DestY, dir = Dir, gx = Gx2, gy = Gy2}, _X, _Y, Gx1, Gy1, IsPush)
when Gx1 < Gx2 andalso Gy1 > Gy2 ->
    ?CROSS_GRID(
        [
            {Gx1 - 1, Gy1 - 1},
            {Gx1 - 1, Gy1},
            {Gx1 - 1, Gy1 + 1},
            {Gx1, Gy1 + 1},
            {Gx1 + 1, Gy1 + 1}
        ],
        [
            {Gx2 - 1, Gy2 - 1},
            {Gx2, Gy2 - 1},
            {Gx2 + 1, Gy2 - 1},
            {Gx2 + 1, Gy2},
            {Gx2 + 1, Gy2 + 1}
        ]
    );
%% 向右下移动
do_move(R = #map_role{pid = Rpid, rid = Rid, srv_id = SrvId, x = DestX, y = DestY, dir = Dir, gx = Gx2, gy = Gy2}, _X, _Y, Gx1, Gy1, IsPush)
when Gx1 < Gx2 andalso Gy1 < Gy2 ->
    ?CROSS_GRID(
        [
            {Gx1 - 1, Gy1 + 1},
            {Gx1 - 1, Gy1},
            {Gx1 - 1, Gy1 - 1},
            {Gx1, Gy1 - 1},
            {Gx1 + 1, Gy1 - 1}
        ],
        [
            {Gx2 + 1, Gy2 - 1},
            {Gx2 + 1, Gy2},
            {Gx2 + 1, Gy2 + 1},
            {Gx2, Gy2 + 1},
            {Gx2 - 1, Gy2 + 1}
        ]
    );
%% 数据异常
do_move(_R, _X, _Y, _Gx1, _Gy1, _IsPush) ->
    ?DEBUG("角色移动时的数据异常"),
    ignore.

