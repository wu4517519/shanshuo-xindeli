%%----------------------------------------------------
%% @doc 垃圾回收进程
%% @author cayleung@gmail.com
%% @end
%%----------------------------------------------------
-module(sys_gc).
-behaviour(gen_server).
-export([
        gc_all/0
        ,gc/1
        ,info/1
    ]
).
-export([start_link/0, init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-include("common.hrl").
-record(state, {len = 0, queue = queue:new()}).
-define(gc_pid_max_len, 5000). %% 最多缓存PID数量

%% ----------------------------------------------------
%% 对外接口
%% ----------------------------------------------------
%% @hidden
%% @spec start_link() -> {ok, Pid} | ignore | {error, Error}
%% Host = binary()
%% Port = int()
%% Pid = pid()
%% Error = atom()
%% @doc 启动服务
start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

%% @doc IFNO信息请求
info(Info) -> ?MODULE ! Info.

%% GC
gc(Pid) -> info({gc, Pid}).

gc_all() ->
    [erlang:garbage_collect(Pid) || Pid <- erlang:processes()],
    ok.

%% ----------------------------------------------------
%% 内部调用处理
%% ----------------------------------------------------
init([]) ->
    ?ECHO_MODULE_START,
    process_flag(trap_exit, true),
    erlang:send_after(600000, self(), loop),
    {ok, #state{}}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(loop, State) ->
    self() ! gc_all,
    erlang:send_after(600000, self(), loop),
    {noreply, State};

handle_info(gc_all, State) ->
    Pids = erlang:processes(),
    self() ! gc,
    {noreply, State#state{len = length(Pids), queue = {[], Pids}}};

%% 增加PID
handle_info({gc, Pid}, State = #state{len = ?gc_pid_max_len, queue = Q}) ->
    {{value, _Pid}, NewQ} = queue:out(Q),
    {noreply, State#state{queue = queue:in(Pid, NewQ)}};
handle_info({gc, Pid}, State = #state{len = 0, queue = Q}) ->
    self() ! gc,
    {noreply, State#state{len = 1, queue = queue:in(Pid, Q)}};
handle_info({gc, Pid}, State = #state{len = Len, queue = Q}) ->
    {noreply, State#state{len = Len + 1, queue = queue:in(Pid, Q)}};

%% 清理
handle_info(gc, State = #state{len = 0}) ->
    {noreply, State};
handle_info(gc, State = #state{len = Len, queue = Q}) ->
    {{value, Pid}, NewQ} = queue:out(Q),
    erlang:garbage_collect(Pid),
    case Len =< 1 of 
        true -> skip;
        _ -> erlang:send_after(10, self(), gc) 
    end,
    {noreply, State#state{len = Len - 1, queue = NewQ}};

handle_info(_Info, State) ->
    ?ELOG("未知消息~w", [_Info]),
    {noreply, State}.

terminate(_Reason, _State) ->
    util:unset_all_timer(),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.
