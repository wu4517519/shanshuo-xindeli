%%----------------------------------------------------
%% 巅峰冠军赛中央服管理进程
%% idle -> check -> ready -> start -> close -> check
%% idle -> check -> check_close -> check
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(c_arena_peak_champion_mgr).
-behaviour(gen_fsm).
-export(
   [
    m/0
    ,info/1
    ,cast/1
    ,call/1
    ,start_link/0
   ]
  ).
-export([call_apply/1, apply/1]).
-export([continue/2, continue/3]).
-export([init/1, handle_event/3, handle_sync_event/4, handle_info/3, terminate/3, code_change/4]).
-export([idle/2, check/2, check_close/2, ready/2, open/2, close/2]).
-export([get_main_id/2]).
-include("common.hrl").
-include("role.hrl").
-include("arena_peak_champion.hrl").
-include("arena_champion.hrl").
-record(state, {
    ts = 0
    ,timeout = 0
    ,switch = open
    ,period = 1
}).

%% @doc 获取赛区主服id
get_main_id(Sids, Period) when is_list(Sids) ->
    [get_main_id(Sid, Period) || Sid <- Sids];
get_main_id(Sid, Period) ->
    ZoneId = get_zone_id(Sid, Period),
    case ets:lookup(c_arena_peak_champion_zone, ZoneId) of
        [#c_arena_zone_info{main_id = MainId} | _] -> {Sid, ZoneId, MainId};
        _ -> {Sid, ZoneId, Sid}
    end.
get_zone_id(Sid, Period) ->
    case ets:lookup(c_arena_peak_champion_srv_zone, {Sid, Period}) of
        [{_, ZoneId} |_] -> ZoneId;
        _ ->
            case ets:info(c_arena_peak_champion_zone, size) of
                Num when is_integer(Num) ->
                    info({srv_join, Sid, Num, Period}),
                    Num;
                _ -> 0
            end
    end.

%% @doc GM指令
-spec m() -> ok.
m() ->
    ?INFO("有人输入了下阶段"),
    gen_fsm:send_event(?MODULE, timeout).

%% @doc 同步操作处理
call_apply({M, F, A}) ->
    call({apply, M, F, A}).

%% @doc 异步操作处理
apply({M, F, A}) ->
    info({apply, M, F, A}).

%% @doc INFO信息请求
info(Info) ->
    ?MODULE ! Info.

%% @doc cast异步请求
cast(Event) ->
    gen_fsm:send_all_state_event(?MODULE, Event).

%% @doc call同步请求
call(Event) ->
    ?GFCALL(?MODULE, Event).

start_link()->
    gen_fsm:start_link({local, ?MODULE}, ?MODULE, [], []).

init([])->
    ?INFO("开始启动"),
    process_flag(trap_exit, true),

    %% 巅峰赛赛区分组信息 {zoneid, num, group_main_ids, srvs}
    d_ets_lib:new_d_ets(c_arena_peak_champion_zone, "dets/c_arena_peak_champion_zone.dets", #c_arena_zone_info.zone_id, set),
    d_ets_lib:load_dets_to_ets(c_arena_peak_champion_zone, undefined),
    Fun = fun(#c_arena_zone_info{zone_id = ZoneId, main_id = MainId}, Acc) ->
        [{ZoneId, MainId} | Acc]
          end,
    MainInfo = ets:foldl(Fun, [], c_arena_peak_champion_zone),
    put(c_arena_peak_champion_zone_main_id, MainInfo),

    %% 巅峰赛服-赛区对应信息 {{sid, Period}, zoneid, main_id}
    d_ets_lib:new_d_ets(c_arena_peak_champion_srv_zone, "dets/c_arena_peak_champion_srv_zone.dets", 1, set),
    d_ets_lib:load_dets_to_ets(c_arena_peak_champion_srv_zone, undefined),

    %% 存储游戏服信息:世界等级，开服时间，合服信息
    d_ets_lib:new_d_ets(c_arena_peak_champion_srv_info, "dets/c_arena_peak_champion_srv_info.dets", 1, set),
    d_ets_lib:load_dets_to_ets(c_arena_peak_champion_srv_info, undefined),
    %% 存储组信息:主服id, 组内所有服，本组符合条件人数
    d_ets_lib:new_d_ets(c_arena_peak_champion_group_info, "dets/c_arena_peak_champion_group_info.dets", 1, set),
    d_ets_lib:load_dets_to_ets(c_arena_peak_champion_group_info, undefined),

    %% 赛季赛区信息
    d_ets_lib:new_d_ets(c_arena_peak_champion_period_info, "dets/c_arena_peak_champion_period_info.dets", 1, set),
    d_ets_lib:load_dets_to_ets(c_arena_peak_champion_period_info, undefined),
    put(c_arena_peak_champion_period_info, ets:tab2list(c_arena_peak_champion_period_info)),

    %% 旧赛季赛区排行榜信息
    d_ets_lib:new_d_ets(c_arena_peak_champion_old_rank, "dets/c_arena_peak_champion_old_rank.dets", 1, set),
    d_ets_lib:load_dets_to_ets(c_arena_peak_champion_old_rank, undefined),

    Ms = date:unixtime(ms),
    {Ts, TimeOut, NewPeriod, Switch} =
        case sys_env:get(c_arena_peak_champion_state) of
            {TsT, TimeOutT, NewPeriodT, StateT} ->
                {TsT, TimeOutT, NewPeriodT, StateT};
            _ ->
                {Week, H, M} = arena_peak_champion_data:get_constant(season_start),
                TimeOutT = (date:week_next_diff([Week], {H, M, 0}) - ?arena_peak_champion_check_time - ?arena_peak_champion_ready_time),
                {Ms, TimeOutT * 1000, 0, idle}
        end,
    sys_env:save(c_arena_peak_champion_state, {Ts, TimeOut, NewPeriod, Switch}),
    State = #state{ts = Ts, timeout = TimeOut, switch = Switch, period = NewPeriod},

    ?INFO("启动完成"),
    {ok, Switch, State, max(1, Ts + TimeOut - Ms)}.

handle_event(_Event, StateName, State) ->
    continue(StateName, State).

%% 同步信息操作处理
handle_sync_event(Request, From, StateName, State) ->
    case catch do_handle_sync_event(Request, From, StateName, State) of
        {reply, Reply, NewStateName, NewState} ->
            continue(NewStateName, Reply, NewState);
        _Reason ->
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理[~w]出现异常，需马上上线查看处理"), [Request]), _Reason),
            ?ERR("状态机消息处理错误, 消息:~w, 状态:~w, ~w", [Request, StateName, _Reason]),
            continue(StateName, {false, ?T("执行出错")}, State)
    end.

handle_info(Info, StateName, State) ->
    case catch do_handle_info(Info, StateName, State) of
        {noreply, NewStateName, NewState} ->
            continue(NewStateName, NewState);
        _Reason ->
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理[~w]出现异常，需马上上线查看处理"), [Info]), _Reason),
            ?ERR("状态机消息处理错误, 消息:~w, 状态:~w, ~w", [Info, StateName, _Reason]),
            continue(StateName, State)
    end.

terminate(_Reason, _StateName, _State) ->
    ?INFO("开始关闭"),
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, StateName, State, _Extra) ->
    {ok, StateName, State}.

do_handle_sync_event(_Request, _From, StateName, State) ->
    {reply, ok, StateName, State}.

%% 保存历史赛季排行榜
do_handle_info({sys_rank_data, Sid, Ranks}, StateName, State = #state{period = Period}) ->
    ZoneId = get_zone_id(Sid, Period),
    ets:insert(c_arena_peak_champion_old_rank, {{Period, ZoneId}, Ranks}),
    dets:insert(c_arena_peak_champion_old_rank, {{Period, ZoneId}, Ranks}),
    {noreply, StateName, State};

do_handle_info(update_process_data, StateName, State) ->
    Fun = fun(#c_arena_zone_info{zone_id = ZoneId, main_id = MainId}, Acc) ->
        [{ZoneId, MainId} | Acc]
          end,
    MainInfo = ets:foldl(Fun, [], c_arena_peak_champion_zone),
    put(c_arena_peak_champion_zone_main_id, MainInfo),
    {noreply, StateName, State};

%% 手动关闭
do_handle_info(gm_close, StateName, _State) ->

    ets:delete_all_objects(c_arena_peak_champion_group_info),
    dets:delete_all_objects(c_arena_peak_champion_group_info),
    ets:delete_all_objects(c_arena_peak_champion_srv_info),
    dets:delete_all_objects(c_arena_peak_champion_srv_info),
    ets:delete_all_objects(c_arena_peak_champion_srv_zone),
    dets:delete_all_objects(c_arena_peak_champion_srv_zone),
    ets:delete_all_objects(c_arena_peak_champion_zone),
    dets:delete_all_objects(c_arena_peak_champion_zone),
    ets:delete_all_objects(c_arena_peak_champion_period_info),
    dets:delete_all_objects(c_arena_peak_champion_period_info),

    erase(c_arena_peak_champion_period_info),
    erase(c_arena_peak_champion_zone_main_id),

    Ts = date:unixtime(ms),
    {Week, H, M} = arena_peak_champion_data:get_constant(season_start),
    TimeOut = (date:week_next_diff([Week], {H, M, 0}) - ?arena_peak_champion_check_time - ?arena_peak_champion_ready_time),
    NState = #state{ts = Ts, timeout = TimeOut * 1000, switch = idle, period = 0},
    sys_env:save(c_arena_peak_champion_state, {Ts, TimeOut, 0, idle}),
    {noreply, idle, NState};

%% 同步巅峰冠军赛赛区信息
do_handle_info({update_all_period_info, SrvId, Sids, Pid}, StateName, State = #state{period = Period}) ->
    L = util:get(c_arena_peak_champion_period_info, []),
    ZoneInfo = [{Sid, get_zone_id(Sid, Period)} || Sid <- Sids],
    MainInfo = util:get(c_arena_peak_champion_zone_main_id, []),
    MainSrvList = case lists:keyfind(SrvId, 2, MainInfo) of
        {ZoneId, _} ->
            case ets:lookup(c_arena_peak_champion_zone, ZoneId) of
                [#c_arena_zone_info{srv_lists = Temp} |_] -> Temp;
                _ -> Sids
            end;
        _ -> Sids
    end,
    del_merge_srv(SrvId, Period),
    Pid ! {update_all_period_info, L, ZoneInfo, MainInfo, MainSrvList},
    {noreply, StateName, State};

%% 合服校验
do_handle_info({check_merge_srvs, Sids}, StateName, State = #state{period = Period}) ->
    ?INFO("巅峰赛合服检验,本次合服总数:~w", [length(Sids)]),
    MainInfo = util:get(c_arena_peak_champion_zone_main_id, []),
    MergeZoneId = [Sid || Sid <- Sids, lists:keymember(Sid, 2, MainInfo)],
    Fun = fun(Sid, Acc) ->
        case lists:keyfind(Sid, 2, MainInfo) of
            {ZoneId, Sid} ->
                ?INFO("巅峰赛合服处理, 赛区的主服将被合，注意留意:~w, ~s", [ZoneId, Sid]),
                case ets:lookup(c_arena_peak_champion_zone, ZoneId) of
                    [Zone = #c_arena_zone_info{srv_lists = SrvList, main_id = Sid, do_merge_lists = L} |_] ->
                        case [SrvId1 || SrvId1 <- SrvList, (not lists:member(SrvId1, Sids ++ L)) andalso  (not is_main(SrvId1))] of
                            [NewMainSrvId | _] ->
                                ?INFO("巅峰赛赛区主服被合,新主服:~w, ~s, ~s", [ZoneId, Sid, NewMainSrvId]),
                                [{Sid, ZoneId, ok} | Acc];
                            _ ->
                                case [SrvId1 || SrvId1 <- SrvList, (not lists:member(SrvId1, Sids)) andalso  (not is_main(SrvId1))] of
                                    [NewMainSrvId | _] ->
                                        ?INFO("巅峰赛赛区主服被合,新主服:~w, ~s, ~s", [ZoneId, Sid, NewMainSrvId]),
                                        [{Sid, ZoneId, ok} | Acc];
                                    _ ->
                                        ?INFO("巅峰赛赛区主服被合，将会出现找不到新的赛区的情况, 不建议合服:~w, ~s", [ZoneId, Sid]),
                                        [{Sid, ZoneId, false} | Acc]
                                end
                        end
                end;
            _ ->
                Acc
        end
    end,
    case [{Sid, ZoneId} || {Sid, ZoneId, false}<- lists:foldl(Fun, [], Sids)] of
        [] ->
            ?INFO("本次合服可行:~w", [MergeZoneId]);
        L ->
            ?INFO("本次合服不可行，以下赛区将会出现没有主服的情况:~w", [L])
    end,
    {noreply, StateName, State};
%% 合服处理
do_handle_info({merge_srv_id, Sid}, StateName, State = #state{period = Period}) ->
    ?INFO("巅峰赛合服处理:~w", [Sid]),
    put(merge_list, [Sid | util:get(merge_list, [])]),

    MainInfo = util:get(c_arena_peak_champion_zone_main_id, []),
    case lists:keyfind(Sid, 2, MainInfo) of
        {ZoneId, Sid} ->
            ?INFO("巅峰赛合服处理, 主服被合掉了:~w", [{Sid, ZoneId}]),
            util:set_ms_timer({do_merge_zone_id, ZoneId}, 60000, {do_merge_zone_id, ZoneId, Sid});
        _ ->
            ?INFO("巅峰赛合服处理:不是主服~w", [Sid]),
            skip
    end,
    add_merge_srv(Sid, Period),
    {noreply, StateName, State};
do_handle_info({do_merge_zone_id, ZoneId, Sid}, StateName, State = #state{period = Period}) ->
    ?INFO("巅峰赛赛区主服被合:~w", [{Period, Sid, ZoneId}]),
    DayMergeList = util:get(merge_list, []),
    case ets:lookup(c_arena_peak_champion_zone, ZoneId) of
        [Zone = #c_arena_zone_info{srv_lists = SrvList, main_id = Sid, do_merge_lists = L} |_] ->
            NewSrvList = [SrvId1 || SrvId1 <- SrvList, (not lists:member(SrvId1, DayMergeList ++ L)) andalso  (not is_main(SrvId1))],
            case NewSrvList of
                [NewMainSrvId | _] ->
                    ?INFO("巅峰赛赛区主服被合,新主服:~w", [{Period, Sid, ZoneId, NewMainSrvId}]),
                    NewZone = Zone#c_arena_zone_info{main_id = NewMainSrvId},
                    ets:insert(c_arena_peak_champion_zone, NewZone),
                    dets:insert(c_arena_peak_champion_zone, NewZone),
                    cluster_lib:cast(Sid, arena_peak_champion_mgr, info, [{move_to_new_main, NewMainSrvId}]),
                    info(update_process_data);
                _ ->
                    ?INFO("巅峰冠军赛处理合服时找不到新的主服, 从非今日合服的区服中再找一轮:~w", [{Period, ZoneId, Sid}]),
                    NewSrvList2 = [SrvId1 || SrvId1 <- SrvList, (not lists:member(SrvId1, DayMergeList)) andalso  (not is_main(SrvId1))],
                    case NewSrvList2 of
                        [NewMainSrvId | _] ->
                            ?INFO("巅峰赛赛区主服被合,新主服:~w", [{Period, Sid, ZoneId, NewMainSrvId}]),
                            NewZone = Zone#c_arena_zone_info{main_id = NewMainSrvId},
                            ets:insert(c_arena_peak_champion_zone, NewZone),
                            dets:insert(c_arena_peak_champion_zone, NewZone),
                            cluster_lib:cast(Sid, arena_peak_champion_mgr, info, [{move_to_new_main, NewMainSrvId}]),
                            info(update_process_data);
                        _ ->
                            ?INFO("巅峰赛赛区主服被合,整个组都是今天被合，合服处理失败:~w", [{Period, Sid, ZoneId}]),
                            ok
                    end
            end;
        _ -> skip
    end,
    {noreply, StateName, State};

%% 新服加入组
do_handle_info({srv_join, Sid, ZoneId, Period}, StateName, State = #state{period = Period}) ->
    case ets:lookup(c_arena_peak_champion_zone, ZoneId) of
        [Zone = #c_arena_zone_info{main_id = MainId, srv_lists = SrvList} |_] ->
            NewZone = Zone#c_arena_zone_info{srv_lists = [Sid | lists:delete(Sid, SrvList)]},
            ets:insert(c_arena_peak_champion_zone, NewZone),
            dets:insert(c_arena_peak_champion_zone, NewZone),

            ets:insert(c_arena_peak_champion_srv_zone, {{Sid, Period}, ZoneId}),
            dets:insert(c_arena_peak_champion_srv_zone, {{Sid, Period}, ZoneId}),
            cluster_lib:cast(MainId, arena_peak_champion_mgr, info, [{synv_srv_join, Sid}]);
        _ -> skip
    end,
    {noreply, StateName, State};
do_handle_info({srv_join, Sid, ZoneId, _}, StateName, State = #state{period = Period}) ->
    ets:insert(c_arena_peak_champion_srv_zone, {{Sid, Period}, ZoneId}),
    dets:insert(c_arena_peak_champion_srv_zone, {{Sid, Period}, ZoneId}),
    {noreply, StateName, State};

%% 同步巅峰冠军赛赛区信息
do_handle_info({synv_zone_info, Sid}, StateName, State = #state{period = Period}) ->
    ZoneInfo =
    case ets:lookup(c_arena_peak_champion_srv_zone, {Sid, Period}) of
        [{_,ZoneId} |_] ->
            case ets:lookup(c_arena_peak_champion_zone, ZoneId) of
                [Zone = #c_arena_zone_info{} |_] ->
                    Zone;
                _ ->
                    #c_arena_zone_info{}
            end;
        _ ->
            #c_arena_zone_info{}
    end,
    cluster_lib:cast(Sid, arena_peak_champion_mgr, info, [{synv_zone_info, Period, ZoneInfo}]),
    {noreply, StateName, State};

%% 收到游戏服信息
do_handle_info({update_zone_info, {SrvId, WorldLev, OPenTime, MergeSrvs}}, StateName, State) ->
    ets:insert(c_arena_peak_champion_srv_info, {SrvId, WorldLev, OPenTime, MergeSrvs}),
    dets:insert(c_arena_peak_champion_srv_info, {SrvId, WorldLev, OPenTime, MergeSrvs}),
    {noreply, StateName, State};

%% 收到游戏服数据信息
do_handle_info({update_zone_group_info, {SrvId, GroupSrvs, Num}}, StateName, State) ->
    ets:insert(c_arena_peak_champion_group_info, {SrvId, GroupSrvs, Num}),
    dets:insert(c_arena_peak_champion_group_info, {SrvId, GroupSrvs, Num}),

%%    ets:insert(c_arena_peak_group_join_ids, {SrvId, JoinIds}),
%%    dets:insert(c_arena_peak_group_join_ids, {SrvId, JoinIds}),
    {noreply, StateName, State};

do_handle_info(_Info, StateName, State) ->
    {noreply, StateName, State}.
%%--------------------------------------------
%% 状态变化
%%--------------------------------------------

%% 继续下一个状态
continue(StateName, State = #state{ts = Ts, timeout = Timeout}) ->
    Ms = date:unixtime(ms),
    {next_state, StateName, State, max(1, Ts + Timeout - Ms)}.
continue(StateName, Reply, State = #state{ts = Ts, timeout = Timeout}) ->
    Ms = date:unixtime(ms),
    {reply, Reply, StateName, State, max(1, Ts + Timeout - Ms)}.

%% 空闲期（初始阶段:到期时通知游戏服上传数据）
idle(timeout, State) ->
    case catch do_state_handle(timeout, idle, State) of
        {noreply, NewStateName, NewState} ->
            continue(NewStateName, NewState);
        _Reason ->
            ?ERR("状态机消息处理错误, 消息:~w, 状态:~w, ~w", [timeout, State, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理出现异常，需马上上线查看处理"), []), _Reason),
            continue(idle, State#state{ts = date:unixtime(ms), timeout = date:unixtime(ms) + ?day_ms})
    end;
idle(_Any, State) ->
    continue(idle, State).

%% 检查期（判断是否符合开启条件）
check(timeout, State) ->
    case catch do_state_handle(timeout, check, State) of
        {noreply, NewStateName, NewState} ->
            continue(NewStateName, NewState);
        _Reason ->
            ?ERR("状态机消息处理错误, 消息:~w, 状态:~w, ~w", [timeout, State, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理出现异常，需马上上线查看处理"), []), _Reason),
            continue(check, State#state{ts = date:unixtime(ms), timeout = date:unixtime(ms) + ?day_ms})
    end;
check(_Any, State) ->
    continue(check, State).

%% 检查期（判断是否符合开启条件）
ready(timeout, State) ->
    case catch do_state_handle(timeout, ready, State) of
        {noreply, NewStateName, NewState} ->
            continue(NewStateName, NewState);
        _Reason ->
            ?ERR("状态机消息处理错误, 消息:~w, 状态:~w, ~w", [timeout, State, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理出现异常，需马上上线查看处理"), []), _Reason),
            continue(ready, State#state{ts = date:unixtime(ms), timeout = date:unixtime(ms) + ?day_ms})
    end;
ready(_Any, State) ->
    continue(ready, State).

%% 检查期（判断是否符合开启条件）
open(timeout, State) ->
    case catch do_state_handle(timeout, open, State) of
        {noreply, NewStateName, NewState} ->
            continue(NewStateName, NewState);
        _Reason ->
            ?ERR("状态机消息处理错误, 消息:~w, 状态:~w, ~w", [timeout, State, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理出现异常，需马上上线查看处理"), []), _Reason),
            continue(open, State#state{ts = date:unixtime(ms), timeout = date:unixtime(ms) + ?day_ms})
    end;
open(_Any, State) ->
    continue(open, State).

%% 检查期（判断是否符合开启条件）
close(timeout, State) ->
    case catch do_state_handle(timeout, close, State) of
        {noreply, NewStateName, NewState} ->
            continue(NewStateName, NewState);
        _Reason ->
            ?ERR("状态机消息处理错误, 消息:~w, 状态:~w, ~w", [timeout, State, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理出现异常，需马上上线查看处理"), []), _Reason),
            continue(close, State#state{ts = date:unixtime(ms), timeout = date:unixtime(ms) + ?day_ms})
    end;
close(_Any, State) ->
    continue(close, State).

%% 未达到开启条件(等待下次检查)
check_close(timeout, State) ->
    case catch do_state_handle(timeout, check_close, State) of
        {noreply, NewStateName, NewState} ->
            continue(NewStateName, NewState);
        _Reason ->
            ?ERR("状态机消息处理错误, 消息:~w, 状态:~w, ~w", [timeout, State, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理出现异常，需马上上线查看处理"), []), _Reason),
            continue(check_close, State#state{ts = date:unixtime(ms), timeout = date:unixtime(ms) + ?day_ms})
    end;
check_close(_Any, State) ->
    continue(check_close, State).

do_state_handle(timeout, idle, State = #state{period = Period}) ->
    ?INFO("巅峰冠军赛进入开启检查期，通知游戏服上传自身数据：~w", [Period]),
    Ts = date:unixtime(ms),
    TimeOut = ?arena_peak_champion_check_time * 1000,

    ets:delete_all_objects(c_arena_peak_champion_group_info),
    dets:delete_all_objects(c_arena_peak_champion_group_info),
    ets:delete_all_objects(c_arena_peak_champion_srv_info),
    dets:delete_all_objects(c_arena_peak_champion_srv_info),
    ets:delete_all_objects(c_arena_peak_champion_srv_zone),
    dets:delete_all_objects(c_arena_peak_champion_srv_zone),
    ets:delete_all_objects(c_arena_peak_champion_zone),
    dets:delete_all_objects(c_arena_peak_champion_zone),

    cluster_lib:cast(all, arena_peak_champion_mgr, info, [update_zone_info]),
    self() ! sync_status_to_zone,
    sys_env:save(c_arena_peak_champion_state, {Ts, TimeOut, Period, check}),
    {noreply, check, State#state{ts = Ts, timeout = TimeOut, switch = check}};
do_state_handle(timeout, check, State = #state{period = Period}) ->
    ?INFO("巅峰冠军赛进入赛区计算阶段", []),
    Ts = date:unixtime(ms),
    NewPeriod = Period + 1,
    case c_arena_peak_champion_lib:calc_zone(NewPeriod) of
        false ->
            ?INFO("巅峰冠军赛赛季进入判断未开启阶段", []),
            {Week, H, M} = arena_peak_champion_data:get_constant(season_start),
            TimeOut = (date:week_next_diff([Week], {H, M, 0}) - ?arena_peak_champion_check_time - ?arena_peak_champion_ready_time) * 1000,
            sys_env:save(c_arena_peak_champion_state, {Ts, TimeOut, Period, check_close}),
            cluster_lib:cast(all, arena_peak_champion_mgr, info, [{synv_period_info, check_close}]),
            {noreply, check_close, State#state{ts = Ts, timeout = TimeOut, switch = check_close}};
        ZoneInfo ->
            ?INFO("巅峰冠军赛赛季进入数据准备阶段", []),
            Timeout = ?arena_peak_champion_ready_time * 1000,
            sys_env:save(c_arena_peak_champion_state, {Ts, Timeout, NewPeriod, ready}),
            MaxZoneId = case ets:info(c_arena_peak_champion_zone, size) of
                            Num when is_integer(Num) -> Num;
                            _ -> 0
                        end,
            L = util:get(c_arena_peak_champion_period_info, []),
            NewL = [{NewPeriod, MaxZoneId} | L],
            ets:insert(c_arena_peak_champion_period_info, NewL),
            dets:insert(c_arena_peak_champion_period_info, NewL),
            put(c_arena_peak_champion_period_info, NewL),

            Fun = fun(#c_arena_zone_info{zone_id = ZoneId, main_id = MainId}, Acc) ->
                [{ZoneId, MainId} | Acc]
                  end,
            MainInfo = ets:foldl(Fun, [], c_arena_peak_champion_zone),
            put(c_arena_peak_champion_zone_main_id, MainInfo),

            cluster_lib:cast(all, arena_peak_champion_mgr, info, [{synv_period_info, NewPeriod, MaxZoneId, MainInfo}]),
%%            [cluster_lib:cast(MainId, arena_peak_champion_mgr, info, [{synv_zone_info, NewPeriod, Data}]) || Data = #c_arena_zone_info{main_id = MainId} <- ZoneInfo],
            {noreply, ready, State#state{ts = Ts, timeout = Timeout, period = Period + 1, switch = ready}}
    end;
do_state_handle(timeout, check_close, State = #state{period = Period}) ->
    ?INFO("巅峰冠军赛进入开启检查期，通知游戏服上传自身数据：~w", [Period]),
    Ts = date:unixtime(ms),
    TimeOut = ?arena_peak_champion_check_time * 1000,

    ets:delete_all_objects(c_arena_peak_champion_group_info),
    dets:delete_all_objects(c_arena_peak_champion_group_info),
    ets:delete_all_objects(c_arena_peak_champion_srv_info),
    dets:delete_all_objects(c_arena_peak_champion_srv_info),
    ets:delete_all_objects(c_arena_peak_champion_srv_zone),
    dets:delete_all_objects(c_arena_peak_champion_srv_zone),
    ets:delete_all_objects(c_arena_peak_champion_zone),
    dets:delete_all_objects(c_arena_peak_champion_zone),

    cluster_lib:cast(all, arena_peak_champion_mgr, info, [update_zone_info]),
    self() ! sync_status_to_zone,
    sys_env:save(c_arena_peak_champion_state, {Ts, TimeOut, Period, check}),
    {noreply, check, State#state{ts = Ts, timeout = TimeOut, switch = check}};
do_state_handle(timeout, ready, State = #state{period = Period}) ->
    ?INFO("巅峰冠军赛进入开启阶段", []),
    Ts = date:unixtime(ms),
    TimeOut = ?day_s(arena_peak_champion_data:get_constant(open_time)) * 1000,
    self() ! sync_status_to_zone,
    sys_env:save(c_arena_peak_champion_state, {Ts, TimeOut, Period, open}),
    ZoneInfo = ets:tab2list(c_arena_peak_champion_zone),
    [cluster_lib:cast(MainId, arena_peak_champion_mgr, info, [open]) || Data = #c_arena_zone_info{main_id = MainId} <- ZoneInfo],
    {noreply, open, State#state{ts = Ts, timeout = TimeOut, switch = open}};
do_state_handle(timeout, open, State = #state{period = Period}) ->
    ?INFO("巅峰冠军赛进入关闭阶段", []),
    Ts = date:unixtime(ms),
    TimeOut = 1000 * (?day_s(arena_peak_champion_data:get_constant(close_time)) - ?arena_peak_champion_check_time - ?arena_peak_champion_ready_time),
    self() ! sync_status_to_zone,
    sys_env:save(c_arena_peak_champion_state, {Ts, TimeOut, Period, close}),
    {noreply, close, State#state{ts = Ts, timeout = TimeOut, switch = close}};
do_state_handle(timeout, close, State = #state{period = Period}) ->
    ?INFO("巅峰冠军赛进入开启检查期，通知游戏服上传自身数据：~w", [Period]),
    Ts = date:unixtime(ms),
    TimeOut = ?arena_peak_champion_check_time * 1000,

    ets:delete_all_objects(c_arena_peak_champion_group_info),
    dets:delete_all_objects(c_arena_peak_champion_group_info),
    ets:delete_all_objects(c_arena_peak_champion_srv_info),
    dets:delete_all_objects(c_arena_peak_champion_srv_info),
    ets:delete_all_objects(c_arena_peak_champion_srv_zone),
    dets:delete_all_objects(c_arena_peak_champion_srv_zone),
    ets:delete_all_objects(c_arena_peak_champion_zone),
    dets:delete_all_objects(c_arena_peak_champion_zone),

    cluster_lib:cast(all, arena_peak_champion_mgr, info, [update_zone_info]),
    self() ! sync_status_to_zone,
    sys_env:save(c_arena_peak_champion_state, {Ts, TimeOut, Period, check}),
    {noreply, check, State#state{ts = Ts, timeout = TimeOut, switch = close}};
do_state_handle(_Info, StateName, State) ->
    {noreply, StateName, State}.

is_main(SidT) ->
    Sid = cluster_lib:call(SidT, sys_lib, srv_id, []),
    MainInfo = util:get(c_arena_peak_champion_zone_main_id, []),
    case lists:keyfind(Sid, 2, MainInfo) of
        {_ZoneId, Sid} -> true;
        _ -> false
    end.

add_merge_srv(Sid, Period) ->
    ZoneId = get_zone_id(Sid, Period),
    case ets:lookup(c_arena_peak_champion_zone, ZoneId) of
        [Zone = #c_arena_zone_info{do_merge_lists = L} |_] ->
            NewZone = Zone#c_arena_zone_info{do_merge_lists = [Sid | lists:delete(Sid, L)]},
            ets:insert(c_arena_peak_champion_zone, NewZone),
            dets:insert(c_arena_peak_champion_zone, NewZone),
            ?DEBUG("巅峰赛合服处理, 已经合并了的服:~w", [{ZoneId, [Sid | lists:delete(Sid, L)]}]),
            ok;
        _ ->
            ?INFO("巅峰赛合服处理:找不到赛区数据~w", [{Sid, ZoneId}]),
            skip
    end.

%% 服还在，把数据从被合列表移除
del_merge_srv(Sid, Period) ->
    ZoneId = get_zone_id(Sid, Period),
    case ets:lookup(c_arena_peak_champion_zone, ZoneId) of
        [Zone = #c_arena_zone_info{do_merge_lists = L} |_] ->
            NewZone = Zone#c_arena_zone_info{do_merge_lists = lists:delete(Sid, L)},
            ets:insert(c_arena_peak_champion_zone, NewZone),
            dets:insert(c_arena_peak_champion_zone, NewZone),
            ok;
        _ -> skip
    end.
