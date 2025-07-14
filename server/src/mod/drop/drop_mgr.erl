%% ---------------------------------------
%% 掉落管理进程
%% @author whjing2012
%% ---------------------------------------
-module(drop_mgr).
-behaviour(gen_server).
-export([start_link/0, init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).

-export([
    login/1
    ,logout/1
    ,get_drop_bag/1
    ,set_drop_bag/1

    ,cache2mon/1
    ,mon2cache/1

    ,get_limit/2
    ,set_limit/3

    ,set_time_val/3
    ,get_time_val/1
    ,unset_time_val/1

    ,set_count_val/3
    ,get_count_val/1
    ,unset_count_val/1

]).

-include("common.hrl").
-include("role.hrl").
-include("drop.hrl").

-record(state, {
}).

%% 角色上线
-spec login(#role{}) -> ok | {ok, #role{}}.
login(#role{id = Id}) ->
    case dets:lookup(drop_bag, Id) of
        [DropBag = #drop_bag{}] -> ets:insert(drop_bag, DropBag);
        _ -> skip 
    end,
    ok.

%% 下线处理
-spec logout(#role{}) -> ok | {ok, #role{}}.
logout(#role{id = Id}) ->
    Limit = #drop_limit{},
    case ets:lookup(drop_bag, Id) of
        [#drop_bag{mon = Limit, mon_cache = Limit, common = Limit}] ->  %% 空的 直接删除
            ets:delete(drop_bag, Id),
            dets:delete(drop_bag, Id);
        [DropBag] -> 
            ets:delete(drop_bag, Id),
            dets:insert(drop_bag, DropBag);
        _ -> skip
    end,
    ok.

%% ---------- drop_bag ----------

get_drop_bag(Id) ->
    case ets:lookup(drop_bag, Id) of
        [DropBag] -> DropBag;
        _ -> #drop_bag{id = Id}
    end.

set_drop_bag(DropBag) ->
    ets:insert(drop_bag, DropBag).
    %% dets:insert(drop_bag, DropBag).

%% ---------- mon 和 mon_cache ----------

%% @doc 缓存drop_bag_cache 赋值给 drop_bag；用于副本胜利
cache2mon(Id) ->
    DropBag = get_drop_bag(Id),
    DropBag2 = DropBag#drop_bag{mon = DropBag#drop_bag.mon_cache},
    set_drop_bag(DropBag2).

%% @doc drop_bag 赋值给 drop_bag_cache；用于副本失败，回滚
mon2cache(Id) ->
    DropBag = get_drop_bag(Id),
    DropBag2 = DropBag#drop_bag{mon_cache = DropBag#drop_bag.mon},
    set_drop_bag(DropBag2).

%% ----------- limit -----------
get_limit(Id, ?drop_limit_flag_mon) ->
    #drop_bag{mon = DropLimit} = get_drop_bag(Id),
    DropLimit;
get_limit(Id, ?drop_limit_flag_mon_cache) ->
    #drop_bag{mon_cache = DropLimit} = get_drop_bag(Id),
    DropLimit;
get_limit(Id, ?drop_limit_flag_common) ->
    #drop_bag{common = DropLimit} = get_drop_bag(Id),
    DropLimit.

set_limit(Id, DropLimit, ?drop_limit_flag_mon) ->
    DropBag = get_drop_bag(Id),
    DropBag2 = DropBag#drop_bag{mon = DropLimit, mon_cache = DropLimit},
    set_drop_bag(DropBag2);
set_limit(Id, DropLimit, ?drop_limit_flag_mon_cache) ->
    DropBag = get_drop_bag(Id),
    DropBag2 = DropBag#drop_bag{mon_cache = DropLimit},
    set_drop_bag(DropBag2);
set_limit(Id, DropLimit, ?drop_limit_flag_common) ->
    DropBag = get_drop_bag(Id),
    DropBag2 = DropBag#drop_bag{common = DropLimit},
    set_drop_bag(DropBag2).

%% ----------- 时间变量 -----------

set_time_val(Key, Val, TimeOut) ->
    ets:insert(drop_g_time_val, {Key, Val, TimeOut}).

%% @spec get_time_val(Key) -> {Val, TimeOut}
%% @doc 获取值和超时时间
get_time_val(Key) ->
    case ets:lookup(drop_g_time_val, Key) of
        [{_, Val, TimeOut}|_] ->
            Now = date:unixtime(),
            case Now>=TimeOut of
                true ->
                    %% 这里可以考虑删除过期数据
                    unset_time_val(Key),
                    {0, 0};
                false ->
                    {Val, TimeOut}
            end;
        [] ->
            {0, 0}
    end.

unset_time_val(Key) ->
    ets:delete(drop_g_time_val, Key).

%% ----------- 次数变量 -----------

set_count_val(Key, Val, MaxVal) ->
    ets:insert(drop_g_count_val, {Key, Val, MaxVal}).

get_count_val(Key) ->
    case ets:lookup(drop_g_count_val, Key) of
        [{_, Val, MaxVal}|_] -> {Val, MaxVal};
        _ -> {0, 0}
    end.

unset_count_val(Key) ->
    ets:delete(drop_g_count_val, Key).

%% ==================== gen_sever ====================

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

init([]) ->
    ?INFO("开始启动..."),
    process_flag(trap_exit, true),
    ets:new(drop_g_time_val, [named_table, public, set, {keypos, 1}]),
    ets:new(drop_g_count_val, [named_table, public, set, {keypos, 1}]),
    dets:open_file(drop_bag, [{file, "./dets/drop_bag.dets"}, {keypos, #drop_bag.id}]),
    ets:new(drop_bag, [named_table, public, set, {keypos, #drop_bag.id}]),
    {ok, #state{}}.

%% 能否公告
handle_call({notice_interval, DropId}, _From, State = #state{}) ->
    Result = can_notice_return(DropId, ?minu_s),
    {reply, {ok, Result}, State};

%% 能否公告(自带分钟限制)
handle_call({notice_interval, DropId, Sec}, _From, State = #state{}) ->
    Result = can_notice_return(DropId, Sec),
    {reply, {ok, Result}, State};

handle_call(_Request, _From, State) ->
    {reply, ok, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(_Info, State) ->
    {noreply, State}.

terminate(Reason, _State) ->
    ?INFO("关闭:~w", [Reason]).

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.


%% ---------- private ----------

can_notice_return(DropId, Sec)->
    Now = date:unixtime(),
    Result =
    case get({notice_interval, DropId}) of
        Ts when is_integer(Ts) ->
            case Now - Ts >= Sec of
                true ->
                    put({notice_interval, DropId}, Now),
                    true;
                false -> false
            end;
        undefined ->
            put({notice_interval, DropId}, Now),
            true
    end,
    Result.

