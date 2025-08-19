%%----------------------------------------------------
%% 测试器启动器
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(test).
-behaviour(gen_server).
-export([
        run/0
        ,stop/0
        ,t/2
        ,t/3
        ,t/4
        ,t/5
        ,t/7
        ,count/0
        ,offline/0
        ,next_lev/0
        ,max_lev/1
    ]
).
-compile(export_all).
-export([start/0, info/1]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {}).
-include("common.hrl").
-include("tester.hrl").

-define(account, <<"tester">>).
-define(name, <<"tester">>).
-define(sex, 1).
-define(srv_id, <<"local_1">>).

-define(host, "127.0.0.1").
-define(port, 8901).

%% 启动测试
-spec run() -> ok.
run() ->
    tester:start(1, robot, ?account, ?name, ?sex, ?srv_id, ?host, ?port),
    ok.

%% 关闭所有机器人
stop() ->
    tester:info(all, del).

%% 下一等级
next_lev() ->
    max_lev(get(next_lev)).

%% 设置最大等级
max_lev(undefined) -> max_lev(2);
max_lev(MaxLev) ->
    put(next_lev, MaxLev + 1),
    tester:info(all, {max_lev, MaxLev}),
    MaxLev.

%% 启动多个测试器
t(N, M) -> t(self, questa, N, M).
t(Mod, N, M) -> t(self, Mod, N, M).
t(Srv, Mod, N, M) -> t(Srv, Mod, N, M, 100).
t(self, Mod, N, M, Time) -> t(N, M, Mod, sys_env:get(server_id), "127.0.0.1", sys_env:get(port), Time); %% 当前服
t(demo_1, Mod, N, M, Time) -> t(N, M, Mod, <<"demo_1">>, "127.0.0.1", 9901, Time); %% 压测1区
t(dev_1, Mod, N, M, Time) -> t(N, M, Mod, <<"dev_1">>, "mg.dev", 9001, Time); %% 开发服1区
t(dev_2, Mod, N, M, Time) -> t(N, M, Mod, <<"dev_2">>, "mg.dev", 9002, Time); %% 开发服2区
t(dev_3, Mod, N, M, Time) -> t(N, M, Mod, <<"dev_3">>, "mg.dev", 9003, Time); %% 开发服3区
t(local_1, Mod, N, M, Time) -> t(N, M, Mod, <<"local_1">>, "127.0.0.1", 9001, Time); %% 本地私服1区
t(local_2, Mod, N, M, Time) -> t(N, M, Mod, <<"local_2">>, "127.0.0.1", 9002, Time). %% 本地私服2区
t(N, M, Mod, SrvId, Host, Port, Time) when is_integer(N) andalso is_integer(M) andalso M >= N andalso is_atom(Mod) ->
    util:for(N, M, fun(I) ->
                spawn( fun() ->
                            util:sleep((I - N) * Time), %% 每个间隔
                            Name = list_to_binary(lists:concat([Mod, I])),
                            tester:start(I, Mod, Name, Name, util:rand(0, 1), SrvId, Host, Port)
                    end
                )
        end
    ).

%% 发送INFO信息
info(Info) ->
    ?MODULE ! Info.

%% 统计各区间人数
count() ->
    F = fun(#tester{mod = Mod}, L) -> 
            case lists:keyfind(Mod, 1, L) of 
                {Mod, N} -> lists:keyreplace(Mod, 1, L, {Mod, N + 1});
                _ -> [{Mod, 1} | L]
            end
    end,
    ets:foldl(F, [], tester_online).

%% 统计掉线人数
offline() ->
    ets:foldl( 
        fun(Tester = #tester{pid = Pid}, L1) ->
                case is_pid(Pid) andalso is_process_alive(Pid) of 
                    true -> L1;
                    _ -> [Tester | L1]
                end
        end
        ,[]
        ,tester_online
    ).

start() ->
    gen_server:start({local, ?MODULE}, ?MODULE, [], []).

init([]) ->
    ?INFO("Tester管理进程启动", []),
    ets:new(tester_online, [set, named_table, public, {keypos, #tester.id}]),
    ets:new(tester_map_point, [set, named_table, public, {keypos, 1}]),
    erlang:send_after(600000, self(), loop), %% 10分钟后再检查
    State = #state{},
    %% process_flag(trap_exit, true), 
    %% erlang:register(test_mgr, self()), %% 注册一个名字，方便查看信息
    ?INFO("Tester管理进程启动完成", []),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

%% 登录
handle_info({start, Info}, State) ->
    T = util:rand(2000, 30000),
    erlang:send_after(T, self(), {do_start, Info}), %% X秒后登录超时
    {noreply, State};

%% 登录
handle_info({do_start, Tester = #tester{n = N, mod = Mod, next_add = NextAdd, max_n = MaxN}}, State) ->
    NextN = if
        N + NextAdd > MaxN -> N + NextAdd - MaxN;
        true -> N + NextAdd 
    end,
    case {get({do_start, Mod, N}), get({do_start, Mod, NextN})} of
        {undefined, undefined} ->
            put({do_start, Mod, NextN}, ?true),
            Name = list_to_binary(lists:concat([Mod, NextN])),
            NewTester = Tester#tester{n = NextN, socket = undefined, pid = undefined, name = Name, account = Name},
            erlang:send_after(60000, self(), {checkadd, 1, N, NewTester}),
            ?DEBUG("启动账号[~ts]角色[~ts]", [Name, Name]),
            spawn(fun() ->
                        tester:info({n, N}, del),
                        ets:match_delete(tester_online, #tester{n = N, mod = Mod, _='_'}),
                        tester:start(NewTester)
                end);
        _ -> skip 
    end,
    {noreply, State};

handle_info({checkadd, Idx, OldN, Tester = #tester{n = N, mod = Mod}}, State) when Idx < 10 ->
    case ets:match_object(tester_online, #tester{n = N, mod = Mod, _='_'}) of
        [_] ->
            erase({do_start, Mod, N});
        [] -> 
            spawn(fun() -> tester:start(Tester) end), 
            erlang:send_after(60000, self(), {checkadd, Idx + 1, OldN, Tester});
        _ ->
            erlang:send_after(60000, self(), {checkadd, Idx + 1, OldN, Tester})
    end,
    {noreply, State};
handle_info({checkadd, _Idx, _OldN, #tester{n = N, mod = Mod}}, State) ->
    erase({do_start, Mod, N}),
    {noreply, State};

%% 循环检测
handle_info(loop, State) ->
    self() ! relogin,
    erlang:send_after(1200000, self(), loop), %% 10分钟后再检查
    {noreply, State};

%% 检查掉线
handle_info(relogin, State) ->
    L = offline(),
    case erase(offline) of 
        undefined ->
            put(offline, L),
            erlang:send_after(90000, self(), relogin); %% 10秒后再检查
        L2 when length(L) < 4500 ->
            spawn(fun() -> 
                        L3 = [{N, Mod} || #tester{n = N, mod = Mod} <- L],
                        L4 = [self() ! {start, Tester} || Tester = #tester{n = N, mod = Mod} <- L2, lists:member({N, Mod}, L3) =:= false],
                        ?INFO("重新启动掉线未重启的角色：~w", [length(L4)])
                end);
        _ ->
            skip
    end,
    {noreply, State};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.
