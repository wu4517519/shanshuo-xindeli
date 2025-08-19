%% ---------------------------------------
%% 集群客户端
%% @author cayleung@gmail.com
%% @end
%% ---------------------------------------
-module(cluster_cli).
-behaviour(gen_server).
-export([info/1, start_link/0, stop/0, init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).

-include("common.hrl").
-include("cluster.hrl").

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

stop() -> ok. 

info(Msg) -> ?MODULE ! Msg.

init([]) ->
%%    ?ECHO_MODULE_START,
    ets:new(srv_id, [set, named_table, public, {keypos, 1}]),
    sys_env:set(is_link_cluster, false),
    erlang:send_after(60000, self(), init),
    {ok, #srv{}}.

handle_call(_Request, _From, State) ->
    {reply, ok, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(init, State) ->
    case sys_env:get(start_finish) of %% 判断是否启动完成了
        undefined -> erlang:send_after(30000, self(), init);
        _ -> self() ! link 
    end,
    {noreply, State};

handle_info(link, Srv0) ->
    ?DEBUG("link!!"),
    Srv1 = #srv{
        id          = sys_lib:srv_id()
        ,full_id    = sys_lib:srv_full_id()
        ,type       = sys_env:get(server_type)
        ,pid        = self()
        ,platform   = sys_env:get(platform)
        ,node       = node()
        ,cookie     = erlang:get_cookie()
        ,ver        = sys_env:get(version)
        ,group_id   = sys_env:get(group_id)
        ,is_main    = sys_env:get(is_main)
    },
    case Srv0#srv.group_id =/= Srv1#srv.group_id orelse Srv0#srv.is_main =/= Srv1#srv.is_main of 
        true -> erlang:send_after(10000, self(), sync_self);
        _ -> skip 
    end,
    CenterNode = sys_env:get(center_node),
    CenterCookie =  sys_env:get(cookie),
    case erlang:is_atom(CenterCookie) 
        andalso CenterNode /= undefined andalso CenterCookie /= undefined 
        andalso CenterNode /= '' andalso CenterCookie /= '' 
    of
    true -> 
        util:set_timer(link, ?LINK_CENTER_NOTE_INTERVAL, link),
        erlang:set_cookie(CenterNode, CenterCookie),
        case net_adm:ping(CenterNode) of
        pong -> 
            erlang:monitor_node(CenterNode, true),  %% 
            erlang:send({cluster_srv, CenterNode}, {link, Srv1}),    %% 通知客户端节点接入
            {noreply, Srv1};
        pang -> 
            ?INFO("无法连接Node:~w，Cookie:~w!", [CenterNode, CenterCookie]),
            {noreply, Srv0}
        end;
    false -> 
        ?ERR("尚未配置中央服"),
        {noreply, Srv0}
    end;

handle_info({center_ver, Ver}, State) ->
    ?INFO("接收到中央服版本号:~s", [Ver]),
    sys_env:set(center_version, Ver),
    {noreply, State};

handle_info({ready, CenterVer}, State) ->
    sys_env:set(center_version, CenterVer),
    sys_env:set(is_link_cluster, true),
    util:unset_timer(link),
    ?INFO("连接中央服[~w]成功: center_ver=~s", [sys_env:get(center_node), CenterVer]),
    fire(center_connect),
    self() ! ping,         %% 通知客户端节点接入
    {noreply, State};

handle_info({ready_cli, Srvs}, State) ->
    ?INFO("ready_cli Srvs ~w", [Srvs]),
    %% 设置cookie，产生跨节点调用时可以自动连接
    [
        begin
            erlang:set_cookie(Node, sys_env:get(cookie)),
%%             erlang:set_cookie(Node, Cookie),
            [ets:insert(srv_id, {SubId, ID, Node}) || SubId <- FullId]
        end
        || #srv{id=ID, full_id=FullId, node=Node, cookie = _Cookie} <- Srvs
    ],
    cluster_group:sync(State, Srvs),
    {noreply, State};

%% 同步一次自己的信息给组进程
handle_info(sync_self, State) ->
    case sys_env:get(is_link_cluster) of 
        true ->
            cluster_group:sync(State, [State]),
            ?INFO("同步信息到自己组进程");
        _ -> skip 
    end,
    {noreply, State};

handle_info(ping, State) ->
    erlang:send({cluster_srv, sys_env:get(center_node)}, {ping, self()}),         %% 通知客户端节点接入
    {noreply, State};

handle_info(reply_ping, State) ->
    util:set_timer(ping, ?PING_INTERVAL, ping),
    {noreply, State};

handle_info({nodedown, Node}, State) ->
    case Node == sys_env:get(center_node) andalso sys_env:get(is_link_cluster) =:= true of
    true -> 
        self() ! link,
        sys_env:set(is_link_cluster, false),
        fire(center_disconnect),
        ?ELOG("本服与中央服断开连接~w", [Node]);
    false -> ignore
    end,
    {noreply, State};

handle_info({srv_leave, Srv = #srv{full_id = FullId}}, State) ->
    ?DEBUG("FullId ~w", [FullId]),
    [ets:delete(srv_id, SubId) || SubId <- FullId],
    cluster_group:leave(Srv),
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

%% @doc 连接以及断开中央服通知活动模块
fire(center_connect) ->
    cluster_lib:center_connect_callback(),
    ok;

fire(center_disconnect) ->
    ok.
