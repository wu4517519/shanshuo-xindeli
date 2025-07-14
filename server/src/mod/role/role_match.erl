%%----------------------------------------------------
%  角色匹配处理
%% 
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(role_match).
-behaviour(gen_server).
-export([
    search/1
    ,update/1
]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {}).
-include("common.hrl").
-include("role.hrl").
-include("role_match.hrl").
-include_lib("stdlib/include/ms_transform.hrl").

%% @doc 匹配查找
-spec search(#{}) -> {ok, #{}, [#role_match{}]} | false.
search(Opt = #{conds := [Cond = #{type := name, name := Name, min_lev := MinLev} | T]}) ->
    Num = maps:get(num, Opt, 1),
    ExcludeList = maps:get(exclude, Opt, []),
    ?DEBUG("==名字=~w", [Name]),
    Spec = ets:fun2ms(fun(RM = #role_match{name = NameT, lev = Lev})
        when NameT == Name -> RM
%%             andalso Lev >= MinLev -> RM
        end),
    case ets:select(role_match, Spec, Num) of
        {List, _Continue} ->
            case [I || I <- List, not lists:member(I#role_match.id, ExcludeList)] of 
                [] -> search(Opt#{conds := T});
                L -> {ok, Cond, L} 
            end;
        _ ->
            search(Opt#{conds := T})
    end;
search(Opt = #{conds := [Cond = #{type := power, min_lev := MinLev,  max_lev := MaxLev, min_power := MinPower, max_power := MaxPower} | T]}) ->
    Num = maps:get(num, Opt, 1),
    ExcludeList = maps:get(exclude, Opt, []),
    Spec = ets:fun2ms(fun(RM = #role_match{power = Power, lev = Lev})
        when Power >= MinPower
             andalso Power =< MaxPower
             andalso Lev =< MaxLev
             andalso Lev >= MinLev -> RM
        end),
    case ets:select(role_match, Spec, Num) of
        {List, _Continue} ->
            case [I || I <- List, not lists:member(I#role_match.id, ExcludeList)] of
                [] -> search(Opt#{conds := T});
                L -> {ok, Cond, L}
            end;
        _ ->
            search(Opt#{conds := T})
    end;
search(Opt = #{conds := [Cond = #{type := arena_power, min_lev := MinLev, max_lev := MaxLev, min_power := MinPower, max_power := MaxPower} | T]}) ->
    Num = maps:get(num, Opt, 1),
    ExcludeList = maps:get(exclude, Opt, []),
    Spec = ets:fun2ms(fun(RM = #role_match{arena_power = Power, lev = Lev})
        when Power >= MinPower
             andalso Power =< MaxPower
             andalso Lev =< MaxLev
             andalso Lev >= MinLev -> RM
        end),
    case ets:select(role_match, Spec, Num) of
        {List, _Continue} ->
            case [I || I <- List, not lists:member(I#role_match.id, ExcludeList)] of 
                [] -> search(Opt#{conds := T});
                L -> {ok, Cond, L} 
            end;
        _ ->
            search(Opt#{conds := T})
    end;
search(_) -> false.

%% @doc 更新数据信息
-spec update(#role{}) -> ok.
update(#role{lev = Lev, power = Power, max_power = MaxPower, arena_power = ArenaPower, arena_max_power = ArenaMaxPower, name = Name, id = RoleId}) when Lev >= ?role_match_min_lev andalso MaxPower >= ?role_match_min_power ->
    R = #role_match{id = RoleId, name = Name, lev = Lev, power = Power, max_power = MaxPower, arena_power = ArenaPower, arena_max_power = ArenaMaxPower},
    ets:insert(role_match, R);
update(_Role) -> ok.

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
    ets:new(role_match, [set,named_table, public, {keypos, #role_match.id}]),
    load(),
    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% @doc 加载数据
load() ->
    Now = date:unixtime(),
    Time = Now - ?day_s(90),
    case db:get_all("select rid, srv_id, name, lev, power, max_power, arena_power, arena_max_power from role where login_time > ? and lev >= ? and power > ? order by power desc limit 10000", [Time, ?role_match_min_lev, ?role_match_min_power], 60000) of 
        {ok, L} -> do_load(L);
        _ -> skip 
    end.
do_load([]) -> ok;
do_load([[Rid, SrvId, Name, Lev, Power, MaxPower, ArenaPower, ArenaMaxPower] | T]) ->
    R = #role_match{id = {Rid, SrvId}, name = Name, lev = Lev, power = Power, max_power = MaxPower, arena_power = ArenaPower, arena_max_power = ArenaMaxPower},
    ets:insert(role_match, R),
    do_load(T).
