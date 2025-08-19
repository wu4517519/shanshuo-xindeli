%%----------------------------------------------------
%% 测试器进程
%% 
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(tester).
-behaviour(gen_server).
-export([
        start/8
        ,start/1
        ,stop/1
        ,info/2
        ,cmd/3
        ,cmd/4
        ,pack_send/2
        ,pack_send/3
    ]
).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-include("common.hrl").
-include("tester.hrl").

-define(TCP_OPTS, [binary, {packet, 0}, {nodelay, false}, {delay_send, true}, {exit_on_close, false}]).

%% 调试选项
-ifdef(dbg_socket).
%% -ifdef(debug).
-define(PRINT_SEND(Bin), <<C:16, B/binary>> = Bin, case 1099 =:= C of true -> ignore; false -> ?P("已发送数据到服务端[~w]: ~w~n", [C, B]) end).
-define(PRINT_RECV(Code, Bin), case 1099 =:= Code of true -> ignore; false -> ?P("接收到服务端命令[Code:~w Bin:~w Data:~w]~n", [Code, Bin, Data]) end).
-else.
-define(PRINT_SEND(Bin), ok).
-define(PRINT_RECV(Cmc, Data), ok).
-endif.
%% -define(ADD_CODE(Mod, Data), ok).
-define(ADD_CODE(Mod, Code), 
	case get(is_login) of 
	   _ when Code div 100 =:= 101 -> skip;
	   undefined -> 
           case get(code_list) of 
               [I0, I1, I2, I3, I4, I5, I6, I7, I8, I9 | _] ->
                   put(code_list, [{Mod, Code}, I0, I1, I2, I3, I4, I5, I6, I7, I8, I9]);
               L ->
                   put(code_list, [{Mod, Code} | L]) 
           end;
	   _ -> skip
	end
).

%% ----------------------------------------------------
%% 对外接口
%% ----------------------------------------------------
%% @doc 创建测试进程
-spec start(N, Mod, Account, Name, Sex, SrvId, Host, Port) -> {ok, pid()} | ignore | {error, term()} when
    N :: non_neg_integer(),
    Mod :: atom(),
    Account :: list() | bitstring(),
    Name :: bitstring(),
    Sex :: 0..1,
    SrvId :: bitstring(),
    Host :: string(),
    Port :: pos_integer().
start(N, Mod, Account, Name, Sex, SrvId, Host, Port) ->
    start(#tester{n = N, mod = Mod, account = Account, name = Name, sex = Sex, srv_id = SrvId, host = Host, port = Port}).
start(Tester = #tester{account = Account}) ->
    LocalName = list_to_atom(lists:concat(["tester_", ?b2l(Account)])), %% 注册一个名字，方便查看信息
    case whereis(LocalName) of 
        undefined -> {ok, _Pid} = gen_server:start({local, LocalName}, ?MODULE, [Tester], []);
        _ -> ok 
    end.

%% @doc 退出
-spec stop(pid() | {pos_integer(), bitstring(), non_neg_integer() | all}) -> ok | ignore.
stop(RoleId) ->
    info(RoleId, logout).

%% @doc INFO信息
-spec info(#tester{} | pid() | pos_integer() | {pos_integer(), bitstring(), non_neg_integer() | all}, Info::any()) -> any().
info(#tester{id = Id, pid = Pid}, del) ->
    ets:delete(tester_online, Id),
    info(Pid, logout);
info(#tester{id = Id, pid = Pid}, {del, Rand}) ->
    case util:rand(1, Rand) of 
        1 -> 
            ets:delete(tester_online, Id),
            info(Pid, logout);
        _ -> ok
    end;
info(T = #tester{}, info) ->
    ?INFO("~w", [T]);
info(#tester{pid = Pid}, Info) ->
    info(Pid, Info);
info(Pid, Info) when is_pid(Pid) ->
    Pid ! Info;
info(0, Info) ->
    ets:foldl( fun(T = #tester{n = N}, _) when N < 10000 -> info(T, Info); (_X, A) -> A end, 0, tester_online);
info(10000, Info) ->
    ets:foldl( fun(T = #tester{n = N}, _) when N >= 10000 andalso N < 20000 -> info(T, Info); (_X, A) -> A end, 0, tester_online);
info(20000, Info) ->
    ets:foldl( fun(T = #tester{n = N}, _) when N >= 20000 andalso N < 30000 -> info(T, Info); (_X, A) -> A end, 0, tester_online);
info(30000, Info) ->
    ets:foldl( fun(T = #tester{n = N}, _) when N >= 30000 andalso N < 100000 -> info(T, Info); (_X, A) -> A end, 0, tester_online);
info(100000, Info) ->
    ets:foldl( fun(T = #tester{n = N}, _) when N >= 100000 -> info(T, Info); (_X, A) -> A end, 0, tester_online);
info(Rand, Info) when is_integer(Rand) ->
    ets:foldl( fun(T = #tester{}, _) -> case util:rand(1, 100) < Rand of true ->  info(T, Info); _ -> ok end end, 0, tester_online);
info(all, Info) ->
    ets:foldl( fun(X, _) -> info(X, Info) end, 0, tester_online),
    ok;
info(Mod, Info) when is_atom(Mod) ->
    ets:foldl( fun(T = #tester{mod = Mod1}, _) when Mod =:= Mod1 -> info(T, Info); (_X, A) -> A end, 0, tester_online);
info(Acc, Info) when is_list(Acc) ->
    ets:foldl( fun(T = #tester{account = Acc1}, _) when Acc =:= Acc1 -> info(T, Info); (_X, A) -> A end, 0, tester_online);
info({Mod, N}, Info) when is_atom(Mod) ->
    ets:foldl( fun(T = #tester{n = N1, mod = Mod1}, _) when N =:= N1 andalso Mod1 =:= Mod -> info(T, Info); (_X, A) -> A end, 0, tester_online);
info(RoleId, Info) ->
    case ets:lookup(tester_online, RoleId) of
        [T = #tester{pid = Pid}] when is_pid(Pid) -> info(T, Info);
        _ -> not_find
    end.

%% @doc 执行模块命令(当前进程)
-spec cmd(atom(), pos_integer() | atom(), tuple()) -> ok.
cmd(Mod, Code, Data) ->
    cmd(self(), Mod, Code, Data).

%% @doc 执行模块命令(指定角色或pid)
-spec cmd(Id, Mod, Code, Data) -> ok | ignore when
    Id :: pid() | {pos_integer(), string(), non_neg_integer()},
    Mod :: atom(),
    Code :: pos_integer() | atom(),
    Data :: tuple().
cmd(Pid, Mod, Cmd, Data) when is_pid(Pid) ->
    Pid ! {cmd, Mod, Cmd, Data},
    ok;
cmd(RoleId, Mod, Cmd, Args)->
    case ets:lookup(tester_online, RoleId) of
        [T] ->
            cmd(T#tester.pid, Mod, Cmd, Args);
        _ ->
            ?T_DBG("角色[~w]未登录系统，无法执行命令", [RoleId]),
            ok
    end.

%% @doc 打包并发送消息到服务器
-spec pack_send(pos_integer(), tuple()) -> ok.
pack_send(Code, Data) ->
    Socket = get(socket),
    case mapping:parser_mod(Code) of
        {ok, Proto} -> 
            case catch Proto:pack(Code, cli, Data) of
                {ok, Bin} -> 
                    ?PRINT_SEND(Bin),
                    put(send_proto, get(send_proto) + 1),
                    ?ADD_CODE(send, Code),
                    gen_tcp:send(Socket, Bin);
                Err ->
                    ?ERR("打包数据出错[~w Reason:~w:~w]", [Code, Err, Data])
            end;
        {error, Reason} ->
            ?ERR("模块映射失败:~p", [Reason])
    end,
    ok.
pack_send(T, Code, Data) ->
    erlang:send_after(T, self(), {pack_send, Code, Data}).

%% ----------------------------------------------------
%% 内部调用处理
%% ----------------------------------------------------

init([Tester = #tester{n = _N, sex = Sex, name = Name, host = Host, port = Port, account = Account, srv_id = SrvId}]) ->
    erlang:statistics(wall_clock),
    ?DEBUG("角色[~ts]开始登录 建立连接开始 [~w]", [Name, _N]),
    {ok, Socket} = gen_tcp:connect(Host, Port, [
            binary
            ,{packet, 0}
            ,{active, false}
            ,{reuseaddr, true}
            ,{nodelay, false}
            ,{delay_send, true}
        ]
    ),
    {_, _Time1} = erlang:statistics(wall_clock),
    gen_tcp:send(Socket, <<"game_client------------">>),
    %% gen_tcp:controlling_process(Socket, self()), 
    {_, _Time2} = erlang:statistics(wall_clock),
    ?DEBUG("角色[~ts]开始登录 建立连接完成 [~w ~w]", [Name, _Time1, _Time2]),
    Now = date:unixtime(),
    State = Tester#tester{socket = Socket, pid = self(), connect_time = Now, is_login = ?false, read_head = undefined},
    case ets:info(tester_online, size) of
        undefined -> test:start();
        _ -> ignore
    end,
    put(socket, Socket), %% 保存socket
    put(account, Account),
    put(name, Name),
    put(sex, Sex),
    put(srv_id, SrvId),
    put(map_roles, []),
    put(map_units, []),
    put(send_proto, 0),
    put(read_proto, 0),
    put(accept_quests, []),
    put(ai_idx, 0),
    put(start_time, Now),
    put(reaction_time, util:rand(500, 3000)), %% 反应速度
    put(code_list, []),
    put(max_lev, 1),
    put(acc_time, 0),
    ServerKey = sys_env:get(server_key),
    Ticket = util:md5(lists:concat([?b2l(Account), ?b2l(SrvId), Now, ServerKey])),
    cmd(test_rpc, login, {Account, Now, Ticket}),
    erlang:send_after(10000, self(), login_check), %% 5秒后登录超时
    ?DEBUG("[~ts]启动完成", [Name]),
    self() ! heartbeat, %% 开始心跳
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(heartbeat, State) ->
    Now = date:unixtime(),
    pack_send(1199, {}),
    erlang:send_after(25000, self(), heartbeat),
    put(acc_time, get(acc_time) + 25),
    case get(heartbeat_time) of
        T when is_integer(T) andalso Now - T > 60 -> 
            ?DEBUG("角色[~ts]接收到心跳包延迟太久 [~w]", [get(name), Now - T]),
            self() ! {restart};
        _ -> skip
    end,
    case get(heartbeat) of 
        undefined -> put(heartbeat, 1);
        N ->
            put(heartbeat, N + 1),
            case N rem 10 of 
                1 -> garbage_collect();
                _ -> skip 
            end
    end,
    {noreply, State};

handle_info(ai, State = #tester{}) ->
    put(ai_next_time, util:rand(1000, 3000)),
    NewState = case get(do_ai_flag) of
        stop -> State;
        _ ->
            put(ai_idx, get(ai_idx) + 1),
            erlang:statistics(wall_clock),
            case tester_ai_base:do(State) of
                NState = #tester{} -> 
                    case get(ai_idx) rem 30 of
                        0 -> ets:insert(tester_online, NState);
                        _ -> skip
                    end,
                    {_, _Time} = erlang:statistics(wall_clock),
                    case _Time > 10000 of
                        true -> ?INFO("AI执行时间超长: ~w ms", [_Time]);
                        _ -> skip
                    end,
                    NState;
                _ -> State
            end
    end,
    erlang:send_after(get(ai_next_time), self(), ai),
    {noreply, NewState};

%% 设置最大等级
handle_info({max_lev, MaxLev}, State) ->
    put(max_lev, MaxLev),
    {noreply, State};

%% AI处理关闭
handle_info({ai, Flag}, State) ->
    put(do_ai_flag, Flag),
    {noreply, State};

%% 打印AI最后步骤
handle_info(ai_act, State) ->
    ?INFO("============================> ~w", [get(ai_act)]),
    {noreply, State};

%% 处理原生命令
handle_info({cmd, Mod, Code, Data}, State) ->
    call(Mod, Code, Data, State, false);

%% 如果检查到帐号未登录则退出进程
handle_info(login_check, State = #tester{account = _Account, is_login = IsLogin})->
    case IsLogin =:= ?false of
        true ->
            ?INFO("[~ts]登录超时，进程结束运行 协议情况~w:~w", [_Account, get(read_proto), get(code_list)]),
            {stop, normal, State};
        false ->
            erlang:send_after(util:rand(1000, 5000), self(), ai),
            erlang:send_after(50000, self(), check_pid),  %% 5秒后登录超时
            NewState = tester_ai_base:init(State),
            {noreply, NewState}
    end;

%% 退出
handle_info(logout, State = #tester{id = Id}) ->
    ets:delete(tester_online, Id),
    pack_send(10399, {<<"强制下线"/utf8>>}),
    put(stop, exit),
    {stop, normal, State};

%% 服务端断开了连接
handle_info({inet_async, _Socket, _Ref, {error, closed}}, State) ->
    ?ERR("连接关闭: ~w", [_Socket]),
    {stop, normal, State};

%% 收到包头数据
handle_info({inet_async, Socket, _Ref, {ok, <<Len:32>>}}, State = #tester{read_head = true}) ->
    %% ?T_DBG("包头长度:~w", [Len]),
    prim_inet:async_recv(Socket, Len, -1), %% 读取内容
    {noreply, State#tester{read_head = false}};

%% 收到正常数据
handle_info({inet_async, _Socket, _Ref, {ok, <<Code:16, Bin/binary>>}}, State = #tester{read_head = false}) ->
    put(read_proto, get(read_proto) + 1),
    case mapping:module(tester, Code) of
        {ok, _, undefined} -> read_next(State, true);
        {ok, Parser, Mod} -> 
            case catch Parser:unpack(Code, cli, Bin) of
                {ok, Data} ->
                    ?PRINT_RECV(Code, Bin),
                    ?ADD_CODE(recv, Code),
                    call(Mod, Code, Data, State, true);
                Err ->
                    ?ERR("解包数据出错: ~w ~w", [Code, Err]),
                    {stop, normal, State}
            end;
        _Other ->
            ?ERR("未知命令: ~w", [Code]),
            read_next(State, true)
    end;

%% 接收socket数据时发生了未预料的错误
handle_info({inet_async, _Socket, _Ref, {error, _Reason}}, State = #tester{account = Account}) ->
    ?ERR("帐号[~ts]读取socket数据出错:~w", [Account, _Reason]),
    {stop, normal, State};

%% 打印角色信息
handle_info({info, F, Pos}, State) ->
    _Msg = case F of
        get when Pos =:= "" -> get();
        get -> get(Pos);
        _ -> 
            L = ?record_to_tuplelist(tester, State),
            case lists:keyfind(F, 1, L) of
                {_, Val} when Pos =:= 0 -> Val;
                {_, Val} -> element(Pos, Val);
                _ -> not_find
            end
    end,
    ?INFO("角色信息: F:~w Pos:~w Msg:~w", [F, Pos, _Msg]),
    {noreply, State};

%% 设置变量
handle_info({set, Key, Val}, State) ->
    put(Key, Val),
    {noreply, State};

%% 重新登录
handle_info({restart}, State = #tester{account = _Account, name = _Name, quests = _QL}) ->
    test:info({start, State}),
    ?DEBUG("帐号[~ts]的角色[~ts]需要重新登录 当前任务: ~w 最后剧情: ~w", [_Account, _Name, _QL, get(plot_last)]),
    put(restart, true),
    {stop, normal, State};

%% 向服务器发信息(部分地方需要延时发)
handle_info({pack_send, Code, Data}, State) ->
    pack_send(Code, Data),
    {noreply, State};

%% 检查PID
handle_info(check_pid, State = #tester{id = Id}) ->
    case ets:lookup(tester_online, Id) of
        [#tester{pid = Pid}] when Pid =:= self() -> 
            erlang:send_after(600000, self(), check_pid),
            {noreply, State};
        L when is_list(L) -> 
            ?ERR("角色[~ts]进程与ETS中绑定不一致", [get(name)]),
            {stop, normal, State};
        _ ->
            {noreply, State}
    end;

%% 停止进程
handle_info(stop, State) ->
    put(stop, exit),
    {stop, normal, State};

%% 异步寻路AI返回
handle_info({async_walkable_ai_repey, L}, State) ->
    tester_wayfind:async_walkable_ai_repey(L),
    {noreply, State};

handle_info(_Info, State = #tester{read_head = Head}) ->
    ?ERR("收到未知消息: ~w read_head:~w", [_Info, Head]),
    {noreply, State}.

terminate(_Reason, Tester = #tester{socket = Socket, account = _Account, name = _Name}) ->
    case get(stop) of
        exit -> skip;
        _ ->
            F = fun() -> 
                    _T = max(1, date:unixtime() - get(start_time)),
                    ?DEBUG("[~ts]本次在线情况：时长：~w AI量：~w 发包数：~w/~w 收包数：~w/~w", [_Account, _T, get(ai_idx), get(send_proto) / _T, get(send_proto), get(read_proto) / _T, get(read_proto)]),
                    case get(restart) of
                        true -> ?DEBUG("帐号[~ts]的角色[~ts]已经退出, 会重新启动", [_Account, _Name]);
                        _ -> test:info({start, Tester}), ?DEBUG("帐号[~ts]的角色[~ts]已经退出，不会重新启动", [_Account, _Name])
                    end
            end,
            catch F()
    end,
    util:sleep(500),
    catch gen_tcp:close(Socket),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% ----------------------------------------------------
%% 私有函数
%% ----------------------------------------------------

%% 调用模块
call(Mod, Code, Data, State = #tester{account = Account, name = Name}, Flag) ->
    case catch Mod:handle(Code, Data, State) of
        restart ->
            put(restart, true),
            {stop, normal, State};
        {ok} ->
            read_next(State, Flag);
        {ok, NewState} when is_record(NewState, tester) ->
            read_next(NewState, Flag);
        {stop} ->
            {stop, normal, State};
        {error, _Reason} ->
            ?ERR("处理命令时出错[Account:~ts Name:~ts Mod:~w Code:~w Why:~w]: ~w", [Account, Name, Mod, Code, _Reason, Data]),
            read_next(State, Flag);
        _Reason ->
            ?ERR("处理命令时发生了未预料的错误[Account:~ts  Name:~ts Mod:~w Code:~w]: ~w", [Account, Name, Mod, Code, _Reason]),
            read_next(State, Flag)
    end.

%% 通知连接器读取下一条指令
read_next(State = #tester{socket = Socket, read_head = undefined}, _Flag) ->
    prim_inet:async_recv(Socket, 4, -1),
    {noreply, State#tester{read_head = true}};
read_next(State = #tester{socket = Socket, read_head = false}, true) ->
    prim_inet:async_recv(Socket, 4, -1),
    {noreply, State#tester{read_head = true}};
%% 上一个数据包还未读取完成，忽略掉
read_next(State, _Flag) ->
    {noreply, State}.
