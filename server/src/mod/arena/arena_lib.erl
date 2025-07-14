%%----------------------------------------------------
% 竞技场对外接口信息
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(arena_lib).
-export([
    role_rank/1
    ,role_score/1
    ,rank_roleid/1
    ,rank_role/1
    ,get_role/1
    ,list_rank/1
    ,list_rank/2
    ,max_rank/0
    ,get_log/1
]).
-include("common.hrl").
-include("role.hrl").
-include("arena.hrl").

%% @doc 获取角色排名
-spec role_rank(role_id()) -> Rank::non_neg_integer().
role_rank(RoleId) ->
    try
        ets:lookup_element(arena_role, RoleId, #arena_role.rank)
    catch
        _:_ -> 0
    end.

%% @doc 获取角色积分
-spec role_score(role_id()) -> Score::pos_integer().
role_score(RoleId)  ->
    try
        ets:lookup_element(arena_role, RoleId, #arena_role.score)
    catch
        _:_ -> arena_data:get_const(init_score)
    end.

%% @doc 根据排名获取角色ID
-spec rank_roleid(pos_integer()) -> role_id() | null.
rank_roleid(Rank) ->
    case ets:lookup(arena_rank, Rank) of 
        [#arena_rank{id = RoleId}] -> RoleId;
        _ -> null 
    end.

%% @doc 根据排名获取角色竞技信息
-spec rank_role(pos_integer()) -> {ok, #arena_role{}} | false.
rank_role(Rank) ->
    case rank_roleid(Rank) of 
        null -> false;
        RoleId -> get_role(RoleId)
    end.

%% @doc 获取指定玩家信息
-spec get_role(role_id()) -> {ok, #arena_role{}} | false.
get_role(RoleId) ->
    case ets:lookup(arena_role, RoleId) of 
        [R] -> {ok, R};
        _ -> false 
    end.

%% @doc 获取指定排行榜信息
-spec list_rank(Num::pos_integer()) -> [#arena_role{}].
list_rank(Num) when Num > 0 ->
    list_rank(1, Num);
list_rank(_Num) ->
    list_rank(1, 100).

%% @doc 获取指定排行榜信息
-spec list_rank(StartRank::pos_integer(), EndRank::pos_integer()) -> [#arena_role{}].
list_rank(StartRank, EndRank) ->
    do_list_rank(StartRank, EndRank, []).
do_list_rank(StartRank, EndRank, L) when StartRank > EndRank ->
    lists:reverse(L);
do_list_rank(StartRank, EndRank, L) ->
    case rank_role(StartRank) of 
        {ok, R} -> do_list_rank(StartRank + 1, EndRank, [R | L]);
        _ -> lists:reverse(L)
    end.

%% @doc 最后排行名次
-spec max_rank() -> non_neg_integer().
max_rank() ->
    ets:info(arena_rank, size).

%% @doc 获取角色日志
-spec get_log(role_id()) -> #arena_role_log{}.
get_log(RoleId) ->
    case ets:lookup(arena_role_log, RoleId) of 
        [Log] -> Log;
        _ -> 
            case dets:lookup(arena_role_log, RoleId) of 
                [Log = #arena_role_log{logs = Logs}] -> 
                    Log#arena_role_log{logs = [log_ver(I) || I <- Logs]};
                [] ->
                    Log = #arena_role_log{id = RoleId},
                    ets:insert(arena_role_log, Log),
                    Log 
            end 
    end.

log_ver({arena_pk_log, Id, Rid, Name, Lev, Sex, Face, AvatarId, Power, Type, Ret, ReplayId, Score, Time}) ->
    FaceUpdateTime = 0,
    FaceFile = <<>>,
    log_ver({arena_pk_log, Id, Rid, Name, Lev, Sex, Face, AvatarId, Power, Type, Ret, ReplayId, Score, Time, FaceUpdateTime, FaceFile});
log_ver(Log = #arena_pk_log{}) ->
    Log.
