%%----------------------------------------------------
%% 勇者夺宝大世界管理进程
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(c_holiday_snatch_mgr).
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
-export([init/1, handle_event/3, handle_sync_event/4, handle_info/3, terminate/3, code_change/4]).
-export([close/2, open/2]).
-export([
    get_holiday_snatch/1
    ,init_info/0
    ,init_info/1
    ,update_ets/3

    ,gm_update_role_info/0
]).
-record(state, {
          ts = 0
          ,timeout = 0
          ,switch = open
          ,period = 1
          ,camp_id = 0    %% 活动id用于判断是否新活动
         }).
-include("common.hrl").
-include("role.hrl").
-include("holiday_snatch.hrl").

%% 通知游戏服上传数据
gm_update_role_info() ->
    case sys_lib:srv_id() == <<"center_7">> of
        false ->
            big_world_lib:cast(all, holiday_snatch_mgr, info, [update_zone_role_info]);
        _ ->
            cluster_lib:cast(all, holiday_snatch_mgr, info, [update_zone_role_info])
    end.

%% 获取一个组信息
-spec get_holiday_snatch(pos_integer()) -> #holiday_snatch{}.
get_holiday_snatch(ZoneId) ->
    case catch ets:lookup(c_holiday_snatch_list, ZoneId) of
        [Data = #holiday_snatch{} | _] -> Data;
        _ ->
            Data = init_zone_info(ZoneId),
            update_ets(c_holiday_snatch_list, Data, all),
            Data
    end.

% 初始化一个组信息
init_zone_info(ZoneId) ->
    #holiday_snatch{
        zone_id = ZoneId
        ,info = init_info()
    }.
init_info() ->
    PosList = holiday_snatch_data:all_pos(),
    [init_info(Pos) || Pos <- PosList].
init_info(Pos) ->
    Fid = holiday_snatch_data:get_pos_f_id(Pos),
    RandList = holiday_snatch_data:get_rand_list(Fid),
    {Id, _} = util:rand_list(RandList, 2),
    #holiday_snatch_info{
        pos = Pos
        ,id = Id
        ,rand_list = do_init_rand_ids(Pos, Id)
    }.

do_init_rand_ids(Pos, Id) ->
    NeedNum = holiday_snatch_data:get_limit_num(Id) + 50,
    Min = 10000 * Pos + 1,
    Max = 10000 * Pos + 9999,
    rand_num(Min, Max, NeedNum, #{}, []).
rand_num(_Min, _Max, 0, _Maps, L) -> L;
rand_num(Min, Max, NeedNum, Maps, L) ->
    RandNum = util:rand(Min, Max),
    case maps:get(RandNum, Maps, undefined) of
        undefined ->
            rand_num(Min, Max, NeedNum-1, Maps#{RandNum => RandNum}, [RandNum | L]);
        _ ->
            rand_num(Min, Max, NeedNum, Maps, L)
    end.
%%rand_num2(Min, Max, NeedNum) ->
%%    List = list_util:shuffle(lists:seq(Min, Max)),
%%    {L, _} = list_util:split(NeedNum, List),
%%    L.

%% 更新ets/dets信息
update_ets(Tab, Data, reset_all) ->
    ets:delete_all_objects(Tab),
    dets:delete_all_objects(Tab),
    update_ets(Tab, Data, ets),
    update_ets(Tab, Data, dets);
update_ets(Tab, Data, all) ->
    update_ets(Tab, Data, ets),
    update_ets(Tab, Data, dets);
update_ets(Tab, Data, ets) ->
    ets:insert(Tab, Data);
update_ets(Tab, Data, dets) ->
    dets:insert(Tab, Data).

%% @doc GM指令
-spec m() -> ok.
m() ->
    ?INFO("有人输入了下阶段"),
    gen_fsm:send_event(?MODULE, timeout).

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
    %% 各个分组信息
    dets:open_file(c_holiday_snatch_list, [{file, "./dets/c_holiday_snatch_list.dets"}, {keypos, #holiday_snatch.zone_id}]),
    ets:new(c_holiday_snatch_list, [set, named_table, public, {keypos, #holiday_snatch.zone_id}]),
    %% 统计游戏服玩家人数
    dets:open_file(c_holiday_snatch_role, [{file, "./dets/c_holiday_snatch_role.dets"}, {keypos, #holiday_snatch_role_info.sid}]),
    ets:new(c_holiday_snatch_role, [set, named_table, public, {keypos, #holiday_snatch_role_info.sid}]),
    %% 游戏服分配的组id
    dets:open_file(c_holiday_snatch_zone_info, [{file, "./dets/c_holiday_snatch_zone_info.dets"}, {keypos, 1}]),
    ets:new(c_holiday_snatch_zone_info, [set, named_table, public, {keypos, 1}]),
    %% 游戏服分配的组id
    dets:open_file(c_holiday_snatch_srv_info, [{file, "./dets/c_holiday_snatch_srv_info.dets"}, {keypos, 1}]),
    ets:new(c_holiday_snatch_srv_info, [set, named_table, public, {keypos, 1}]),
    %% 游戏服分配的组id
    dets:open_file(c_holiday_snatch_zone_log, [{file, "./dets/c_holiday_snatch_zone_log.dets"}, {keypos, 1}]),
    ets:new(c_holiday_snatch_zone_log, [set, named_table, public, {keypos, 1}]),
    %% 杂项数据
    dets:open_file(c_holiday_snatch_other, [{file, "./dets/c_holiday_snatch_other.dets"}, {keypos, 1}]),
    ets:new(c_holiday_snatch_other, [set, named_table, public, {keypos, 1}]),
    %% 缓存分组管理进程id
    ets:new(c_holiday_snatch_pids, [set, named_table, public, {keypos, 1}]),

    ets:from_dets(c_holiday_snatch_role, c_holiday_snatch_role),
    ets:from_dets(c_holiday_snatch_list, c_holiday_snatch_list),
    ets:from_dets(c_holiday_snatch_zone_info, c_holiday_snatch_zone_info),
    ets:from_dets(c_holiday_snatch_srv_info, c_holiday_snatch_srv_info),
    ets:from_dets(c_holiday_snatch_other, c_holiday_snatch_other),
    ets:from_dets(c_holiday_snatch_zone_log, c_holiday_snatch_zone_log),

    Ms = date:unixtime(ms),
    {Ts, TimeOut, NewPeriod, Switch, CampId} =
        case sys_env:get(c_holiday_snatch_state) of
            {TsT, TimeOutT, NewPeriodT, StateT, CampIdT} ->
                {TsT, TimeOutT, NewPeriodT, StateT, CampIdT};
            _ ->
                OpenTime = holiday_snatch_data:get_constant(holiday_open_time),
                TimeOutT = date:next_diff(OpenTime),
                {Ms, TimeOutT * 1000, 1, close, 0}
        end,
    case sys_env:get(c_holiday_snatch_camp) of
        {_, close} ->
            %% 游戏服已通知了活动关闭
            sys_env:save(c_holiday_snatch_state, {Ts, TimeOut, NewPeriod, close, CampId}),
            State = #state{ts = Ts, timeout = TimeOut, switch = Switch, period = NewPeriod},
            ?INFO("启动完成"),
            {ok, close, State, max(1, Ts + TimeOut - Ms)};
        _ ->
            do_init(),
            sys_env:save(c_holiday_snatch_state, {Ts, TimeOut, NewPeriod, Switch, CampId}),
            State = #state{ts = Ts, timeout = TimeOut, switch = Switch, period = NewPeriod, camp_id = CampId},
            ?INFO("启动完成"),
            {ok, Switch, State, max(1, Ts + TimeOut - Ms)}
    end.

do_init() ->
    Fun = fun(Data) ->
        {ok, _Pid} = c_holiday_snatch:start_link(Data),
        continue
    end,
    dets:traverse(c_holiday_snatch_list, Fun).

handle_event(_Event, StateName, State) ->
    continue(StateName, State).

handle_sync_event(_Event, _From, StateName, State) ->
    Reply = ok,
    continue(StateName, Reply, State).

%% 开始控制
handle_info({switch, S}, StateName, State) when S =:= open orelse S =:= close ->
    continue(StateName, State#state{switch = S});

%% 游戏服上传了活跃人数
handle_info({update_zone_role_info, {SrvId, Num, OPenTime, MergeList}}, StateName, State) ->
    Info = #holiday_snatch_role_info{sid = SrvId, num = Num, open_srv_time = OPenTime, merge_srvs = MergeList},
    update_ets(c_holiday_snatch_role, Info, all),
    ZoneId = c_holiday_snatch_lib:get_zone_id(SrvId),
    case ZoneId > 0 of
        true -> update_ets(c_holiday_snatch_srv_info, {SrvId, ZoneId}, all);
        _ -> ok
    end,
    continue(StateName, State);

%% 重新分组 并启动管理进程
handle_info(star_all_zone, StateName, State) ->
    ?INFO("活动手动执行重新分组", []),
    Pids = ets:tab2list(c_holiday_snatch_pids),
    [Pid ! {stop, normal} || {Pid, _} <- Pids],

    ets:delete_all_objects(c_holiday_snatch_list),
    dets:delete_all_objects(c_holiday_snatch_list),
    ets:delete_all_objects(c_holiday_snatch_pids),

    MaxZoneId = c_holiday_snatch_lib:calc_zone(),
    start_all_zone(MaxZoneId),
    big_world_lib:cast(center_all, holiday_snatch_mgr, info, [{sync_data, big_world}]),
    ?INFO("活动手动执行重新分组完成", []),
    continue(StateName, State);

%% 游戏服上传活动重载了
handle_info({holiday_reset, CampId}, StateName, State = #state{camp_id = CampId}) ->
    ?INFO("活动重载后，没变化~w", [CampId]),
    continue(StateName, State);
handle_info({holiday_reset, CampId}, StateName, State = #state{}) ->
    %% 活动id变化 处理新的活动
    ?INFO("活动重载后，处理新的活动~w", [{CampId, State#state.camp_id}]),
    Pids = ets:tab2list(c_holiday_snatch_pids),
    [Pid ! {stop, normal} || {Pid, _} <- Pids],

    ets:delete_all_objects(c_holiday_snatch_list),
    dets:delete_all_objects(c_holiday_snatch_list),

    ets:delete_all_objects(c_holiday_snatch_zone_info),
    dets:delete_all_objects(c_holiday_snatch_zone_info),

    ets:delete_all_objects(c_holiday_snatch_zone_log),
    dets:delete_all_objects(c_holiday_snatch_zone_log),

    ets:delete_all_objects(c_holiday_snatch_srv_info),
    dets:delete_all_objects(c_holiday_snatch_srv_info),

    ets:delete_all_objects(c_holiday_snatch_pids),

    MaxZoneId = c_holiday_snatch_lib:calc_zone(),
    start_all_zone(MaxZoneId),

    {Ts, TimeOut, Period, Status, _} = sys_env:get(c_holiday_snatch_state),
    sys_env:save(c_holiday_snatch_state, {Ts, TimeOut, Period, Status, CampId}),

    continue(StateName, State#state{camp_id = CampId});

%% 游戏服同步数据
handle_info({sync_data, Sid, FromPid}, StateName, State) ->
    Type =
    case sys_lib:srv_id() == <<"center_7">> of
        false -> big_world;
        _ -> cluster
    end,
    ZoneId = c_holiday_snatch_lib:get_zone_id(Sid),
    ZonePid = c_holiday_snatch_lib:get_pid(ZoneId),
    {Ts, TimeOut, _, _, _} = sys_env:get(c_holiday_snatch_state),
    FromPid ! {sync_status_to_zone, StateName, Ts, TimeOut, ZonePid, Type},
    ?INFO("[~ts]同步了活动数据， ZoneId:~w, zone_pid:~w", [Sid, ZoneId, ZonePid]),
    continue(StateName, State);
handle_info(sync_status_to_zone, StateName, State) ->
    {Ts, TimeOut, _, _, _} = sys_env:get(c_holiday_snatch_state),
    case sys_lib:srv_id() == <<"center_7">> of
        false ->
            big_world_lib:cast(all, holiday_snatch_mgr, info, [{sync_status_to_zone2, StateName, Ts, TimeOut, big_world}]);
        _ ->
            cluster_lib:cast(all, holiday_snatch_mgr, info, [{sync_status_to_zone2, StateName, Ts, TimeOut, cluster}])
    end,
    continue(StateName, State);


handle_info({'EXIT', Pid, Reason}, StateName, State) when Reason =/= normal ->
    case ets:lookup(c_holiday_snatch_pids, Pid) of
        [{Pid, ZoneId}] ->
            ?ERR("接收到夺宝活动异常退出信息:~w ~w", [ZoneId, Reason]),
            ets:delete(c_holiday_snatch_pids, Pid),
            case c_holiday_snatch:start_link(ZoneId) of
                {ok, _Gpid} -> ok;
                _Err -> ?ERR("重启夺宝活动进程失败:~w ~w", [ZoneId, _Err])
            end;
        _Err ->
            ?ERR("接收到夺宝活动异常退出信息 不能重启, 原因:~w :~w ", [Reason, _Err])
    end,
    continue(StateName, State);

handle_info(_Info, StateName, State) ->
    continue(StateName, State).

terminate(_Reason, _StateName, _State) ->
    ?INFO("开始关闭"),
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, StateName, State, _Extra) ->
    {ok, StateName, State}.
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

%% 空闲
close(timeout, State = #state{period = Period, camp_id = CampId}) ->
    Ts = date:unixtime(ms),
    TimeOut = date:next_diff(holiday_snatch_data:get_constant(holiday_close_time)) * 1000,
    sys_env:save(c_holiday_snatch_state, {Ts, TimeOut, Period, open, CampId}),
    self() ! sync_status_to_zone,

    Pids = ets:tab2list(c_holiday_snatch_pids),
    [Pid ! open || {Pid, _} <- Pids],

    continue(open, State#state{ts = Ts, timeout = TimeOut});
close(_Any, State) ->
    continue(close, State).

%% 开启状态
open(timeout, State = #state{period = Period, camp_id = CampId}) ->
    ?INFO("勇者夺宝进入第~w期结束", [Period]),
    Ts = date:unixtime(ms),
    TimeOut = date:next_diff(holiday_snatch_data:get_constant(holiday_open_time)) * 1000,
    sys_env:save(c_holiday_snatch_state, {Ts, TimeOut, Period + 1, close, CampId}),
    self() ! sync_status_to_zone,

    Pids = ets:tab2list(c_holiday_snatch_pids),
    [Pid ! close || {Pid, _} <- Pids],

    continue(close, State#state{ts = Ts, timeout = TimeOut});
open(_Any, State) ->
    continue(open, State).

start_all_zone(MaxZoneId) when MaxZoneId =< 0 -> ok;
start_all_zone(MaxZoneId) ->
    c_holiday_snatch:start_link(MaxZoneId),
    start_all_zone(MaxZoneId - 1).
