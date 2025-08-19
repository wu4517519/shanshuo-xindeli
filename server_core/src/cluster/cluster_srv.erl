%% ---------------------------------------
%% 集群服务端
%% @author cayleung@gmail.com
%% @end
%% ---------------------------------------
-module(cluster_srv).
-behaviour(gen_server).
-export([]).
-export([start_link/0, stop/0, init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-include("common.hrl").
-include("cluster.hrl").
-record(state, {ver}).

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

stop() -> ok. 

other_srvs(Node, _Platform) ->
    [XSrv||XSrv=#srv{node=XNode} <- ets:tab2list(srv), XNode /= Node].

init([]) ->
    %?ECHO_MODULE_START,
    process_flag(trap_exit, true),
    net_kernel:monitor_nodes(true, [{node_type, all}]),
    ets:new(srv, [ordered_set, named_table, public, {keypos, #srv.id}]),
    ets:new(srv_id, [set, named_table, public, {keypos, 1}]),
    ets:new(srv_ver, [ordered_set, named_table, public, {keypos, #srv.id}]), %% 其它版本
    {ok, #state{ver = sys_env:get(version)}}.

handle_call(_Request, _From, State) ->
    {reply, ok, State}.
handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info({link, Srv=#srv{id=ID, full_id=FullId, node=Node, group_id = GroupId, ver=Ver, pid=Pid, platform=Platform}}, State = #state{ver = Ver}) ->
    ets:delete(srv_ver, ID),
    case ets:lookup(srv, ID) of
        [Srv] ->
            ?DEBUG("服务器[~s]已经存在", [ID]);
        [OldSrv] ->
            ets:insert(srv, Srv),
            [ets:insert(srv_id, {SubId, ID, Node}) || SubId <- FullId],
            OtherSrvs = other_srvs(Node, Platform),
            erlang:send(Pid, {center_ver, Ver}),   %% 通知新节点，当前中央服版本号
            erlang:send(Pid, {ready_cli, OtherSrvs}),   %% 通知新节点，其他的节点
            [erlang:send(XPid, {srv_leave, OldSrv})||#srv{pid=XPid} <- OtherSrvs],    %% 通知现有的节点，节点离开
            [erlang:send(XPid, {ready_cli, [Srv]})||#srv{pid=XPid} <- OtherSrvs],    %% 通知现有的节点，新开了节点
            ?INFO("服务器[~s]信息变化:~w", [ID, GroupId]);
        [] -> 
            ets:insert(srv, Srv),
            [ets:insert(srv_id, {SubId, ID, Node}) || SubId <- FullId],
            erlang:send(Pid, {ready, Ver}),
            %% erlang:send(Pid, {center_ver, Ver}),   %% 通知新节点，当前中央服版本号
            OtherSrvs = other_srvs(Node, Platform),
            erlang:send(Pid, {ready_cli, OtherSrvs}),   %% 通知新节点，其他的节点
            [erlang:send(XPid, {ready_cli, [Srv]})||#srv{pid=XPid} <- OtherSrvs],    %% 通知现有的节点，新开了节点
            ?INFO("服务器[~s]~w接入成功~p", [ID, Node, Ver])
    end,
    {noreply, State};
handle_info({link, Srv = #srv{id=ID, node=Node, ver=Ver1, group_id = GroupId, pid = Pid}}, State = #state{ver = Ver2}) when GroupId > 0 ->
    ?INFO("节点[~w:~w]版本号与中央服不一致:~s=/=~s", [ID, Node, Ver1, Ver2]),
    case ets:lookup(srv_ver, ID) of
        [Srv] -> skip;
        [OldSrv = #srv{group_id = GroupId0, ver = Ver0}] when Ver0 =/= Ver1 ->
            OtherSrvs0 = [S || S = #srv{ver = Ver3, group_id = GroupId3} <- ets:tab2list(srv_ver), Ver0 =:= Ver3, GroupId0 =:= GroupId3, GroupId3 > 0],
            [erlang:send(XPid, {srv_leave, OldSrv})||#srv{pid=XPid} <- OtherSrvs0],    %% 通知现有的节点，节点离开
            OtherSrvs = [S || S = #srv{ver = Ver3, group_id = GroupId3} <- ets:tab2list(srv_ver), Ver1 =:= Ver3, GroupId =:= GroupId3, GroupId3 > 0],
            erlang:send(Pid, {ready_cli, OtherSrvs}),   %% 通知新节点，其他的节点
            [erlang:send(XPid, {ready_cli, [Srv]})||#srv{pid=XPid} <- OtherSrvs],    %% 通知现有的节点，新开了节点
            ets:insert(srv_ver, Srv);
        _ ->
            OtherSrvs = [S || S = #srv{ver = Ver3, group_id = GroupId3} <- ets:tab2list(srv_ver), Ver1 =:= Ver3, GroupId =:= GroupId3, GroupId3 > 0],
            erlang:send(Pid, {ready_cli, OtherSrvs}),   %% 通知新节点，其他的节点
            [erlang:send(XPid, {ready_cli, [Srv]})||#srv{pid=XPid} <- OtherSrvs],    %% 通知现有的节点，新开了节点
            ets:insert(srv_ver, Srv) 
    end,
    {noreply, State};
handle_info({link, #srv{id=ID, node=Node, ver=Ver1}}, State = #state{ver = Ver2}) ->
    ?INFO("节点[~w:~w]版本号与中央服不一致:~s=/=~s", [ID, Node, Ver1, Ver2]),
    {noreply, State};

handle_info({ping, Pid}, State) ->
    erlang:send(Pid, reply_ping),
    {noreply, State};

handle_info({nodeup, _Node}, State) ->
    {noreply, State};
handle_info({nodeup, _Node, _}, State) ->
    {noreply, State};

handle_info({nodedown, Node}, State) ->
    do_nodedown(Node),
    {noreply, State};
handle_info({nodedown,Node, _}, State) ->
    do_nodedown(Node),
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

do_nodedown(Node) ->
    case ets:match_object(srv, #srv{node=Node, _='_'}) of
    [] -> ignore;
    [Srv = #srv{id=ID, full_id=FullId}|_] ->
        ets:delete(srv, ID),
        send_to_all({srv_leave, Srv}),
        [ets:delete(srv_id, SubId) || SubId <- FullId],
        ?INFO("服务器[~s]~w断开连接", [ID, Node])
    end,
    case ets:match_object(srv_ver, #srv{node=Node, _='_'}) of
        [] -> skip;
        [Srv1 = #srv{id = ID1, group_id = GroupId1, ver = Ver1}] ->
            ets:delete(srv_ver, ID1),
            [erlang:send(XPid, {srv_leave, Srv1})||#srv{pid=XPid, group_id = Group2, ver = Ver2} <- ets:tab2list(srv_ver), GroupId1 =:= Group2, Ver1 =:= Ver2, Group2 > 0],    %% 通知现有的节点，新开了节点
            ?INFO("服务器[~s]~w断开连接", [ID1, Node])
    end.

send_to_all(Msg) ->
    AllSrv = ets:tab2list(srv),
    [erlang:send(XPid, Msg)||#srv{pid=XPid} <- AllSrv].    %% 通知现有的节点，新开了节点
