%%----------------------------------------------------
%% 连接器
%% 客户端(可以是游戏客户端或是GM工具客户端等)在系统中的一个影射,
%% 负责收发数据，用来控制角色进程或其它进程
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(sys_conn).
-behaviour(gen_server).
-export([
        create/4
        ,send/2
        ,pack/2
        ,pack_send/2
        ,pack_send/3
    ]
).
-export([print_send/3, print_recv/4]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-include("common.hrl").
-include("conn.hrl").

-define(MAX_LEN, 524288). %% 限制最大的单条协议长度

%% 调试选项
-ifdef(dbg_socket).
-define(PRINT_SEND(Bin), print_send(true, Account, Bin)).
-define(PRINT_RECV(Code, Bin), print_recv(true, _Account, Code, Bin)).
-else.
%% -ifdef(enable_gm_cmd).
-define(PRINT_SEND(Bin), print_send(_Debug, Account, Bin)).
-define(PRINT_RECV(Code, Bin), print_recv(_Debug, _Account, Code, Bin)).
%% -else.
%% -define(PRINT_SEND(Bin), ok).
%% -define(PRINT_RECV(Cmc, Data), ok).
%% -endif.
-endif.
print_send(true, Account, Bin) ->
    L = info:unpack(Bin),
    lists:foreach(
        fun({_Len, Code, Data, SubBin}) ->
                case Code of
                    10215 -> skip;
                    1199 -> skip;
                    _ ->
                        %% Pdesc = case catch rpc_cfg:desc_fun({reply, Code}, Code) of
                        %%     ProDesc when is_list(ProDesc) -> ProDesc;
                        %%     _ -> ""
                        %% end,
                        Pdesc = "",
                        ?P("~w--> <SEND> [Code:~p Acc:~s Pid:~w Desc:~s Data:~w, Bin:~w]~n", [time(), Code, Account, self(), Pdesc, Data, SubBin])
                end;
            (Err) ->
                ?P("--> <SEND-ERR> ~w, Bin:~w]~n", [Err, Bin])
        end, L);
print_send(_Flag, _Account, _Bin) -> ok.
print_recv(true, Account, Code, Bin) ->
    case info:unpack(Code, Bin) of
        {Code, PrtData} ->
            case Code of
                10215 -> skip;
                1199 -> skip;
                10397 -> skip;
                _ ->
                    %% Pdesc = case catch rpc_cfg:desc_fun({req, Code}, PrtData) of
                    %%     ProDesc when is_list(ProDesc) -> ProDesc;
                    %%     _ -> ""
                    %% end,
                    Pdesc = "",
                    ?P("~w<-- <RECV> [Code:~w Acc:~s Pid:~w Desc:~s Data:~w, Bin:~w]~n", [time(), Code, Account, self(), Pdesc, PrtData, Bin])
            end;
        Err ->
            ?P("<-- <RECV-ERR> ~w, Bin:~w]~n", [Err, Bin])
    end;
print_recv(_Flag, _Account, _Code, _Bin) -> ok.

%% ----------------------------------------------------
%% 对外接口
%% ----------------------------------------------------

%% @doc 创建一个连接器
-spec create(ClientType, Socket, Ip, Port) -> {ok, pid()} | ignore | {error, term()} when
    ClientType :: monitor | game | tester,
    Socket :: port(),
    Ip :: tuple(),
    Port :: pos_integer().
create(ClientType, Socket, Ip, Port) ->
    gen_server:start(?MODULE, [ClientType, Socket, Ip, Port], []).

%% @doc 通知连接器发送数据
%% <div>当此函数在角色进程内执行时会自动处理发送缓冲区的操作</div>
%% <div>如果不是在角色进程内执行则会直接将数据发送到客户端</div>
-spec send(pid(), binary()) -> ok.
send(ConnPid, Bin) ->
    case get('@conn_pid') of
        ConnPid ->  %% 自己的信息
            case get(send_buff) of
                [H | T] -> put(send_buff, [[Bin | H] | T]);
                _ -> ConnPid ! {send_data, Bin}
            end;
        _ -> %% 不是角色自己的信息 不进行拦截处理
            ConnPid ! {send_data, Bin}
    end.

%% @doc 打包协议数据
-spec pack(pos_integer(), tuple()) -> {ok, binary()} | {false, bitstring()}.
pack(Code, Data) ->
    case proto_lib:info(Code) of
        {ok, _Auth, _Caller, Parser, _ModName} ->
            case catch Parser:pack(Code, srv, Data) of
                {ok, Bin} -> {ok, Bin};
                _Err -> {false, <<"打包数据时发生异常">>}
            end;
        {error, _Code} ->
            {false, <<"打包数据时发生异常">>}
    end.

%% @doc 给当前角色打包并发送消息(在角色进程内调用才有效)
-spec pack_send(pos_integer(), tuple()) -> ok.
pack_send(Code, Data) ->
    case get('@conn_pid') of
        undefined -> ?ERR("无法在非角色进程内调用: ~w", [Code]);
        ConnPid -> pack_send(ConnPid, Code, Data)
    end.

%% @doc 打包并发送消息
-spec pack_send(pid(), pos_integer(), tuple()) -> ok.
pack_send(ConnPid, Code, Data) ->
    case proto_lib:info(Code) of
        {ok, _Auth, _Caller, Parser, _ModName} ->
            case catch Parser:pack(Code, srv, Data) of
                {ok, Bin} ->
                    send(ConnPid, Bin);
                Err ->
                    ?ERR("打包数据出错[Code: ~w][Err: ~w][Data: ~w][stacktrace:~w]", [Code, Err, Data, util:get_stacktrace()])
            end;
        {error, _Code} ->
            ?ERR("模块影射失败[~w]:~w", [Code, Data])
    end.

%% ----------------------------------------------------
%% 内部处理
%% ----------------------------------------------------

init([ClientType, Socket, Ip, Port]) ->
    process_flag(trap_exit, true),
    self() ! server_time,
    self() ! read_next,
    erlang:send_after(60000, self(), client_check),
    erlang:send_after(30000, self(), account_check),
    erlang:send_after(10000, self(), loop),
    ip_mgr:inc(Ip),
    ConnectTime = erlang:timestamp(),
    State = #conn{type = ClientType, socket = Socket, ip = Ip, port = Port, connect_time = ConnectTime, conn_pid = self()},
    ?DEBUG("建立连接成功：~w", [self()]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

%% 客户端状态检查，如果客户端一定时间内不发送指令则认定为已断线
handle_info(client_check, State = #conn{account = _Account, recv_count = RecvCount, last_recv_count = LastRecvCount}) ->
    case RecvCount > LastRecvCount of
        true ->
            erlang:send_after(60000, self(), client_check),
            {noreply, State#conn{last_recv_count = RecvCount}};
        false ->
            ?ERR("[~s]的客户端长时间未发送指令，可能已经断线", [_Account]),
            {stop, normal, State}
    end;

handle_info(read_next, State) ->
    read_next(State);

%% 检查是否已经验证了身份
handle_info(account_check, State = #conn{account = Account, ip = Ip}) when Account =:= <<>> ->
    ?ERR("客户端[~w]连接后长时间未登录帐号，强制断开连接", [Ip]),
    {stop, normal, State};

%% 发送服务器基准时间
handle_info(server_time, State) ->
    sys_conn:pack_send(self(), 1199, {date:unixtime()}),
    erlang:send_after(180000, self(), server_time),
    {noreply, State};

%% 发送socket数据
handle_info({send_data, Bin}, State = #conn{account = Account, debug = _Debug, socket = Socket, send_count = SendCount, error_send = ErrSend}) ->
    case catch erlang:port_command(Socket, Bin) of
        true ->
            ?PRINT_SEND(Bin),
            {noreply, State#conn{send_count = SendCount + 1}};
        false ->
            ?ERR("帐号[~s]执行port_command失败", [Account]),
            {noreply, State#conn{error_send = ErrSend + 1}};
        Else ->
            ?ERR("帐号[~s]发送socket数据失败:~w", [Account, Else]),
            {noreply, State#conn{error_send = ErrSend + 1}}
    end;

%% -------------------------------------------------------------------
%% 处理socket数据读取结果
%% -------------------------------------------------------------------

%% 客户端断开了连接
handle_info({inet_async, _Socket, _Ref, {error, closed}}, State = #conn{account = _Account}) ->
    %% ?ERR("在服务端接收数据时，帐号[~s]关闭了socket连接", [_Account]),
    {stop, normal, State};

%% 收到包头数据，检查长度，如果太长的数据则不接受
handle_info({inet_async, _Socket, _Ref, {ok, <<Len:32>>}}, State = #conn{account = Account, read_head = true}) when Len > ?MAX_LEN ->
    ?ERR("帐号[~s]发送的socket数据过长: ~w", [Account, Len]),
    {stop, normal, State};
%% 收到包头数据
handle_info({inet_async, Socket, _Ref, {ok, <<Len:32>>}}, State = #conn{read_head = true}) ->
    %% ?DEBUG("包头长度:~w", [Len]),
    prim_inet:async_recv(Socket, Len, 80000), %% 读取内容
    {noreply, State#conn{length = Len, read_head = false}};

%% 收到正常数据
handle_info({inet_async, _Socket, _Ref, {ok, <<Code:16, Bin/binary>>}}, State = #conn{read_head = false, account = _Account, debug = _Debug}) ->
    ?PRINT_RECV(Code, Bin),
    routing(Code, Bin, State);
%% 收到异常数据
handle_info({inet_async, _Socket, _Ref, {ok, _Bin}}, State = #conn{bad_req_count = BadReq, account = Account, ip = IP}) when BadReq > 10 ->
    %% 最多记录10个错误，不要全部记录，避免被攻击
    ?INFO("客户端[ACC:~s, IP:~w]发送了过多无效请求,断开连接", [Account, IP]),
    {stop, normal, State};
    %% {noreply, State#conn{bad_req_count = BadReq + 1}};
handle_info({inet_async, Socket, _Ref, {ok, Bin}}, State = #conn{account = Account, ip = Ip, socket = Socket, bad_req_count = BadReq}) ->
    ?ERR("客户端[Acc:~s IP:~w]发送了无效请求: ~w", [Account, Ip, Bin]),
    {noreply, State#conn{bad_req_count = BadReq + 1}};
%% 接收socket数据时发生了未预料的错误
handle_info({inet_async, _Socket, _Ref, {error, _Reason}}, State = #conn{account = Account}) ->
    case _Reason of
        timeout -> ?DEBUG("帐号[~s]读取socket数据出错:~w", [Account, _Reason]);
        _ -> ?ERR("帐号[~s]读取socket数据出错:~w", [Account, _Reason])
    end,
    {stop, normal, State};

%% 处理socket数据发送结果
handle_info({inet_reply, _Socket, ok}, State) ->
    {noreply, State};
handle_info({inet_reply, _Socket, {error, closed}}, State = #conn{account = _Account}) ->
    ?ERR("在服务端发送数据时，帐号[~s]关闭了socket连接", [_Account]),
    {stop, normal, State};
handle_info({inet_reply, _Socket, {error, timeout}}, State = #conn{error_send = ErrSend}) ->
    {noreply, State#conn{error_send = ErrSend + 1}};
handle_info({inet_reply, _Socket, _Else}, State = #conn{account = _Account}) ->
    ?ERR("帐号[~s]发送socket数据时发生了未预料的错误: ~w", [_Account, _Else]),
    {stop, normal, State};

handle_info({'EXIT', Pid, normal}, State = #conn{pid_object = Pid}) ->
    ?ERR("角色进程关闭"),
    {stop, normal, State};

%% 处理关联进程异常退出
handle_info({'EXIT', Pid, Why}, State = #conn{account = Account, pid_object = ObjectPid}) when Pid =:= ObjectPid ->
    ?ERR("帐号[~s]控制的目标进程[~w]异常退出:~w", [Account, Pid, Why]),
    {stop, normal, State};

%% 内部循环
handle_info(loop, State = #conn{loop_counter = C, pid_object = _ObjectPid}) ->
    %% 约每隔180秒执行一次GC
    sys_gc:gc(self()),
    %% 10秒后进行下次循环
    erlang:send_after(180000, self(), loop),
    {noreply, State#conn{loop_counter = C + 1}};

%% 信息发送接收监控开关
handle_info({debug, Debug}, State = #conn{account = Account}) when Debug =:= true orelse Debug =:= false ->
    ?INFO("账号[~s]监控开关切换到：~w", [Account, Debug]),
    {noreply, State#conn{debug = Debug}};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, #conn{ip = Ip, account = _Account, socket = Socket, object = _Object, pid_object = _ObjectPid}) ->
    %% catch _Object:disconnect(_ObjectPid), %% 通知被控制对象连接已断开
    ip_mgr:dec(Ip),
    catch gen_tcp:close(Socket),
    ?DEBUG("帐号[~s]的连接进程已退出 ~w", [_Account, _Reason]),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% ----------------------------------------------------
%% 私有函数
%% ----------------------------------------------------

%% 路由处理
routing(Code, Bin, State = #conn{account = Account, recv_count= RecvCount, bad_req_count = BadReq}) ->
    case proto_lib:info(Code) of
        %% 处理需要验证的模块，只是检查account是否为空
        {ok, skip, _Caller, _Parser, _Mod} ->
            read_next(State);
        {ok, Auto, Caller, Parser, Mod} when Auto =:= false orelse Account =/= <<>> ->
            case catch Parser:unpack(Code, srv, Bin) of
                {ok, Data} ->
                    call(Caller, Mod, Code, Data, State#conn{recv_count = RecvCount + 1});
                _Err ->
                    ?ERR("解包数据出错[Mod:~w Code:~w Err:~w]:~w", [Mod, Code, _Err, Bin]),
                    read_next(State)
            end;
        _Else -> %% 匹配失败，有可能是非法客户端发的错误数据
            ?ERR("帐号[~s]发送了无效请求[~w] ~w", [Account, Code, _Else]),
            read_next(State#conn{bad_req_count = BadReq + 1})
    end.

%% 通知连接器读取下一条指令
read_next(State = #conn{socket = Socket, recv_count = RecvCount, read_head = false}) ->
    prim_inet:async_recv(Socket, 4, 60000),
    {noreply, State#conn{recv_count = RecvCount + 1, read_head = true}};
read_next(State) ->
    %% 上一个数据包还未读取完成，忽略掉
    {noreply, State}.

%% 由connector执行调用
call(connector, Mod, Code, Data, State = #conn{account = Account, recv_count = RecvCount, socket = Socket, pid_object = ObjectPid}) ->
    case catch Mod:handle(Code, Data, State#conn{recv_count = RecvCount + 1}) of
        ok ->
            read_next(State);
        {ok, NewState} when is_record(NewState, conn) ->
            read_next(NewState);
        {reply, Reply} ->
            pack_send(self(), Code, Reply),
            read_next(State);
        {reply, Reply, NewState} when is_record(NewState, conn) ->
            pack_send(self(), Code, Reply),
            read_next(NewState);
        stop when is_pid(ObjectPid) ->
            ?ERR("关闭连接"),
            ObjectPid ! normal_exit,
            {stop, normal, State};
        stop ->
            ?ERR("关闭连接"),
            {stop, normal, State};
        {stop, Reply} when is_tuple(Reply) ->
            ?DEBUG("关闭连接:~w", [Reply]),
            case pack(Code, Reply) of
                {ok, Bin1} -> 
                    catch gen_tcp:send(Socket, Bin1),
                    util:sleep(500);
                _ -> ignore
            end,
            {stop, normal, State};
        {stop, Reason} ->
            ?DEBUG("关闭连接:~ts", [Reason]),
            case pack(10310, {?true, Reason}) of
                {ok, Bin1} -> 
                    catch gen_tcp:send(Socket, Bin1),
                    util:sleep(500);
                _ -> ignore
            end,
            {stop, normal, State};
        {error, _Reason} ->
            ?ERR("帐号[~s]的连接器在处理命令时出错:~w [Code:~w Data:~w]", [Account, _Reason, Code, Data]),
            read_next(State);
        _Reason ->
            ?ERR("帐号[~s]的连接器在处理命令时发生了未预料的错误[Mod:~w Code:~w Data:~w Reason:~w]", [Account, Mod, Code, Data, _Reason]),
            {noreply, State}
    end;

%% 过滤无效请求
call(object, _Mod, _Code, _Data, State = #conn{pid_object = undefined}) -> read_next(State);
call(object, _Mod, _Code, _Data, State = #conn{object = undefined}) -> read_next(State);

%% 由object执行调用
call(object, Mod, Code, Data, State = #conn{object = Object, pid_object = ObjectPid}) ->
    Object:rpc(ObjectPid, Mod, Code, Data),
    {noreply, State}; %% 注意:此处不能直接read_next，必须等调用者通知后才读取下一个包，否则容易被攻击
call(role, _Mod, _Code, _Data, State = #conn{pid_object = undefined}) -> read_next(State);
call(role, _Mod, _Code, _Data, State = #conn{object = undefined}) -> read_next(State);
call(role, Mod, Code, Data, State = #conn{object = Object, pid_object = ObjectPid}) ->
    Object:rpc(ObjectPid, Mod, Code, Data),
    {noreply, State}. %% 注意:此处不能直接read_next，必须等调用者通知后才读取下一个包，否则容易被攻击
