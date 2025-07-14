%%----------------------------------------------------
%% 英雄随机池管理进程
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(partner_rand_mgr).
-behaviour(gen_server).
-export([call_apply/1, apply/1]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-export([
    get_num/1
]).
-record(state, {}).
-include("common.hrl").

%% @doc 获取战力区间当前数量
-spec get_num({pos_integer(), pos_integer(), pos_integer()}) -> pos_integer().
get_num(Key) ->
    case ets:lookup(partner_rand_max_num, Key) of
        [{_, NumT} | _] ->
            NumT;
        _ -> 0
    end.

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
    partner_rand_match_mgr:do_open_match_pro(),
    d_ets_lib:new_ets(partner_rand_max_num, 1, set),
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
%% 连接大世界服成功 请求中央服同步数据
do_handle_info(sync_data, State) ->
    erlang:send_after(util:rand(1, 300000), self(), do_sync_data),
    {noreply, State};
%% 连接大世界服成功 请求中央服同步数据
do_handle_info(do_sync_data, State) ->
    big_world_lib:cast(center, c_partner_rand_mgr, info, [{sync_data, self()}]),
    {noreply, State};
%% 同步中央服数据
do_handle_info({update_max_num, {Bid, Star, PowerType, MaxNum}}, State) ->
    ets:insert(partner_rand_max_num, {{Bid, Star, PowerType}, MaxNum}),
    {noreply, State};
%% 同步中央服数据
do_handle_info({sync_status_to_zone, L}, State) ->
    ets:insert(partner_rand_max_num, L),
    {noreply, State};
%% 同步中央服数据
do_handle_info(c_partner_rand_do_rester, State) ->
    ?INFO("中央服重置了英雄池数据"),
    ets:delete_all_objects(partner_rand_max_num),
    {noreply, State};
do_handle_info(_Info, State) ->
    {noreply, State}.
