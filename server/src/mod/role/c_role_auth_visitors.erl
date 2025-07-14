%%----------------------------------------------------
%% 游客模式时间存储
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(c_role_auth_visitors).
-behaviour(gen_server).
-export([call_apply/1, apply/1]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {}).
-include("common.hrl").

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
    d_ets_lib:new_d_ets(c_role_auth_visitors_info, "dets/c_role_auth_visitors_info.dets", 1, set),
    dets:to_ets(c_role_auth_visitors_info, c_role_auth_visitors_info),
    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(Request, From, State) ->
    case catch do_handle_call(Request, From, State) of
        {reply, Reply, NewState} ->
            {reply, Reply, NewState};
        _Reason ->
            ?ERR("消息处理错误, 消息:~w, ~w", [Request, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理[~w]出现异常，需马上上线查看处理"), [Request]), _Reason),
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
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理[~w]出现异常，需马上上线查看处理"), [Info]), _Reason),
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
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理[~w:~w]出现异常，需马上上线查看处理"), [M,F]), _Reason),
            {reply, {false, ?T("执行错误")}, State}
    end;

do_handle_call(_Request, _From, State) ->
    {reply, ok, State}.

%% 执行异步方法
do_handle_info({apply, M, F, A}, State) ->
    case util:exec_fun(M, F, [State | A]) of
        {ok, NewState} ->
            {noreply, NewState};
        _Reason ->
            ?ERR("执行方法~w时，返回错误的格式~w", [{M, F}, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理[~w:~w]出现异常，需马上上线查看处理"), [M,F]), _Reason),
            {noreply, State}
    end;
%% 同步游客累计时间
do_handle_info({update_time, Account, Pid}, State) ->
    Now = date:unixtime(),
    case ets:lookup(c_role_auth_visitors_info, Account) of
        [{Account, ResetTime, AccTime} | _] when ResetTime > Now ->
            role:apply(async, Pid, {role_auth_visitors, apply_visitors_time, [{ResetTime, AccTime}]}),
            ?DEBUG("同步累计时间:~w", [{ResetTime, AccTime}]),
            ok;
        _ ->
            ResetTime = Now + ?day_s(15),
            AccTime = 0,
            ets:insert(c_role_auth_visitors_info, {Account, ResetTime, AccTime}),
            dets:insert(c_role_auth_visitors_info, {Account, ResetTime, AccTime}),
            ?DEBUG("同步累计时间:~w", [{ResetTime, AccTime}]),
            role:apply(async, Pid, {role_auth_visitors, apply_visitors_time, [{ResetTime, AccTime}]}),
            ok
    end,
    {noreply, State};
%% 同步游客累计时间
do_handle_info({reset_time, Account, Pid}, State) ->
    Now = date:unixtime(),
    case ets:lookup(c_role_auth_visitors_info, Account) of
        [{Account, ResetTime, AccTime} | _] when ResetTime > Now -> %% 时间没到 可能是以执行了
            ok;
        _ ->
            ResetTime = Now + ?day_s(15),
            AccTime = 0,
            ets:insert(c_role_auth_visitors_info, {Account, ResetTime, AccTime}),
            dets:insert(c_role_auth_visitors_info, {Account, ResetTime, AccTime}),
            role:apply(async, Pid, {role_auth_visitors, apply_visitors_time, [{ResetTime, AccTime}]}),
            ok
    end,
    {noreply, State};
%% 增加游客累计时间
do_handle_info({add_login_time, Account, AddTime}, State) ->
    Now = date:unixtime(),
    case ets:lookup(c_role_auth_visitors_info, Account) of
        [{Account, ResetTime, AccTime} | _] when ResetTime > Now -> %% 时间没到 可能是以执行了
            ets:insert(c_role_auth_visitors_info, {Account, ResetTime, AccTime + AddTime}),
            dets:insert(c_role_auth_visitors_info, {Account, ResetTime, AccTime + AddTime});
        _Err ->
            ?ERR("游客模式累加时间时异常，找不到数据:~w", [{Account, _Err}]),
            ok
    end,
    {noreply, State};
%% 游客时间已超时
do_handle_info({time_out, Account}, State) ->
    Now = date:unixtime(),
    case ets:lookup(c_role_auth_visitors_info, Account) of
        [{Account, ResetTime, _AccTime} | _] when ResetTime > Now -> %% 时间没到 可能是以执行了
            ets:insert(c_role_auth_visitors_info, {Account, ResetTime, 3600}),
            dets:insert(c_role_auth_visitors_info, {Account, ResetTime, 3600});
        _Err ->
            ?ERR("游客模式累加时间时异常，找不到数据:~w", [{Account, _Err}]),
            ok
    end,
    {noreply, State};
do_handle_info(_Info, State) ->
    {noreply, State}.
