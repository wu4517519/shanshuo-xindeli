%% ---------------------------------------
%% 集群接口
%% @author whjing2012
%% @end
%% ---------------------------------------
-module(cluster_lib).
-export([
        type/0, ids/1, srvs/1, srv_ids/0, platforms/1,
        main_srv_id/1, is_local/1,
        split_srv_exec/3, split_by_srv/2,
        split_pid_exec/3, split_by_pid/2,
        split_plat_group_exec/4, split_by_plat_group/3,
        call/3, call/4, cast/4, send/3,
        is_normal_srv/0, is_link/0, link/0,
        center_connect_callback/0,
        is_same_center_ver/0, center_node/0,
        rpc_call/4, rpc_cast/4,
        is_connect_zone_node/1,
        sync_connect_zone_node/1
    ]
).
-include("common.hrl").
-include("cluster.hrl").

type() -> sys_env:get(server_type).

is_local(SrvId) ->
    sys_lib:is_local(SrvId).

%% @doc 判断是否为普通服务器（会用进程字典缓存
is_normal_srv() ->
    case get('@is_normal_srv') of
    undefined ->
        B = (sys_env:get(server_type) == zone),
        put('@is_normal_srv', B),
        B;
    Bool -> Bool
    end.

%% 判断与中央服版本是否一致
is_same_center_ver() ->
    sys_env:get(version) =:= sys_env:get(center_version).

%% @doc 判断是否连接中央服了
is_link() ->
    sys_env:get(is_link_cluster) == true.

link() ->
    IsLink = is_link(),
    case sys_env:get(server_type) of
    center -> ignore;
    _ when IsLink == false -> cluster_cli!link;
    _ -> ignore
    end.

%% ids(Mix) -> [SrvId]
%% Mix = {Flag, Item} | all
%% Flag = type | platform
%% Item = term()
%% SrvId = binary()
%% @doc 同步调用
ids(Mix) ->
    case sys_env:get(server_type) of
    center -> loop_ids(Mix);
    _ -> call(center, ?MODULE, ids, [Mix])
    end.

loop_ids(Type) ->
    [SrvId || #srv{id=SrvId} <- loop_srvs(Type)].

srvs(Mix) ->
    case sys_env:get(server_type) of
    center -> loop_srvs(Mix);
    _ -> call(center, ?MODULE, srvs, [Mix])
    end.

platforms(Mix) ->
    list_util:group_by(#srv.platform, srvs(Mix)).

loop_srvs({type, normal}) ->
    loop_srvs({type, zone});
loop_srvs({type, Type}) ->
    ets:match_object(srv, #srv{type=Type, _='_'});
loop_srvs({platform, Platform}) ->
    ets:match_object(srv, #srv{platform=Platform, _='_'});
loop_srvs({plat_group, SysFlag, PGroup}) ->
    [S || S <- ets:tab2list(srv), cluster_data:get_group(SysFlag, S#srv.platform) =:= PGroup];
loop_srvs(all) ->
    ets:tab2list(srv).

%% 获取全部子服的ID列表
%% srv_ids() -> [{Sid, MainSrvId, MainNode},...]
srv_ids() ->
    case sys_env:get(server_type) of
        center -> ets:tab2list(srv_id);
        _ -> call(center, ?MODULE, srv_ids, [])
    end.

%% 按PID分服执行
split_pid_exec(List, Pos, Fun) ->
    ZoneL = split_by_pid(List, Pos),
    [Fun(Z) || Z <- ZoneL].

%% 按PID分服
split_by_pid(List, Pos) ->
    do_split_by_pid(List, Pos, []).
do_split_by_pid([], _Pos, List) ->
    [{Node, lists:reverse(L)} || {Node, L} <- List];
do_split_by_pid([R | T], Pos, List) ->
    Pid = element(Pos, R),
    case catch node(Pid) of
        Node when is_atom(Node) ->
            NewList = case lists:keyfind(Node, 1, List) of
                false -> [{Node, [R]} | List];
                {Node, L1} -> lists:keyreplace(Node, 1, List, {Node, [R | L1]})
            end,
            do_split_by_pid(T, Pos, NewList);
        _ ->
            ?ERR("位置POS:~w 非法PId:~w", [Pos, Pid]),
            do_split_by_pid(T, Pos, List)
    end.

%% @doc 区分平台执行
-spec split_srv_exec([tuple()], Pos::pos_integer(), function()) -> ok.
split_srv_exec(List, Pos, Fun) ->
    ZoneL = split_by_srv(List, Pos),
    [Fun(Z) || Z <- ZoneL].

%% 按照区服拆分
split_by_srv(List, Pos) ->
    split_by_srv(List, Pos, []).
split_by_srv([], _Pos, List) ->
    [{Dest, lists:reverse(L)} || {Dest, L} <- List];
split_by_srv([R | T], Pos, List) ->
    SrvId1 =
    case is_function(Pos) of
        true -> Pos(R);
        _ ->
            case element(Pos, R) of
                {_, SrvId} -> SrvId;
                SrvId when is_binary(SrvId) -> SrvId
            end
    end,
    MainSrvId = case main_srv_id(SrvId1) of
        {ok, SrvId2} -> SrvId2;
        _ -> SrvId1
    end,
    NewList = case lists:keyfind(MainSrvId, 1, List) of
        false ->
            [{MainSrvId, [R]} | List];
        {MainSrvId, L1} ->
            lists:keyreplace(MainSrvId, 1, List, {MainSrvId, [R | L1]})
    end,
    split_by_srv(T, Pos, NewList).

%% 按平台组号拆分执行
split_plat_group_exec(List, SysFlag, Pos, Fun) ->
    ZoneL = split_by_plat_group(List, SysFlag, Pos),
    [Fun(Z) || Z <- ZoneL].

%% 按照平台组号拆分
split_by_plat_group(List, SysFlag, Pos) ->
    do_split_by_plat_group(List, SysFlag, Pos, []).
do_split_by_plat_group([], _SysFlag, _Pos, List) ->
    [{Group, lists:reverse(L)} || {Group, L} <- List];
do_split_by_plat_group([R | T], SysFlag, Pos, List) ->
    Group = case element(Pos, R) of
        PGroup when is_integer(PGroup) -> PGroup;
        {_, SrvId} -> cluster_data:get_group(SysFlag, SrvId);
        SrvId when is_binary(SrvId) -> cluster_data:get_group(SysFlag, SrvId)
    end,
    NewList = case lists:keyfind(Group, 1, List) of
        false ->
            [{Group, [R]} | List];
        {Group, L1} ->
            lists:keyreplace(Group, 1, List, {Group, [R | L1]})
    end,
    do_split_by_plat_group(T, SysFlag, Pos, NewList).

%% main_srv_id(SrvId) -> {ok, MainSrvId} | {error, Why}
%% @doc 获取合服后的srvid
main_srv_id(SrvId) ->
    case ets:lookup(srv_id, SrvId) of
    [{_, MainSrvId, _Node}] -> {ok, MainSrvId};
    _ ->
        case sys_lib:is_local(SrvId) of
            true -> {ok, sys_lib:srv_id()};
            _ -> {error, badsrv}
        end
    end.

%% 同步中央服请求
call(M, F, A) ->
    case sys_env:get(server_type) of
        center -> apply(M, F, A);
        _ -> call(center, M, F, A)
    end.

%% call(Mix, M, F, A) -> Res | {error, Reason} | {badrpc, Resaon}
%% Mix = center | srv() | SrvId | {Flag, Item} | all
%% Flag = type | platform | pid | node
%% Item = term()
%% @doc 同步调用
call(undefined, _M, _F, _A) -> {error, badsrv};
call(<<"center">>, M, F, A) -> call(center, M, F, A);
call(<<"center_", _/binary>>, M, F, A) -> call(center, M, F, A);
call(center, M, F, A) ->
    case center_node() of
    undefined ->
        {error, not_ready};
    CenterNode -> rpc:call(CenterNode, M, F, A, 20000)
    end;
call(#srv{node=Node}, M, F, A) ->
    rpc_call(Node, M, F, A);
call(SrvId, M, F, A) when is_binary(SrvId) ->
    case sys_lib:is_local(SrvId) of
        true -> apply(M, F, A);
        false ->
            case ets:lookup(srv_id, SrvId) of
                [{_, _MainSrvId, Node}] -> call({node, Node}, M, F, A);
                _ -> 
                    big_world_lib:call(SrvId, M, F, A)
            end
    end;
    %_ -> call(center, ?MODULE, call, [SrvId, M, F, A])
    %end;
call({node, Node}, M, F, A) ->
    rpc_call(Node, M, F, A);
call({pid, Pid}, M, F, A) ->
    rpc_call(node(Pid), M, F, A);
call(Mix, M, F, A) ->
    case sys_env:get(server_type) of
    center -> loop_call(loop_srvs(Mix), M, F, A, []);
    _ -> call(center, ?MODULE, call, [Mix, M, F, A])
    end.

loop_call([], _M, _F, _A, Res) -> lists:reverse(Res);
loop_call([S|T], M, F, A, Res) ->
    loop_call(T, M, F, A, [call(S, M, F, A)|Res]).

rpc_call(Node, M, F, A) when node() =:= Node -> %% 本服 直接调用处理
    apply(M, F, A);
rpc_call(Node, M, F, A) ->
    %% rpc:call(Node, M, F, A).
    case sys_env:get(server_type) =:= center orelse not is_link() orelse is_connect_zone_node(Node) of
        true ->
            rpc:call(Node, M, F, A, 20000);
        _ -> %% 不是中央服 经由中央服统一处理
            call(center, ?MODULE, rpc_call, [Node, M, F, A])
    end.

%% cast(Mix, M, F, A) -> Res | {error, Reason}
%% Mix = center | srv() | SrvId | all | {Flag, Item}
%% Flag = type | platform | pid | node
%% Item = term()
%% @doc 异步调用
cast(<<"center">>, M, F, A) -> cast(center, M, F, A);
cast(<<"center_", _/binary>>, M, F, A) -> cast(center, M, F, A);
cast(center, M, F, A) ->
    case center_node() of
    undefined -> {error, not_ready};
    CenterNode -> rpc:cast(CenterNode, M, F, A)
    end;
cast(#srv{node=Node}, M, F, A) ->
    rpc_cast(Node, M, F, A);
cast(SrvId, M, F, A) when is_binary(SrvId) ->
    %case sys_env:get(server_type) of
    %center ->
    case sys_lib:is_local(SrvId) of
        true -> apply(M, F, A);
        false ->
            case ets:lookup(srv_id, SrvId) of
                [{_, _MainSrvId, Node}] -> cast({node, Node}, M, F, A);
                _ -> 
                    big_world_lib:cast(SrvId, M, F, A)
            end
    end;
    %_ -> cast(center, ?MODULE, cast, [SrvId, M, F, A])
    %end;
cast({node, Node}, M, F, A) ->
    rpc_cast(Node, M, F, A);
cast({pid, Pid}, M, F, A) when node() =:= node(Pid) ->
    apply(M, F, A);
cast({pid, Pid}, M, F, A) ->
    rpc_cast(node(Pid), M, F, A);
cast(Mix, M, F, A) ->
    case sys_env:get(server_type) of
    center -> loop_cast(loop_srvs(Mix), M, F, A);
    _ -> cast(center, ?MODULE, cast, [Mix, M, F, A])
    end.

loop_cast([], _M, _F, _A) -> ok;
loop_cast([S|T], M, F, A) ->
    cast(S, M, F, A),
    loop_cast(T, M, F, A).

rpc_cast(Node, M, F, A) when Node =:= node() ->
    apply(M, F, A);
rpc_cast(Node, M, F, A) ->
    %% rpc:cast(Node, M, F, A).
    case sys_env:get(server_type) =:= center orelse not is_link() orelse is_connect_zone_node(Node) of
        true ->
            rpc:cast(Node, M, F, A);
        _ -> %% 不是中央服 经由中央服统一处理
            cast(center, ?MODULE, rpc_cast, [Node, M, F, A])
    end.

%% @doc 发送消息
%% @spec send(Mix, Dest, Msg) -> Res | {error, Reason}
send(Mix, Dest, Msg) -> cast(Mix, erlang, send, [Dest, Msg]).

%% 获取中央服节点
center_node() ->
    case is_same_center_ver() of
        true -> sys_env:get(center_node);
        _ -> undefined
    end.
%% 中央服连接成功回调
%% 注意这里面不能报错！
center_connect_callback() ->
    catch guild_war_mgr:info(sync_data),
    catch arena_elite_mgr:info(sync_data),
    catch group_control_mgr:reload(),
    catch cluster_dynamic_group:sync_data(),
    catch arena_peak_champion_mgr:info(cluster_ready),
    catch holiday_arena_team_mgr:info(cluster_ready),
%%    catch holiday_snatch_mgr:info({sync_data, cluster}),
    catch rank_mgr:info({all_info, sync_group_rank}),
    ok.

%% 判断是否直接连通节点
is_connect_zone_node(Node) ->
    ets:member(zone_connect_node, Node).

%% 同步直接连通节点
sync_connect_zone_node(#srv{node = Node}) ->
    do_sync_connect_zone_node(Node);
sync_connect_zone_node(SrvId) ->
    case ets:lookup(srv_id, SrvId) of
        [{_, _MainSrvId, Node}] -> do_sync_connect_zone_node(Node);
        _ -> pass 
    end.
do_sync_connect_zone_node(Node) when Node =:= node() -> pass;
do_sync_connect_zone_node(Node) ->
    ets:insert(zone_connect_node, {Node, 1}).
