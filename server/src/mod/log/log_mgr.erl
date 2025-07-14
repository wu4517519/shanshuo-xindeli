%%----------------------------------------------------
%  日志管理
%% 
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(log_mgr).
-behaviour(gen_server).
-export([write/1, info/1, cast/1, call/1, print/0, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {next_id = 0, switch = open}).
-include("common.hrl").
-define(PROC_NUM, 5).      %% 需启动的日志处理器数量

%% @doc 写日志
write(Log) -> ?MODULE ! {write, Log}.

%% @doc IFNO信息请求
info(Info) -> ?MODULE ! Info.

%% @doc CAST信息请求
cast(Info) -> gen_server:cast(?MODULE, Info).

%% @doc CALL同步调用
call(Info) ->
    ?CALL(?MODULE, Info).

%% @doc 查看日志进程信息
print() -> ?MODULE ! print.

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

init([]) ->
    ?INFO("[~w] 正在启动...", [?MODULE]),
    process_flag(trap_exit, true),
    ets:new(log_pids, [set, named_table, public, {keypos, 1}]),
    log_file:start_num(),
    start_proc(?PROC_NUM),
    start_type_proc(),
    NextId = sys_env:get(log_next_id, 1),
    State = #state{next_id = NextId},
    erlang:send_after(50000, self(), loop), %% 定时保存日志ID，以减少系统故障时丢失的日志
    ?INFO("[~w] 启动完成 log_next_id=~w", [?MODULE, NextId]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

%% 处理日志ID并转发到处理进程
handle_info({write, Content = #{"header_type" := Type}}, State = #state{next_id = Id, switch = open}) ->
    Pid = get_type_pid(Type),
    Pid ! {write, Id, Content},
    NextId = Id + 1,
    {noreply, State#state{next_id = NextId}};
handle_info({write, Content}, State = #state{next_id = Id, switch = open}) ->
    Pid = get(Id rem ?PROC_NUM + 1),
    Pid ! {write, Id, Content},
    NextId = Id + 1,
    {noreply, State#state{next_id = NextId}};

handle_info(loop, State = #state{next_id = NextId}) ->
    sys_env:save(log_next_id, NextId),
    erlang:send_after(5000, self(), loop), %% 定时保存日志ID，以减少系统故障时丢失的日志
    {noreply, State};

%% 开关处理
handle_info({switch, Switch}, State) ->
    {noreply, State#state{switch = Switch}};

handle_info({'EXIT', Pid, Reason}, State) when Reason =/= normal ->
    case erase(Pid) of 
        {Type, N} ->
            erase({Type,N}),
            ?ERR("收到日志[~s_~w]异常退出信息:~w", [Type, N, Reason]);
        FileName when is_list(FileName) ->
            ?ERR("收到日志[~s]异常退出信息:~w", [FileName, Reason]),
            case log_proc:start_link(FileName, false) of 
                {ok, NPid} -> 
                    put(NPid, FileName),
                    put(FileName, NPid);
                _Err -> ?ERR("重启日志[~s]失败:~w", [FileName, _Err])
            end;
        _Err ->
            ok
    end,
    {noreply, State};

handle_info(print, State)  ->
    [Pid ! print || {_, Pid} <- get(), is_pid(Pid)],
    {noreply, State};

handle_info(_Info, State = #state{switch = open}) ->
    ?ERR("接收到非法信息:~w", [_Info]),
    {noreply, State};
handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, #state{next_id = NextId}) ->
    sys_env:save(log_next_id, NextId),
    ?INFO("关闭:~w", [_Reason]),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% 启动日志处理进程
start_proc(0) -> ok;
start_proc(N) ->
    FileName = lists:concat(["log_", N]),
    {ok, Pid} = log_proc:start_link(FileName, N =:= 1),
    put(FileName, Pid),
    put(Pid, FileName),
    put(N, Pid),
    start_proc(N - 1).

%% 根据类型获取PID
get_type_pid(Type) ->
    Id = util:get({log_idx, Type}, 0),
    put({log_idx, Type}, Id + 1),
    MaxProc = type_proc_num(Type),
    N = Id rem MaxProc + 1,
    case get({Type, N}) of 
        undefined -> start_type_proc(Type, N);
        Pid -> Pid 
    end.

%% 启动指定类型日志进程
start_type_proc() ->
    [start_type_proc(Type) || Type <- type_list()].
start_type_proc(Type) ->
    [start_type_proc(Type, N) || N <- lists:seq(1, type_proc_num(Type))].
start_type_proc(Type, N) ->
    FileName = lists:concat(["log_", util:to_list(Type), "_", N]),
    {ok, Pid} = log_proc:start_link(FileName, false),
    put({Type, N}, Pid),
    put(Pid, {Type, N}),
    Pid.

%% 日志所有类型
type_list() ->
    [<<"virtual-currencies">>
     ,<<"virtual-items">> 
     ,<<"level-up">> 
     ,<<"task-log">> 
     ,<<"custom-event">> 
     ,<<"join-log">> 
     ,<<"payment">> 
     ,<<"experience">> 
     ,<<"login">> 
     ,<<"session">> 
     ,<<"rank-list">> 
    ].     %% 日志类型

%% 指定类型启动进程数量
type_proc_num(<<"virtual-currencies">>) -> 5;
type_proc_num(<<"virtual-items">>) -> 3;
type_proc_num(<<"task-log">>) -> 3;
type_proc_num(<<"experience">>) -> 3;
type_proc_num(<<"pet">>) -> 5;
type_proc_num(_) -> 2.
