%%----------------------------------------------------
%% 录像缓存
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(combat_replay_cache_mgr).
-behaviour(gen_server).
-export([call_apply/1, apply/1]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-export([save_replay/2]).
-export([get_replay_id/0]).
-record(state, {next_id = 0}).
-include("common.hrl").

-include("combat_replay.hrl").
-include("common.hrl").
-include("combat.hrl").
-include("replay_hall.hrl").
-include("cluster_dynamic_group.hrl").

save_replay(_Combat = #combat{type = CombatType, replay_info = ReplayInfo}, Plays) ->
    CombatReplay = #combat_replay{combat_type = CombatType, combat_plays = Plays, info = ReplayInfo},
    gen_server:call(?MODULE, {save_replay, CombatReplay}).

get_replay_id() ->
    gen_server:call(?MODULE, {get_replay_id}).

%% @doc 同步操作处理
call_apply({M, F, A}) ->
    call({apply, M, F, A}).

%% @doc 异步操作处理
apply({M, F, A}) ->
    info({apply, M, F, A}).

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
    State = #state{next_id = sys_env:get(replay_next_id)},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(Request, From, State) ->
    case catch do_handle_call(Request, From, State) of
        {reply, Reply, NewState} ->
            {reply, Reply, NewState};
        _Reason ->
            ?ERR("消息处理错误, 消息:~w, ~w", [Request, _Reason]),
            {reply, {false, ?T("执行出错")}, State}
    end.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(Info, State) ->
    case catch do_handle_info(Info, State) of
        {noreply, NewState} ->
            {noreply, NewState};
        _Reason ->
            ?ERR("消息处理错误, 消息:~w, ~w", [Info, _Reason]),
            {noreply, State}
    end.

terminate(_Reason, _State) ->
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% 执行同步方法
do_handle_call({apply, M, F, A}, _From, State) ->
    case util:exec_fun(M, F, [State | A]) of
        {ok, Reply, NewState} ->
            {reply, Reply, NewState};
        _Reason ->
            ?ERR("执行方法~w时，返回错误的格式~w", [{M, F}, _Reason]),
            {reply, {false, ?T("执行错误")}, State}
    end;

%% 保存录像
do_handle_call({save_replay, CombatReplay = #combat_replay{}}, _From, State = #state{next_id = NextId}) ->
    combat_replay_mgr:save_replay(CombatReplay, NextId),
    ets:insert(ets_combat_replay, {NextId, CombatReplay, date:unixtime()}),
    {reply, NextId, State#state{next_id = NextId + 1}};

%% 获取录像ID
do_handle_call({get_replay_id}, _From, State = #state{next_id = NextId}) ->
    {reply, NextId, State#state{next_id = NextId + 1}};

do_handle_call(_Request, _From, State) ->
    {reply, ok, State}.

%% 执行异步方法
do_handle_info({apply, M, F, A}, State) ->
    case util:exec_fun(M, F, [State | A]) of
        {ok, NewState} ->
            {noreply, NewState};
        _Reason ->
            ?ERR("执行方法~w时，返回错误的格式~w", [{M, F}, _Reason]),
            {noreply, State}
    end;
do_handle_info(_Info, State) ->
    {noreply, State}.
