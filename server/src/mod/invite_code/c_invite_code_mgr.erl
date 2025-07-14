%%----------------------------------------------------
%% 邀请码中央服管理进程
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(c_invite_code_mgr).
-behaviour(gen_server).
-export([lookup/1, lookup_acc/1, info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {}).
-include("common.hrl").
-include("invite_code.hrl").

%% 查看邀请码
lookup(Code) ->
    case ets:lookup(invite_code, Code) of 
        [I] -> {ok, I};
        _ ->
            case dets:lookup(invite_code, Code) of 
                [I] -> 
                    ets:insert(invite_code, I),
                    {ok, I};
                _ -> false
            end 
    end.

%% 查看账号信息
lookup_acc(Account) ->
    case ets:lookup(invite_code_acc, Account) of 
        [I] -> {ok, I};
        _ ->
            case dets:lookup(invite_code_acc, Account) of 
                [I] -> 
                    ets:insert(invite_code_acc, I),
                    {ok, I};
                _ -> false
            end 
    end.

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
    d_ets_lib:new_d_ets(invite_code, "dets/invite_code.dets", 1, set),
    %% d_ets_lib:load_dets_to_ets(invite_code, undefined),
    d_ets_lib:new_d_ets(invite_code_acc, "dets/invite_code_acc.dets", 1, set),
    %% d_ets_lib:load_dets_to_ets(invite_code_acc, undefined),
    [put({code, I}, sys_env:get({invite_code, I}, I * 10000)) || I <- lists:seq(1, 9)],
    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call({make_code, RoleId, Account}, _From, State) ->
    Idx = util:rand(1, 9),
    NextCode = next_code(get({code, Idx})),
    put({code, Idx}, NextCode),
    sys_env:save({invite_code, Idx}, NextCode),
    d_ets_lib:save_d_ets(invite_code, {NextCode, RoleId, Account, date:unixtime()}),
    {reply, {ok, NextCode}, State};

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ?INFO("开始关闭"),
    [sys_env:save({invite_code, I}, get({code, I})) || I <- lists:seq(1, 9)],
    d_ets_lib:save(invite_code),
    d_ets_lib:save(invite_code_acc),
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

next_code(19999) -> 100001;
next_code(199999) -> 1000001;
next_code(1999999) -> 10000001;
next_code(19999999) -> 100000001;
next_code(199999999) -> 1000000001;
next_code(1999999999) -> 10000000001;
next_code(19999999999) -> 100000000001;
next_code(29999) -> 200001;
next_code(299999) -> 2000001;
next_code(2999999) -> 20000001;
next_code(29999999) -> 200000001;
next_code(299999999) -> 2000000001;
next_code(2999999999) -> 20000000001;
next_code(29999999999) -> 200000000001;
next_code(39999) -> 300001;
next_code(399999) -> 3000001;
next_code(3999999) -> 30000001;
next_code(39999999) -> 300000001;
next_code(399999999) -> 3000000001;
next_code(3999999999) -> 30000000001;
next_code(39999999999) -> 300000000001;
next_code(49999) -> 400001;
next_code(499999) -> 4000001;
next_code(4999999) -> 40000001;
next_code(49999999) -> 400000001;
next_code(499999999) -> 4000000001;
next_code(4999999999) -> 40000000001;
next_code(49999999999) -> 400000000001;
next_code(59999) -> 500001;
next_code(599999) -> 5000001;
next_code(5999999) -> 50000001;
next_code(59999999) -> 500000001;
next_code(599999999) -> 5000000001;
next_code(5999999999) -> 50000000001;
next_code(59999999999) -> 500000000001;
next_code(69999) -> 600001;
next_code(699999) -> 6000001;
next_code(6999999) -> 60000001;
next_code(69999999) -> 600000001;
next_code(699999999) -> 6000000001;
next_code(6999999999) -> 60000000001;
next_code(69999999999) -> 600000000001;
next_code(79999) -> 700001;
next_code(799999) -> 7000001;
next_code(7999999) -> 70000001;
next_code(79999999) -> 700000001;
next_code(799999999) -> 7000000001;
next_code(7999999999) -> 70000000001;
next_code(79999999999) -> 700000000001;
next_code(89999) -> 800001;
next_code(899999) -> 8000001;
next_code(8999999) -> 80000001;
next_code(89999999) -> 800000001;
next_code(899999999) -> 8000000001;
next_code(8999999999) -> 80000000001;
next_code(89999999999) -> 800000000001;
next_code(99999) -> 900001;
next_code(999999) -> 9000001;
next_code(9999999) -> 90000001;
next_code(99999999) -> 900000001;
next_code(999999999) -> 9000000001;
next_code(9999999999) -> 90000000001;
next_code(99999999999) -> 900000000001;
next_code(N) -> N + 1.
