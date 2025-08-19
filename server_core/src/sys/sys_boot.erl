%%----------------------------------------------------
%% 系统启动程序
%%
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(sys_boot).
-behaviour(gen_server).
-export([start_link/1]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).

-include("common.hrl").
-include("service.hrl").
-record(state, {}).

%%----------------------------------------------------
%% 对外接口
%%----------------------------------------------------

%% 启动
-spec start_link(atom()) -> {ok, pid()} | ignore | {error, term()}.
start_link(Type) ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [Type], []).

%%----------------------------------------------------
%% 内部实现
%%----------------------------------------------------

init([Type]) ->
    State = #state{},
    %% 初如化系统启动成功次数
    case sys_env:get(sys_boot_times) of
        undefined -> sys_env:save(sys_boot_times, 0);
        _ -> ignore
    end,
    db:init(),
    self() ! {init, Type},
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info({init, Type}, State) ->
    T0 = date:unixtime(),
    Result = case services:config(Type) of
        {ok, Services} ->
            start_services(Services);
        _ ->
            {error, services_cfg_undefined}
    end,
    case Result of
        ok ->
            sys_env:set(start_finish, ?true),
            sys_env:save_counter(sys_boot_times, 1), %% 系统启动成功次数加一
            io:format("-------------------------------------------------------------~n"),
            io:format(">> 系统第[~w]次启动完成，用时 ~w 秒~n", [sys_env:get(sys_boot_times), date:unixtime() - T0]);
        {error, Err} ->
            ?INFO("系统启动失败，原因: ~w.", [Err])
    end,
    {noreply, State};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%%----------------------------------------------------
%% 私有函数
%%----------------------------------------------------

start_services([]) -> ok;
start_services([{Id, Args} | T]) ->
    case services:get(Id) of
        {error, undefined} -> {error, {service_undefined, Id}};
        {ok, #service{id = Id, mfa = {M, F, A}, restart = Restart, type = Type}} ->
            case supervisor:start_child(sup_node, {Id, {M, F, A ++ Args}, Restart, 300000, Type, [Id]}) of
                {ok, _Pid} -> start_services(T);
                {error, Reason} -> {error, {Id, Reason}}
            end
    end.
