%%----------------------------------------------------
%% @doc 角色进程
%% 角色进程内部进程字典命名为'@xxxxx'
%% @author cayleung@gmail.com
%% @end
%%----------------------------------------------------
-module(role).
-behaviour(gen_server).
-export([
    start/5, stop/3, stop/4
    , rpc/4, rpc/5, redirect/3
    , apply/3, convert/2, convert/3, element/2
    , get_dict/1, get_dict_int/1, get_dict/2, put_dict/2, put_dict/3, erase_dict/1, erase_dict/2, get_dict_role_info/1
    , set_ms_timer/3, set_loop_ms_timer/4, unset_timer/1, unset_timers/1

    , send_buff_begin/0, send_buff_flush/0, send_buff_clean/0
    , pack_send/2, pack_send/3, pack_send/4, send/1, send/2, proxy_send/2
]
).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-define(role_delay_stop, ?minu_ms(3)).    %% 角色进程延时关闭（单位：毫秒
-define(role_delay_stop_min, ?minu_ms(3)). %% 小号 角色进程延时关闭（单位：毫秒

-include("common.hrl").
-include("role.hrl").
-include("role_misc.hrl").
-include("pos.hrl").
-include("link.hrl").
-include("login.hrl").
-include("attr.hrl").
-include("trigger.hrl").
-include("assets.hrl").
-include("timer.hrl").
-include("combat.hrl").

%% ----------------------------------------------------
%% 对外接口
%% ----------------------------------------------------

%% @spec start(Rid, SrvId, Account, Link) -> {ok, Pid, TmpId} | ignore | {error, Error}
%% Pid = pid()
%% TmpId = int()
%% Rid = integer()
%% SrvId = binary()
%% Account = binary()
%% Link = #link{}
%% Error = term()
%% @doc 创建一个角色进程
start(Rid, SrvId, Account, Link, Args) ->
    LocalName = list_to_atom(lists:concat(["role_", bitstring_to_list(Account), "_", Rid, "_", bitstring_to_list(SrvId)])),
    gen_server:start({local, LocalName}, ?MODULE, [Rid, SrvId, Account, Link, Args], []).

%% @spec stop(Type, RolePid, Msg) -> ok
%% Type = sync | async
%% RolePid = pid()
%% Msg = bitstring()
%% @doc 强制终止角色进程的运行，可选择同步或异步方式
%% <div>注意:如果Msg为非空则需要等Msg发送完成后才有返回，当玩家网络不好时，这个时间可能会比较长</div>
stop(sync, RolePid, Msg) ->
    gen_server:call(RolePid, {stop, normal, Msg});
stop(async, RolePid, Msg) ->
    stop(async, RolePid, normal, Msg).

stop(sync, RolePid, Reason, Msg) ->
    gen_server:call(RolePid, {stop, Reason, Msg});
stop(async, RolePid, Reason, Msg) ->
    RolePid ! {stop, Reason, Msg}.

%% @spec rpc(RolePid, Mod, Cmd, Data) -> ok
%% RolePid = pid()
%% Mod = atom()
%% Cmd = int()
%% Data = tuple()
%% @doc 客户端调用接口(socket事件处理)
rpc(RolePid, Mod, Cmd, Data) ->
    rpc(RolePid, Mod, Cmd, Data, false).
rpc(RolePid, Mod, Cmd, Data, IsScript) ->
    RolePid ! {rpc, Mod, Cmd, Data, IsScript}.


%% @spec redirect(RolePid, Cmd, Data) -> void()
%% RolePid = pid()
%% Cmd = int()
%% Data = tuple()
%% @doc 命令重定向接口
redirect(#role{pid = RolePid}, Cmd, Data) ->
    redirect(RolePid, Cmd, Data),
    ok;
redirect(RolePid, Cmd, Data) when is_pid(RolePid) ->
    case mapping:module(game_server, Cmd) of
        {ok, _Group, object, _Proto, Mod} ->
            RolePid ! {redirect, Mod, Cmd, Data};
        _ -> ignore
    end;
redirect(Id = {_Rid, _SrvId}, Cmd, Data) ->
    case role_query:pid(by_id, Id) of
        {ok, RolePid} -> redirect(RolePid, Cmd, Data);
        _ -> ignore
    end;
redirect(_Unknow, _Cmd, _Data) ->
    ?ERR("命令重定向接口参数错误:~w", [_Unknow]),
    ignore.


%% @spec apply(async, RolePid, Mfa) -> ok
%% RolePid = pid()
%% Mfa = {F} | {F, A} | {M, F, A}
%% @doc 对指定角色应用MFA(异步方式)
%% <div>注意:F的返回值格式要求: F([Role | A]) -> {ok} | {ok, NewRole}</div>
apply(_, RolePid, _Mfa) when not is_pid(RolePid) ->
    {error, not_pid};
apply(async, RolePid, {F}) ->
    RolePid ! {apply_async, {F}};
apply(async, RolePid, {F, A}) ->
    RolePid ! {apply_async, {F, A}};
apply(async, RolePid, {M, F, A}) ->
    RolePid ! {apply_async, {M, F, A}};
apply(async, RolePid, {Min, Max, M, F, A}) ->
    RolePid ! {apply_async, {Min, Max, M, F, A}};

%% @spec apply(sync, RolePid, Mfa) -> Reply | {error, self_call}
%% RolePid = pid()
%% Mfa = {F} | {F, A} | {M, F, A}
%% Reply = term()
%% @doc 对指定角色应用MFA(同步方式)
%% <div>注意:F的返回值格式要求: F([Role | A]) -> {ok, Reply} | {ok, Reply, NewRole}</div>
apply(sync, RolePid, Mfa) when self() =:= RolePid ->
    ?ERR("执行apply时发生错误：调用了自身[~w, ~w]", [RolePid, Mfa]),
    {error, self_call};
apply(sync, RolePid, {F}) ->
    gen_server:call(RolePid, {apply_sync, {F}});
apply(sync, RolePid, {F, A}) ->
    gen_server:call(RolePid, {apply_sync, {F, A}});
apply(sync, RolePid, {M, F, A}) ->
    gen_server:call(RolePid, {apply_sync, {M, F, A}}).

%% @spec get_dict(Key) -> {ok, Data} | {error, Reason}
%% Key = term()
%% Data = term()
%% Reason = atom()
%% @doc 获取当前角色的进程字典数据
get_dict(Key) ->
    case get('@is_role_process') of
        true -> {ok, get(Key)};
        _ ->
            ?ERR("当前进程不是一个角色进程，不能使用get_dict/1"),
            {error, not_a_role_process}
    end.

get_dict_int(Key) ->
    case get_dict(Key) of
        {ok, Val} when is_integer(Val) -> Val;
        _ -> 0
    end.

%% @doc 获取角色进程字典初始化信息
get_dict_role_info(role_id) ->
    get_dict('@role_id');
get_dict_role_info(role_account) ->
    get_dict('@role_account');
get_dict_role_info(Unknow) ->
    ?ERR("未处理的标签信息:~w", [Unknow]),
    undefined.

%% @spec get_dict(RolePid, Key) -> {ok, Data} | {error, Reason}
%% Key = term()
%% Data = term()
%% Reason = atom()
%% @doc 获取当前角色的进程字典数据
get_dict(RolePid, _Key) when self() =:= RolePid ->
    {error, self_call};
get_dict(RolePid, Key) ->
    gen_server:call(RolePid, {get_dict, Key}).

%% @spec put_dict(RKey, Val) -> {ok, LastData} | {error, Reason}
%% Key = term()
%% Val = term()
%% LastData = term()
%% Reason = atom()
%% @doc 写入数据到当前角色的进程字典
put_dict(Key, Val) ->
    case get('@is_role_process') of
        true -> {ok, put(Key, Val)};
        _ ->
            ?ERR("当前进程不是一个角色进程，不用使用put_dict/2 Key:~w",[Key]),
            {error, not_a_role_process}
    end.

%% @spec put_dict(RolePid, Key, Val) -> {ok, LastData} | {error, Reason}
%% Key = term()
%% Val = term()
%% LastData = term()
%% Reason = atom()
%% @doc 写入数据到指定角色的进程字典
put_dict(RolePid, _Key, _Val) when self() =:= RolePid ->
    ?ERR("进行put_dict/3操作时调用了自身"),
    {error, self_call};
put_dict(RolePid, Key, Val) ->
    gen_server:call(RolePid, {put_dict, Key, Val}).

%% @spec erase_dict(Key) -> {ok, Data} | {error, Reason}
%% Key = term()
%% Data = term()
%% Reason = atom()
%% @doc 清除当前角色的进程字典数据
erase_dict(Key) ->
    case get('@is_role_process') of
        true -> {ok, erase(Key)};
        _ -> {error, not_a_role_process}
    end.

%% @spec erase_dict(RolePid, Key) -> {ok, Data} | {error, Reason}
%% Key = term()
%% Data = term()
%% Reason = atom()
%% @doc 清除指定角色的进程字典数据
erase_dict(RolePid, _Key) when self() =:= RolePid ->
    {error, self_call};
erase_dict(RolePid, Key) ->
    gen_server:call(RolePid, {erase_dict, Key}).

%% @spec convert(RolePid, Type) -> {ok, record()} | {error, term()}
%% Type = atom()
%% RolePid = pid()
%% @doc 将角色转换为指定的数据类型
%% <div>此接口在跨节点访问时可以节省大量的数据传输</div>
convert(RoleId, Type) when is_tuple(RoleId) ->
    case role_query:pid(by_id, RoleId) of
        {ok, Pid} ->
            convert(Pid, Type);
        Err -> Err
    end;
convert(RolePid, _Type) when self() =:= RolePid ->
    {error, self_call};
convert(RolePid, Type) ->
    gen_server:call(RolePid, {convert, Type}).

convert(RolePid, _Type, _Timeout) when self() =:= RolePid ->
    {error, self_call};
convert(RolePid, Type, Timeout) ->
    gen_server:call(RolePid, {convert, Type}, Timeout).

%% @spec element(RolePid, ElemPos) -> {error, self_call} | [term()] | term()
%% RolePid = pid()
%% ElemPos = integer() | [integer()]
%% @doc 获取指定角色的某一个或多个属性
%% <div>示例:Event = role:prop(RolePid, #role.event)</div>
%% <div>示例:[Event, Status] = role:element(RolePid, [#role.event, #role.status])</div>
element(RolePid, _ElemPos) when self() =:= RolePid ->
    {error, self_call};
element(RolePid, ElemPos) when is_integer(ElemPos) ->
    [E] = gen_server:call(RolePid, {element, [ElemPos]}),
    {ok, E};
element(RolePid, ElemPos) when is_list(ElemPos) ->
    EL = gen_server:call(RolePid, {element, ElemPos}),
    {ok, EL}.

%% @doc 清除所有可能使用的进程字典buff TODO apply 异常出错后调用
clean_all_dict_buff() ->
    send_buff_clean_all(),
    log:buff_clean_all(),
    fun_call:trans_clean_all(),
    ok.

%% @doc 开启发送缓冲区(需要进行事务性处理时使用)
%% <div>注意:send_buff_begin/0必须跟send_buff_flush/0或send_buff_clean/0配对使用</div>
%% <div>否则将会导致数据一直发送到缓冲区，因此客户端会一直收不到数据</div>
%% <div>此函数支持嵌套使用，只是必须保证成对出现</div>
%% <div>使用发送缓冲区会增加少量的性能消耗，确定是否有必要使用</div>
-spec send_buff_begin() -> ok.
send_buff_begin() ->
    case get('@is_role_process') of
        true ->
            case get(evt_transaction) of
                undefined -> put(evt_transaction, []);
                _ -> ok
            end,
            %% ?DEBUG("开始新事务: ~w", [get(send_buff)]);
            put(send_buff, [[] | get(send_buff)]);
        _ ->
            ?ERR("不能在非角色进程内使用发送缓冲区"),
            ignore
    end,
    fun_call:trans_begin(),
    ok.

%% @doc 立即发送缓冲区中的数据并关闭缓冲区(只会关闭一层)
-spec send_buff_flush() -> ok.
send_buff_flush() ->
    case get(send_buff) of
        [] -> ?ERR("发送缓冲区数据时发生异常:缓冲区为空");
        [[]] -> %% 没有数据，不需要发送
            put(send_buff, []);
        [H] -> %% 已经是最后一层的事务了，可以直接发送
            get('@conn_pid') ! {send_data, lists:reverse(H)}, %% 注意:必须直接发送到连接器
            put(send_buff, []);
        [H, H1 | T] ->
            put(send_buff, [[lists:reverse(H) | H1] | T]);
        [H | T] ->
            put(send_buff, [[lists:reverse(H) | T]])
    end,
    fun_call:trans_flush(),
    ok.

%% @spec send_buff_clean_all() -> ok
%% @doc 清空所有缓冲数据，角色apply 异常出错后，清空未处理堆栈数据
send_buff_clean_all() ->
    erase(evt_transaction),
    case put(send_buff, []) of
        L = [_ | _] -> ?ERR("缓冲包未被清除~w", [L]);
        _ -> ok
    end.

%% @doc 清空发送缓冲区并关闭缓冲区(只会关闭一层)
-spec send_buff_clean() -> ok.
send_buff_clean() ->
    case get(send_buff) of
        [] -> ?ERR("清空缓冲区数据时发生异常:缓冲区为空");
        [_H] ->
            put(send_buff, []);
        [_H | T] ->
            put(send_buff, T)
    end,
    erase(evt_transaction),
    fun_call:trans_clean(),
    ok.

%% @spec pack_send(Cmd, Data) -> void()
%% @doc 打包并发送，只能在角色进程内部调用（当启用缓冲功能后，数据包不会立即发送
pack_send(Cmd, Data) ->
    Bin = proto_lib:pack(Cmd, Data),
    sys_conn:send(get('@conn_pid'), Bin).

%% @spec pack_send(Mix, Cmd, Data) -> void()
%% Mix = ConnPid | Id | Role
%% ConnPid = pid()
%% Id = {Rid, SrvId}
%% Role = role()
%% @doc 打包并发送，在外部调用
pack_send(Id = {Rid, _SrvId}, Cmd, Data) when is_integer(Rid) ->
    case role_query:conn_pid(by_id, Id) of
        {ok, ConnPid} -> pack_send(ConnPid, Cmd, Data);
        _ -> ignore
    end;
pack_send(ConnPid, Cmd, Data) when is_pid(ConnPid) ->
    Bin = proto_lib:pack(Cmd, Data),
    sys_conn:send(ConnPid, Bin);
pack_send({role_pid, RolePid}, Cmd, Data) ->
    pack_send(proxy, RolePid, Cmd, Data);
pack_send(#role{link = #link{conn_pid = ConnPid}}, Cmd, Data) ->
    pack_send(ConnPid, Cmd, Data);
pack_send(#link{conn_pid = ConnPid}, Cmd, Data) ->
    pack_send(ConnPid, Cmd, Data);
pack_send(_, _Cmd, _Data) -> ok.

%% @spec pack_send(proxy, RolePid, Cmd, Data) -> void()
%% @doc 打包并发送（数据经由角色进程，再到连接进程，非特殊情况，不能使用
pack_send(proxy, RolePid, Cmd, Data) ->
    RolePid ! {socket_proxy, proto_lib:pack(Cmd, Data)}.

%% @spec send(ConnPidOrRoleId, Bin) -> void()
%% ConnPidOrRoleId = ConnPid | RoleId
%% 发送包
send({role_pid, RolePid}, Bin) ->
    RolePid ! {socket_proxy, Bin};
send(Id = {_Rid, _SrvId}, Bin) ->
    case role_query:conn_pid(by_id, Id) of
        {ok, ConnPid} -> ?MODULE:send(ConnPid, Bin);
        _ -> ignore
    end;
send(#role{link = #link{conn_pid = ConnPid}}, Bin) ->
    sys_conn:send(ConnPid, Bin);
send(ConnPid, Bin) when is_pid(ConnPid) ->
    sys_conn:send(ConnPid, Bin).

send(Bin) ->
    case get('@conn_pid') of
        ConnPid when is_pid(ConnPid) ->
            sys_conn:send(ConnPid, Bin);
        _ -> pass
    end.

%% @doc 向角色进程发送协议信息
proxy_send(RolePid, Bin) when is_pid(RolePid) ->
    RolePid ! {socket_proxy, Bin}.

%% @spec set_ms_timer(Name, Timout, Mix) -> void()
%% Name = term()
%% Timeout = int()
%% Mix = {M, F, A} | {Fun, A}
%% M = atom()
%% F = atom()
%% A = [term()]
%% Fun = function()
%% Info = term()
%% @doc 设置timer只能在role进程内部使用
%% Timeout毫秒
set_ms_timer(Name, Timeout, {Fun}) when is_function(Fun) ->
    util:set_ms_timer(Name, Timeout, {apply_async, {Fun}}),
    ok;
set_ms_timer(Name, Timeout, {Fun, A}) when is_function(Fun) ->
    util:set_ms_timer(Name, Timeout, {apply_async, {Fun, A}}),
    ok;
set_ms_timer(Name, Timeout, {M, F, A}) ->
    util:set_ms_timer(Name, Timeout, {apply_async, {M, F, A}}),
    ok;
%set_ms_timer(Name, Timeout, {info, Info}) ->
%    util:set_ms_timer(Name, Timeout, Info),
%    ok;
set_ms_timer(Name, Timeout, {info, Mod, Event, Arg}) ->
    util:set_ms_timer(Name, Timeout, {reply, Mod, Event, Arg}),
    ok.

%% @spec set_loop_ms_timer(Name, Timeout, Count, Mix) -> void()
%% Name = term()
%% Timeout = int()
%% Mix = {M, F, A} | {Fun, A}
%% M = atom()
%% F = atom()
%% A = [term()]
%% Fun = function()
%% Info = term()
%% @doc 设置循环timer只能在role进程内部使用
set_loop_ms_timer(Name, Timeout, Count, Mix) when is_integer(Count) ->
    util:set_ms_timer(Name, Timeout, {loop_timer, {Name, Timeout, Count}, Mix}),
    ok.

%% @spec unset_timer(Name) -> void()
%% @doc 清除timer只能在role进程内部使用
unset_timer(Name) ->
    util:unset_timer(Name),
    ok.

%% @spec unset_timers(Names) -> void()
%% Names = [term()]
%% @doc 清除多个定时器只能在role进程内部使用
unset_timers(Names) ->
    util:unset_timers(Names),
    ok.

%% ----------------------------------------------------
%% 内部调用处理
%% ----------------------------------------------------
%% @hidden
init([Rid, SrvId, Account, Link = #link{conn_pid = ConnPid}, Args]) ->
    Id = {Rid, SrvId},
    Now = date:unixtime(),
    Channel =  list_util:keyfind(channel, Args, <<>>),
    case catch role_data:local_fetch(by_id, Id) of
        {ok, _Flag, #role{account = Acc, name = Name, interdict_time = InterdictTime}} when Acc =:= Account, InterdictTime > Now, Channel =/= <<"release2">>, Channel =/= <<"demo">> -> %% 角色被封号
            ?INFO("~ts ~w,~s,~ts 角色被封号===~w", [Acc, Rid, SrvId, Name, InterdictTime]),
            {stop, interdict};
        {ok, _Flag, #role{data_lock = LockTs}} when LockTs > Now ->   %% 数据被锁(可能正被其它进程离线修改)
            ?INFO("玩家数据被锁定!Rid ~w, SrvId ~w, Account ~w", [Rid, SrvId, Account]),
            {stop, {data_lock, LockTs - Now}};
        {ok, _Flag, Role = #role{account = Acc, name = Name, login = Login, power = Power, max_power = MaxPower, lev = Lev, arena_power = ArenaPower, reg_time = RegTime, arena_max_power = ArenaMaxPower}} when Acc =:= Account ->   %% 帐号一致
            process_flag(trap_exit, true),
            erlang:group_leader(sys_env:get(group_leader), self()),
            put('sync_times', 0),
            IDFA = list_util:keyfind(idfa, Args, <<>>),
            put('@is_role_process', true),      %% 标识下这是一个角色进程
            put('@role_id', Id),                %% 角色id
            put(role_name, Name),
            put('@role_account', Account),      %% 角色帐号
            put('@conn_pid', ConnPid),          %% 缓存连接器进程，以供缓冲区发送时直接调用
            put(last_power_save, {Lev, Power, MaxPower, ArenaPower, ArenaMaxPower}),
            put(send_buff, []),
            put('@idfa', IDFA), %% IOS的IDFA
            put('@timer_idx', 1),
            put(province_name, list_util:keyfind(province_name, Args, <<>>)),
            put(city_name, list_util:keyfind(city_name, Args, <<>>)),
            NRole = login_rpc:update_login_args(Role#role{pid = self(), is_online = 1, link = Link, loop_counter = 0, need_sync = ?false, is_ready = ?false, login = Login#login{log_login_time = Now, login_time = Now}, misc = #role_misc{reg_zero_time = date:unixtime({zero, RegTime}), self_charge = adm_mgr:self_charge_status(Account)}}, Args, false),
            erlang:link(ConnPid),
            true = role_monitor:check_role(NRole),
            role_num_online:inc_channel_online(NRole#role.channel),
            put(save_db_time, Now + util:rand(3000, 4000)),
            case date:unixtime() - Now of 
                UseTime when UseTime > 5 -> 
                    ?ERR("角色加载用时太长:~w", [UseTime]);
                _ -> skip 
            end,
            self() ! init,
            {ok, NRole};
        {ok, _Flag, Role} -> %% 帐号不一致，不会来到这里
            ?ERR("玩家登录帐号异常Self Account:~s[~w] Target Account:~s[~w]", [Account, Account, Role#role.account, Role#role.account]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("加载角色失败"), util:fbin(?LS("角色[~w:~s:~ts]加载失败，需马上上线查看处理"), [Rid, SrvId, Account])),
            {stop, bad_account};
        {error, Why} when is_binary(Why) ->
            ?ERR("加载角色数据[~w:~s:~s]时发生异常: ~s", [Rid, SrvId, Account, Why]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("加载角色失败"), util:fbin(?LS("角色[~w:~s:~ts]加载失败，需马上上线查看处理"), [Rid, SrvId, Account])),
            {stop, load_failure};
        {error, Why} ->
            ?ERR("加载角色数据[~w:~s:~s]时发生异常: ~w", [Rid, SrvId, Account, Why]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("加载角色失败"), util:fbin(?LS("角色[~w:~s:~ts]加载失败，需马上上线查看处理"), [Rid, SrvId, Account])),
            {stop, load_failure};
        {'EXIT', Reason} ->
            ?ERR("加载角色数据[~w:~s:~s]时发生异常: ~w", [Rid, SrvId, Account, Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("加载角色失败"), util:fbin(?LS("角色[~w:~s:~ts]加载失败，需马上上线查看处理"), [Rid, SrvId, Account])),
            {stop, load_failure}
    end.
%% @hidden
handle_call({apply_sync, {F}}, _From, Role) ->
    handle_apply_sync_return(catch erlang:apply(F, [Role]), {undefined, F, []}, Role);

handle_call({apply_sync, {F, A}}, _From, Role) ->
    handle_apply_sync_return(catch erlang:apply(F, [Role | A]), {undefined, F, A}, Role);

handle_call({apply_sync, {M, F, A}}, _From, Role) ->
    handle_apply_sync_return(catch erlang:apply(M, F, [Role | A]), {M, F, A}, Role);

handle_call({get_dict, Key}, _From, Role) ->
    {reply, {ok, get(Key)}, Role};

handle_call({put_dict, Key, Val}, _From, Role) ->
    {reply, {ok, put(Key, Val)}, Role};

handle_call({erase_dict, Key}, _From, Role) ->
    {reply, {ok, erase(Key)}, Role};

handle_call({convert, to_role}, _From, Role) ->
    {reply, {ok, Role}, Role};
handle_call({convert, KeyPosList}, _From, Role) when is_list(KeyPosList) ->
    {reply, {ok, [erlang:element(KeyPos, Role) || KeyPos <- KeyPosList]}, Role};
handle_call({convert, Type}, _From, Role) ->
    {reply, role_convert:do(Type, Role), Role};

handle_call({element, Pos}, _From, Role) when is_list(Pos) ->
    {reply, lists:reverse(do_element(Pos, Role, tuple_size(Role), [])), Role};

%% 将角色踢下线(同步操作)
handle_call({stop, Reason, Msg}, _From, Role) ->
    {stop, Reason, ok, do_stop(Role, Reason, Msg)};

handle_call(_Request, _From, Role) ->
    ?INFO("role handle_call _Request:~w", [_Request]),
    {noreply, Role}.

%% @hidden
handle_cast(_Msg, Role) ->
    {noreply, Role}.

%% 初始化处理
handle_info(init, Role) ->
    role_query:sync_index(Role),
    send_buff_begin(),
    Now = date:unixtime(),
    case role_login:do(Role) of
        {error, Msg} ->
            server_monitor:error(?error_login),
            send_buff_clean(),
            catch pack_send(10310, {?true, Msg}),
            {stop, normal, Role};
        {ok, NewRole} ->
            erase(partner_attr_update),
            send_buff_clean(),
            true = role_monitor:check_role(NewRole),
            role_data:set_online(NewRole#role.id),
            role_group:join(all, NewRole),
            role_query:sync_cache(NewRole),
            role_query:sync_index(NewRole),
            role_data:sync_reg(NewRole),
            log:save(login, {NewRole}),
            put(already_login, true),
            case date:unixtime() - Now of 
                UseTime when UseTime > 5 -> 
                    ?ERR("角色login用时太长:~w", [UseTime]);
                _ -> skip 
            end,
            self() ! loop,
            {noreply, NewRole}
    end;

%% 循环定时处理
handle_info(loop, Role = #role{name = Name, loop_counter = C, need_sync = Sync, lev = Lev}) ->
    case C rem 9 of
        0 ->
            sys_gc:gc(self()),
            clean_all_dict_buff();
        6 ->
            role_data:update_power(Role);
        _ -> skip
    end,
    %% 约每隔20秒检查一次数据保存需求
    S = case C rem 2 == 0 andalso Sync == ?true andalso Lev >= 10 of
        false -> Sync;
        true ->
            Now = date:unixtime(),
            case Now > util:get(save_db_time, 0) of 
                true ->
                    case time() of 
                        {0, _, _} -> %% 0点存在压力问题，先不考虑存数据库
                            put(save_db_time, Now + util:rand(60, 800)),
                            role_data:local_save(cache, Role);
                        _ ->
                            role_data:local_save(to_db, Role),
                            put(save_db_time, Now + util:rand(3000, 4000)) 
                    end;
                _ -> 
                    role_data:local_save(cache, Role) 
            end,
            ?false
    end,
    %% 约每隔2分种检查连接进程是否堆积过多的消息
    case C rem 6 =:= 0 of
        false -> ignore;
        true ->
            ConnPid = get('@conn_pid'),
            case process_info(ConnPid, message_queue_len) of
                {_, QueueLen} when QueueLen > 1500 ->
                    ?ERR("角色[~ts]连接进程堆积消息过多，断开连接", [Name]),
                    erlang:exit(ConnPid, kill);
                _ -> ignore
            end
    end,
    check_combat_replay(C),
    erlang:send_after(20000, self(), loop),
    {noreply, Role#role{need_sync = S, loop_counter = C + 1}};

handle_info({apply_async, {F}}, Role) ->
    handle_apply_async_return(catch erlang:apply(F, [Role]), {undefined, F, []}, Role);

handle_info({apply_async, {F, A}}, Role) ->
    handle_apply_async_return(catch erlang:apply(F, [Role | A]), {undefined, F, A}, Role);

handle_info({apply_async, {M, F, A}}, Role) ->
    handle_apply_async_return(catch erlang:apply(M, F, [Role | A]), {M, F, A}, Role);
handle_info({apply_async, {MinT, MaxT, M, F, A}}, Role) when MaxT >= MinT ->
    erlang:send_after(util:rand(MinT, MaxT), self(), {apply_async, {M, F, A}}),
    {noreply, Role};

handle_info({rpc, Mod, Cmd, Data, IsScript}, Role = #role{id = {Rid, SrvId}, name = Name, link = #link{conn_pid = ConnPid}}) ->
    case catch Mod:handle(Cmd, Data, Role) of
        ok ->
            read_next(ConnPid, Role);
        {ok} ->
            read_next(ConnPid, Role);
        {ok, NewRole} when is_record(NewRole, role) ->
            rpc_monitor:rpc_do_check(IsScript, Cmd, Data, NewRole),
            read_next(ConnPid, role_monitor:check(Mod, Cmd, Data, ?LINE, NewRole, Role));
        {reply, Reply} ->
            sys_conn:pack_send(ConnPid, Cmd, Reply),
            read_next(ConnPid, Role);
        {reply, Reply, NewRole} when is_record(NewRole, role) ->
            sys_conn:pack_send(ConnPid, Cmd, Reply),
            rpc_monitor:rpc_do_check(IsScript, Cmd, Data, NewRole),
            read_next(ConnPid, role_monitor:check(Mod, Cmd, Data, ?LINE, NewRole, Role));
        {sync, NewRole} when is_record(NewRole, role) ->
            role_query:sync_cache(NewRole),
            rpc_monitor:rpc_do_check(IsScript, Cmd, Data, NewRole),
            read_next(ConnPid, role_monitor:check(Mod, Cmd, Data, ?LINE, NewRole#role{need_sync = ?true}, Role));
        {sync, Reply, NewRole} when is_record(NewRole, role) ->
            sys_conn:pack_send(ConnPid, Cmd, Reply),
            role_query:sync_cache(NewRole),
            rpc_monitor:rpc_do_check(IsScript, Cmd, Data, NewRole),
            read_next(ConnPid, role_monitor:check(Mod, Cmd, Data, ?LINE, NewRole#role{need_sync = ?true}, Role));
        {error, unknow_command} ->
            read_next(ConnPid, Role);
        _Reason ->
            ?ERR("id: {~w, ~s} [~ts]的角色进程处理命令时出错[Mod:~w Cmd:~w Data:~w] Reason:~w ", [Rid, SrvId, Name, Mod, Cmd, Data, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("角色处理协议异常"), util:fbin(?LS("协议处理异常:~w,~w"), [Mod, Cmd])),
            clean_all_dict_buff(),
            read_next(ConnPid, Role)
    end;

handle_info({redirect, Mod, Cmd, Data}, Role = #role{name = Name, link = #link{conn_pid = ConnPid}}) ->
    case catch Mod:handle(Cmd, Data, Role) of
        ok ->
            {noreply, Role};
        {ok} ->
            {noreply, Role};
        {ok, NewRole} when is_record(NewRole, role) ->
            {noreply, role_monitor:check(Mod, Cmd, Data, ?LINE, NewRole, Role)};
        {reply, Reply} ->
            sys_conn:pack_send(ConnPid, Cmd, Reply),
            {noreply, Role};
        {reply, Reply, NewRole} when is_record(NewRole, role) ->
            sys_conn:pack_send(ConnPid, Cmd, Reply),
            {noreply, role_monitor:check(Mod, Cmd, Data, ?LINE, NewRole, Role)};
        {sync, NewRole} when is_record(NewRole, role) ->
            role_query:sync_cache(NewRole),
            {noreply, role_monitor:check(Mod, Cmd, Data, ?LINE, NewRole#role{need_sync = ?true}, Role)};
        {sync, Reply, NewRole} when is_record(NewRole, role) ->
            sys_conn:pack_send(ConnPid, Cmd, Reply),
            role_query:sync_cache(NewRole),
            {noreply, role_monitor:check(Mod, Cmd, Data, ?LINE, NewRole#role{need_sync = ?true}, Role)};
        _Reason ->
            ?ERR("[~ts]的角色进程处理命令时出错[Mod:~w Cmd:~w Data:~w] Reason:~w ", [Name, Mod, Cmd, Data, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("角色处理协议异常"), util:fbin(?LS("协议处理异常:~w,~w"), [Mod,Cmd])),
            clean_all_dict_buff(),
            {noreply, Role}
    end;

handle_info({loop_timer, TimerData, {F}}, Role) ->
    handle_loop_timer_return(catch erlang:apply(F, [Role]), TimerData, {undefined, F, []}, Role);
handle_info({loop_timer, TimerData, {F, A}}, Role) ->
    handle_loop_timer_return(catch erlang:apply(F, [Role | A]), TimerData, {undefined, F, A}, Role);
handle_info({loop_timer, TimerData, {M, F, A}}, Role) ->
    handle_loop_timer_return(catch erlang:apply(M, F, [Role | A]), TimerData, {M, F, A}, Role);

%% 触发定时器
handle_info({timer_tick, Key, _M}, Role = #role{timer = #rtimer{key = Key, timers = [Timer | _]}}) ->
    NewRole = role_timer:tick(Role),
    NRole = role_monitor:check(timer, 0, {Timer}, ?LINE, NewRole, Role),
    {noreply, NRole};
handle_info({timer_tick, Key1, _M}, Role = #role{timer = #rtimer{key = Key}}) when Key > Key1 ->
    {noreply, Role};
handle_info({timer_tick, _Key, _M}, Role = #role{name = _Name, timer = Timer}) -> %% 非法定时器 需要重新整理设置定时器 可能定时已停止
    ?ERR("角色[~ts]接收到非法定时器:~w, mod:~w, rtimer:~w last_update_timer=~w", [_Name, _Key, _M, Timer, get(last_update_timer)]),
    {noreply, role_timer:next(Role)};

%% 转发数据到连接进程
handle_info({socket_proxy, Bin}, Role = #role{link = #link{conn_pid = ConnPid}}) ->
    sys_conn:send(ConnPid, Bin),
    {noreply, Role};

%% 连接器进程异常退出，协助处理收尾工作
handle_info({'EXIT', Pid, Why}, Role = #role{name = Name, link = #link{socket = Socket, conn_pid = ConnPid}}) when Pid =:= ConnPid ->
    catch gen_tcp:close(Socket),
    self() ! disconnect,
    case Why of
        normal -> skip;
        _ -> ?INFO("角色[~ts]的连接器进程[~w]退出，原因:~w", [Name, Pid, Why])
    end,
    {noreply, Role};


handle_info({'DOWN', _MonitorRef, process, Pid, Why}, Role = #role{name = Name, link = #link{socket = Socket, conn_pid = ConnPid}}) when Pid =:= ConnPid ->
    catch gen_tcp:close(Socket),
    self() ! disconnect,
    ?ERR("角色[~ts]的连接器进程[~w]异常退出，原因:~w", [Name, Pid, Why]),
    {noreply, Role};

%% 处理客户端进程后台一段时间,服务端主动断开客户端的连接
handle_info(back_disconnect, Role = #role{link = #link{conn_pid = ConnPid}}) ->
    case is_pid(ConnPid) of
        true -> erlang:exit(ConnPid, normal);
        _ -> skip
    end,
    {noreply, Role};%% 断线之后,不关闭角色进程,(过一段时间自动关闭)
%% 处理客户端断开连接事件
handle_info(disconnect, Role = #role{lev = Lev}) ->
    Role2 = role_listener:disconnect(Role),
    DelayTime = case Lev < 20 of
        true -> ?role_delay_stop_min;
        _ -> ?role_delay_stop
    end,
    util:set_ms_timer('delay_stop', DelayTime, {delay_stop, 'delay_stop', ?T("角色进程延时关闭")}),
    {noreply, Role2};%% 断线之后,不关闭角色进程,(过一段时间自动关闭)

%% 将角色踢下线(异步操作)
handle_info({delay_stop, Reason, Msg}, Role = #role{combat_type_list = CombatTypeList}) ->
    IsMultipleCombat = get('is_multiple_combat'),
    NRole = role_logout:set_offline(Role),
    case [1 || {_, CPid} <- CombatTypeList, util:is_process_alive(CPid)] of
        [_ | _] ->%% 正在战斗中,不马上关掉进程,等战斗结束后再关
            util:set_ms_timer('delay_stop', 60000, {delay_stop, Reason, Msg}),
            {noreply, NRole};
        _ when IsMultipleCombat == ?true ->  %% 在多战斗过程中，可能刚好战斗切换时收到了退出信息，这时延时退出
            put('is_multiple_combat', ?false),
            util:set_ms_timer('delay_stop', 600000, {delay_stop, Reason, Msg}),
            ?INFO("角色~ts在多战斗中，延时关闭进程", [Role#role.name]),
            {noreply, NRole};
        _ ->
            {stop, normal, do_stop(Role, Reason, Msg)}
    end;
%% 将角色踢下线(异步操作)
handle_info({stop, Reason, Msg}, Role) ->
    {stop, normal, do_stop(Role, Reason, Msg)};

%% 外部不可直接执行此操作
handle_info(stop, Role) ->
    {stop, normal, Role};

handle_info(_Info, Role) ->
    ?ERR("异常的消息~w", [_Info]),
    {noreply, Role}.

%% @hidden
terminate(Reason, Role=#role{channel = Channel}) ->
    role_num_online:dec_channel_online(Channel),
    NewRole = case get('@already_handle_stop') of
        true -> Role;
        _ -> do_stop(Role, Reason, <<>>)
    end,
    {ok, NRole1} = map:role_leave(NewRole),       %% 离开场景
    role_query:clean(NRole1), %% 清除相关的缓存信息
    role_data:local_save(to_db, NRole1),
    ok.

%% @hidden
code_change(_OldVsn, Role, _Extra) ->
    ?DEBUG("代码热更新[OldVsn:~w~n Role:~w~n Extra:~w]", [_OldVsn, Role, _Extra]),
    {ok, Role}.

%% ----------------------------------------------------
%% 私有函数
%% ----------------------------------------------------
%% 处理退出操作（这里的调用有顺序要求，不能随便换位置
do_stop(Role = #role{id = Id = {Rid, SrvId}, name = Name, link = #link{conn_pid = ConnPid}}, Reason, Msg) ->
    role_group:leave(all, Role),
    say_subtitle:leave(Role),
    util:unset_all_timer(),                     %% 清除定时器
    put('@already_handle_stop', true),
    case is_binary(Msg) of
        true -> ?INFO("角色~w,~s[~ts]退出了Reason:~w Msg:~ts", [Rid, SrvId, Name, Reason, Msg]);
        _ -> ?ERR("角色~w,~s[~ts]的退出信息异常~w", [Rid, SrvId, Name, Msg])
    end,
    case Msg /= <<>> andalso Reason /= disconnect of
        false -> ignore;    %% 断开连接不提示
        true -> catch pack_send(ConnPid, 10310, {?true, Msg})   %% 无视所有错误
    end,
    role_data:set_offline(Id),
    case get(already_login) of
        true -> role_logout:do(Role);
        _ -> Role
    end.

%% 获取#role{}中的某些属性
do_element([], _Role, _MaxPos, L) -> L;
do_element([H | T], Role, MaxPos, L) when H > 0 andalso H =< MaxPos ->
    do_element(T, Role, MaxPos, [erlang:element(H, Role) | L]);
do_element([H | T], Role, MaxPos, L) ->
    ?ERR("传给role:element/2的参数不正确: ~w", [H]),
    do_element(T, Role, MaxPos, L).

%% 通知连接器读取下一条指令
read_next(ConnPid, Role) ->
    ConnPid ! read_next,
    {noreply, Role}.

%% 处理异步apply的返回值
handle_apply_async_return({ok, NewRole}, Mfa, Role) when is_record(NewRole, role) ->
    {noreply, role_monitor:check(async, 0, Mfa, ?LINE, NewRole, Role)};
handle_apply_async_return({sync, NewRole}, Mfa, Role) when is_record(NewRole, role) ->
    role_query:sync_cache(NewRole),
    {noreply, role_monitor:check(async, 0, Mfa, ?LINE, NewRole#role{need_sync = ?true}, Role)};
handle_apply_async_return({ok}, _Mfa, Role) ->
    {noreply, Role};
handle_apply_async_return(ok, _Mfa, Role) ->
    {noreply, Role};
handle_apply_async_return(Else, {M, F, A}, Role) ->
    ?ERR("角色[~ts]执行{~w, ~w, ~w}时得到错误的返回值格式:~w", [Role#role.name, M, F, A, Else]),
    ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("角色异步处理异常"), util:fbin(?LS("异步处理异常:~w,~w"), [M, F])),
    clean_all_dict_buff(),
    {noreply, Role}.

%% 处理同步apply的返回值
handle_apply_sync_return({ok, Reply, NewRole}, Mfa, Role) when is_record(NewRole, role) ->
    {reply, Reply, role_monitor:check(sync, 0, Mfa, ?LINE, NewRole, Role)};
handle_apply_sync_return({sync, Reply, NewRole}, Mfa, Role) when is_record(NewRole, role) ->
    role_query:sync_cache(NewRole),
    {reply, Reply, role_monitor:check(sync, 0, Mfa, ?LINE, NewRole#role{need_sync = ?true}, Role)};
handle_apply_sync_return({ok, Reply}, _Mfa, Role) ->
    {reply, Reply, Role};
handle_apply_sync_return(Else, {M, F, A}, Role) ->
    ?ERR("角色[~ts]同步执行{~w, ~w, ~w}时得到错误的返回值格式:~w", [Role#role.name, M, F, A, Else]),
    ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("角色同步处理异常"), util:fbin(?LS("同步处理异常:~w,~w"), [M, F])),
    clean_all_dict_buff(),
    {reply, Else, Role}.

%% 处理timer_loop的返回值
handle_loop_timer_return({cancel, NewRole}, {_Name, _Timeout, _Count}, MFA, Role) when is_record(NewRole, role) ->
    {noreply, role_monitor:check(loop_timer, 0, MFA, ?LINE, NewRole, Role)};
handle_loop_timer_return({cancel}, {_Name, _Timeout, _Count}, _MFA, Role) ->
    {noreply, Role};
handle_loop_timer_return({ok, NewRole}, {Name, Timeout, Count}, MFA, Role) when is_record(NewRole, role) ->
    case Count of
        0 -> set_loop_ms_timer(Name, Timeout, Count, MFA);
        Tmp when Tmp > 1 -> set_loop_ms_timer(Name, Timeout, Count - 1, MFA);
        _ -> ignore
    end,
    {noreply, role_monitor:check(loop_timer, 0, MFA, ?LINE, NewRole, Role)};
handle_loop_timer_return({ok}, {Name, Timeout, Count}, MFA, Role) ->
    case Count of
        0 -> set_loop_ms_timer(Name, Timeout, Count, MFA);
        Tmp when Tmp > 1 -> set_loop_ms_timer(Name, Timeout, Count - 1, MFA);
        _ -> ignore
    end,
    {noreply, Role};
handle_loop_timer_return(ok, {Name, Timeout, Count}, MFA, Role) ->
    handle_loop_timer_return({ok}, {Name, Timeout, Count}, MFA, Role);
handle_loop_timer_return(Else, _TimerData, {M, F, A}, Role) ->
    ?ERR("角色[~ts]执行{~w, ~w, ~w}时得到错误的返回值格式:~w", [Role#role.name, M, F, A, Else]),
    ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("角色定时处理异常"), util:fbin(?LS("定时处理异常:~w,~w"), [M, F])),
    clean_all_dict_buff(),
    {noreply, Role}.

check_combat_replay(C) ->
    [do_check_combat_replay(I, C) || I <- ?COMBAT_TYPE_CHARE_LIST],
    ok.
do_check_combat_replay(CombatType, C) ->
    case get({last_combat_replay, CombatType}) of
        {ReplayId, C1} when C > C1 + 5 -> %% 录像过期，清理
            erase({last_combat_replay, CombatType}),
            erase({combat_replay, ReplayId});
        _ -> skip 
    end.
