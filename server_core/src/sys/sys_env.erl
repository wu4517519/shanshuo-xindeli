%%----------------------------------------------------
%% 系统环境变量管理器
%% 注意: env.cfg中的值优先级最高，系统中原来保存的同名变量值将会被覆盖
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(sys_env).
-behaviour(gen_server).
-export([
        start_link/2
        ,srv_open_time/0
        ,init/2
        ,get/1
        ,get/2
        ,set/2
        ,update_counter/2
        ,save/1
        ,save/2
        ,save_counter/2
        ,del/1
        ,dump/2
        ,reload/0
        ,const_var/1
        ,const_var/2
        ,lock/1
        ,unlock/1
    ]
).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {}).
-include("common.hrl").

%%----------------------------------------------------
%% 外部接口
%%----------------------------------------------------

%% @doc 获取开服时间
-spec srv_open_time() -> non_neg_integer().
srv_open_time() ->
    ?MODULE:get(open_timestamp_zero).

%% @doc 取出指定的环境变量值
%% <div>注意: 如果不存预设置，则一律返回undefined</div>
%% <div>注意: 当环境变量服务器异常时取值也会返回undefined，需要在代码中小心应对</div>
-spec get(any()) -> undefined | any().
get(Key) -> get(Key, undefined).
get(Key, DefVal) ->
    case catch ets:lookup(env, Key) of
        [{_, Val}] -> Val;
        {'EXIT', {badarg, _}} ->
            ?ERR("系统环境变量服务器异常：未运行或已经崩溃"),
            DefVal;
        _ ->
            DefVal
    end.

%% @doc 初始化变量
-spec init(any(), any()) -> any().
init(Key, Val) ->
    case ets:lookup(env, Key) of 
        [] -> ets:insert(env, {Key, Val}), Val;
        [{_,V}] -> V 
    end.

%% @doc 设置一个环境变量值
%% <div>注意:进行并发操作get/set同一key时的事务性需要使用者来保证，或考虑使用update_counter/2</div>
%% <div>注意:设置的值并不会被保存，如果需要保存则使用save/2</div>
-spec set(any(), any()) -> any().
set(Key, Val) ->
    ets:insert(env, {Key, Val}),
    Val.

%% @doc 更新某个计数器
-spec update_counter(term(), integer()) -> integer().
update_counter(Key, Val) when is_integer(Val) ->
    ets:update_counter(env, Key, Val).

%% @doc 对指定变量作持久化处理
-spec save(any()) -> any().
save(Key) ->
    case ?MODULE:get(Key) of 
        undefined -> undefined;
        Val ->
            dets:insert(env_file, {Key, Val}),
            Val 
    end.

%% @doc 保存一个环境变量值
%% <div>注意:写入性能并不高(写入一次大约需要几十微秒)，所以不要用于需大量重复写入的情况</div>
-spec save(any(), any()) -> any().
save(Key, Val) ->
    ets:insert(env, {Key, Val}),
    dets:insert(env_file, {Key, Val}),
    Val.

%% @doc 更新并保存某个计数器
-spec save_counter(term(), integer()) -> integer().
save_counter(Key, Val) ->
    V = ets:update_counter(env, Key, Val),
    dets:insert(env_file, {Key, V}),
    V.

%% @doc 删除一个环境变量
-spec del(any()) -> ok | {error, term()}.
del(Key) ->
    ets:delete(env, Key),
    dets:delete(env_file, Key),
    ok.

%% @doc 获取变量 频繁请求
-spec const_var(any()) -> undefined | any().
const_var(Key) ->
    case erlang:get(Key) of 
        undefined -> 
            Val = ?MODULE:get(Key),
            put(Key, Val),
            Val;
        Val -> Val 
    end.

%% @doc 获取常量 频繁请求
-spec const_var(any(), DefVal::any()) -> undefined | any().
const_var(Key, DefVal) ->
    case const_var(Key) of 
        undefined -> 
            put(Key, DefVal),
            DefVal;
        Val -> Val 
    end.

%% @doc 全服加锁
-spec lock(any()) -> true | false.
lock(Key) ->
    ets:insert_new(game_lock, {Key, ?true}).

%% @doc 解锁
-spec unlock(any()) -> ok.
unlock(Key) ->
    ets:delete(game_lock, Key).

%% @doc 导出指定变量的值到文件
-spec dump(any(), string()) -> ok | {error, term()}.
dump(Key, File) ->
    util:save(File, ?MODULE:get(Key)).

%% @doc 重载配置
-spec reload() -> ok.
reload() ->
    gen_server:cast(?MODULE, reload).

%% @doc 启动环境变量服务器(加载指定的配置文件)
-spec start_link(string(), pid()) -> ignore | {error, term()} | {ok, pid()}.
start_link(CfgFile, Leader) ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [CfgFile, Leader], []).

%%----------------------------------------------------
%% 内部处理
%%----------------------------------------------------

init([Cfg, Leader]) ->
    process_flag(trap_exit, true),
    %% 环境变量存储器
    ets:new(game_lock, [set, named_table, public, {keypos, 1}]),
    ets:new(env, [set, named_table, public, {keypos, 1}]),
    dets:open_file(env_file, [{file, "./dets/env.dets"}, {keypos, 1}, {type, set}]),
    dets:to_ets(env_file, env),
    case filelib:is_file("./srv_clear_flag.txt") of
        true -> %% 清档标识文件
            ?INFO("存在清档标识，需要清档处理"),
            RoleMaxId = get(role_max_rid, 0),
            dets:delete_all_objects(env_file),
            ets:delete_all_objects(env),
            save(role_max_rid, RoleMaxId),
            file:delete("./srv_clear_flag.txt");
        _ -> skip
    end,
    Root = filename:absname(""),
    set(root, Root),
    State = #state{},
    case Cfg of
        "" -> {ok, State};
        _ ->
            case load_env_cfg(?MODULE:get(root) ++ "/env.cfg", all) of
                {error, Reason} ->
                    ?ERR("载入配置[~ts]失败: ~w", [Cfg, Reason]),
                    {stop, {can_not_load_env_file, Reason}};
                ok ->
                    io:format("~n~n+------------------------------------------------------------+~n"),
                    io:format("|                             o.O                            |~n"),
                    io:format("+------------------------------------------------------------+~n"),
                    %% ?INFO("!!!请核对服务器时间是否正确，此行前面是当前服务器的时间!!!"),
                    true = erlang:set_cookie(node(), ?MODULE:get(cookie)),
                    ?INFO("已载入[~ts]的配置内容", [Cfg]),
                    %% set(center, #center{ready = ?false, platform = ?MODULE:get(platform), zone_id = ?MODULE:get(zone_id), combine = ?MODULE:get(combine)}),
                    erlang:send_after(date:next_diff(0, 0, 0) * 1000, self(), zero),
                    init_time(),
                    ?MODULE:set(group_leader, Leader),
                    ?INFO("env环境配置完成", []),
                    {ok, State}

            end
    end.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(reload, State) ->
    ?INFO("重载配置脚本"),
    catch load_env_cfg(?MODULE:get(root) ++ "/env.cfg", [center_node, open_datetime, merge_datetime, server_id, server_full_id, server_key, other_key, is_main, group_id, need_register, is_maintain, flume_host_group]),
    catch cluster_cli ! link,
    init_time(),
    catch holiday_mgr:reload(),
    catch group_control_mgr:reload(),
    {noreply, State};

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(init_time, State) ->
    init_time(),
    {noreply, State};

handle_info(zero, State) ->
    erlang:send_after(date:next_diff(0, 0, 0) * 1000, self(), zero),
    {noreply, State};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    dets:close(env_file),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%%----------------------------------------------------
%% 私有函数
%%----------------------------------------------------

%% @doc 从指定的文件中加载变量设置
-spec load_env_cfg(string(), Load::all|list()) -> ok | {error, term()}.
load_env_cfg(File, Load) ->
    case util:load(File) of
        {error, Reason} -> {error, Reason};
        {ok, undefined} -> ok;
        {ok, L} ->
            [set(K, V) || {K, V} <- L, (Load =:= all orelse lists:member(K, Load))],
            ok
    end.

%% 初始化时间
init_time() ->
    case ?MODULE:get(open_datetime) of
        {D, T} ->
            set(open_timestamp_zero, date:datetime_to_seconds({D, {0,0,0}})),
            set(open_timestamp, date:datetime_to_seconds({D, T}));
        T when is_integer(T) ->
            set(open_datetime, date:seconds_to_datetime(T)),
            set(open_timestamp_zero, date:unixtime({zero, T})),
            set(open_timestamp, T)
    end,
    case ?MODULE:get(merge_datetime) of
        {{0,_,_}, _} ->
            set(merge_timestamp, 0),
            set(merge_timestamp_zero, 0);
        {D1, T1} ->
            set(merge_timestamp_zero, date:datetime_to_seconds({D1, {0,0,0}})),
            set(merge_timestamp, date:datetime_to_seconds({D1, T1}));
        T1 when is_integer(T1) ->
            set(merge_datetime, date:seconds_to_datetime(T1)),
            set(merge_timestamp_zero, date:unixtime({zero,T1})),
            set(merge_timestamp, T1);
        _T1 ->
            set(merge_datetime, date:seconds_to_datetime(0)),
            set(merge_timestamp, 0),
            set(merge_timestamp_zero, 0)
    end.
