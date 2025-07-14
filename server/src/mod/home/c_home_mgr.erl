%%----------------------------------------------------
%% 全跨服家园信息
%%
%% @author 
%%----------------------------------------------------
-module(c_home_mgr).
-behaviour(gen_server).
-export([sync_role/1, call_apply/1, apply/1]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {}).
-include("common.hrl").
-include("home.hrl").

%% @doc 同步信息角色
sync_role(RandVisit = #home_rand_visit{id = RoleId}) ->
    TabName = tab(RoleId),
    d_ets_lib:save_d_ets(TabName, RandVisit),
    ok.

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

    %% 随机访问玩家数据
    open_ets(10),

    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

%% 启动随机访问玩家数据ets
open_ets(0) -> ok;
open_ets(N) ->
    TabName = tab(N),
    d_ets_lib:new_d_ets(TabName, lists:concat(["./dets/c_home_rand_visit_", N, ".dets"]), #home_rand_visit.id, set),
    d_ets_lib:load_dets_to_ets(TabName, undefined),
    open_ets(N - 1).

%% @doc 角色家园对应表
tab({Rid, _}) -> tab(Rid);
tab(1) -> c_home_rand_visit_1;
tab(2) -> c_home_rand_visit_2;
tab(3) -> c_home_rand_visit_3;
tab(4) -> c_home_rand_visit_4;
tab(5) -> c_home_rand_visit_5;
tab(6) -> c_home_rand_visit_6;
tab(7) -> c_home_rand_visit_7;
tab(8) -> c_home_rand_visit_8;
tab(9) -> c_home_rand_visit_9;
tab(10) -> c_home_rand_visit_10;
tab(N) when is_integer(N) andalso N > 0 -> tab(N rem 10 + 1);
tab(_) -> c_home_rand_visit_1.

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

%% 获取随机玩家信息
do_handle_call(get_rand_visit, _From, State) ->
    RandId = util:rand(1, 10),
    TabName = tab(RandId),
    NewMatchList =
        case util:get(TabName, '$end_of_table') of
            Continuation when is_tuple(Continuation) ->
                case ets:match(Continuation) of
                    {MatchList, NewContinuation} ->
                        NewMatchListT = [Match || [Match] <- MatchList],
                        put(TabName, NewContinuation),
                        NewMatchListT;
                    _ ->
                        case ets:match(TabName, '$1', 10) of
                            {MatchList, NewContinuation} ->
                                NewMatchListT = [Match || [Match] <- MatchList],
                                put(TabName, NewContinuation),
                                NewMatchListT;
                            _ ->
                                put(TabName, '$end_of_table'),
                                []
                        end
                end;
            _ ->
                case ets:match(TabName, '$1', 10) of
                    {MatchList, NewContinuation} ->
                        NewMatchListT = [Match || [Match] <- MatchList],
                        put(TabName, NewContinuation),
                        NewMatchListT;
                    _ ->
                        put(TabName, '$end_of_table'),
                        []
                end
        end,
    {reply, {ok, NewMatchList}, State};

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
