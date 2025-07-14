%%----------------------------------------------------
%% 新版组队竞技场中央服管理进程
%%
%% @author liufenglin/240039421@qq.com
%%----------------------------------------------------
-module(c_holiday_arena_team_mgr).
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
-export([
    gm_clear/0
    ,update_ets/3
]).
-export([call_apply/1, apply/1]).
-export([continue/2, continue/3]).
-export([init/1, handle_event/3, handle_sync_event/4, handle_info/3, terminate/3, code_change/4]).
-export([idle/2, check/2, open/2]).
-record(state, {
    ts = 0
    ,timeout = 0
    ,switch = idle
    ,period = 0
}).
-include("common.hrl").
-include("role.hrl").

%% @doc gm指令:清空赛季数据，重新开启
gm_clear() ->
    ?MODULE ! gm_clear.

%% @doc GM指令
-spec m() -> ok.
m() ->
    ?INFO("有人输入了下阶段"),
    gen_fsm:send_event(?MODULE, timeout).

%% @doc  更新ets|dets信息
-spec update_ets(atom(), any(), ets | dets | all) -> ok.
update_ets(Tab, Data, all) ->
    ets:insert(Tab, Data),
    dets:insert(Tab, Data).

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

    %% sid-main_id对应表 {{Sid, Period}, MainId}
    d_ets_lib:new_d_ets(c_holiday_arena_team_main_ids, "dets/c_holiday_arena_team_main_ids.dets", 1, set),
    d_ets_lib:load_dets_to_ets(c_holiday_arena_team_main_ids, undefined),

    Ms = date:unixtime(ms),
    {Ts, TimeOut, NewPeriod, Switch} =
        case sys_env:get(c_holiday_arena_team_state) of
            {TsT, _T, NewPeriodT, idle} -> %% 空闲期校验下个周期的开启时间
                TimeOutT = ?minu_s(300) * 1000,
                {TsT, TimeOutT, NewPeriodT, idle};
            {TsT, TimeOutT, NewPeriodT, StateT} ->
                {TsT, TimeOutT, NewPeriodT, StateT};
            _ ->
                TimeOutT = ?minu_s(300) * 1000,
                {Ms, TimeOutT, 0, idle}
        end,
    sys_env:save(c_holiday_arena_team_state, {Ts, TimeOut, NewPeriod, Switch}),
    State = #state{ts = Ts, timeout = TimeOut, switch = Switch, period = NewPeriod},
    ?INFO("启动完成"),
    {ok, Switch, State, max(?minu_ms(300), Ts + TimeOut - Ms)}.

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
    dets:insert(c_holiday_arena_team_main_ids, ets:tab2list(c_holiday_arena_team_main_ids)),
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, StateName, State, _Extra) ->
    {ok, StateName, State}.

do_handle_sync_event(_Request, _From, StateName, State) ->
    {reply, ok, StateName, State}.

do_handle_info(update_period_info, StateName, State = #state{period = Period}) ->
    cluster_lib:cast(all, holiday_arena_team_mgr, info, [{update_period_info, StateName, Period}]),
    {noreply, StateName, State};

do_handle_info({update_period_info, FromPid}, StateName, State = #state{period = Period}) ->
    FromPid ! {update_period_info, StateName, Period},
    {noreply, StateName, State};
do_handle_info(gm_clear, StateName, State = #state{period = Period}) ->
    ?INFO("GM重置"),
    Ms = date:unixtime(ms),
    TimeOutT = 5000,
    ets:delete_all_objects(c_holiday_arena_team_main_ids),
    sys_env:save(c_holiday_arena_team_state, {Ms, TimeOutT, 0, idle}),
    cluster_lib:cast(all, holiday_arena_team_mgr, info, [{synv_period_info, idle, 0}]),
    {noreply, idle, State#state{period = 0, switch = idle, ts = date:unixtime(ms), timeout = TimeOutT}};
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

%% 空闲
idle(timeout, State) ->
    case catch do_state_handle(timeout, idle, State) of
        {noreply, NewStateName, NewState} ->
            continue(NewStateName, NewState);
        _Reason ->
            ?ERR("状态机消息处理错误, 消息:~w, 状态:~w, ~w", [timeout, idle, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理出现异常，需马上上线查看处理"), []), _Reason),
            continue(idle, State#state{ts = date:unixtime(ms), timeout = date:unixtime(ms) + ?day_ms})
    end;
idle(_Any, State) ->
    continue(idle, State).

%% 空闲
check(timeout, State) ->
    case catch do_state_handle(timeout, check, State) of
        {noreply, NewStateName, NewState} ->
            continue(NewStateName, NewState);
        _Reason ->
            ?ERR("状态机消息处理错误, 消息:~w, 状态:~w, ~w", [timeout, check, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理出现异常，需马上上线查看处理"), []), _Reason),
            continue(check, State#state{ts = date:unixtime(ms), timeout = date:unixtime(ms) + ?day_ms})
    end;
check(_Any, State) ->
    continue(check, State).

%% 进行中
open(timeout, State) ->
    case catch do_state_handle(timeout, open, State) of
        {noreply, NewStateName, NewState} ->
            continue(NewStateName, NewState);
        _Reason ->
            ?ERR("状态机消息处理错误, 消息:~w, 状态:~w, ~w", [timeout, open, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理出现异常，需马上上线查看处理"), []), _Reason),
            continue(open, State#state{ts = date:unixtime(ms), timeout = date:unixtime(ms) + ?day_ms})
    end;
open(_Any, State) ->
    continue(open, State).

do_state_handle(timeout, idle, State = #state{period = Period}) ->
    ?INFO("活动组队竞技场判断是否开启：~w", [State]),
    NewPeriod = Period + 1,
    Ts = date:unixtime(ms),
    case holiday_arena_team_data:get_period_info(NewPeriod) of
        {StartTimeT, EndTimeT} ->
            Now = date:unixtime(),
            StartTime = date:parse_time(StartTimeT),
            EndTime = date:parse_time(EndTimeT),

            CheckTime = StartTime - ?minu_s(30),

            case Now >= CheckTime andalso Now =< EndTime of
                true ->
                    ?INFO("活动组队竞技场判断为在数据采集期间内，进入数据采集阶段"),
                    TimeOut = ?minu_ms(30),
                    sys_env:save(c_holiday_arena_team_state, {Ts, TimeOut, NewPeriod, check}),
                    cluster_lib:cast(all, holiday_arena_team_mgr, info, [{synv_period_info, check, NewPeriod}]),
                    {noreply, check, State#state{ts = Ts, timeout = TimeOut, switch = check, period = NewPeriod}};
                _ when Now < CheckTime ->
                    ?INFO("活动组队竞技场判断为未到数据采集时间:~w", [CheckTime]),
                    TimeOut = (CheckTime - Now) * 1000,
                    sys_env:save(c_holiday_arena_team_state, {Ts, TimeOut, Period, idle}),
                    {noreply, idle, State#state{ts = Ts, timeout = TimeOut, switch = idle}};
                _ ->
                    ?INFO("活动组队竞技场判断不在数据检查时间内:~w", [EndTime]),
                    {noreply, idle, State#state{ts = Ts, timeout = ?day_ms, switch = idle}}
            end;
        _Err ->
            ?INFO("活动组队竞技场判断为不开启, 读取不到下一周期的数据：~w", [_Err]),
            {noreply, idle, State#state{ts = Ts, timeout = ?day_ms, switch = idle}}
    end;

do_state_handle(timeout, check, State = #state{period = Period}) ->
    ?INFO("活动组队竞技场判断是否开启：~w", [State]),
    Ts = date:unixtime(ms),
    case holiday_arena_team_data:get_period_info(Period) of
        {StartTimeT, EndTimeT} ->
            Now = date:unixtime(),
            StartTime = date:parse_time(StartTimeT),
            EndTime = date:parse_time(EndTimeT),

            case Now >= StartTime andalso Now < EndTime of
                true ->
                    ?INFO("活动组队竞技场判断为在活动开启期间内，进入开启阶段"),
                    TimeOut = (EndTime - Now) * 1000,
                    sys_env:save(c_holiday_arena_team_state, {Ts, TimeOut, Period, open}),
                    cluster_lib:cast(all, holiday_arena_team_mgr, info, [{synv_period_info, open, Period}]),
                    {noreply, open, State#state{ts = Ts, timeout = TimeOut, switch = open, period = Period}};
                _ ->
                    ?INFO("活动组队竞技场判断不在活动开启期间内:~w", [{StartTime, EndTime}]),
                    {noreply, idle, State#state{ts = Ts, timeout = ?day_ms, switch = idle}}
            end;
        _Err ->
            ?INFO("活动组队竞技场判断为不开启, 读取不到下一周期的数据：~w", [_Err]),
            {noreply, idle, State#state{ts = Ts, timeout = ?day_ms, switch = idle}}
    end;

do_state_handle(timeout, open, State = #state{period = Period}) ->
    ?INFO("活动组队竞技场进入空闲期：~w", [State]),
    Ts = date:unixtime(ms),
    %% 等结算完 再判断开启下一阶段
    TimeOut = ?minu_ms(30),
    sys_env:save(c_holiday_arena_team_state, {Ts, TimeOut, Period, idle}),
    cluster_lib:cast(all, holiday_arena_team_mgr, info, [{synv_period_info, idle, Period}]),
    {noreply, idle, State#state{ts = Ts, timeout = TimeOut, switch = idle, period = Period}};

do_state_handle(_Info, StateName, State) ->
    {noreply, StateName, State}.
