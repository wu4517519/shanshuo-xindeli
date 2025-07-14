%%----------------------------------------------------
%% 天梯对外接口
%%
%% @author 
%%----------------------------------------------------
-module(sky_ladder_lib).
-export([
    update_ets/3
    ,delete_ets/2
    ,role_rank/1
    ,rank_roleid/1
    ,rank_role/1
    ,get_role/1
    ,rank_log/1
    ,get_log/1
    ,get_rank/1
    ,list_rank/1
    ,hero_hall/0
    ,get_role_rank_num/0
    ,log_ver/1
]).
-include("common.hrl").
-include("role.hrl").
-include("sky_ladder.hrl").

%% @doc 判断天梯排行真实玩家数量
-spec get_role_rank_num() -> integer().
get_role_rank_num() ->
    RankList = list_rank(256),
    length([ok || #sky_ladder_role{id = {_, Sid}} <- RankList, Sid =/= <<"robot">> andalso Sid =/= <<>>]).

%% @doc  更新ets|dets信息
-spec update_ets(atom(), any(), ets | dets | all) -> ok.
update_ets(Tab, Data, ets) ->
    ets:insert(Tab, Data);
update_ets(Tab, Data, dets) ->
    dets:insert(Tab, Data);
update_ets(Tab, Data, all) ->
    ets:insert(Tab, Data),
    dets:insert(Tab, Data).

%% @doc  更新ets|dets信息
-spec delete_ets(atom(), any()) -> ok.
delete_ets(Tab, Data) ->
    ets:delete(Tab, Data),
    dets:delete(Tab, Data).

%% @doc 获取角色排名
-spec role_rank(role_id()) -> Rank::non_neg_integer().
role_rank(RoleId) ->
    try
        ets:lookup_element(sky_ladder_role, RoleId, #sky_ladder_role.rank)
    catch
        _:_ -> 0
    end.

%% @doc 根据排名获取角色ID
-spec rank_roleid(pos_integer()) -> role_id() | null.
rank_roleid(Rank) ->
    case ets:lookup(sky_ladder_rank, Rank) of
        [#sky_ladder_rank{id = RoleId}] -> RoleId;
        _ -> null
    end.

%% @doc 根据排名获取角色竞技信息
-spec rank_role(pos_integer()) -> {ok, #sky_ladder_role{}} | false.
rank_role(Rank) ->
    case rank_roleid(Rank) of
        null -> false;
        RoleId -> get_role(RoleId)
    end.

%% @doc 获取指定玩家信息
-spec get_role(role_id()) -> {ok, #sky_ladder_role{}} | false.
get_role(RoleId) ->
    case ets:lookup(sky_ladder_role, RoleId) of
        [R] -> {ok, R};
        _ -> false
    end.

%% @doc 根据排名获取角色日志
-spec rank_log(pos_integer()) -> {ok, #sky_ladder_role_log{}} | false.
rank_log(Rank) ->
    case rank_roleid(Rank) of
        null -> false;
        {_, <<"robot">>} -> false;
        RoleId -> get_log(RoleId)
    end.

%% @doc 获取角色日志
-spec get_log(role_id()) -> #sky_ladder_role_log{}.
get_log(RoleId) ->
    case ets:lookup(sky_ladder_role_log, RoleId) of
        [Log] -> Log;
        _ ->
            case dets:lookup(sky_ladder_role_log, RoleId) of
                [Log] ->
                    NewLog = log_ver(Log),
                    ets:insert(sky_ladder_role_log, NewLog),
                    NewLog;
                [] ->
                    Log = #sky_ladder_role_log{id = RoleId},
                    ets:insert(sky_ladder_role_log, Log),
                    dets:insert(sky_ladder_role_log, Log),
                    Log
            end
    end.

log_ver({sky_ladder_role_log, RoleId, Name, Face, Logs}) ->
    FaceUpdateTime = 0,
    FaceFile = <<>>,
    log_ver({sky_ladder_role_log, RoleId, Name, Face, Logs, FaceUpdateTime, FaceFile});
log_ver(Log = #sky_ladder_role_log{logs = Logs}) ->
    Log#sky_ladder_role_log{logs = [log_ver(I) || I <- Logs]};

log_ver({sky_ladder_pk_log, Id, Rid, Name, Lev, Sex, Face, AvatarId, Power, AtkPower, EnemyOldRank, OldRank, Type, Ret, ReplayId, RankType, Rank, Time}) ->
    FaceUpdateTime = 0,
    FaceFile = <<>>,
    log_ver({sky_ladder_pk_log, Id, Rid, Name, Lev, Sex, Face, AvatarId, Power, AtkPower, EnemyOldRank, OldRank, Type, Ret, ReplayId, RankType, Rank, Time, FaceUpdateTime, FaceFile});
log_ver(Log = #sky_ladder_pk_log{}) ->
    Log;

log_ver({sky_ladder_highlight, Id, AtkId, AtkName, AtkFace, AtkRank, DefId, DefName, DefFace, DefRank, Ret, ReplayId, Time}) ->
    AtkFaceUpdateTime = 0,
    AtkFaceFile = <<>>,
    DefFaceUpdateTime = 0,
    DefFaceFile = <<>>,
    log_ver({sky_ladder_highlight, Id, AtkId, AtkName, AtkFace, AtkRank, DefId, DefName, DefFace, DefRank, Ret, ReplayId, Time, AtkFaceUpdateTime, AtkFaceFile, DefFaceUpdateTime, DefFaceFile});
log_ver(Log = #sky_ladder_highlight{}) ->
    Log.

%% @doc 获取排名数据
-spec get_rank(pos_integer()) -> #sky_ladder_rank{}.
get_rank(Rank) ->
    case ets:lookup(sky_ladder_rank, Rank) of
        [SKRank] -> SKRank;
        _ -> #sky_ladder_rank{}
    end.

%% 前三英雄殿数据
-spec hero_hall() -> [#sky_ladder_role{}].
hero_hall() ->
    sky_ladder:list_rank(3).

%% @doc 获取指定排行榜信息
-spec list_rank(Num::pos_integer()) -> [#sky_ladder_role{}].
list_rank(Num) when Num > 0 ->
    list_rank(1, Num);
list_rank(_Num) ->
    list_rank(1, 100).

%% @doc 获取指定排行榜信息
-spec list_rank(StartRank::pos_integer(), EndRank::pos_integer()) -> [#sky_ladder_role{}].
list_rank(StartRank, EndRank) ->
    do_list_rank(StartRank, EndRank, []).
do_list_rank(StartRank, EndRank, L) when StartRank > EndRank ->
    lists:reverse(L);
do_list_rank(StartRank, EndRank, L) ->
    case rank_role(StartRank) of
        {ok, R} -> do_list_rank(StartRank + 1, EndRank, [R | L]);
        _ -> lists:reverse(L)
    end.
