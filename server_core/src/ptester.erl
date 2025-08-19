%%----------------------------------------------------
%% 性能测试工具
%% 
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(ptester).
-compile(export_all).

%%----------------------------------------------------
%% 对外接口
%%----------------------------------------------------

%% @doc 运行一个测试集
-spec run(Times, TestSpec) -> ok when
    Times :: pos_integer(),
    TestSpec :: [{Title, Fun}],
    Title :: string(),
    Fun :: function().
run(N, List) ->
    [[L, T1, T2] = H | T] = [timer(Label, F, N) || {Label, F} <- List],
    io:format("========================================================================~n"),
    io:format("~-20s = ~9.2fms [~8.2f%] ~9.2fms [~8.2f%]~n", [L, T1 + 0.0, 100.0, T2 + 0.0, 100.0]),
    compare(T, H),
    io:format("========================================================================~n").

%% @doc 多线程运行一个测试集
-spec pro_run(ProN, Times, TestSpec) -> ok when
    ProN :: pos_integer(),
    Times :: pos_integer(),
    TestSpec :: [{Title, Fun}],
    Title :: string(),
    Fun :: function().
pro_run(ProN, N, List) ->
    [[L, T1, T2] = H | T] = [pro_timer(Label, F, N, ProN) || {Label, F} <- List],
    io:format("========================================================================~n"),
    io:format("~-20s = ~9.2fms [~8.2f%] ~9.2fms [~8.2f%]~n", [L, T1 + 0.0, 100.0, T2 + 0.0, 100.0]),
    compare(T, H),
    io:format("========================================================================~n").

%% @doc 运行单项测试并计时
-spec timer(string(), function(), pos_integer()) -> list().
timer(Label, F, N) ->
    statistics(runtime),
    statistics(wall_clock),
    for(1, N, F),
    {_, Time1} = statistics(runtime),
    {_, Time2} = statistics(wall_clock),
    U1 = Time1 * 1000 / N,
    U2 = Time2 * 1000 / N,
    io:format("~p [total: ~p(~p)ms avg: ~.3f(~.3f)us]~n", [Label, Time1, Time2, U1, U2]),
    [Label, Time1, Time2].

%% @doc 运行计时器(并发测试时使用)
-spec ptimer(string(), pos_integer(), function()) -> list().
ptimer(Label, N, F)->
    T = get_us(),
    for(1, N, F),
    DT = (get_us() - T),
    U = DT * 1000 / N,
    io:format("~p [total: ~.2fms avg: ~.2fus]~n", [Label, DT + 0.0, U + 0.0]),
    [Label, DT].

%% @doc 运行单项测试并计时(多线程)
-spec pro_timer(string(), function(), pos_integer(), pos_integer()) -> list().
pro_timer(Label, F, N, ProN) ->
    statistics(runtime),
    statistics(wall_clock),
    pro_for(ProN, fun(_) -> for(1, N, F) end),
    {_, Time1} = statistics(runtime),
    {_, Time2} = statistics(wall_clock),
    U1 = Time1 * 1000 / N,
    U2 = Time2 * 1000 / N,
    io:format("~p [total: ~p(~p)ms avg: ~.3f(~.3f)us]~n", [Label, Time1, Time2, U1, U2]),
    [Label, Time1, Time2].

%% @doc 产生随机数
-spec rand(pos_integer(), pos_integer()) -> pos_integer().
rand(Min, Max)->
    case get("rand_seed") of
        undefined ->
            RandSeed = erlang:now(),
            random:seed(RandSeed),
            put("rand_seed", RandSeed);
        _ ->
            skip
    end,
    M = Min - 1,
	random:uniform(Max - M) + M.

%%----------------------------------------------------
%% 私有函数
%%----------------------------------------------------

%% 比较结果
compare([], _) ->
    ok;
compare([[L, T1, T2] | T], [_, TB1, TB2] = TB) ->
    io:format("~20s = ~9.2fms [~8.2f%] ~9.2fms [~8.2f%]~n", [L, T1 + 0.0, T1 / (TB1 + 0.00000001) * 100, T2 + 0.0, T2 / (TB2 + 0.00000001) * 100]),
    compare(T, TB).

%% for循环
for(Max, Max, F) -> F(Max);
for(I, Max, F)   -> F(I), for(I + 1, Max, F).

%% 开启多进程
pro_for(N, F) -> do_pro_for(N, 0, F).
do_pro_for(0, 0, _F)  -> ok;
do_pro_for(N, PN, F) when N > 0 ->
    Pid = self(),
    spawn(fun() -> Pid ! {self(), Pid, catch F(N)} end),
    do_pro_for(N - 1, PN + 1, F);
do_pro_for(N, PN, F) ->
    Pid = self(),
    receive 
        {_, Pid, _Ret} ->
            do_pro_for(N, PN - 1, F)
    end.

%% 取当前时间戳，单位:毫秒
get_us()->
    {M, S, U} = erlang:now(),
    M * 1000000000 + S * 1000 + U / 1000.
