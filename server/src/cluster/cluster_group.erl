%% ---------------------------------------
%% 集群分组客户端
%% @author whjing2012
%% @end
%% ---------------------------------------
-module(cluster_group).
-behaviour(gen_server).
-export([sync/2, leave/1]).
-export([
    is_main/0
    , has_main/0
    , call_main/3
    , cast_main/3
    , group_cast/3
    , group_other_cast/3
    , call/4
    , cast/4
    , get_group/0
    , get_group_list/0
    , get_other_group_list/0
    , info/1
    , is_local_group/1
    , group_main_node/0
    , group_main_srvid/0
    , handle_repair/0
]).

-export([start_link/0, stop/0, init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-include("common.hrl").
-include("cluster.hrl").
-record(state, {
}
).

handle_repair() ->
    P = sys_env:get(platform),
    case get_group() of
        {true, CrossGroup = #cross_group{group_list = GroupList}} when (P =:= "symix" orelse P =:= "symix2") -> 
            GroupList1 = [S || S = #srv{platform = P1} <- GroupList, P =:= P1], 
            case lists:keyfind(?true, #srv.is_main, GroupList1) of
                MainSrv = #srv{} ->
                    ?INFO("分组修正处理：~w==>~w", [length(GroupList), length(GroupList1)]),
                    NewCrossGroup = CrossGroup#cross_group{main = MainSrv, group_list = GroupList1},
                    ets:insert(ets_cluster_group, NewCrossGroup);
                _ -> skip 
            end;
        _ -> skip 
    end.

%% 小组信息变化事件
-spec group_update_fire() -> ok.
group_update_fire() ->
%%    catch world_mgr:info(group_update),
    catch days_rank_mgr:info(cluster_open),
%%    catch sky_ladder_mgr:info(cluster_open),
    catch holiday_groupon:info(cluster_open),
    ok.

%% 请求组服务器
call_main(M, F, A) ->
    LocalNode = node(),
    case get_group() of
        {true, #cross_group{main = #srv{node = LocalNode}}} ->
            catch apply(M, F, A);
        {true, #cross_group{main = #srv{node = NodeName}}} ->
        case rpc:call(NodeName, M, F, A) of
                {badrpc, Reason} -> {false, Reason};
                Rtn -> Rtn
            end;
        _ ->
            {false, "服务尚未准备好, 无法获得信息"}
    end.

%% 异步组服务器
cast_main(M, F, A) ->
    LocalNode = node(),
    case get_group() of
        {true, #cross_group{main = #srv{node = LocalNode}}} ->
            catch apply(M, F, A);
        {true, #cross_group{main = #srv{node = NodeName}}} ->
            case rpc:cast(NodeName, M, F, A) of
                {badrpc, Reason} -> {false, Reason};
                Rtn -> Rtn
            end;
        _ ->
            {false, "服务尚未准备好, 无法获得信息"}
    end.

group_main_node() ->
    case get_group() of
        {true, #cross_group{main = #srv{node = MainNode}}} ->
            case net_adm:ping(MainNode) of
                pong ->
                    MainNode;
                pang ->
                    undefined
            end;
        _ ->
            undefined
    end.

group_main_srvid() ->
    case get_group() of
        {true, #cross_group{main = #srv{id = SrvId}}} ->
            SrvId;
        _ ->
            undefined
    end.

%% 组内广播
group_cast(M, F, A) ->
    apply(M, F, A),
    group_other_cast(M, F, A).

%% 组内广播给其他服
group_other_cast(M, F, A)->
    case get_group() of
        {true, #cross_group{group_list = GroupList}} ->
            LocalNode = node(),
            Connect = [Mr || Mr = #srv{node = NodeName} <- GroupList, NodeName =/= LocalNode],
            %% ?INFO("===~w==~w", [LocalNode, Connect]),
            %% apply(M, F, A),
            lists:foreach(fun(#srv{node = Node}) ->
                rpc:cast(Node, M, F, A)
                          end, Connect),
            true;
        {false, Reason} ->
            ?ERR("组内广播[~w ~w]时,无法获取组服务:~w",[M, F, Reason]),
            false
    end.

%% 同步单服
call(SrvId, M, F, A) ->
    case get_group() of
        {true, #cross_group{group_list = GroupList}} ->
            LocalNode = node(),
            case find_node(SrvId, GroupList) of
                {true, #srv{node = LocalNode}} ->
                    catch apply(M, F, A);
                {true, #srv{node = NodeName}} ->
                    case rpc:call(NodeName, M, F, A) of
                        {badrpc, Reason} -> {false, Reason};
                        Rtn -> Rtn
                    end;
                _ ->
                    ?ERR("无法在组内找到目标服务器"),
                    {false, "找不到目标服务器"}
            end;
        {false, Reason} ->
            {false, Reason}
    end.

%% 异步单服
cast(SrvId, M, F, A) ->
    case get_group() of
        {true, #cross_group{group_list = GroupList}} ->
            LocalNode = node(),
            case find_node(SrvId, GroupList) of
                {true, #srv{node = LocalNode}} ->
                    apply(M, F, A);
                {true, #srv{node = NodeName}} ->
                    rpc:cast(NodeName, M, F, A);
                _ ->
                    ?ERR("无法在组内找到目标服务器"),
                    ok
            end;
        {false, _Reason} ->
            ok
    end.

%% 当前服务器是否为主服务器
is_main() ->
    LocalNode = node(),
    case get_group() of
        {true, #cross_group{main = #srv{node = LocalNode}}} ->
            true;
        _ ->
            false
    end.

%% 判断当前分组是服有主服ID
has_main() ->
    LocalNode = node(),
    case get_group() of
        {true, #cross_group{main = #srv{node = LocalNode}}} ->
            true;
        {true, #cross_group{main = #srv{node = MainNode}}} ->
            case net_adm:ping(MainNode) of
                pong ->
                    true;
                pang ->
                    false
            end;
        _ -> false
    end.

%% 是否本组节点
is_local_group(Pid) when is_pid(Pid) ->
    is_local_group(node(Pid));
is_local_group(Node) when Node =:= node() ->
    true;
is_local_group({_, SrvId}) ->
    is_local_group(SrvId);
is_local_group(SrvId) when is_binary(SrvId) ->
    case sys_lib:is_local(SrvId) of 
        true -> true;
        _ ->
            case get_group() of 
                {true, #cross_group{group_list = GroupList}} ->
                    [1 || #srv{full_id = FullId} <- GroupList, lists:member(SrvId, FullId)] =/= [];
                _ -> 
                    false 
            end 
    end;
is_local_group(Node) ->
    case get_group() of 
        {true, #cross_group{group_list = GroupList}} ->
            [1 || #srv{node = Node1} <- GroupList, Node =:= Node1] =/= [];
        _ -> 
            false 
    end.

%% 查找对应节点信息
find_node(_SrvId, []) -> false;
find_node(SrvId, [M = #srv{id = SrvId} | _T]) ->
    {true, M};
find_node(SrvId, [M = #srv{full_id = FullId} | T]) ->
    case lists:member(SrvId, FullId) of
        true ->
            {true, M};
        false ->
            find_node(SrvId, T)
    end.


%% 同组节点同步(连接上的时候调用)
sync(Self, SrvList) ->
    [cluster_dynamic_group:srv_sync(Srv) || Srv <- SrvList],
    do_sync(Self, SrvList).
do_sync(#srv{group_id = 0}, _SrvList) -> ignore;
do_sync(Srv = #srv{group_id = GroupId, platform = P}, SrvList) ->
    SrvList1 = [S||S = #srv{group_id = Gid, platform = P1}<-SrvList, Gid =:= GroupId, P =:= P1],
    case SrvList1 of
        [_ | _] ->
            ?MODULE ! {sync, Srv, SrvList1};
        _ ->
            ok
    end.

%% 同组节点断开
leave(Srv = #srv{}) ->
    cluster_dynamic_group:srv_leave(Srv),
    ?MODULE ! {leave, Srv},
    ok.
%% @doc 获取组服务信息
get_group() ->
    case catch ets:lookup(ets_cluster_group, cross_group) of
        [CrossGroup = #cross_group{}] -> {true, CrossGroup};
        [] -> {false, "暂未连接服务, 无法获取信息"};
        _Err ->
            ?ERR("无法获取组服务信息:~w",[_Err]),
            {false, "服务正忙, 无法获取信息"}
    end.

get_group_list()->
    case get_group() of
        {true, #cross_group{group_list = GroupList}}->
            ServerIdList = [ServerId ||#srv{id=ServerId}<-GroupList],
            {true, ServerIdList};
        {false, Err} ->
            {false, Err}
    end.

get_other_group_list()->
    case get_group_list() of
        {true, ServerIdList} ->
            ServerId = game_lib:get_server_id(),
            ServerIdList1 = [ServerId1 || ServerId1<-ServerIdList, ServerId1 /= ServerId],
            {true, ServerIdList1};
        {false, Err} ->
            {false, Err}
    end.

info(Msg) ->
    ?MODULE ! Msg.

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

stop() -> ok. 

init([]) ->
    ?INFO("开始启动"),
    process_flag(trap_exit, true),
    ets:new(ets_cluster_group, [set, named_table, public, {keypos, 1}]),
    ets:new(zone_connect_node, [set, named_table, public, {keypos, 1}]),
    erlang:send_after(3600000, self(), check_connect_node),
    {ok, #state{}}.

handle_call(_Request, _From, State) ->
    {reply, ok, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

%% @doc 判断已连接节点
handle_info(check_connect_node, State) ->
    [ets:insert(zone_connect_node, {Node, 0}) || Node <- erlang:nodes(connected), not ets:member(zone_connect_node, Node)],
    erlang:send_after(3600000, self(), check_connect_node),
    {noreply, State};

%% 执行这个消息有两种情况，
%% 1，自己新加入的时候，GroupSrv是目前全部已存在的节点列表。
%% 2，其它节点连接上来时，这个时间GroupSrv仅仅是新加的节点，这时候需要把原来已经加入的节点也保存
handle_info({sync, Srv = #srv{id = _Id, group_id = GroupId}, GroupSrv}, State) ->
    ?DEBUG("sync ! GroupId ~w, GroupSrv ~w", [GroupId, GroupSrv]),
    GroupList =
    case get_group() of
        {true, #cross_group{group_list = GroupList1, group_id = GroupId}} -> GroupList1;
        _ -> []
    end,
    GroupSrv1 = merge_group_list(GroupSrv, [Srv]),
    NGroupSrv = merge_group_list(GroupList, GroupSrv1),
    %% NGroupSrv =
    %% case lists:keyfind(Id, #srv.id, GroupSrv1) of
    %%     #srv{} -> GroupSrv1;
    %%     _ -> [Srv|GroupSrv1]
    %% end,
    case lists:keyfind(?true, #srv.is_main, NGroupSrv) of
        MainSrv = #srv{} ->
            CrossGroup = #cross_group{group_id = GroupId, main = MainSrv, group_list = NGroupSrv},
            ets:insert(ets_cluster_group, CrossGroup),
            group_event(MainSrv, connect);
        _ ->
            CrossGroup = #cross_group{group_id = GroupId, main = undefined, group_list = NGroupSrv},
            ets:insert(ets_cluster_group, CrossGroup)
    end,
    group_update_fire(),
    {noreply, State};

handle_info({leave, #srv{id = Sid, group_id = GroupId}}, State) ->
    ?DEBUG("leave ! GroupId ~w", [GroupId]),
    case get_group() of
        {true, CrossGroup = #cross_group{group_id = GroupId, main = Main, group_list = GroupList}} ->
            NewGroupList = lists:keydelete(Sid, #srv.id, GroupList),
            NewMain = case Main of 
                #srv{id = Sid} -> undefined;
                _ -> Main 
            end,
            NewCrossGroup = CrossGroup#cross_group{group_list = NewGroupList, main = NewMain},
            ets:insert(ets_cluster_group, NewCrossGroup),
            ok;
        {true, _} ->
            ?ERR("组内信息不同步, 无法更新"),
            ok;
        {false, Reason} ->
            ?ERR("更新组内节点信息时, 无法获取组服务:~w",[Reason]),
            ok
    end,
    {noreply, State};

%% 收到节点更新
handle_info({update, Srv = #srv{group_id = GroupId, node = NodeName, is_main = IsMain}}, State) ->
    ?DEBUG("update ! GroupId ~w", [GroupId]),
    case get_group() of
        {true, CrossGroup = #cross_group{group_id = GroupId, main = Main, group_list = GroupList}} ->
            NewMain = case IsMain of
            %% 主服务器改变
                ?true ->
                    NodeName;
            %% 其他服务器改变
                ?false ->
                    Main
            end,
            NewGroupList = lists:keystore(NodeName, #srv.node, GroupList, Srv),
            NewCrossGroup = CrossGroup#cross_group{main = NewMain, group_list = NewGroupList},
            ets:insert(ets_cluster_group, NewCrossGroup),
            {noreply, State};
        {true, _} ->
            ?ERR("组内信息不同步, 无法更新"),
            {noreply, State};
        {false, Reason} ->
            ?ERR("更新组内节点信息时, 无法获取组服务:~w",[Reason]),
            {noreply, State}
    end;

handle_info(repair, State) ->
    GroupId = sys_env:get(group_id),
    case get_group() of
        {true, CrossGroup = #cross_group{group_list = GroupList, group_id = GroupId}} ->
            List = merge_group_list(GroupList, []),
            NewCrossGroup = CrossGroup#cross_group{group_list = List},
            ets:insert(ets_cluster_group, NewCrossGroup);
        {true, _} ->
            ets:delete_all_objects(ets_cluster_group);
        _ -> 
            skip 
    end,
    {noreply, State};

handle_info(_Info, State) ->
    ?ERR("未知消息~w", [_Info]),
    {noreply, State}.
terminate(normal, _State) ->
    util:unset_all_timer(),
    ok;
terminate(Reason, _State) ->
    util:unset_all_timer(),
    ?ERR("~w", [Reason]).
code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

group_event(#srv{node = Node}, Flag) ->
    group_event(Node, Flag);
group_event(_Node, connect) ->
    ?DEBUG("与组服务器[~w]建立连接",[_Node]),
    ok;
group_event(_Node, disconnect) ->
    ?DEBUG("与组服务器[~w]断开连接",[_Node]),
    ok.

merge_group_list([], List) ->
    List;
merge_group_list([S = #srv{id = Id} | T], List) ->
    cluster_lib:sync_connect_zone_node(S),
    case lists:keyfind(Id, #srv.id, List) of 
        false -> merge_group_list(T, [S | List]);
        _ -> merge_group_list(T, List)
    end.
