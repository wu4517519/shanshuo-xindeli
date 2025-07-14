%%----------------------------------------------------
%% 竞技场日志
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(arena_log).
-behaviour(gen_server).
-export([info/1, cast/1, call/1, start_link/0, async_exec/3, save_log/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {}).
-include("common.hrl").
-include("arena.hrl").

%% @doc IFNO信息请求
info(Info) -> ?MODULE ! Info.

%% @doc CAST信息请求
cast(Info) -> gen_server:cast(?MODULE, Info).

%% @doc CALL同步调用
call(Info) ->
    ?CALL(?MODULE, Info).

%% @doc 保存log数据到dets中
-spec save_log() -> ok.
save_log() ->
    dets:insert(arena_role_log, [Log || Log = #arena_role_log{logs = Logs} <- ets:tab2list(arena_role_log), Logs =/= []]).

%% @doc 异步管理进程操作处理
-spec async_exec(atom(), atom(), list) -> ok.
async_exec(Mod, Fun, Args) ->
    info({async, Mod, Fun, Args}).

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

init([]) ->
    ?INFO("[~w] 正在启动...", [?MODULE]),
    process_flag(trap_exit, true),
    d_ets_lib:new_d_ets(arena_role_log, "dets/arena_role_log.dets", #arena_role_log.id, set),
    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

%% 异常操作处理
handle_info({async, Fun, Mod, Args}, State) ->
    try
        apply(Fun, Mod, Args)
    catch
        X:T -> ?ERR("exec_fun:~w,~w, error:~w,~w", [Fun, Mod, X, T])
    end,
    {noreply, State};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    dets:insert(arena_role_log, [Log || Log = #arena_role_log{logs = Logs} <- ets:tab2list(arena_role_log), Logs =/= []]),
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.
