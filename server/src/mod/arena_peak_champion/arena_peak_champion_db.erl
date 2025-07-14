%%----------------------------------------------------
%% 巅峰冠军赛数据处理
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(arena_peak_champion_db).
-export([
    get_ext/2
    ,get_role/1
    ,get_pk/1
    ,get_bet/1
    ,get_log/1
    ,rank_role/1
    ,list_rank/1
    ,list_rank/2
    ,list_rank2/1
    ,list_rank3/2
    ,cluster_list_rank/2
    ,cluster_list_rank/3
    ,role_rank/1
    ,cluster_role_rank_info/2
    ,get_role_rank_info/1
    ,cluster_get_bet/2
]).
-include("common.hrl").
-include("role.hrl").
-include("arena_peak_champion.hrl").
-include("arena_champion.hrl").

%% @doc 获取额外信息
-spec get_ext(Key::any(), DefVal::any()) -> Val::any().
get_ext(Key, DefVal) ->
    case ets:lookup(arena_peak_champion_ext, Key) of
        [{Key, Val}] -> Val;
        _ -> DefVal
    end.

%% @doc 获取指定玩家信息
-spec get_role(role_id()) -> {ok, #arena_peak_champion_role{}} | false.
get_role(RoleId) ->
    case ets:lookup(arena_peak_champion_role, RoleId) of
        [R] -> {ok, R};
        _ -> false
    end.

%% @doc 获取指定场次竞猜信息
-spec get_pk(pos_integer() | tuple()) -> {ok, #peak_champion_pk{}} | false.
get_pk([]) ->
    false;
get_pk([Id | T]) ->
    case get_pk(Id) of
        false -> get_pk(T);
        Ret -> Ret
    end;
get_pk(Id) ->
    case ets:lookup(arena_peak_champion_pk, Id) of
        [O] -> {ok, O};
        _ -> false
    end.

%% @doc 获取角色下注信息
-spec get_bet(role_id()) -> #champion_bet{}.
get_bet(RoleId) ->
    case ets:lookup(arena_peak_champion_bet, RoleId) of
        [Bet] ->
            Bet;
        _ ->
            DefVal = case get_ext(arena_champion_state, #{}) of
                         #{step := ?arena_peak_champion_step_256} -> arena_peak_champion_data:get_constant(guess_number2);
                         #{step := ?arena_peak_champion_step_64} -> arena_peak_champion_data:get_constant(guess_number2);
                         #{step := ?arena_peak_champion_step_8} -> arena_peak_champion_data:get_constant(guess_number2);
                         _ -> arena_peak_champion_data:get_constant(guess_number1)
                     end,
            Bet = #champion_bet{id = RoleId, bet = DefVal},
            d_ets_lib:save_ets(arena_peak_champion_bet, Bet),
            Bet
    end.
cluster_get_bet(Sid, RoleId) ->
    case catch cluster_lib:call(Sid, arena_peak_champion_db, get_bet, [RoleId]) of
        Bet = #champion_bet{} -> Bet;
        _ -> #champion_bet{id = RoleId, bet = arena_peak_champion_data:get_constant(guess_number1)}
    end.

%% @doc 获取角色日志
-spec get_log(role_id()) -> #champion_role_log{}.
get_log(RoleId) ->
    case ets:lookup(arena_peak_champion_role_log, RoleId) of
        [O] -> O;
        _ -> #champion_role_log{id = RoleId}
    end.

%% @doc 获取角色排名
-spec role_rank(role_id()) -> Rank::non_neg_integer().
role_rank(RoleId) ->
    try
        case ets:lookup_element(arena_peak_champion_role, RoleId, #arena_peak_champion_role.rank) of
            Rank when is_integer(Rank) -> Rank;
            _ -> 0
        end
    catch
        _:_ -> 0
    end.
cluster_role_rank_info(Sid, RoleId) ->
    case catch cluster_lib:call(Sid, arena_peak_champion_db, get_role_rank_info, [RoleId]) of
        {Rank, Score, Power, Group256, Group64} -> {Rank, Score, Power, Group256, Group64};
        _ -> {0, 0, 0, 0, 0}
    end.
get_role_rank_info(RoleId) ->
    try
        case ets:lookup(arena_peak_champion_role, RoleId) of
            [#arena_peak_champion_role{rank = Rank, group256 = Group256, group64 = Group64, score = Score, power = Power}|_] ->
                {Rank, Score, Power, Group256, Group64};
            _ -> {0, 0, 0, 0, 0}
        end
    catch
        _:_ -> {0, 0, 0, 0, 0}
    end.

%% @doc 根据排名获取角色竞技信息
-spec rank_role(pos_integer()) -> {ok, #arena_peak_champion_role{}} | false.
rank_role(Rank) ->
    case rank_roleid(Rank) of
        null -> false;
        RoleId -> get_role(RoleId)
    end.

%% @doc 根据排名获取角色ID
-spec rank_roleid(pos_integer()) -> role_id() | null.
rank_roleid(Rank) ->
    case ets:lookup(arena_peak_champion_rank, Rank) of
        [#arena_champion_rank{id = RoleId}] -> RoleId;
        _ -> null
    end.

%% @doc 获取指定排行榜信息
-spec list_rank(Num::pos_integer()) -> [#arena_peak_champion_role{}].
list_rank(Num) when Num > 0 ->
    list_rank(1, Num);
list_rank(_Num) ->
    list_rank(1, 100).
list_rank2(Num) when Num > 0 ->
    L = list_rank(1, Num),
    [#arena_peak_rank{rank = Rank, id = Id, name = Name, lev = Lev, face_id = FaceId, face_update_time = FaceUpdateTime, face_file = FaceFile, avatar_bid = AvatarBid, score = Score, power = Power, sex = Sex}
        || #arena_peak_champion_role{rank = Rank, id = Id, name = Name, lev = Lev, face_id = FaceId, face_update_time = FaceUpdateTime, face_file = FaceFile, avatar_bid = AvatarBid, score = Score, power = Power, sex = Sex} <- L];
list_rank2(_Num) ->
    L = list_rank(1, 100),
    [#arena_peak_rank{rank = Rank, id = Id, name = Name, lev = Lev, face_id = FaceId, face_update_time = FaceUpdateTime, face_file = FaceFile, avatar_bid = AvatarBid, score = Score, power = Power, sex = Sex}
        || #arena_peak_champion_role{rank = Rank, id = Id, name = Name, lev = Lev, face_id = FaceId, face_update_time = FaceUpdateTime, face_file = FaceFile, avatar_bid = AvatarBid, score = Score, power = Power, sex = Sex} <- L].
list_rank3(Start, Num) ->
    L = list_rank(Start, Num),
    [#arena_peak_rank{rank = Rank, id = Id, name = Name, lev = Lev, face_id = FaceId, face_update_time = FaceUpdateTime, face_file = FaceFile, avatar_bid = AvatarBid, score = Score, power = Power, sex = Sex}
        || #arena_peak_champion_role{rank = Rank, id = Id, name = Name, lev = Lev, face_id = FaceId, face_update_time = FaceUpdateTime, face_file = FaceFile, avatar_bid = AvatarBid, score = Score, power = Power, sex = Sex} <- L].
cluster_list_rank(Sid, Num) when Num > 0 ->
    case catch cluster_lib:call(Sid, arena_peak_champion_db, list_rank2, [Num]) of
        L when is_list(L) -> L;
        _ -> []
    end;
cluster_list_rank(_Sid, _) ->
    [].
cluster_list_rank(Sid, Start, End) ->
    case catch cluster_lib:call(Sid, arena_peak_champion_db, list_rank3, [Start, End]) of
        L when is_list(L) -> L;
        _ -> []
    end.

%% @doc 获取指定排行榜信息
-spec list_rank(StartRank::pos_integer(), EndRank::pos_integer()) -> [#arena_peak_champion_role{}].
list_rank(StartRank, EndRank) ->
    do_list_rank(StartRank, EndRank, []).
do_list_rank(StartRank, EndRank, L) when StartRank > EndRank ->
    lists:reverse(L);
do_list_rank(StartRank, EndRank, L) ->
    case rank_role(StartRank) of
        {ok, R} -> do_list_rank(StartRank + 1, EndRank, [R | L]);
        _ -> lists:reverse(L)
    end.