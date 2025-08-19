%%----------------------------------------------------
%% {{desc}}
%%
%% @author {{author}}
%%----------------------------------------------------
-module({{mod}}).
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
-export([idle/2]).
-record(state, {
          ts = 0
          ,timeout = 0
          ,switch = open
         }).
-include("common.hrl").
-include("role.hrl").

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
    IdelTimeout = 86400000,
    State = #state{ts = date:now(), timeout = IdelTimeout},
    ?INFO("启动完成"),
    {ok, idle, State, IdelTimeout}.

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

%% 开始控制
handle_info({switch, S}, StateName, State) when S =:= open orelse S =:= close ->
    continue(StateName, State#state{switch = S});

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

do_handle_info(_Info, StateName, State) ->
    {noreply, StateName, State}.
%%--------------------------------------------
%% 状态变化
%%--------------------------------------------

%% 继续下一个状态
continue(StateName, State = #state{ts = Ts, timeout = Timeout}) ->
    {next_state, StateName, State, date:time_left(Timeout, Ts)}.

continue(StateName, Reply, State = #state{ts = Ts, timeout = Timeout}) ->
    {reply, Reply, StateName, State, date:time_left(Timeout, Ts)}.

%% 空闲
idle(timeout, State) ->
    case catch do_state_handle(timeout, idle, State) of
        {noreply, NewStateName, NewState} ->
            continue(NewStateName, NewState);
        _Reason ->
            ?ERR("状态机消息处理错误, 消息:~w, 状态:~w, ~w", [timeout, idle, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理出现异常，需马上上线查看处理"), []), _Reason),
            continue(idle, State#state{ts = date:now()})
    end;
idle(_Any, State) ->
    continue(idle, State).

do_state_handle(_Info, StateName, State) ->
    {noreply, StateName, State}.


