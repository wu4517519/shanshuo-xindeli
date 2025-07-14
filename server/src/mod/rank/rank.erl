%%----------------------------------------------------
%  排行榜处理
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(rank).
-export([
    list/1
    ,idx/2
    ,idx/3
    ,rank/2
    ,rank/3
    ,get_partners_in_rank/2
    ,my_rank/2
    ,check_rank_cond/1
    ,check_rank_cond_endless/1
]).
-include("common.hrl").
-include("rank.hrl").
-include("role.hrl").
-include("partner.hrl").

%% @doc 获取一个榜的数据
-spec list(Type::pos_integer()) -> RankList::list().
list(Type) ->
    #rank{list = L} = rank_mgr:lookup(Type),
    L.

%% @doc 获取指定键值排名
-spec idx(Type :: pos_integer(), tuple()) -> non_neg_integer().
-spec idx(Type :: pos_integer(), tuple(), [#rank_rc{}]) -> non_neg_integer().

idx(Type, Key) ->
    idx(Type, Key, list(Type)).
idx(_Type, _Key, []) -> 0;
idx(_Type, Key, List) ->
    case lists:keyfind(Key, ?rank_rc_key, List) of
        #rank_rc{idx = Idx} -> Idx;
        _ -> 0
    end.

%% @doc 获取指定排名信息
-spec rank(Type :: pos_integer(), Idx :: pos_integer()) -> {ok, #rank_rc{}} | undefined.
-spec rank(Type :: pos_integer(), Idx :: pos_integer(), [#rank_rc{}]) -> {ok, #rank_rc{}} | undefined.

rank(Type, Idx) ->
    rank(Type, Idx, list(Type)).
rank(_Type, _Idx, []) -> undefined;
rank(_Type, Idx, List) ->
    case lists:keyfind(Idx, #rank_rc.idx, List) of
        RankRc = #rank_rc{} -> {ok, RankRc};
        _ -> undefined
    end.

%% @doc 获取排行榜信息
-spec get_partners_in_rank(#role{}, MinVal::non_neg_integer()) -> list().
get_partners_in_rank(#role{partner_bag = #partner_bag{partner_list = List}}, MinVal) ->
    L1 = util:keys_sort([#partner.star, #partner.quality, #partner.power], [P || P <- List, P#partner.power >= MinVal]),
    lists:sublist(L1, 1).

%% @doc 获取榜上信息
-spec my_rank(any(), list()) -> tuple().
my_rank(Rid, List) ->
    case lists:keyfind(Rid, #rank_rc.id, List) of
        false -> {0, 0, 0, 0};
        #rank_rc{idx = Rank, val1 = Val1, val2 = Val2, val3 = Val3} -> {Rank, Val1, Val2, Val3}
    end.

%% @doc 检查查看排行榜是否符合条件
-spec check_rank_cond(#role{}) -> ok | false.
check_rank_cond(#role{lev = Lev}) when Lev >= ?rank_limit_lev ->
    ok;
check_rank_cond(_Role) ->
    notice:alert(?T("30级开启")),
    false.

%% @doc 检查查看无尽前三排行榜是否符合条件
-spec check_rank_cond_endless(#role{}) -> ok | false.
check_rank_cond_endless(#role{lev = Lev}) when Lev >= ?rank_limit_lev ->
    ok;
check_rank_cond_endless(_Role) ->
    false.


