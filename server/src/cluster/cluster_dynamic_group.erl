%%----------------------------------------------------
%% 集群动态分组 （本地管理进程)
%% 
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(cluster_dynamic_group).
-behaviour(gen_server).
-export([
    push/0
    ,is_main/1
    ,has_main/1
    ,call_main/4
    ,cast_main/4
    ,group_main_node/1
    ,group_main_srvid/1
    ,group_cast/4
    ,group_other_cast/4
    ,get_group/1
]).
-export([sync_data/0, sync_data/1, sync_world_lev/0]).
-export([srv_leave/1, srv_sync/1]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {}).
-include("common.hrl").
-include("cluster.hrl").
-include("cluster_dynamic_group.hrl").
-include("mail.hrl").
-include("rank.hrl").

%% @doc 推送动态跨服信息
-spec push() -> ok.
push() ->
    {StartTime, EndTime} = 
    case sys_env:get(cluster_dynamic_group_state) of 
        #{start_time := StartTime1, end_time := EndTime1} when EndTime1 > 0 -> 
            {StartTime1, EndTime1};
        _ ->
            Now = date:unixtime(),
            {Week, Hour, Minu, Sec} = cluster_dynamic_group_data:get_const(reset_time),
            EndTime1 = Now + date:week_next_diff([Week], {Hour, Minu, Sec}),
            {Now, EndTime1}
    end,
    SrvId = sys_env:get(server_id),
    SrvList =
    case ets:lookup(cluster_dynamic_srv, {?cluster_group_type_normal, SrvId}) of 
        [#cluster_dynamic_srv{list = List, mode = ?cluster_group_mode_rand}] ->
            to_cli(List, ?cluster_group_type_normal, []);
        _ ->
            []
    end,
    sys_conn:pack_send(22150, {StartTime, EndTime, SrvList}),
    ok.
to_cli([], _Type, L) ->
    lists:reverse(L);
to_cli([SrvId | T], Type, L) ->
    case ets:lookup(cluster_dynamic_srv, {Type, SrvId}) of 
        [#cluster_dynamic_srv{name = Name, world_lev = WorldLev, open_time = OpenTime}] ->
            Data = {SrvId, Name, WorldLev, OpenTime},
            to_cli(T, Type, [Data | L]);
        _ ->
            case cluster_lib:call(center, ets, lookup, [cluster_dynamic_srv, {Type, SrvId}]) of 
                [#cluster_dynamic_srv{name = Name, world_lev = WorldLev, open_time = OpenTime}] ->
                    Data = {SrvId, Name, WorldLev, OpenTime},
                    to_cli(T, Type, [Data | L]);
                _Err ->
                    ?ERR("请求服务器[~s]信息失败:~w", [SrvId, _Err]),
                    Data = {SrvId, <<>>, 0, 0},
                    to_cli(T, Type, [Data | L]) 
            end 
    end.

%% 小组信息变化事件
-spec group_update_fire(Type::non_neg_integer(), true | false) -> ok.
group_update_fire(_, true) -> %% 主服连接上
    catch sky_ladder_mgr:info(cluster_open),
    catch guild_rank:info(sync_group_rank),
    catch arena_cluster_mgr:info(cluster_open),
    %% catch adventure_mine_mgr:info(cluster_main),
    catch arena_team_mgr:info(cluster_main),
    catch rank_mgr:info({all_info, sync_group_rank});
group_update_fire(_, _IsMain) ->
    catch sky_ladder_mgr:info(cluster_open),
    catch arena_cluster_mgr:info(cluster_open),
    ok.

%% 小组信息重置
-spec group_reset_fire(#cluster_dynamic_srv{}, [#cluster_dynamic_srv{}], IsMain::boolean()) -> ok.
group_reset_fire(_NewSrv, [], _IsMain) -> %% 首次开通跨服
    catch sky_ladder_mgr:info(cluster_open),
    catch guild_rank:info(sync_group_rank),
    catch rank_mgr:info({all_info, sync_group_rank}),
    catch arena_cluster_mgr:info(cluster_open),
    catch arena_cluster_mgr:info(re_sync_robot_to_main_zone),
    catch home_mgr:info(re_sync_rand_to_main_zone),
    %% catch adventure_mine_mgr:info(re_sync_robot_to_main_zone),
    %% catch adventure_mine_mgr:info(cluster_change),
    catch arena_cluster_champion_mgr:info(cluster_change),
    ?INFO("首次开通跨服");
group_reset_fire(#cluster_dynamic_srv{list = SrvList, time = Time, mode = Mode}, [#cluster_dynamic_srv{list = SrvList1, time = Time1}], IsMain) when Time =/= Time1 -> %% 重新分配
    case Mode of 
        ?cluster_group_mode_rand ->
            mail:global_send(#gmail{id = {cluster,1}, end_time = date:unixtime() + ?day_s(2), subject = ?T("跨服时空重置"), content = ?T("亲爱的冒险者大人，本次跨服组已进行重组，跨服天梯、公会战将按照新分组进行匹配，详情可前往主城-跨服时空查看"), conds = [{minlev,30}]});
        _ -> pass 
    end,
    catch sky_ladder_mgr:info(clear_data),
    catch sky_ladder_mgr:info(cluster_open),
    rank_mgr:clear(?rank_cross_types),
    catch guild_rank:info(sync_group_rank),
    catch rank_mgr:info({all_info, sync_group_rank}),
    catch arena_cluster_mgr:info(clear_data),
    catch arena_cluster_mgr:info(cluster_open),
    catch arena_cluster_mgr:info(re_sync_robot_to_main_zone),
    catch home_mgr:info(clear_data),
    catch home_mgr:info(re_sync_rand_to_main_zone),
    %% catch adventure_mine_mgr:info(re_sync_robot_to_main_zone),
    %% catch adventure_mine_mgr:info(cluster_change),
    catch arena_cluster_champion_mgr:info(cluster_change),
    ?INFO("动态跨服信息重新分配~w => ~w", [SrvList, SrvList1]);
group_reset_fire(_NewSrv, _OldSrv, _IsMain) ->
    ok.

%% @doc 当前服务器是否为主服务器
-spec is_main(pos_integer()) -> true | false.
is_main(Type) ->
    SrvId = sys_env:get(server_id),
    case get_group(Type) of 
        {true, #cluster_dynamic_local_group{main = SrvId}} -> true;
        _ -> false 
    end.

%% @doc 判断当前分组是服有主服ID
-spec has_main(pos_integer()) -> true | false.
has_main(Type) ->
    SrvId = sys_env:get(server_id),
    case get_group(Type) of 
        {true, #cluster_dynamic_local_group{main = SrvId}} -> true;
        {true, #cluster_dynamic_local_group{main = MainSrvId}} when MainSrvId =/= undefined -> 
            case ets:lookup(srv_id, MainSrvId) of
                [{_, _MainSrvId, MainNode}] -> 
                    case net_adm:ping(MainNode) of
                        pong ->
                            true;
                        pang ->
                            false
                    end;
                _ ->false 
            end;
        _ -> false 
    end.

%% @doc 请求组服务器
call_main(Type, M, F, A) ->
    SrvId = sys_env:get(server_id),
    case get_group(Type) of
        {true, #cluster_dynamic_local_group{main = SrvId}} ->
            catch apply(M, F, A);
        {true, #cluster_dynamic_local_group{main = MainSrvId}} when MainSrvId =/= undefined ->
            cluster_lib:call(MainSrvId, M, F, A);
        _ ->
            {false, "服务尚未准备好, 无法获得信息"}
    end.

%% @doc 异步组服务器
cast_main(Type, M, F, A) ->
    SrvId = sys_env:get(server_id),
    case get_group(Type) of
        {true, #cluster_dynamic_local_group{main = SrvId}} ->
            catch apply(M, F, A);
        {true, #cluster_dynamic_local_group{main = MainSrvId}} when MainSrvId =/= undefined ->
            cluster_lib:cast(MainSrvId, M, F, A);
        _ ->
            {false, "服务尚未准备好, 无法获得信息"}
    end.

%% 主服节点名
group_main_node(Type) ->
    case get_group(Type) of
        {true, #cluster_dynamic_local_group{main = MainSrvId}} when MainSrvId =/= undefined ->
            case ets:lookup(srv_id, MainSrvId) of
                [{_, _MainSrvId, MainNode}] -> 
                    case net_adm:ping(MainNode) of
                        pong ->
                            MainNode;
                        pang ->
                            undefined
                    end;
                _ -> undefined
            end;
        _ ->
            undefined
    end.

%% 主服服务器id
group_main_srvid(Type) ->
    case get_group(Type) of
        {true, #cluster_dynamic_local_group{main = MainSrvId}} -> MainSrvId;
        _ -> undefined 
    end.

%% @doc 组内广播
group_cast(Type, M, F, A) ->
    apply(M, F, A),
    group_other_cast(Type, M, F, A).

%% 组内广播给其它服
group_other_cast(Type, M, F, A) ->
    case get_group(Type) of
        {true, #cluster_dynamic_local_group{list = List}} ->
            SrvId = sys_env:get(server_id),
            [cluster_lib:cast(SrvId1, M, F, A) || SrvId1 <- List, SrvId1 =/= SrvId],
            true;
        _ ->
            ?ERR("~w 组内广播[~w ~w]时,无法获取组服务",[Type, M, F]),
            false 
    end.

%% @doc 获取组信息
get_group(Type) ->
    case ets:lookup(cluster_dynamic_local_group, Type) of
        [G] -> {true, G};
        [] -> {false, "暂未连接服务, 无法获取信息"};
        _Err ->
            ?ERR("~w无法获取组服务信息:~w",[Type, _Err]),
            {false, "服务正忙, 无法获取信息"}
    end.

%% @doc 同步数据信息
sync_data() ->
    [sync_data(Type) || Type <- ?cluster_group_type_list].

sync_data(Type) ->
    info({sync_data, Type}).

%% @doc 服断开
srv_leave(Srv) ->
    [info({srv_leave, Type, Srv}) || Type <- ?cluster_group_type_list],
    ok.

%% @doc 服同步
srv_sync(Srv = #srv{}) ->
    [info({srv_sync, Type, Srv}) || Type <- ?cluster_group_type_list],
    ok.

%% @doc 同步世界等级
sync_world_lev() ->
    [info({sync_world_lev, Type}) || Type <- ?cluster_group_type_list],
    ok.

%% @doc IFNO信息请求
info(Info) -> ?MODULE ! Info.

%% @doc CAST信息请求
cast(Info) -> gen_server:cast(?MODULE, Info).

%% @doc CALL同步调用
call(Info) ->
    ?CALL(?MODULE, Info).

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

init([]) ->
    ?INFO("[~w] 正在启动...", [?MODULE]),
    d_ets_lib:new_d_ets(cluster_dynamic_srv, "dets/cluster_dynamic_srv_new.dets", #cluster_dynamic_srv.id, set),
    ets:new(cluster_dynamic_local_group, [set, named_table, public, {keypos, #cluster_dynamic_local_group.type}]),
    ets:new(cluster_dynamic_srv_id, [set, named_table, public, {keypos, 1}]),
    case sys_env:get(platform) of 
        "verifyios" ->
            SelfSrvId = sys_env:get(server_id),
            dets:insert(cluster_dynamic_srv, #cluster_dynamic_srv{id = {?cluster_group_type_normal, SelfSrvId}, main_srv = SelfSrvId, list = [SelfSrvId]});
        _ -> skip 
    end,
    d_ets_lib:load_dets_to_ets(cluster_dynamic_srv, fun(Srv = #cluster_dynamic_srv{id = {Type, _}, main_srv = MainSrvId, list = List}) ->
         [ets:insert(cluster_dynamic_srv_id, {{Type, SrvId}, MainSrvId}) || SrvId <- List],
         load_group_srv_info(List, MainSrvId, #cluster_dynamic_local_group{type = Type}),
         {ok, Srv}  
    end),
    process_flag(trap_exit, true),
    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

%% 服务器合并处理
handle_info(srv_merge, State) ->
    SrvId = sys_env:get(server_id),
    Type = ?cluster_group_type_normal,
    cluster_lib:cast(center, ets, insert, [merge_srv_id, {SrvId, date:unixtime()}]),
    case ets:lookup(cluster_dynamic_srv, {Type, SrvId}) of 
        [] -> 
            ?INFO("当前没有跨服信息", []);
        [_] ->
            erlang:send_after(60000, self(), notify_srv_merge),
            ?INFO("存在跨服信息");
        _ ->
            erlang:send_after(60000, self(), notify_srv_merge),
            ?INFO("获取跨服信息失败") 
    end,
    {noreply, State};

%% 通知服务器合并
handle_info(notify_srv_merge, State) ->
    SrvId = sys_env:get(server_id),
    ?INFO("通知中央服，服务器即将做合服处理:~s", [SrvId]),
    cluster_lib:cast(center, c_cluster_dynamic_group, info, [{srv_merge, SrvId}]),
    {noreply, State};

%% 接收到合服跨服消息清理处理
handle_info(merge_clear, State) ->
    ?INFO("接收到跨服消息清理"),
    merge_before_stat:cluster_clear(),
    d_ets_lib:clear_d_ets(cluster_dynamic_srv),
    ets:delete_all_objects(cluster_dynamic_local_group),
    ets:delete_all_objects(cluster_dynamic_srv_id),
    {noreply, State};

%% 主服接收到合服跨服消息清理处理
handle_info({merge_clear, SrvList}, State) ->
    ?INFO("接收到跨服消息清理:~w", [SrvList]),
    SrvId = sys_env:get(server_id),
    Type = ?cluster_group_type_normal,
    case ets:lookup(cluster_dynamic_srv, {Type, SrvId}) of 
        [Srv] when SrvList =/= [] ->
            [NewMainSrvId | _] = SrvList,
            merge_before_stat:switch_main_srv(old_main, Srv, Srv#cluster_dynamic_srv{main_srv = NewMainSrvId, list = SrvList});
        _ -> pass 
    end,
    merge_before_stat:cluster_clear(),
    d_ets_lib:clear_d_ets(cluster_dynamic_srv),
    ets:delete_all_objects(cluster_dynamic_local_group),
    ets:delete_all_objects(cluster_dynamic_srv_id),
    {noreply, State};

%% @doc 接收到跨服信息变化
handle_info({merge_update, Srv = #cluster_dynamic_srv{id = {Type, _}, main_srv = MainSrvId, list = List}}, State) ->
    ?INFO("接收到跨服信息变化:~w", [Srv]),
    d_ets_lib:save_d_ets(cluster_dynamic_srv, Srv),
    ets:match_delete(cluster_dynamic_srv_id, {{Type, '_'}, '_'}),
    [ets:insert(cluster_dynamic_srv_id, {{Type, SrvId1}, MainSrvId}) || SrvId1 <- List],
    load_group_srv_info(List, MainSrvId, #cluster_dynamic_local_group{type = Type}),
    {noreply, State};

%% @doc 接收到跨服主服信息变化
handle_info({merge_main_switch, Srv = #cluster_dynamic_srv{id = {Type, SrvId}, main_srv = MainSrvId, list = List}}, State) ->
    ?INFO("接收到跨服主服信息变化:~w", [Srv]),
    case ets:lookup(cluster_dynamic_srv, {Type, SrvId}) of 
        [OldSrv] when SrvId =:= MainSrvId ->
            merge_before_stat:switch_main_srv(new_main, OldSrv, Srv);
        [OldSrv] ->
            merge_before_stat:switch_main_srv(zone, OldSrv, Srv);
        _ -> pass 
    end,
    d_ets_lib:save_d_ets(cluster_dynamic_srv, Srv),
    ets:match_delete(cluster_dynamic_srv_id, {{Type, '_'}, '_'}),
    [ets:insert(cluster_dynamic_srv_id, {{Type, SrvId1}, MainSrvId}) || SrvId1 <- List],
    load_group_srv_info(List, MainSrvId, #cluster_dynamic_local_group{type = Type}),
    {noreply, State};

%% GM清数据
handle_info(gm_clear, State) ->
    ?INFO("GM清空数据"),
    d_ets_lib:clear_d_ets(cluster_dynamic_srv),
    ets:delete_all_objects(cluster_dynamic_local_group),
    ets:delete_all_objects(cluster_dynamic_srv_id),
    {noreply, State};

%% 信息同步处理
handle_info({sync_data, Type}, State) ->
    case sys_env:get(srv_merge_flag) of 
        1 -> pass; %% 开始合服 不再同步数据 避免主服切换引起数据清除处理
        _ ->
            ?INFO("开始同步分组信息:~w", [Type]),
            case cluster_lib:call(center, sys_env, get, [cluster_dynamic_group_state]) of 
                StateInfo = #{} ->
                    ?INFO("同步状态信息成功:~w", [StateInfo]),
                    sys_env:save(cluster_dynamic_group_state, StateInfo);
                _ -> pass 
            end,
            SrvId = sys_env:get(server_id),
            case cluster_lib:call(center, ets, lookup, [cluster_dynamic_srv, {Type, SrvId}]) of 
                [Srv = #cluster_dynamic_srv{list = List, main_srv = MainSrvId, mode = Mode}] ->
                    sys_env:save(cluster_dynamic_group_mode, Mode),
                    case ets:lookup(cluster_dynamic_srv, {Type, SrvId}) of 
                        [Srv] ->
                            ?INFO("分组信息没有变化type=~w", [Type]);
                        OldInfo -> %% 数据变化
                            ?INFO("分组信息变化，同步完成type=~w", [Type]),
                            d_ets_lib:save_d_ets(cluster_dynamic_srv, Srv),
                            ets:match_delete(cluster_dynamic_srv_id, {{Type, '_'}, '_'}),
                            [ets:insert(cluster_dynamic_srv_id, {{Type, SrvId1}, MainSrvId}) || SrvId1 <- List],
                            load_group_srv_info(List, MainSrvId, #cluster_dynamic_local_group{type = Type}),
                            group_reset_fire(Srv, OldInfo, SrvId =:= MainSrvId)
                    end;
                [] ->
                    case ets:member(cluster_dynamic_srv, {Type, SrvId}) of 
                        true ->
                            ?INFO("分组信息被清空:~w", [Type]),
                            d_ets_lib:clear_d_ets(cluster_dynamic_srv, {Type, SrvId}),
                            ets:delete(cluster_dynamic_local_group, Type),
                            ets:match_delete(cluster_dynamic_srv_id, {{Type, '_'}, '_'});
                        _ -> 
                            ok 
                    end;
                _Err -> 
                    ?ERR("同步分组信息失败,type=~w, err=~w", [Type, _Err])
            end,
            info({sync_world_lev, Type}) 
    end,
    {noreply, State};

%% @doc 同步世界等级
handle_info({sync_world_lev, Type}, State) ->
    WorldLev = world_lev:get_world_lev(),
    SrvId = sys_env:get(server_id),
    case ets:lookup(cluster_dynamic_srv, {Type, SrvId}) of 
        [Srv = #cluster_dynamic_srv{world_lev = WorldLev1}] when WorldLev1 =/= WorldLev ->
            cluster_lib:cast(center, ets, update_element, [cluster_dynamic_srv, {Type, SrvId}, {#cluster_dynamic_srv.world_lev, WorldLev}]),
            NewSrv = Srv#cluster_dynamic_srv{world_lev = WorldLev},
            d_ets_lib:save_d_ets(cluster_dynamic_srv, NewSrv),
            ?INFO("世界等级变化，type=~w world_lev=~w>~w", [Type, WorldLev1, WorldLev]);
        _ -> pass 
    end,
    {noreply, State};

%% @doc 服离开
handle_info({srv_leave, Type, #srv{id = SrvId}}, State) ->
    case ets:member(cluster_dynamic_srv_id, {Type, SrvId}) of 
        true ->
            case get_group(Type) of 
                {true, G = #cluster_dynamic_local_group{main = SrvId, list = List}} ->
                    ?INFO("主服退出type=~w, srv_id=~s", [Type, SrvId]),
                    NewG = G#cluster_dynamic_local_group{main = undefined, list = List -- [SrvId]},
                    ets:insert(cluster_dynamic_local_group, NewG);
                {true, G = #cluster_dynamic_local_group{list = List}} ->
                    ?INFO("普通服退出type=~w, srv_id=~s", [Type, SrvId]),
                    NewG = G#cluster_dynamic_local_group{list = List -- [SrvId]},
                    ets:insert(cluster_dynamic_local_group, NewG); 
                _ -> 
                    ok
            end;
        _ ->
            ok 
    end,
    {noreply, State};

%% @doc 服进入
handle_info({srv_sync, Type, Srv = #srv{id = SrvId}}, State) ->
    case ets:lookup(cluster_dynamic_srv_id, {Type, SrvId}) of 
        [{_, MainSrvId}] ->
            cluster_lib:sync_connect_zone_node(Srv),
            case get_group(Type) of 
                {true, G = #cluster_dynamic_local_group{list = List}} when MainSrvId =:= SrvId ->
                    ?INFO("主服进入type=~w, srv_id=~s", [Type, SrvId]),
                    List1 = lists:delete(SrvId, List),
                    NewG = G#cluster_dynamic_local_group{main = SrvId, list = [SrvId | List1]},
                    ets:insert(cluster_dynamic_local_group, NewG), 
                    group_update_fire(Type, true);
                {true, G = #cluster_dynamic_local_group{list = List}} ->
                    ?INFO("普通服进入type=~w, srv_id=~s", [Type, SrvId]),
                    List1 = lists:delete(SrvId, List),
                    NewG = G#cluster_dynamic_local_group{list = List1 ++ [SrvId]},
                    ets:insert(cluster_dynamic_local_group, NewG),
                    group_update_fire(Type, false);
                _ -> 
                    ok
            end;
        _ ->
            ok 
    end,
    {noreply, State};

handle_info(center_get_srv_info, State) ->
    ?INFO("接收到中央服取", []),
    cluster_lib:cast(center, c_cluster_dynamic_group, info, [{push_srv_info, sys_env:get(server_id), {sys_env:get(zone_name), world_lev:get_world_lev(), sys_env:get(open_timestamp)}}]),
    {noreply, State};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

load_group_srv_info([], _MainSrvId, CrossGroup) ->
    ets:insert(cluster_dynamic_local_group, CrossGroup);
load_group_srv_info([SrvId | T], MainSrvId, CrossGroup = #cluster_dynamic_local_group{list = List}) ->
    cluster_lib:sync_connect_zone_node(SrvId),
    case cluster_lib:main_srv_id(SrvId) of 
        {ok, MainSrvId} ->
            List1 = lists:delete(MainSrvId, List),
            load_group_srv_info(T, MainSrvId, CrossGroup#cluster_dynamic_local_group{main = MainSrvId, list = [MainSrvId | List1]});
        {ok, SrvId1} ->
            List1 = lists:delete(SrvId1, List),
            load_group_srv_info(T, MainSrvId, CrossGroup#cluster_dynamic_local_group{list = List1 ++ [SrvId1]});
        _ ->
            load_group_srv_info(T, MainSrvId, CrossGroup)
    end.

