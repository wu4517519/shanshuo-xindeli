%%----------------------------------------------------
%% 地图
%% 地图进程仅仅是管理地图单位和角色的位置信息，并处理广播
%% 对于单位的控制和事件处理则由控制进程处理
%%
%% 角色进入或离开地图时可以受地图所设定的影响
%% 角色进入或离开地图时不可以影响地图状态(出于性能考虑，不考虑实现此特性)
%%
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(map).
-behaviour(gen_server).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-export([
        start_link/1
        ,stop/1
        ,add_listener/3
        ,remove_listener/3
        ,pack_send_to_all/3
        ,apply_to_all/2

        ,role_enter/2
        ,role_move/4
        ,role_move/5
        ,role_update/1
        ,role_update/2
        ,role_looks/3
        ,role_update_conn_pid/3
        ,role_leave/1
        ,role_switch_layer/4

        ,unit_enter/2
        ,unit_move/4
        ,unit_update/2
        ,unit_update/1
        ,unit_leave/2
        ,unit_list/1

        ,repush/1
        ,can_see/2
        ,dynamic_block/3

        ,apply_enter/4
    ]
).
-include("common.hrl").
-include("role.hrl").
-include("map.hrl").
-include("unit.hrl").
-include("pos.hrl").
-include("trigger.hrl").
-include("condition.hrl").
-include("link.hrl").

%% ----------------------------------------------------
%% 外部接口
%% ----------------------------------------------------

%% @doc 启动
-spec start_link(#map{}) -> {ok, pid()} | ignore | {error, term()}.
start_link(Map) ->
    gen_server:start_link(?MODULE, [Map], []).

%% @doc 关闭地图
-spec stop(pid()) -> ok.
stop(MapPid) when is_pid(MapPid) ->
    MapPid ! stop,
    ok;
stop(_) -> ok.

%% @doc 地图广播
-spec pack_send_to_all(MapId::pos_integer(), Cmd::pos_integer(), Data::tuple()) -> ok | {error, term()}.
pack_send_to_all(0, _Code, _Data) -> ok;
pack_send_to_all(MapId, Code, Data) ->
    case catch sys_conn:pack(Code, Data) of
        {ok, Bin} ->
            send_to_all(MapId, Bin);
        Err ->
            ?ERR("打包数据出错[Code:~w][Err:~w]", [Code, Err]),
            {error, pack_error}
    end.

%% @doc 发送给地图广播数据
-spec send_to_all(MapInfo::pos_integer() | pid(), Bin::any()) -> ok | {error, term()}.
send_to_all(0, _Bin) -> ok;
send_to_all(MapPid, Bin) when is_pid(MapPid) ->
    MapPid ! {send_to_all, Bin},
    ok;
send_to_all(MapId, Bin) ->
    case map_mgr:pid(MapId) of
        {ok, MapPid} ->
            MapPid ! {send_to_all, Bin},
            ok;
        _Err ->
            ?ERR("~w",[_Err]),
            {error, map_id_error}
    end.

%% 地图所有人执行
apply_to_all(MapPid, MFA) when is_pid(MapPid) ->
    MapPid ! {async_apply, MFA};
apply_to_all(MapId, MFA) ->
    case map_mgr:pid(MapId) of
        {ok, MapPid} -> apply_to_all(MapPid, MFA);
        _ -> error
    end.

%% 动态区域切换
dynamic_block(MapPid, Id, Val) when is_pid(MapPid) andalso is_integer(Id) andalso is_integer(Val) ->
    MapPid ! {dynamic_block, Id, Val}.

%% @doc 进入本服节点或跨服节点的指定地图
-spec role_enter(Entry, #role{}) -> {ok, NewRole} | {error, bitstring()} when
    NewRole :: #role{},
    Entry :: Bid | {MapId, DestX, DestY} | {SrvId, MapId, DestX, DestY},
    SrvId :: bitstring(),
    Bid   :: pos_integer(),
    MapId :: pos_integer(),
    DestX :: non_neg_integer(),
    DestY :: non_neg_integer().
role_enter(Bid, Role) when is_integer(Bid) ->
    case map_data:get(Bid) of
        #map_data{relive = Relive = [_ | _]} ->
            {X,Y} = util:rand_list(Relive),
            role_enter({Bid, X, Y}, Role);
        _ ->
            {error, ?T("地图不存在，无法进入")}
    end;
role_enter({Map, DestX, DestY}, Role) when is_record(Map, map) ->
    do_enter(DestX, DestY, Map, undefined, Role);
role_enter({MapId, DestX, DestY}, Role) ->
    case map_mgr:info(MapId) of
        {error, not_found} -> {error, ?T("地图不存在，无法进入")};
        {ok, Map} -> do_enter(DestX, DestY, Map, undefined, Role)
    end;
role_enter({<<>>, MapId, DestX, DestY}, Role) ->
    role_enter({MapId, DestX, DestY}, Role);
role_enter({SrvId, MapId, DestX, DestY}, Role) ->
    case map_mgr:info(SrvId, MapId) of
        {error, not_found} -> {error, ?T("地图不存在，无法进入")};
        {error, _} -> {error, ?T("域外时空失去联系，无法进入")};
        {ok, Map} ->
            ?DEBUG("~s",[SrvId]),
            do_enter(DestX, DestY, Map, undefined, Role)
    end;
role_enter({SrvId, MapId, MapGridPid, DestX, DestY}, Role) ->
    case map_mgr:info(SrvId, MapId) of
        {error, not_found} -> {error, ?T("地图不存在，无法进入")};
        {error, _} -> {error, ?T("域外时空失去联系，无法进入")};
        {ok, Map} ->
            ?DEBUG("~s, ~w",[SrvId, MapGridPid]),
            do_enter(DestX, DestY, Map, MapGridPid, Role)
    end.

%% @doc 角色移动
-spec role_move(non_neg_integer(), non_neg_integer(), Dir::non_neg_integer(), #role{}) -> #role{}.
role_move(DestX, DestY, Dir, Role) ->
    role_move(DestX, DestY, Dir, true, Role).
role_move(DestX, DestY, Dir, IsPush, Role = #role{id = RoleId, name = RoleName, pid = Rpid, pos = Pos = #pos{map_pid = MapPid, map_bid = MapBaseId, x = Sx, y = Sy}}) ->
    {W, H} = case map_data:get(MapBaseId) of
        #map_data{width = Width, height = Height} -> {Width, Height};
        _ -> {1500, 720}
    end,
    Dx = ?DX(DestX, W),
    Dy = ?DX(DestY, H),
%%  ?DEBUG("DestX:~w, DestY:~w, Dx:~w, Dy:~w",[DestX, DestY, Dx, Dy]),
    MapPid ! {role_move, RoleId, RoleName, Rpid, Sx, Sy, Dx, Dy, Dir, IsPush},
    NRole = Role#role{pos = Pos#pos{x = Dx, y = Dy, dir = Dir}},
    NRole.

%% @doc 角色刷新属性
-spec role_update(#role{}) -> ok.
role_update(Role = #role{pos = #pos{map_grid_pid = Pid, map_bid = BaseId}}) when BaseId =/= 0 ->
    case role_convert:do(map_role, Role) of
        {ok, Mr} -> (map_lib:grid_mod(BaseId)):update(Pid, Mr);
        {error, Reason} -> ?ERR("角色转换失败: ~w", [Reason])
    end,
    ok;
role_update(#role{name = _Name}) ->
    ?DEBUG("角色[~ts]没有在地图中，忽略掉该刷新请求", [_Name]),
    ignore.

role_update(Role = #role{pos = #pos{map_pid = MapPid, map_grid_pid = GridPid}}, to_map) ->
    case role_convert:do(map_role, Role) of
        {ok, Mr} ->
            MapPid ! {role_update, GridPid, Mr};
        {error, Reason} -> ?ERR("角色转换失败: ~w", [Reason])
    end,
    ok;
role_update(#role{name = _Name}, _) ->
    ?DEBUG("角色[~ts]没有在地图中，忽略掉该刷新请求", [_Name]),
    ignore.

%% @doc 角色刷新外观
-spec role_looks(#role{}, list(), 0|1) -> ok.
role_looks(Role = #role{pos = #pos{map_grid_pid = Pid, map_bid = BaseId}}, Looks, Type) when is_list(Looks) ->
    case role_convert:do(map_role, Role) of
        {ok, Mr} -> (map_lib:grid_mod(BaseId)):update_looks(Pid, {Mr, Looks, Type});
        {error, Reason} -> ?ERR("角色转换失败: ~w", [Reason])
    end;
role_looks(#role{name = _Name}, _Looks, _Type) ->
    ?DEBUG("角色[~ts]没有在地图中，忽略掉该刷新请求", [_Name]),
    ignore.

%% @doc 更新缓存的conn_pid
-spec role_update_conn_pid(#role{}, pid(), pid()) -> ok.
role_update_conn_pid(#role{pid = Rpid, pos = #pos{map_pid = MapPid}}, ConnPid, NewConnPid) when is_pid(MapPid) ->
    MapPid ! {role_update_conn_pid, Rpid, ConnPid, NewConnPid},
    ok;
role_update_conn_pid(_Role, _ConnPid, _NewConnPid) ->
    ok.

%% @doc 角色离开地图
-spec role_leave(#role{}) -> {ok, #role{}}.
role_leave(Role = #role{pos = undefined}) -> {ok, Role#role{pos = #pos{}}};
role_leave(Role = #role{pos = #pos{map_id = 0}}) -> {ok, Role};
role_leave(Role = #role{pos = #pos{map_pid = undefined}}) -> {ok, Role}; %% 上线登录
role_leave(Role = #role{pid = Rpid, pos = #pos{last = Last, map_pid = MapPid, dir = Dir}}) ->
    %% @todo 处理离开地图时对角色的影响
    case is_pid(MapPid) of
        true -> MapPid ! {role_leave, Rpid};
        false -> ignore
    end,
    %% 清空位置信息并记录最后所在地点
    %% Role1 = Role#role{pos = #pos{map = 0, last = #pos_history{map = MapId, platform = P, zone_id = Zid, x = X, y = Y}}},
    Role1 = Role#role{pos = #pos{map_id = 0, last = Last, dir = Dir}},
    %% 触发离开地图事件
    %% TODO:这里有风险，角色的X，Y有可能是超出地图尺寸的非法值，但要处理成绝对正确的值会比较低效
    %% 也就是说不要把离开地图时的坐标值作重要依据
    {ok, Role1}.

%% @doc 角色切换层
-spec role_switch_layer(#role{}, MapPid::pid(), OldGPid::pid(), NewGPid::pid()) -> {ok, #role{}}.
role_switch_layer(Role = #role{pid = RolePid, pos = Pos = #pos{map_pid = MapPid, map_grid_pid = OldGPid}}, MapPid, OldGPid, NewGPid) when is_pid(MapPid) andalso OldGPid =/= NewGPid ->
    MapPid ! {switch_layer, RolePid, OldGPid, NewGPid},
    {ok, Role#role{pos = Pos#pos{map_grid_pid = NewGPid}}};
role_switch_layer(Role, _MapPid, _OldGPid, _NewGPid) ->
    {ok, Role}.

%% 换层失败处理 回到原层上
apply_switch_layer_fail(Role = #role{name = Name, pos = Pos = #pos{map_pid = MapPid, map_bid = BaseId, map_grid_pid = NewGPid}}, MapPid, OldGPid, NewGPid) when is_pid(MapPid) andalso OldGPid =/= NewGPid ->
    ?ERR("角色[~ts]在地图[~w]切换层失败：", [Name, BaseId]),
    {ok, Role#role{pos = Pos#pos{map_grid_pid = OldGPid}}};
apply_switch_layer_fail(Role, _MapPid, _OldGPid, _NewGPid) ->
    {ok, Role}.

%% @doc 地图单位进入地图
-spec unit_enter(pos_integer(), #map_unit{}) -> {ok, pos_integer(), pid(), pid() | 0} | error.
unit_enter(MapId, MapUnit) ->
    case map_mgr:info(MapId) of
        {ok, #map{base_id = BaseId, pid = MapPid, grid_info = GridInfo}} ->
            MapPid ! {unit_enter, MapUnit},
            GridPid = case GridInfo of
                [{GridPid1, _} | _] -> GridPid1;
                _ -> 0
            end,
            {ok, BaseId, MapPid, GridPid};
        _ -> error
    end.

%% @doc 地图单位移动
-spec unit_move(MapPid, Unit, DestX, DestY) -> ok when
    MapPid :: pid(),
    Unit :: #unit{},
    DestX :: non_neg_integer(),
    DestY :: non_neg_integer().
unit_move(MapPid, #unit{id = UnitId, base_id = UnitBaseId, type = UnitType, disabled = Disabled}, DestX, DestY) ->
    MapPid ! {unit_move, UnitId, UnitBaseId, UnitType, DestX, DestY, Disabled},
    ok.

%% @doc 更新地图中地图单位信息
-spec unit_update(#unit{}) -> ok.
unit_update(Unit = #unit{pos = #pos{map_pid = MapPid}}) when is_pid(MapPid) ->
    {ok, MapUnit} = unit_convert:to(map_unit, Unit),
    unit_update(MapPid, MapUnit).


%% @doc 更新地图中的地图单位信息
-spec unit_update(pid(), #map_unit{}) -> ok.
unit_update(MapPid, MapUnit) ->
    MapPid ! {unit_update, MapUnit},
    ok.

%% @doc 地图单位离开地图
-spec unit_leave(pid(), UnitId :: tuple()) -> ok.
unit_leave(MapPid, UnitId) when is_pid(MapPid) ->
    MapPid ! {unit_leave, UnitId},
    ok;
unit_leave(MapPid, UnitId) ->
    ?ERR("单位移除错误指令:[~w, ~w]",[MapPid, UnitId]),
    ok.

%% @doc 获取地图单位列表
-spec unit_list(pid()) -> {ok, [#map_unit{}]} | {error, term()}.
unit_list(MapPid) ->
    ?CALL(MapPid, get_unit_list).

%% @doc 重新推送地图数据
-spec repush(#role{}) -> ok.
repush(#role{pid = RolePid, pos = #pos{map_pid = MapPid}, link = #link{conn_pid = ConnPid}}) when is_pid(MapPid) ->
    MapPid ! {repush, ConnPid, RolePid};
repush(_Role = #role{pid = RolePid}) ->
    role:stop(async, RolePid, kick, ?T("连接断开，请刷新重新登录")),
    ok.

%% @doc 判断2个人能否互相看到对方
-spec can_see(Pos1 :: #pos{}, Pos2 :: #pos{}) -> true | false.
can_see(Pos1, Pos2) ->
    case calc_distance(Pos1, Pos2) of
        {ok, {Dx, Dy}} when Dx =< 1 andalso Dy < 1 ->
            true;
        _Other ->
            false
    end.

%% @doc 注册事件监听
-spec add_listener(pid(), atom, pid()) -> ok.
add_listener(MapPid, Type, RecvPid) ->
    MapPid ! {add_listener, Type, RecvPid}.

%% @doc 移除事件监听
-spec remove_listener(pid(), atom, pid()) -> ok.
remove_listener(MapPid, Type, RecvPid) ->
    MapPid ! {remove_listener, Type, RecvPid},
    ok.

%% ----------------------------------------------------
%% 内部处理
%% ----------------------------------------------------

init([Map = #map{base_id = BaseId, max_pre_layer = MaxPreLayer}]) ->
    process_flag(trap_exit, true),
    put(role_pids, []),
    put(unit_list, []),
    put(map_grid_mode, map_lib:grid_mod(BaseId)),
    {ok, GridPid} = grid_start(Map),
    NewMap = Map#map{pid = self(), grid_info = [{GridPid, 0}], max_pre_layer = MaxPreLayer},
    #map_data{unit_list = UnitList} = map_data:get(BaseId),
    sync(NewMap),
    create_unit(UnitList, NewMap),
    {ok, NewMap}.

%% 获取地图单位列表
handle_call(get_unit_list, _From, State) ->
    {reply, {ok, get(unit_list)}, State};

handle_call(_Request, _From, Map) ->
    {noreply, Map}.

handle_cast(_Msg, Map) ->
    {noreply, Map}.

%% 可行走区域切换
handle_info({dynamic_block, Id, Val}, Map = #map{base_id = Bid, dynamic_block = List}) ->
    NewList = lists:keystore(Id, 1, List, {Id, Val}),
    NewMap = Map#map{dynamic_block = NewList},
    {ok, Msg} = proto_102:pack(10211, srv, {Bid, NewList}),
    do_cast(get(role_pids), Msg),%% 广播动态区域变化
    {noreply, NewMap};

%% @doc 开新层
handle_info(open_layer, Map = #map{grid_info = MapInfo}) ->
    {ok, GridPid} = grid_start(Map),
    NewMap = Map#map{grid_info = MapInfo ++ [{GridPid, 0}]},
    {noreply, NewMap};

%% @doc 分层处理 重新设置层的最大值
handle_info(set_layer_max, Map = #map{max_pre_layer = MaxPreLayer}) ->
    {noreply, Map#map{max_pre_layer = max(500, MaxPreLayer)}};

%% 角色进入地图(外部传入的X,Y都不可信，需做?DX和?DY处理)(无需更新gx,gy，没有意义)
handle_info({role_enter, MapRole = #map_role{pid = Pid, conn_pid = ConnPid, name = _Name, x = X, y = Y, dir = Dir}, MapGridPid}, Map = #map{srv_id = SrvId, base_id = MapBaseId, res_id = ResId, grid_info = GridInfo, num = Num, width = W, height = H, dynamic_block = DynamicBlock}
) when is_pid(MapGridPid) ->
    case get({role, Pid}) of
        undefined ->
            case lists:keyfind(MapGridPid, 1, GridInfo) of
                {Gpid, Gnum} ->
                    Dx = ?DX(X, W),
                    Dy = ?DY(Y, H),
                    Mr = MapRole#map_role{grid_pid = Gpid, x = Dx, y = Dy},
                    put({role, Pid}, Mr), %% 保存角色数据
                    put(role_pids, [{ConnPid,Pid} | get(role_pids)]), %% 添加到角色索引中
                    put({role_ref, Pid}, erlang:monitor(process, Pid)), %% 增加角色进程监视器

                    %% 通知客户端切换地图
                    sys_conn:pack_send(ConnPid, 10210, {MapBaseId, ResId, Dx, Dy, Dir}),
                    %% 推送地图单位列表给客户端
                    sys_conn:pack_send(ConnPid, 10211, {MapBaseId, DynamicBlock}),
                    sys_conn:pack_send(ConnPid, 10220, {get(unit_list)}),
                    (get(map_grid_mode)):enter(Gpid, Mr), %% 加入到网格中

                    %% 如果有新建层，不同的更新方式
                    NewMap = Map#map{grid_info = lists:keyreplace(Gpid, 1, GridInfo, {Gpid, Gnum + 1}), num = Num + 1},
                    sync(NewMap),
                    ?DEBUG("角色[~ts]进入地图[~w]成功", [_Name, MapBaseId]),
                    role:apply(async, Pid, {?MODULE, apply_enter, [SrvId, MapBaseId, Gpid]}),
                    {noreply, NewMap};
                _ ->
                    ?ERR("角色[~ts]请求进入的地图层[~w]不存在", [_Name, MapGridPid]),
                    self() ! {role_enter, MapRole, undefined},
                    {noreply, Map}
            end;
        _ ->
            ?DEBUG("角色[~ts]进入地图失败，已经在地图中，不能重复进入", [_Name]),
            {noreply, Map}
    end;
handle_info({role_enter, MapRole = #map_role{pid = Pid, conn_pid = ConnPid, name = _Name, x = X, y = Y, dir = Dir}, _MapGridPid}, Map = #map{base_id = MapBaseId, res_id = ResId, grid_info = GridInfo, num = Num, max_pre_layer = MaxPreLayer, width = W, height = H, srv_id = SrvId}) ->
    case get({role, Pid}) of
        undefined ->
            {GridPid, GridNum} = get_layer(GridInfo, MaxPreLayer, Num),
            %% 如果该层已经达到最大数量，新开一个层
            {Gnew, Gpid, Gnum} = case GridNum >= MaxPreLayer of
                false -> {false, GridPid, GridNum};
                true ->
                    case grid_start(Map) of
                        {ok, NewGridPid} when NewGridPid =/= 0 -> {true, NewGridPid, 1};
                        _Err -> {false, GridPid, GridNum}
                    end
            end,

            Dx = ?DX(X, W),
            Dy = ?DY(Y, H),
            Mr = MapRole#map_role{grid_pid = Gpid, x = Dx, y = Dy},
            put({role, Pid}, Mr), %% 保存角色数据
            put(role_pids, [{ConnPid,Pid} | get(role_pids)]), %% 添加到角色索引中
            put({role_ref, Pid}, erlang:monitor(process, Pid)), %% 增加角色进程监视器

            %% 通知客户端切换地图
            sys_conn:pack_send(ConnPid, 10210, {MapBaseId, ResId, Dx, Dy, Dir}),
            %% 推送地图单位列表给客户端
            sys_conn:pack_send(ConnPid, 10220, {get(unit_list)}),
            (get(map_grid_mode)):enter(Gpid, Mr), %% 加入到网格中

            %% 如果有新建层，不同的更新方式
            NewMap = case Gnew of
                true -> Map#map{grid_info = GridInfo ++ [{Gpid, Gnum}], num = Num + 1};
                false -> Map#map{grid_info = lists:keyreplace(Gpid, 1, GridInfo, {Gpid, Gnum + 1}), num = Num + 1}
            end,
            sync(NewMap),
            ?DEBUG("角色[~ts]进入地图[~w]成功", [_Name, MapBaseId]),
            role:apply(async, Pid, {?MODULE, apply_enter, [SrvId, MapBaseId, Gpid]}),
            {noreply, NewMap};
        _ ->
            ?DEBUG("角色[~ts]进入地图失败，已经在地图中，不能重复进入", [_Name]),
            {noreply, Map}
    end;

%% 重新推送角色所在地图数据
handle_info({repush, ConnPid, RolePid}, Map = #map{base_id = MapBaseId, res_id = ResId}) ->
    case get({role, RolePid}) of
        Mr = #map_role{grid_pid = GridPid, x = X, y = Y, dir = Dir} ->
            put({role, RolePid}, Mr#map_role{conn_pid = ConnPid}),
            sys_conn:pack_send(ConnPid, 10210, {MapBaseId, ResId, X, Y, Dir}),
            sys_conn:pack_send(ConnPid, 10220, {get(unit_list)}),
            put(role_pids, [{ConnPid, RolePid} | lists:keydelete(RolePid, 2, get(role_pids))]), %% 从索引中删除
            (get(map_grid_mode)):repush(GridPid, Mr#map_role{conn_pid = ConnPid}); %% 加入到网格中
        _ ->
            role:stop(async, RolePid, kick, ?T("连接断开，请刷新重新登录"))
    end,
    {noreply, Map};

%% 添加事件监听器
handle_info({add_listener, Type, Pid}, State) when is_atom(Type) andalso is_pid(Pid) ->
    ?DEBUG("地图接收到事件增加：~w ~w", [Type, Pid]),
    case get({listener, Type}) of
        undefined -> put({listener, Type}, [Pid]);
        L -> put({listener, Type}, [Pid | L])
    end,
    {noreply, State};
handle_info({add_listener, _Type, _Pid}, State) ->
    {noreply, State};

%% 移除事件监听器
handle_info({remove_listener, Type, Pid}, State) ->
    ?DEBUG("地图接收到事件删除：~w ~w", [Type, Pid]),
    case get({listener, Type}) of
        undefined -> ignore;
        L -> put({listener, Type}, lists:delete(Pid, L))
    end,
    {noreply, State};

%% 更新ConnPid
handle_info({role_update_conn_pid, RolePid, ConnPid, NewConnPid}, Map) ->
    case get({role, RolePid}) of
        Mr = #map_role{x = X, y = Y, grid_pid = GridPid} ->
            put({role, RolePid}, Mr#map_role{conn_pid = NewConnPid}),
            put(role_pids, [{NewConnPid, RolePid} | lists:keydelete(RolePid, 2, get(role_pids))]), %% 从索引中删除
            (get(map_grid_mode)):update_conn_pid(GridPid, RolePid, X, Y, ConnPid, NewConnPid);
        _ -> ignore
    end,
    {noreply, Map};

%% 角色移动(无需更新Gx,Gy，没有意义)
handle_info({role_move, _RoleId, _RoleName, Rpid, _Sx, _Sy, Dx, Dy, Dir, IsPush}, Map = #map{width = _W, height = _H}) ->
    case get({role, Rpid}) of
        R = #map_role{grid_pid = GridPid, x = SrcX, y = SrcY} ->
            %% 消息之前已经判断
            %% Dx = ?DX(DestX, W),
            %% Dy = ?DY(DestY, H),
            %% ?INFO("~ts=================== ~w", [RoleName, Dir]),
            put({role, Rpid}, R#map_role{x = Dx, y = Dy, dir = Dir}),
            (get(map_grid_mode)):move(GridPid, {Rpid, SrcX, SrcY, Dx, Dy, Dir, IsPush});
        _ ->
            ?DEBUG("角色移动处理失败，该角色不在地图中")
    end,
    {noreply, Map};

%% 更新玩家信息
handle_info({role_update, GridPid, Mr}, Map = #map{base_id = _BaseId}) ->
    (get(map_grid_mode)):update(GridPid, Mr),
    {noreply, Map};

%% 广播数据
handle_info({send_to_all, Bin}, State) ->
    do_cast(get(role_pids), Bin),
    {noreply, State};

%% 全地图异步调用
handle_info({apply_async, MFA}, State) ->
    do_apply(get(role_pids), MFA),
    {noreply, State};

handle_info({'DOWN', _Ref, _Type, Rpid, _Reason}, Map) ->
    {noreply, do_leave(Map, erase({role, Rpid}))};

%% 角色离开地图
handle_info({role_leave, Rpid}, Map) ->
    case get({role, Rpid}) of
        undefined ->
            ?DEBUG("角色离开地图失败，该角色不在地图中"),
            {noreply, Map};
        _ ->
            {noreply, do_leave(Map, erase({role, Rpid}))}
    end;

%% 单位进入地图
handle_info({unit_enter, MapUnit = #map_unit{id = UnitId, name = _Name, x = X, y = Y}}, State = #map{width = W, height = H}) ->
    UnitList = get(unit_list),
    case lists:keyfind(UnitId, #map_unit.id, UnitList) of
        false ->
            ?DEBUG("地图单位[~w:~ts]进入了地图", [UnitId, _Name]),
            Dx = ?DX(X, W),
            Dy = ?DY(Y, H),
            Unit = MapUnit#map_unit{x = Dx, y = Dy},
            put(unit_list, [Unit | UnitList]),
            {ok, Msg} = proto_102:pack(10260, srv, MapUnit),
            do_cast(get(role_pids), Msg);
        _ ->
            ignore
    end,
    {noreply, State};

%% 单位移动
handle_info({unit_move, UnitId = {BattleId, Id}, _UnitBaseId, _UnitType, DestX, DestY, _Disabled}, State = #map{width = W, height = H}) ->
    UnitList = get(unit_list),
    NewState = case lists:keyfind(UnitId, #map_unit.id, UnitList) of
        false ->
            ?DEBUG("无效的移动操作"),
            State;
        N = #map_unit{name = _Name} ->
            %% ?DEBUG("[~ts]移动到了[~w:~w]", [_Name, Dx, Dy]),
            Dx = ?DX(DestX, W),
            Dy = ?DY(DestY, H),
            NewN = N#map_unit{x = Dx, y = Dy},
            put(unit_list, lists:keyreplace(UnitId, #map_unit.id, UnitList, NewN)),
            {ok, Msg} = proto_102:pack(10264, srv, {BattleId, Id, Dx, Dy}),
            do_cast(get(role_pids), Msg),
            State
    end,
    {noreply, NewState};

%% 更新单位信息(x,y不能被外部更新)
handle_info({unit_update, MapUnit = #map_unit{id = UnitId}}, State = #map{}) ->
    UnitList = get(unit_list),
    case lists:keyfind(UnitId, #map_unit.id, UnitList) of
        false -> ignore;
        #map_unit{x = X, y = Y} ->
            NewN = MapUnit#map_unit{x = X, y = Y},
            put(unit_list, lists:keyreplace(UnitId, #map_unit.id, UnitList, NewN)),
            {ok, Msg} = proto_102:pack(10266, srv, NewN),
            do_cast(get(role_pids), Msg)
    end,
    {noreply, State};

%% 单位离开地图
handle_info({unit_leave, UnitId}, State = #map{}) ->
    UnitList = get(unit_list),
    case lists:keyfind(UnitId, #map_unit.id, UnitList) of
        false ->
            ?DEBUG("离开地图失败:地图单位[~w]不在地图中", [UnitId]),
            {noreply, State};
        _Unit ->
            put(unit_list, lists:keydelete(UnitId, #map_unit.id, UnitList)),
            {ok, Msg} = proto_102:pack(10262, srv, UnitId),
            do_cast(get(role_pids), Msg),
            {noreply, State}
    end;

%% 定时检查层 当人数减少时 把不必要的层删除 使人数较少的层可以看到更多的人
handle_info(check_layer, Map = #map{num = RNum, max_pre_layer = MaxLayer, grid_info = GridInfo, layer_flag = LayerFlag}) ->
    LayerNum = length(GridInfo), %% 层数量
    N = MaxLayer div 2,
    NewMap = case LayerNum > 1 andalso (LayerNum - 1) * MaxLayer - N > RNum of
        true when LayerFlag >= 3 -> %% 当前多于一层且在减少一层情况下，还有半层以上人数可容纳，回收人数最少一层
            case lists:keysort(2, GridInfo) of
                [{Gpid, Num1}, {NextGPid, _Num2} | _] when Num1 < 20 -> %% 取人数最少层处理
                    Self = self(),
                    [role:apply(async, Pid, {?MODULE, role_switch_layer, [Self, Gpid, NextGPid]}) || {{role, Pid}, #map_role{grid_pid = GridPid}} <- get(), Gpid =:= GridPid],
                    Map#map{layer_flag = 0};
                _ ->
                    Map#map{layer_flag = LayerFlag + 1}
            end;
        true ->
            Map#map{layer_flag = LayerFlag + 1};
        _ ->
            Map#map{layer_flag = 0}
    end,
    {noreply, NewMap};

%% @doc 层切换
handle_info({switch_layer, RolePid, OldGPid, NewGPid}, Map = #map{grid_info = GridInfo}) ->
    case get({role, RolePid}) of
        OldMr = #map_role{grid_pid = OldGPid, rid = Rid, srv_id = SrvId, x = X, y = Y} ->
            case lists:keyfind(NewGPid, 1, GridInfo) of
                {NewGPid, NewGNum} ->
                    %% 离开原层处理
                    (get(map_grid_mode)):leave(OldGPid, RolePid, X, Y, Rid, SrvId),
                    %% 没有角色存在的层自动关闭
                    NewGridInfo = case lists:keyfind(OldGPid, 1, GridInfo) of
                        false ->
                            GridInfo;
                        {OldGPid, Gnum} when Gnum > 1 ->
                            lists:keyreplace(OldGPid, 1, GridInfo, {OldGPid, Gnum - 1});
                        _ ->
                            (get(map_grid_mode)):stop(OldGPid),
                            lists:keydelete(OldGPid, 1, GridInfo)
                    end,
                    %% 加入新层处理
                    Mr = OldMr#map_role{grid_pid = NewGPid},
                    put({role, RolePid}, Mr), %% 保存新角色数据
                    NewMap = Map#map{grid_info = lists:keyreplace(NewGPid, 1, NewGridInfo, {NewGPid, NewGNum + 1})},
                    (get(map_grid_mode)):enter(NewGPid, Mr), %% 加入到网格中
                    sync(NewMap),
                    {noreply, NewMap};
                _ -> %% 新层已不存在
                    role:apply(async, RolePid, {fun apply_switch_layer_fail/4, [self(), OldGPid, NewGPid]}),
                    {noreply, Map}
            end;
        _ ->
            {noreply, Map}
    end;

%% @doc 聊天，离线用
handle_info({say, _SayData}, Map) ->
    {noreply, Map};

%% 关闭地图
handle_info(stop, State) ->
    {stop, normal, State};

handle_info({'EXIT', _, normal}, Map) -> {noreply, Map};
handle_info(_Info, Map = #map{base_id = BaseId}) ->
    ?ERR("地图[~w]收到未知消息: ~w", [BaseId, _Info]),
    {noreply, Map}.

terminate(_Reason, #map{id = Id, grid_info = GridInfo, base_id = _BaseId}) ->
    lists:map(fun({Pid, _}) ->
                (get(map_grid_mode)):stop(Pid)
        end,
        GridInfo
    ),
    catch ets:delete(map_info, Id),
    %% ?INFO("关闭地图：Id:~w BaseId:~w", [Id, BaseId]),
    lists:foreach(
        fun(#map_unit{activity = Activity, id = UnitId}) when Activity =:= ?false ->
                catch ets:delete(unit_info, UnitId),
                ok;
            (_) -> skip
        end, get(unit_list)),
    ok.

code_change(_OldVsn, Map, _Extra) ->
    {ok, Map}.

%% ----------------------------------------------------
%% 私有函数
%% ----------------------------------------------------

%% 同步地图信息到ets中
sync(Map) -> ets:insert(map_info, Map).

%% 处理进入地图操作
do_enter(DestX, DestY, #map{width = W, height = H, base_id = BaseId}, _MapGridPid, _Role) when DestX < 0 orelse DestY < 0 orelse DestX > W orelse DestY > H ->
    ?ERR("进入地图[~w]坐标错误:DestX:~w DestY:~w width:~w height:~w", [BaseId, DestX, DestY, W, H]),
    {error, ?T("地图坐标错误")};
do_enter(DestX, DestY, #map{id = MapId, srv_id = SrvId, base_id = BaseId, pid = Pid, condition = Cond}, MapGridPid, Role = #role{pos = OldPos}) ->
    case role_cond:check(Cond, Role) of
        {false, #condition{msg = Msg}} ->
            {error, Msg};
        true ->
            %% 离开上一个地图
            {ok, Role1 = #role{pos = Pos}} = role_leave(Role),
            Dir = case {OldPos,  Pos} of
                {#pos{map_id = MapId, dir = Dir1}, _} -> Dir1;
                {_, #pos{dir = Dir1}} -> Dir1;
                _ -> 0
            end,
            %% @todo 处理进入地图时对角色的影响
            Pos1 = Pos#pos{srv_id = SrvId, map_id = MapId, map_bid = BaseId, map_pid = Pid, x = DestX, y = DestY, hidden = ?true, dir = Dir},
            %%取消角色打坐状态
            NRole = Role1#role{pos = Pos1},
            {ok, MapRole} = role_convert:do(map_role, NRole),
            Pid ! {role_enter, MapRole, MapGridPid},
            ?DEBUG("~ts==MapGridPid:~w",[Role#role.name, MapGridPid]),
            {ok, NRole}
    end.

%% 角色进入地图，异步更新grid_pid
apply_enter(Role = #role{pos = Pos = #pos{srv_id = SrvId, map_bid = BaseId}}, SrvId, BaseId, Gpid) ->
    Role1 = Role#role{pos = Pos#pos{map_grid_pid = Gpid}},
    Role2 = role_trigger:fire(#evt_enter_map{}, Role1),
    {ok, Role2};
apply_enter(#role{name = Name, pos = #pos{map_bid = BaseId, srv_id = SrvId0}}, SrvId, NewBaseId, _Gpid) ->
    ?ERR("角色[~ts]收到非当前地图信息: [~s:~w]=/=[~s:~w]", [Name, SrvId0, BaseId, SrvId, NewBaseId]),
    ok.

%% 处理离开地图操作
do_leave(Map, undefined) -> Map;
do_leave(Map = #map{grid_info = GridInfo, num = Num}, #map_role{grid_pid = GridPid, pid = Rpid, conn_pid = _ConnPid, rid = Rid, srv_id = SrvId, x = X, y = Y}) ->
    {Gpid, Gnum} = case lists:keyfind(GridPid, 1, GridInfo) of
        {GridPid, GridNum} -> {GridPid, GridNum - 1};
        false -> {0, 0}
    end,
    erlang:demonitor(get({role_ref, Rpid})),
    put(role_pids, lists:keydelete(Rpid, 2, get(role_pids))), %% 从索引中删除
    erase({role_ref, Rpid}), %% 删除角色进程监视器
    (get(map_grid_mode)):leave(GridPid, Rpid, X, Y, Rid, SrvId),
    %% 没有角色存在的层自动关闭
    NewMap = case GridInfo of
        [_, _ | _] when Gnum =< 0 -> %% 多于一层 则关闭层处理
            (get(map_grid_mode)):stop(GridPid),
            Map#map{grid_info = lists:keydelete(GridPid, 1, GridInfo), num = max(0, Num - 1)};
        _ ->
            Map#map{grid_info = lists:keyreplace(GridPid, 1, GridInfo, {Gpid, max(0, Gnum)}), num = max(0, Num - 1)}
    end,
    sync(NewMap),
    NewMap.

%% 发送广播数据
do_cast([], _Bin) -> ok;
do_cast([{0,_RolePid} | T], Bin) ->
    do_cast(T, Bin);
do_cast([{ConnPid,_RolePid} | T], Bin) ->
    ConnPid ! {send_data, Bin},
    do_cast(T, Bin).

%% 异步调用
do_apply([], _MFA) -> ok;
do_apply([{_ConnPid,RolePid} | T], MFA) ->
    role:apply(async, RolePid, MFA),
    do_apply(T, MFA).

%% 启动网络进程
grid_start(#map{id = MapId, base_id = BaseId, width = W, height = H}) ->
    %% ?DEBUG("[~w]新建了一个地图层", [BaseId]),
    (get(map_grid_mode)):start_link(#map_grid{map_id = MapId, base_id = BaseId, map_pid = self(), width = W, height = H}).

%% 获取人数最旧能进入层
get_layer([], _Max, _Num) -> {0, 9999999999};
get_layer([H | _T], Max, Num) when Num < Max -> H; %% 地图总人数小于单层人数 集于第一层
get_layer(LayerL, Max, Num) ->
    N = util:ceil(Num / Max), %% 需要层数
    L = lists:sublist(LayerL, 1, N), %% 取出需要层
    [H | _] = lists:keysort(2, L),  %% 取人数最少层
    H.

%% 计算2个位置的距离，不同地图则返回false -> {ok, {Dx, Dy}} | false
calc_distance(#pos{map_pid = MapPid, x = X1, y = Y1}, #pos{map_pid = MapPid, x = X2, y = Y2}) ->
    Dx = erlang:abs(?GX(X1) - ?GX(X2)),
    Dy = erlang:abs(?GY(Y1) - ?GY(Y2)),
    {ok, {Dx, Dy}};
calc_distance(_, _) -> false.

%% 初始化单位数据
create_unit([], _Map) ->
    ok;
create_unit([{Id, Bid, X, Y} | T], Map = #map{id = MapId}) ->
    case unit_data:get(Bid) of
        #unit_data{cli_create = ?true} -> skip;
        _ -> unit_mgr:create({?battle_id_normal, Id}, Bid, {MapId, X, Y}) 
    end,
    create_unit(T, Map).
