%%----------------------------------------------------
%%  集群动态分组 (中央服管理进程)
%% 
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(c_cluster_dynamic_group).
-behaviour(gen_server).
-export([srv_info/0, print/1, handle_srv_group/4]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {start_time = 0, end_time = 0}).
-include("common.hrl").
-include("cluster.hrl").
-include("cluster_dynamic_group.hrl").
-include_lib("stdlib/include/ms_transform.hrl").

%% 输出所有信息
print(all) ->
    do_print(ets:tab2list(cluster_dynamic_group));
print({mode, Mode}) ->
    do_print(ets:match_object(cluster_dynamic_group, #cluster_dynamic_group{mode = Mode, _='_'}));
print({Type, GroupLev}) ->
    do_print(ets:match_object(cluster_dynamic_group, #cluster_dynamic_group{id = {Type, '_'}, group_lev = GroupLev, _='_'}));
print(Type) ->
    do_print(ets:match_object(cluster_dynamic_group, #cluster_dynamic_group{id = {Type, '_'}, _='_'})).
do_print(L) ->
    SortL = lists:keysort(#cluster_dynamic_group.id, L),
    ?P("group num=~w ~n", [length(SortL)]),
    [print_group(G) || G <- SortL].
print_group(#cluster_dynamic_group{id = {Type, MainSrvId}, list = SrvIds, group_lev = GroupLev, srv_num = SrvNum, mode = Mode}) ->
    ?P("=======start group type=~w main_srv=~s group_lev=~w srv_num=~w mode=~w ========== ~n", [Type, MainSrvId, GroupLev, SrvNum, Mode]),
    [print_srv(ets:lookup(cluster_dynamic_srv, {Type, SrvId})) || SrvId <- SrvIds],
    ?P("=========end group type=~w main_srv=~s group_lev=~w srv_num=~w mode=~w ========== ~n", [Type, MainSrvId, GroupLev, SrvNum, Mode]).
print_srv([#cluster_dynamic_srv{id = {_, SrvId}, name = SName, group_lev = GroupLev, world_lev = WorldLev, time = Time}]) ->
    ?P("~s ~ts group_lev=~w world_lev=~w time=~w ~n", [SrvId, SName, GroupLev, WorldLev, Time]);
print_srv(_) -> ok.

%% @doc 获取服务器信息
srv_info() -> 
    {ok, sys_env:get(zone_name), world_lev:get_world_lev(), sys_env:get(open_timestamp)}.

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
    process_flag(trap_exit, true),
    d_ets_lib:new_d_ets(cluster_dynamic_srv, "dets/cluster_dynamic_srv.dets", #cluster_dynamic_srv.id, set),
    d_ets_lib:load_dets_to_ets(cluster_dynamic_srv, undefined),
    d_ets_lib:new_d_ets(cluster_dynamic_group, "dets/cluster_dynamic_group.dets", #cluster_dynamic_group.id, set),
    d_ets_lib:load_dets_to_ets(cluster_dynamic_group, undefined),
    d_ets_lib:new_d_ets(merge_srv_id, "dets/merge_srv_id.dets", 1, set),
    d_ets_lib:load_dets_to_ets(merge_srv_id, undefined),
    ets:new(srv_info_temp, [set, named_table, public, {keypos, 1}]),
    State = 
    case sys_env:get(cluster_dynamic_group_state) of 
        #{start_time := StartTime, end_time := EndTime} when EndTime > 0 -> 
            util:set_timer(reset_collect_timer, max(1, EndTime - date:unixtime() - 20), reset_collect),
            util:set_timer(reset_timer, max(5, EndTime - date:unixtime()), reset),
            util:set_timer(check_timer, 600, check),
            #state{start_time = StartTime, end_time = EndTime};
        _ -> 
            {Week, Hour, Minu, Sec} = cluster_dynamic_group_data:get_const(reset_time),
            DiffTime = date:week_next_diff([Week], {Hour, Minu, Sec}),
            util:set_timer(reset_timer, DiffTime, reset),
            #state{} 
    end,
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

%% GM清空数据
handle_info(gm_clear, State) ->
    ?INFO("GM空数据", []),
    d_ets_lib:clear_d_ets(cluster_dynamic_srv),
    d_ets_lib:clear_d_ets(cluster_dynamic_group),
    d_ets_lib:clear_d_ets(merge_srv_id),
    cluster_lib:cast(all, cluster_dynamic_group, info, [gm_clear]),
    {noreply, State};

%% 合服通知处理
handle_info({srv_merge, SrvId}, State) ->
    d_ets_lib:save_d_ets(merge_srv_id, {SrvId, date:unixtime()}),
    Type = ?cluster_group_type_normal,
    ?INFO("接收到服务器即将做合服处理:~s type=~w", [SrvId, Type]),
    case ets:lookup(cluster_dynamic_srv, {Type, SrvId}) of 
        [] -> 
            ?INFO("找不到指定服[~s]的跨服信息 type=~w", [SrvId, Type]);
        [Srv = #cluster_dynamic_srv{main_srv = SrvId}] -> %% 跨服主服进行合服操作
            [Group = #cluster_dynamic_group{list = SrvList}] = ets:lookup(cluster_dynamic_group, {Type, SrvId}),
            d_ets_lib:clear_d_ets(cluster_dynamic_group, {Type, SrvId}),
            NewSrvList = [SrvId1 || SrvId1 <- SrvList, not ets:member(merge_srv_id, SrvId1)],
            case NewSrvList of 
                [NewMainSrvId | _] ->
                    NewGroup = Group#cluster_dynamic_group{id = {Type, NewMainSrvId}, list = NewSrvList, srv_num = length(NewSrvList)},
                    d_ets_lib:save_d_ets(cluster_dynamic_group, NewGroup),
                    merge_before_stat:switch_main_srv(center, Srv, Srv#cluster_dynamic_srv{main_srv = NewMainSrvId, list = NewSrvList}),
                    ?INFO("指定服[~s]的为跨服主服 需要做切换主服处理:~s ~w", [SrvId, NewMainSrvId, SrvList]);
                [] ->
                    ?INFO("指定服[~s]的为跨服主服 查找不到新的主服 本组解散处理", [SrvId])
            end,
            Fun = fun(SrvId1) ->
                MergeFlag = ets:member(merge_srv_id, SrvId1),
                case ets:lookup(cluster_dynamic_srv, {Type, SrvId1}) of 
                    [_] when SrvId =:= SrvId1 -> %% 主服被合服 清理数据
                        ?INFO("主服被合服，跨服消息清理:~s", [SrvId1]),
                        d_ets_lib:clear_d_ets(cluster_dynamic_srv, {Type, SrvId1}),
                        cluster_lib:cast(SrvId1, cluster_dynamic_group, info, [{merge_clear, NewSrvList}]);
                    [_] when MergeFlag =:= true -> %% 被合服 清理数据
                        ?INFO("被合服，跨服消息清理:~s", [SrvId1]),
                        d_ets_lib:clear_d_ets(cluster_dynamic_srv, {Type, SrvId1}),
                        cluster_lib:cast(SrvId1, cluster_dynamic_group, info, [merge_clear]);
                    [Srv1] ->
                        [NewMainSrvId1 | _] = NewSrvList,
                        ?INFO("~s 跨服消息 主服变化 ~s => ~s", [SrvId1, SrvId, NewMainSrvId1]),
                        NewSrv1 = Srv1#cluster_dynamic_srv{main_srv = NewMainSrvId1, list = NewSrvList},
                        cluster_lib:cast(SrvId1, cluster_dynamic_group, info, [{merge_main_switch, NewSrv1}]),
                        d_ets_lib:save_d_ets(cluster_dynamic_srv, NewSrv1);
                    _Info ->
                        ?INFO("~s正常不应该到这里:~w", [SrvId1, _Info])
                end
            end,
            [Fun(SrvId1) || SrvId1 <- SrvList];
        [#cluster_dynamic_srv{main_srv = MainSrvId}] ->
            case ets:member(merge_srv_id, MainSrvId) of 
                true ->
                    ?INFO("~s主服也是被合服之一，等待主服消息处理:~s", [SrvId, MainSrvId]);
                _ ->
                    ?INFO("被合服，跨服消息清理:~s", [SrvId]),
                    d_ets_lib:clear_d_ets(cluster_dynamic_srv, {Type, SrvId}),
                    cluster_lib:cast(SrvId, cluster_dynamic_group, info, [merge_clear]),
                    [Group = #cluster_dynamic_group{list = SrvList}] = ets:lookup(cluster_dynamic_group, {Type, MainSrvId}),
                    NewSrvList = lists:delete(SrvId, SrvList),
                    NewGroup = Group#cluster_dynamic_group{list = NewSrvList, srv_num = length(NewSrvList)},
                    d_ets_lib:save_d_ets(cluster_dynamic_group, NewGroup),
                    Fun = fun(SrvId1) ->
                        case ets:lookup(cluster_dynamic_srv, {Type, SrvId1}) of 
                            [Srv1] -> %% 更新其它服的跨服信息
                                NewSrv1 = Srv1#cluster_dynamic_srv{list = NewSrvList},
                                cluster_lib:cast(SrvId1, cluster_dynamic_group, info, [{merge_update, NewSrv1}]),
                                d_ets_lib:save_d_ets(cluster_dynamic_srv, NewSrv1);
                            _Info ->
                                ?INFO("~s正常不应该到这里:~w", [SrvId1, _Info])
                        end
                    end,
                    [Fun(SrvId1) || SrvId1 <- NewSrvList, SrvId =/= SrvId1],
                    ok 
            end;
        _Info -> 
            ?INFO("~s正常不应该到这里:~w", [SrvId, _Info])
    end,
    {noreply, State};

%% 提前采集数据
handle_info(reset_collect, State) ->
    ?INFO("重置提前通知所有服上报数据信息", []),
    cluster_lib:cast(all, cluster_dynamic_group, info, [center_get_srv_info]),
    {noreply, State};

%% 接收到单服上报的服务器信息
handle_info({push_srv_info, SrvId, SrvInfo}, State) ->
    ets:insert(srv_info_temp, {SrvId, SrvInfo}),
    {noreply, State};

%% 重置数据
handle_info(reset, State = #state{start_time = StartTime, end_time = EndTime}) ->
    ?INFO("清空数据重置,start_time=~w, end_time=~w", [StartTime, EndTime]),
    d_ets_lib:clear_d_ets(cluster_dynamic_srv),
    d_ets_lib:clear_d_ets(cluster_dynamic_group),
    d_ets_lib:clear_d_ets(merge_srv_id),
    Now = date:unixtime(),
    {Week, Hour, Minu, Sec} = cluster_dynamic_group_data:get_const(reset_time),
    NewEndTime = Now + date:week_next_diff([Week], {Hour, Minu, Sec}) + ?week_s(max(0, cluster_dynamic_group_data:get_const(reset_week_num) - 1)),
    Type = ?cluster_group_type_normal,
    ?INFO("开始采集服务器信息,type=~w end_time=~w", [Type, NewEndTime]),
    {RandL, OrderL} = collect_all_srv(ets:tab2list(srv), Type, Now, true, [], []),
    ?INFO("开始服务器信息分组处理,type=~w", [Type]),
    handle_srv_group(RandL, Type, Now, []),
    handle_srv_group_by_order(OrderL, Type, Now, order_srv_num(), []),
    ?INFO("完成服务器信息分组处理,type=~w", [Type]),
    util:set_timer(reset_collect_timer, max(1, NewEndTime - date:unixtime() - 20), reset_collect),
    util:set_timer(reset_timer, max(1, NewEndTime - Now), reset),
    util:set_timer(check_timer, 600, check),
    ets:delete_all_objects(srv_info_temp),
    NewState = State#state{start_time = Now, end_time = NewEndTime},
    save_state(NewState),
    cluster_lib:cast(all, cluster_dynamic_group, sync_data, [Type]),
    {noreply, NewState};

%% @doc 检查未开启跨服处理
handle_info(check, State) ->
    Now = date:unixtime(),
    Type = ?cluster_group_type_normal,
    {_RandL, OrderL} = collect_all_srv(ets:tab2list(srv), Type, Now, false, [], []),
    SrvL = handle_srv_group_by_order(OrderL, Type, Now, order_srv_num(), []),
    [cluster_lib:call(SrvId, cluster_dynamic_group, sync_data, [Type]) || #cluster_dynamic_srv{id = {_, SrvId}} <- SrvL],
    util:set_timer(check_timer, 600, check),
    {noreply, State};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, State) ->
    save_state(State),
    d_ets_lib:save(cluster_dynamic_srv),
    d_ets_lib:save(cluster_dynamic_group),
    d_ets_lib:save(merge_srv_id),
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% @doc 状态保存
save_state(#state{start_time = StartTime, end_time = EndTime}) ->
    sys_env:save(cluster_dynamic_group_state, #{start_time => StartTime, end_time => EndTime}),
    ok.

%% 获取服务器信息
get_srv_info(S = #srv{id = SrvId}) ->
    case ets:lookup(srv_info_temp, SrvId) of 
        [{SrvId, {SrvName, WorldLev, OpenTime}}] ->
            {ok, SrvName, WorldLev, OpenTime};
        _ ->
            cluster_lib:call(S, ?MODULE, srv_info, []) 
    end.

%% @doc 采集所有服务器信息
collect_all_srv([], _Type, _Now, _IsFirst, RandL, OrderL) ->
    {lists:keysort(#cluster_dynamic_srv.group_lev, RandL), lists:keysort(#cluster_dynamic_srv.open_time, OrderL)};
collect_all_srv([S = #srv{id = SrvId} | T], Type, Now, IsFirst, RandL, OrderL) ->
    IsMergeSrv = ets:member(merge_srv_id, SrvId),
    case ets:member(cluster_dynamic_srv, {Type, SrvId}) of 
        _ when IsMergeSrv -> %% 已经合服了 不需要重新采集信息
            collect_all_srv(T, Type, Now, IsFirst, RandL, OrderL);
        true -> %% 已经分组了，不需要重新采集信息
            collect_all_srv(T, Type, Now, IsFirst, RandL, OrderL);
        false ->
            IsTrySrv = lists:member(SrvId, [<<"symlf_1">>, <<"symlf_2">>, <<"symlf_3">>, <<"symlf_4">>, <<"symlf_5">>, <<"symlf_6">>]),
            case get_srv_info(S) of 
                {ok, SrvName, WorldLev, OpenTime} when IsFirst =:= false orelse IsTrySrv =:= true ->
                    Mode = util:if_true(IsTrySrv, ?cluster_group_mode_rand, ?cluster_group_mode_order), %% 优先体验服特殊处理
                    Srv = #cluster_dynamic_srv{id = {Type, SrvId}, name = SrvName, init_world_lev = WorldLev, world_lev = WorldLev, open_time = OpenTime, time = Now, mode = Mode},
                    collect_all_srv(T, Type, Now, IsFirst, RandL, [Srv | OrderL]);
                {ok, SrvName, WorldLev, OpenTime} ->
                    case cluster_dynamic_group_data:get({Type, WorldLev}) of 
                        #{group_lev := GroupLev} ->
                            ?INFO("[type:~w]服务器[~s]世界等级满足要求:~w 使用随机分组:~w", [Type, SrvId, WorldLev, GroupLev]),
                            Srv = #cluster_dynamic_srv{id = {Type, SrvId}, name = SrvName, group_lev = GroupLev, init_world_lev = WorldLev, world_lev = WorldLev, open_time = OpenTime, time = Now, mode = ?cluster_group_mode_rand},
                            collect_all_srv(T, Type, Now, IsFirst, [Srv | RandL], OrderL);
                        _ ->
                            ?INFO("[type:~w]服务器[~s]世界等级不满足要求:~w 使用顺序分组", [Type, SrvId, WorldLev]),
                            Srv = #cluster_dynamic_srv{id = {Type, SrvId}, name = SrvName, init_world_lev = WorldLev, world_lev = WorldLev, open_time = OpenTime, time = Now, mode = ?cluster_group_mode_order},
                            collect_all_srv(T, Type, Now, IsFirst, RandL, [Srv | OrderL])
                    end;
                _Err ->
                    ?ERR("[type:~w]请求服务器[~s]名称信息失败:~w", [Type, SrvId, _Err]),
                    collect_all_srv(T, Type, Now, IsFirst, RandL, OrderL)
            end 
    end.

%% @doc 服务器信息分组处理(由group_lev低到高处理)
handle_srv_group([], _Type, Now, LastL) ->
    find_near_group_lev_enter([0,1,-1,2,-2,3,-3,4,-4,5,-5], Now, LastL);
handle_srv_group([#cluster_dynamic_srv{group_lev = GroupLev, world_lev = WorldLev, id = {_, SrvId}} | _] = L, Type, Now, LastL) ->
    {L1, L2} = lists:partition(fun(#cluster_dynamic_srv{group_lev = GroupLev1, id = {_, SrvId1}}) -> GroupLev =:= GroupLev1 andalso platform_no(SrvId) =:= platform_no(SrvId1) end, L),
    SortL = lists:keysort(#cluster_dynamic_srv.open_time, L1),
    Data = cluster_dynamic_group_data:get({Type, WorldLev}),
    NewLastL = do_handle_srv_group(SortL, Type, Now, Data, LastL),
    handle_srv_group(L2, Type, Now, NewLastL).

%% 同group_lev分组处理
do_handle_srv_group(L = [_ | _], Type, Now, Data = #{num := Num}, LastL) ->
    {L1, L2} = list_util:split(max(0, Num * cluster_dynamic_group_data:get_const(group_times) - length(LastL)), L), %% 取出最近开服的n组数据进行随机组合
    SortL = util:shuffle(L1),
    ?DEBUG("type : ~w======~w", [Type, length(SortL)]),
    NewLastL = do_handle_srv_group2(SortL, Type, Now, Data, LastL),
    do_handle_srv_group(L2, Type, Now, Data, NewLastL);
do_handle_srv_group(L, _Type, _Now, _Data, LastL) ->
    LastL ++ L.

do_handle_srv_group2(L, Type, Now, Data = #{num := Num, min_num := MinNum}, LastL) when length(LastL) + length(L) >= MinNum ->
    {L1, L2} = list_util:split(max(0, Num - length(LastL)), L),
    save_new_group(LastL ++ L1, Type, Now, Data),
    do_handle_srv_group2(L2, Type, Now, Data, []);
do_handle_srv_group2(L, Type, _Now, _Data, LastL) ->
    ?INFO("group_lev=~w len=~w", [maps:get(group_lev, _Data, 0), length(L)]),
    L1 = find_not_full_enter(L, Type, []),
    LastL ++ L1.

%% 产生一个新组 并存档
save_new_group(L = [#cluster_dynamic_srv{mode = Mode} | _], Type, Now, #{min_lev := MinWorldLev, group_lev := GroupLev}) ->
    SortL = lists:keysort(#cluster_dynamic_srv.open_time, L),
    SrvIds = [MainSrvId | _] = [SrvId || #cluster_dynamic_srv{id = {_, SrvId}} <- SortL],
    SrvL = [Srv#cluster_dynamic_srv{main_srv = MainSrvId, list = SrvIds} || Srv <- L],
    d_ets_lib:save_d_ets(cluster_dynamic_srv, SrvL),
    SrvNum = length(SrvIds),
    Group = #cluster_dynamic_group{id = {Type, MainSrvId}, group_lev = GroupLev, min_world_lev = MinWorldLev, list = SrvIds, time = Now, srv_num = SrvNum, mode = Mode},
    d_ets_lib:save_d_ets(cluster_dynamic_group, Group),
    put(last_new_group, MainSrvId),
    ok.

%% 查找未满的进入
find_not_full_enter([], _Type, L) ->
    L;
find_not_full_enter([Srv = #cluster_dynamic_srv{group_lev = GroupLev, world_lev = WorldLev, mode = Mode} | T], Type, L) ->
    #{num := Num, min_num := MinNum} = cluster_dynamic_group_data:get({Type, WorldLev}),
    MaxNum = Num + MinNum - 1,
    case ets:lookup(cluster_dynamic_group, {Type, get(last_new_group)}) of 
        [G = #cluster_dynamic_group{group_lev = GroupLev, srv_num = SrvNum}] when SrvNum < MaxNum ->
            srv_enter_group(Srv, G, not_full_enter),
            find_not_full_enter(T, Type, L);
        _ ->
            Ms = ets:fun2ms(fun(G = #cluster_dynamic_group{id = {Type1, _}, group_lev = GroupLev1, srv_num = SrvNum, mode = Mode1}) when Type =:= Type1 andalso GroupLev1 =:= GroupLev andalso Mode =:= Mode1 andalso SrvNum < MaxNum -> G end),
            case ets:select(cluster_dynamic_group, Ms, 1) of 
                {[G], _} ->
                    srv_enter_group(Srv, G, not_full_enter),
                    find_not_full_enter(T, Type, L);
                _ ->
                    find_not_full_enter(T, Type, [Srv | L])
            end 
    end.

%% 查找最近组进入
find_near_group_lev_enter(_, _Now, []) ->
    ok;
find_near_group_lev_enter([], Now, SrvL = [#cluster_dynamic_srv{id = {Type, SrvId}, world_lev = WorldLev} | _]) ->
    {SrvL1, SrvL2} = lists:partition(fun(#cluster_dynamic_srv{id = {_, SrvId1}}) -> platform_no(SrvId) =:= platform_no(SrvId1) end, SrvL),
    [?ERR("没法正常分组处理：列为一组, type=~w srv_id=~s", [Type, SrvId1]) || #cluster_dynamic_srv{id = {_, SrvId1}} <- SrvL1],
    Data = cluster_dynamic_group_data:get({Type, WorldLev}),
    save_new_group(SrvL1, Type, Now, Data),
    find_near_group_lev_enter([], Now, SrvL2);
find_near_group_lev_enter([Offset | T], Now, SrvL) ->
    NewSrvL = do_find_near_group_lev_enter(SrvL, Offset, []),
    find_near_group_lev_enter(T, Now, NewSrvL).
do_find_near_group_lev_enter([], _Offset, L) ->
    L;
do_find_near_group_lev_enter([Srv = #cluster_dynamic_srv{id = {Type, SrvId}, mode = Mode, group_lev = GroupLev} | T], Offset, L) ->
    MatchGroupLev = GroupLev + Offset,
    MatchL = ets:match_object(cluster_dynamic_group, #cluster_dynamic_group{id = {Type, '_'}, mode = Mode, group_lev = MatchGroupLev, _='_'}),
    {MatchL1, _} = lists:partition(fun(#cluster_dynamic_group{id = {_, SrvId1}}) -> platform_no(SrvId) =:= platform_no(SrvId1) end, MatchL),
    case util:keys_sort([#cluster_dynamic_group.time, {asc, #cluster_dynamic_group.srv_num}], MatchL1) of 
        [G | _] ->
            srv_enter_group(Srv, G, near_group_enter),
            do_find_near_group_lev_enter(T, Offset, L);
        _ ->
            do_find_near_group_lev_enter(T, Offset, [Srv | L])
    end.

%% 服加入组
srv_enter_group(Srv = #cluster_dynamic_srv{id = {Type, SrvId}, group_lev = GroupLev1}, G = #cluster_dynamic_group{id = {_, MainSrvId}, list = SrvIds, srv_num = SrvNum, group_lev = GroupLev}, Flag) ->
    ?INFO("服[~s : ~w]加入已有分组[~s : ~w] type=~w flag=~w", [SrvId, GroupLev1, MainSrvId, GroupLev, Type, Flag]),
    NewSrvIds = SrvIds ++ [SrvId],
    NewG = G#cluster_dynamic_group{list = NewSrvIds, srv_num = SrvNum + 1},
    d_ets_lib:save_d_ets(cluster_dynamic_group, NewG),
    NewSrv = Srv#cluster_dynamic_srv{main_srv = MainSrvId, list = NewSrvIds},
    d_ets_lib:save_d_ets(cluster_dynamic_srv, NewSrv),
    update_group_srv_list(SrvIds, Type, NewSrvIds).

%% 更新小组内其它服信息
update_group_srv_list([], _Type, _SrvIds) ->
    ok;
update_group_srv_list([SrvId | T], Type, SrvIds) ->
    case ets:lookup(cluster_dynamic_srv, {Type, SrvId}) of 
        [Srv] ->
            NewSrv = Srv#cluster_dynamic_srv{list = SrvIds},
            d_ets_lib:save_d_ets(cluster_dynamic_srv, NewSrv);
        _ ->
            ?ERR("查找不到服务器信息[type:~w srv_id:~s]", [Type, SrvId])
    end,
    update_group_srv_list(T, Type, SrvIds).

%% @doc 顺序分组处理
handle_srv_group_by_order([#cluster_dynamic_srv{id = {_, SrvId}} | _] = L, Type, Now, SrvNum, GroupL) ->
    {L1, L2} = lists:partition(fun(#cluster_dynamic_srv{id = {_, SrvId1}}) -> platform_no(SrvId) =:= platform_no(SrvId1) end, L),
    NewGroupL = do_handle_srv_group_by_order(L1, Type, Now, SrvNum, GroupL),
    handle_srv_group_by_order(L2, Type, Now, SrvNum, NewGroupL);
handle_srv_group_by_order(_, _Type, _Now, _SrvNum, GroupL) ->
    GroupL.

do_handle_srv_group_by_order(OrderL, Type, Now, SrvNum, GroupL) when length(OrderL) >= SrvNum ->
    {L1, L2} = list_util:split(SrvNum, OrderL),
    save_new_group(L1, Type, Now, #{min_lev => 0, group_lev => 0}),
    do_handle_srv_group_by_order(L2, Type, Now, SrvNum, L1 ++ GroupL);
do_handle_srv_group_by_order(_OrderL, _Type, _Now, _SrvNum, GroupL) ->
    GroupL.

%% 平台组号 平台组号相同才有可能在同一组内
platform_no(<<"symlf_", _/binary>>) -> 1;
platform_no(<<"iosmlf_", _/binary>>) -> 2;
platform_no(<<"symix_", _/binary>>) -> 3;
platform_no(<<"symix2_", _/binary>>) -> 4;
platform_no(_) -> 0.

%% @doc 顺序分组数量
order_srv_num() ->
    case sys_env:get(server_id) of 
        <<"center_6">> -> 6;
        <<"center_7">> -> 6;
        <<"center_9">> -> 6;
        <<"center_11">> -> 6;
        <<"center_12">> -> 6;
        <<"center_13">> -> 6;
        <<"center_14">> -> 6;
        <<"center_15">> -> 6;
        _ -> 
            case sys_env:get(flume_host_group) of 
                1 -> 6;
                2 -> 6;
                _ -> 2
            end
    end.
