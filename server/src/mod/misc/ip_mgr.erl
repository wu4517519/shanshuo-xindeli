%%----------------------------------------------------
%% IP管理(对连接的客户端进行接入控制)
%% 
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(ip_mgr).
-behaviour(gen_server).
-export([
        start_link/0
        ,info/1
        ,is_max/1
        ,set/1
        ,del/1
        ,inc/1
        ,dec/1
        ,top/1
        ,top/2
        ,reload_block/0
        ,reload_white/0
        ,reload_white_acc/0
        ,is_blocked/1
        ,is_white/1
        ,is_white_acc/1
        ,ip2bitstring/1
        ,ip_to_address/1

        ,num_reg_idfa/1
        ,reg_idfa/1
        ,inc_reg_idfa/1

        ,num_reg_ip/1
        ,reg_ip/1
        ,inc_reg_ip/1

        ,num_reg_getui_cid/1
        ,reg_getui_cid/1
        ,inc_reg_getui_cid/1

        ,reload_device_black/0
        ,device_black_type/1

    ]
).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).

-include("common.hrl").
-include("ip_info.hrl").
-record(state, {}).

%% ----------------------------------------------------
%% 对外接口
%% ----------------------------------------------------

%% @doc 启动
-spec start_link() -> {ok, pid()} | ignore | {error, term()}.
start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

%% @doc 查询某个IP的相关信息
-spec info(tuple()) -> {ok, #ip_info{}} | {error, term()}.
info(Ip) ->
    case catch ets:lookup(ip_mgr, Ip) of
        [Info] -> {ok, Info};
        [] -> {error, ip_info_undefined};
        {'EXIT', {badarg, _}} -> {error, ip_mgr_not_running}
    end.

%% @doc 是否已达到最大连接数?
-spec is_max(tuple()) -> boolean().
is_max(Ip) ->
    case info(Ip) of
        {ok, #ip_info{max_conn = -1}} ->
            false;
        {ok, #ip_info{connected = C, max_conn = M}} when C =< M ->
            false;
        _ ->
            true
    end.

%% 根据ip获取地址
ip_to_address({IP1,IP2,IP3,IP4}) -> 
    ip_to_address(util:fbin("~w.~w.~w.~w", [IP1, IP2, IP3, IP4]));
ip_to_address(Ip) ->
    case ets:lookup(ip_address, Ip) of 
        [{Ip, Names}] ->
            Names;
        _ ->
            DataL = [{ip, Ip}],
            Url = lists:concat(["http://", game_lib:oss_url(), "/index.php/ip/area"]),
            Time = date:unixtime(),
            Sign = string_util:md5(lists:concat([?b2l(?GAME_NAME), Time, ?OSS_KEY])),
            List = [{product_name, ?GAME_NAME}, {date_time, Time}, {sign, Sign} | DataL],
            Body = game_lib:to_url_body_str(List),
            case catch httpc:request(post, {Url, [], "application/x-www-form-urlencoded", Body}, [{timeout, 5000}], []) of 
                {ok, {_StatusLine, _Headers, RtnBody}} ->
                    case catch ejson:decode(RtnBody) of
                        {[{<<"success">>, true}, {<<"message">>, {L}}]} ->
                            [?DEBUG("~s==~ts", [K, V]) || {K, V} <- L],
                            case lists:keyfind(<<"province">>, 1, L) of
                                {_, PName} when PName =/= <<>> ->
                                    CityName = list_util:keyfind(<<"city">>, L, PName),
                                    ets:insert(ip_address, {Ip, {PName, CityName}}),
                                    {PName, CityName};
                                _ ->
                                    ?ERR("解析IP失败:~s ~w", [Ip, L]),
                                    {?T("神秘之地"), ?T("神秘之地")}
                            end;
                        {[{<<"success">>, false},{<<"message">>, Msg}]} when is_binary(Msg) ->
                            ?ERR("ret=ip=~s=>~ts", [Ip, RtnBody]),
                            {?T("神秘之地"), ?T("神秘之地")};
                        _ ->
                            ?ERR("ret=ip=~s=>~ts", [Ip, RtnBody]),
                            {?T("神秘之地"), ?T("神秘之地")}
                    end;
                _Err ->
                    ?ERR("ret=ip=~s=>~w", [Ip, _Err]),
                    {?T("神秘之地"), ?T("神秘之地")}
            end 
    end.

%% @doc 设定IP相关信息，连接数限制等，原来的连接数信息会保留
%% <div>如果想清空原来的连接数则将#ip_info.connected设置为reset</div>
-spec set(#ip_info{}) -> ok | {error, term()}.
set(Info = #ip_info{ip = Ip, connected = C}) ->
    case info(Ip) of
        {ok, _} when C =:= reset ->
            ets:insert(ip_mgr, Info#ip_info{connected = 0}),
            ok;
        {ok, #ip_info{connected = Connected}} ->
            ets:insert(ip_mgr, Info#ip_info{connected = Connected}),
            ok;
        {error, ip_info_undefined} ->
            ets:insert(ip_mgr, Info),
            ok;
        Err -> Err
    end.

%% @doc 删除某个IP的相关信息
-spec del(tuple()) -> ok | {error, term()}.
del(Ip) ->
    case ets:info(ip_mgr, size) of
        undefined -> {error, ip_mgr_not_running};
        _ ->
            ets:delete(ip_mgr, Ip),
            ok
    end.

%% @doc 连接数加一
-spec inc(tuple()) -> ok | {error, max_connection} | {error, term()}.
inc(Ip) ->
    case info(Ip) of
        {ok, _} ->
            ets:update_counter(ip_mgr, Ip, [{#ip_info.connected, 1}, {#ip_info.conn_times, 1}]),
            ok;
        {error, ip_info_undefined} ->
            set(#ip_info{ip = Ip, connected = 1, conn_times = 1});
        Err ->
            Err
    end.

%% @doc 连接数减一
-spec dec(tuple()) -> ok | {error, term()}.
dec(Ip) ->
    case info(Ip) of
        {ok, _} ->
            ets:update_counter(ip_mgr, Ip, {#ip_info.connected, -1}),
            ok;
        Err -> Err
    end.

%%============== 设备号 ==========================

%% 查找设备号数量超过指定值
num_reg_idfa(Num) ->
    [{Idfa, N} || {Idfa, N} <- ets:tab2list(reg_idfa), N >= Num].

%% 指定设备注册数量
reg_idfa(Idfa) ->
    case ets:lookup(reg_idfa, Idfa) of 
        [{_, N}] -> N;
        _ -> 0 
    end.

%% 注册设备累计加1
inc_reg_idfa(Idfa) ->
    case reg_idfa(Idfa) of 
        0 -> ets:insert(reg_idfa, {Idfa, 1});
        _N -> ets:update_counter(reg_idfa, Idfa, 1) 
    end.

%%============== 设备号 ==========================

%%============== 注册IP ==========================

%% 查找注册IP数量超过指定值
num_reg_ip(Num) ->
    [{Ip, N} || {Ip, N} <- ets:tab2list(reg_ip_num), N >= Num].

%% 指定注册ip数量
reg_ip(Ip) ->
    case ets:lookup(reg_ip_num, Ip) of 
        [{_, N}] -> N;
        _ -> 0 
    end.

%% 注册IP累计加1
inc_reg_ip(Ip) ->
    case reg_ip(Ip) of 
        0 -> ets:insert(reg_ip_num, {Ip, 1});
        _N -> ets:update_counter(reg_ip_num, Ip, 1) 
    end.

%%============== 注册IP ==========================

%%============== 个推Id ==========================

%% 查找注册个推数量超过指定值
num_reg_getui_cid(Num) ->
    [{Cid, N} || {Cid, N} <- ets:tab2list(reg_getui_cid_num), N >= Num].

%% 指定注册个推数量
reg_getui_cid(Cid) ->
    case ets:lookup(reg_getui_cid_num, Cid) of 
        [{_, N}] -> N;
        _ -> 0 
    end.

%% 注册个推id累计加1
inc_reg_getui_cid(Cid) ->
    case reg_getui_cid(Cid) of 
        0 -> ets:insert(reg_getui_cid_num, {Cid, 1});
        _N -> ets:update_counter(reg_getui_cid_num, Cid, 1) 
    end.

%%============== 个推Id ==========================

%% 重载设备黑名单
reload_device_black() ->
    ?MODULE ! reload_device_black.

%% @doc 获取设备类型
device_black_type(Device) ->
    case ets:lookup(device_black, Device) of 
        [{_, Type}] -> Type;
        _ -> 0
    end.

%% @doc 显示连当前接数或连接次数最多的前30个IP信息
%% <div>注意：此函数性能不足以支持频繁调用，一般用于管理功能</div>
top(T) -> top(T, 30).

%% @doc 显示连当前接数或连接次数最多的前N个IP信息
%% <div>注意：此函数性能不足以支持频繁调用，一般用于管理功能</div>
top(connected, N) ->
    L = ets:tab2list(ip_mgr),
    Nl = lists:sort(fun sort_connected/2, L),
    lists:sublist(Nl, N);
top(conn_times, N) ->
    L = ets:tab2list(ip_mgr),
    Nl = lists:sort(fun sort_conn_times/2, L),
    lists:sublist(Nl, N).

%% @doc 重新加载被封禁ip列表
reload_block() ->
    ?MODULE ! reload_block.

%% @doc 重新加载白名单ip列表
reload_white() ->
    ?MODULE ! reload_white.

%% @doc 重新加载白名单账号列表
reload_white_acc() ->
    ?MODULE ! reload_white_acc.

%% @doc 判定是否为封禁
is_blocked(Ip = {_, _, _, _}) -> is_blocked(ip2bitstring(Ip));
is_blocked(Ip) ->
    case catch ets:lookup(ip_block, Ip) of
        [_] -> true;
        [] -> false;
        _Err ->
            ?ERR("查询是否被封禁ip时发生错误:~w", [_Err]),
            false
    end.

%% @doc 判定是否为白名单
is_white(Ip = {_, _, _, _}) -> is_white(ip2bitstring(Ip));
is_white(Ip) ->
    case catch ets:lookup(ip_white, Ip) of
        [_] -> true;
        [] -> false;
        _Err ->
            ?ERR("查询是否被白名单ip时发生错误:~w", [_Err]),
            false
    end.

%% @doc 是否为账号白名单
-spec is_white_acc(bitstring()) -> true | false.
is_white_acc(Account) ->
    case catch ets:lookup(account_white, Account) of
        [_] -> true;
        [] -> false;
        _Err ->
            ?ERR("查询是否被白名单账号时发生错误:~w", [_Err]),
            false
    end.

ip2bitstring({N1, N2, N3, N4}) ->
    list_to_bitstring(integer_to_list(N1) ++ "." ++ integer_to_list(N2) ++ "." ++ integer_to_list(N3) ++ "." ++ integer_to_list(N4)).

%% ----------------------------------------------------
%% 内部处理
%% ----------------------------------------------------

init([]) ->
    ?INFO("[~w] 正在启动...", [?MODULE]),
    process_flag(trap_exit, true),
    ets:new(ip_mgr, [set, named_table, public, {keypos, #ip_info.ip}]),
    ets:new(ip_block, [set, named_table, public, {keypos, 1}]),
    ets:new(ip_white, [set, named_table, public, {keypos, 1}]),
    ets:new(device_black, [set, named_table, public, {keypos, 1}]),
    ets:new(account_white, [set, named_table, public, {keypos, 1}]),
    ets:new(ip_address, [set, named_table, public, {keypos, 1}]),
    ets:new(reg_idfa, [set, named_table, public, {keypos, 1}]),
    ets:new(reg_ip_num, [set, named_table, public, {keypos, 1}]),
    ets:new(reg_getui_cid_num, [set, named_table, public, {keypos, 1}]),
    load_reg_info(),
    %% 延迟加载封禁IP列表
    erlang:send_after(10000, self(), reload_block),
    erlang:send_after(11000, self(), reload_white),
    erlang:send_after(12000, self(), reload_white_acc),
    erlang:send_after(13000, self(), reload_device_black),
    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

%% 重载封禁IP
handle_info(reload_block, State) ->
    load_block(),
    {noreply, State};

%% 重载白名单IP
handle_info(reload_white, State) ->
    load_white(),
    {noreply, State};

%% 重载白名单账号
handle_info(reload_white_acc, State) ->
    load_white_acc(),
    {noreply, State};

%% 重载设备黑名单
handle_info(reload_device_black, State) ->
    load_device_black(),
    {noreply, State};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ?INFO("[~w] 正在关闭...", [?MODULE]),
    ?INFO("[~w] 关闭完成", [?MODULE]),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% ----------------------------------------------------
%% 私有函数
%% ----------------------------------------------------

%% 排序当前连接数
sort_connected(#ip_info{connected = C1}, #ip_info{connected = C2}) when C1 =< C2 -> false;
sort_connected(_, _) -> true.

%% 排序总连接次数
sort_conn_times(#ip_info{conn_times = C1}, #ip_info{conn_times = C2}) when C1 =< C2 -> false;
sort_conn_times(_, _) -> true.

%% 加载数据库中保存的被封禁的ip
load_block() ->
    Sql = <<"select ip from mod_black_ip where status = 1">>,
    case db:get_all(Sql) of
        {ok, L} ->
            ?DEBUG("封禁的ip列表: ~w", [L]),
            ets:delete_all_objects(ip_block),
            lists:foreach(
                fun([Ip]) ->
                        ets:insert(ip_block, {Ip})
                end, L);
        {error, _Err} -> 
            ?ERR("加载封禁ip列表时发生错误: ~w", [_Err])
    end,
    ok.

%% 加载数据库中保存的白名单的ip
load_white() ->
    Sql = <<"select ip from mod_white_ip where status = 1">>,
    case db:get_all(Sql) of
        {ok, L} ->
            ?DEBUG("白名单ip列表: ~w", [L]),
            ets:delete_all_objects(ip_white),
            lists:foreach(
                fun([Ip]) ->
                        ets:insert(ip_white, {Ip})
                end, L),
            catch save_ip_to_register(L);
        {error, _Err} -> 
            ?ERR("加载白名单ip列表时发生错误: ~w", [_Err])
    end,
    ok.

%% 加载数据库中保存的白名单账号
load_white_acc() ->
    Sql = <<"select account from mod_white_acc where status = 1">>,
    case db:get_all(Sql) of
        {ok, L} ->
            ?DEBUG("白名单acc列表: ~w", [L]),
            ets:delete_all_objects(account_white),
            [ets:insert(account_white, {Account}) || [Account] <- L],
            catch load_white_acc_file();
        {error, _Err} -> 
            ?ERR("加载白名单acc列表时发生错误: ~w", [_Err])
    end,
    ok.

%% 加载数据库中保存的设备黑名称信息
load_device_black() ->
    Sql = <<"select device, type from mod_black_device where status = 1">>,
    case db:get_all(Sql) of
        {ok, L} ->
            ?DEBUG("设置黑名单列表: ~w", [L]),
            ets:delete_all_objects(device_black),
            [ets:insert(device_black, {Device, Type}) || [Device, Type] <- L];
        {error, _Err} -> 
            ?ERR("加载设备黑名单列表时发生错误: ~w", [_Err])
    end,
    ok.

%% 保存ip到注册服
save_ip_to_register(IpL) ->
    case register_var_dir(sys_env:get(server_id)) of 
        undefined -> skip;
        Dir ->
            S = ?S("<?php 
return array(
~ts
);", [string:join([?S("'~ts'", [Ip]) || Ip <- IpL], ",\n")]),
            file:write_file(Dir ++ "/white_ip.cache.php", S) 
    end.
register_var_dir(<<"local_1">>) -> ".";
register_var_dir(<<"dev_1">>) -> "/data/zsyz.dev/register/var";
register_var_dir(<<"sy_1">>) -> "/data/sszg_register/var";
register_var_dir(_) -> undefined.

%% 加载白名单IP
load_white_acc_file() ->
    File = "/data/zone/white_acc.cfg",
    case catch util:load(File) of
        {ok, L} ->
            [ets:insert(account_white, {util:to_binary(Account)}) || Account <- L];
        _Err ->
            ?ERR("加载账号白名单配置文件[~s]出错:~w", [File, _Err])
    end.

%% 加载注册信息
load_reg_info() ->
    Sql = <<"select reg_idfa, reg_ip, getui_cid from role">>,
    case db:get_all(Sql, [], 30000) of 
        {ok, L} ->
            do_load_reg_info(L);
        {error, _Err} -> 
            ?ERR("加载设备信息失败: ~w", [_Err])
    end,
    ok.
do_load_reg_info([]) ->
    ok;
do_load_reg_info([[RegIdfa, RegIp, GetuiCid] | T]) ->
    inc_reg_idfa(RegIdfa),
    inc_reg_ip(RegIp),
    inc_reg_getui_cid(GetuiCid),
    do_load_reg_info(T).
