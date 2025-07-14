%%----------------------------------------------------
%% 竞技冠军赛通用接口
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(arena_cluster_champion_lib).
-export([
    role_rank/1
    ,rank_roleid/1
    ,rank_role/1
    ,get_role/1
    ,list_rank/1
    ,list_rank/2
    ,get_ext/2
    ,get_bet/1
    ,get_pk/1
    ,get_log/1
    ,trigger/2

    ,cluster_get_bet/1
]).
-include("common.hrl").
-include("role.hrl").
-include("arena_champion.hrl").
-include("trigger.hrl").
-include("cluster_dynamic_group.hrl").

%% @doc 获取角色排名
-spec role_rank(role_id()) -> Rank::non_neg_integer().
role_rank(RoleId) ->
    try
%%        case cluster_dynamic_group:call_main(?cluster_group_type_normal, ets, lookup_element, [arena_cluster_champion_role, RoleId, #arena_champion_role.rank]) of
        case arena_cluster_champion_mgr:cluster_call(ets, lookup_element, [arena_cluster_champion_role, RoleId, #arena_champion_role.rank]) of
            Rank when is_integer(Rank) -> Rank;
            _ -> 0
        end
%%        ets:lookup_element(arena_champion_role, RoleId, #arena_champion_role.rank)
    catch
        _:_ -> 0
    end.

%% @doc 根据排名获取角色ID
-spec rank_roleid(pos_integer()) -> role_id() | null.
rank_roleid(Rank) ->
%%    case ets:lookup(arena_cluster_champion_rank, Rank) of
%%    case catch cluster_dynamic_group:call_main(?cluster_group_type_normal, ets, lookup, [arena_cluster_champion_rank, Rank]) of
    case catch arena_cluster_champion_mgr:cluster_call(ets, lookup, [arena_cluster_champion_rank, Rank]) of
        [#arena_champion_rank{id = RoleId}] -> RoleId;
        _ -> null 
    end.

%% @doc 根据排名获取角色竞技信息
-spec rank_role(pos_integer()) -> {ok, #arena_champion_role{}} | false.
rank_role(Rank) ->
    case rank_roleid(Rank) of 
        null -> false;
        RoleId -> get_role(RoleId)
    end.

%% @doc 获取指定玩家信息
-spec get_role(role_id()) -> {ok, #arena_champion_role{}} | false.
get_role(RoleId) ->
%%    case ets:lookup(arena_champion_role, RoleId) of
%%    case catch cluster_dynamic_group:call_main(?cluster_group_type_normal, ets, lookup, [arena_cluster_champion_role, RoleId]) of
    case catch arena_cluster_champion_mgr:cluster_call(ets, lookup, [arena_cluster_champion_role, RoleId]) of
        [R] -> {ok, R};
        _ -> false 
    end.

%% @doc 获取指定排行榜信息
-spec list_rank(Num::pos_integer()) -> [#arena_champion_role{}].
list_rank(Num) when Num > 0 ->
    list_rank(1, Num);
list_rank(_Num) ->
    list_rank(1, 100).

%% @doc 获取指定排行榜信息
-spec list_rank(StartRank::pos_integer(), EndRank::pos_integer()) -> [#arena_champion_role{}].
list_rank(StartRank, EndRank) ->
    do_list_rank(StartRank, EndRank, []).
do_list_rank(StartRank, EndRank, L) when StartRank > EndRank ->
    lists:reverse(L);
do_list_rank(StartRank, EndRank, L) ->
    case rank_role(StartRank) of 
        {ok, R} -> do_list_rank(StartRank + 1, EndRank, [R | L]);
        _ -> lists:reverse(L)
    end.

%% @doc 获取额外信息
-spec get_ext(Key::any(), DefVal::any()) -> Val::any().
get_ext(Key, DefVal) ->
%%    case ets:lookup(arena_cluster_champion_ext, Key) of
%%    case catch cluster_dynamic_group:call_main(?cluster_group_type_normal, ets, lookup, [arena_cluster_champion_ext, Key]) of
    case catch arena_cluster_champion_mgr:cluster_call(ets, lookup, [arena_cluster_champion_ext, Key]) of
        [{Key, List = [_ | _]}] -> [arena_champion_lib:ver(I) || I <- List];
        [{Key, Val}] -> Val;
        _ -> DefVal 
    end.

%% @doc 获取角色下注信息
cluster_get_bet(RoleId) ->
%%    case catch cluster_dynamic_group:call_main(?cluster_group_type_normal, ets, lookup, [arena_cluster_champion_bet, RoleId]) of
    case catch arena_cluster_champion_mgr:cluster_call(ets, lookup, [arena_cluster_champion_bet, RoleId]) of
        [Bet = #champion_bet{}|_] ->
            Bet;
        _ ->
            #champion_bet{id = RoleId, bet = arena_cluster_champion_data:get_const(guess_number1)}
    end.
-spec get_bet(role_id()) -> #champion_bet{}.
get_bet(RoleId) ->
    case ets:lookup(arena_cluster_champion_bet, RoleId) of
        [Bet] ->
            Bet;
        _ ->
            DefVal = case get_ext(arena_champion_state, #{}) of
                #{step := ?arena_champion_step_4} -> arena_cluster_champion_data:get_const(guess_number2);
                #{step := ?arena_champion_step_32} -> arena_cluster_champion_data:get_const(guess_number2);
                _ -> arena_cluster_champion_data:get_const(guess_number1)
            end,
            Bet = #champion_bet{id = RoleId, bet = DefVal},
            d_ets_lib:save_ets(arena_cluster_champion_bet, Bet),
            Bet
    end.

%% @doc 获取指定场次竞猜信息
-spec get_pk(pos_integer() | tuple()) -> {ok, #champion_pk{}} | false.
get_pk([]) ->
    false;
get_pk([Id | T]) ->
    case get_pk(Id) of 
        false -> get_pk(T);
        Ret -> Ret 
    end;
get_pk(Id) ->
    case ets:lookup(arena_cluster_champion_pk, Id) of
        [O] -> {ok, do_ver(O)};
        _ -> false 
    end.
do_ver(O = #champion_pk{a_plist = APList, b_plist = BPList}) ->
    Fun = fun(Cache, Acc) ->
        ExtData = maps:get(ext_data, Cache, []),
        [Cache#{ext_data => ExtData}|Acc]
    end,
    NAPList = lists:foldl(Fun, [], APList),
    NBPList = lists:foldl(Fun, [], BPList),
    O#champion_pk{a_plist = NAPList, b_plist = NBPList}.

%% @doc 获取角色日志
-spec get_log(role_id()) -> #champion_role_log{}.
get_log(RoleId) ->
    case ets:lookup(arena_cluster_champion_role_log, RoleId) of
        [O] -> O;
        _ -> #champion_role_log{id = RoleId}
    end.

%% @doc 处理冠军赛任务触发(进入32强)
-spec trigger(#role{}, arena_cluster_champion_32) -> {ok, #role{}}.
%%trigger(Role = #role{id = Id}, arena_cluster_champion_32) ->
%%    Ids = sys_env:get(arena_cluster_champion_32_ids, []),
%%    case lists:member(Id, Ids) of
%%        true ->
%%            NewR = role_trigger:fire([#evt_championships_32{}], Role),
%%            {ok, NewR};
%%        _ ->
%%            {ok, Role}
%%    end;
trigger(Role, _) ->
    {ok, Role}.
