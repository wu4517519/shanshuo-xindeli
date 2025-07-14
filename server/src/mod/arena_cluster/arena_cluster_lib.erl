%%----------------------------------------------------
% 竞技场对外接口信息
%% @author
%%----------------------------------------------------
-module(arena_cluster_lib).
-export([
    role_rank/1
    ,role_score/1
    ,rank_roleid/1
    ,rank_role/1
    ,get_log/1
    ,get_role/1
    ,hero_hall/0
    ,list_rank/1
    ,list_rank/2
    ,cluster_get_role/1
    ,cluster_get_log/1
    ,cluster_hero_hall/0
    ,cluster_list_rank/1
    ,cluster_role_rank/1
    ,cluster_role_score/1
    ,push_log/2
    ,push_log_info/3
    ,rank_role_to_cli/1
    ,log_ver/1
]).
-include("common.hrl").
-include("role.hrl").
-include("arena_cluster.hrl").

%% @doc 获取角色排名
-spec role_rank(role_id()) -> Rank::non_neg_integer().
role_rank(RoleId) ->
    try
        ets:lookup_element(arena_cluster_role, RoleId, #arena_cluster_role.rank)
    catch
        _:_ -> 0
    end.

%% @doc 获取角色积分
-spec role_score(role_id()) -> Score::pos_integer().
role_score(RoleId)  ->
    try
        ets:lookup_element(arena_cluster_role, RoleId, #arena_cluster_role.score)
    catch
        _:_ -> arena_cluster_data:get_const(init_score)
    end.

%% @doc 根据排名获取角色ID
-spec rank_roleid(pos_integer()) -> role_id() | null.
rank_roleid(Rank) ->
    case ets:lookup(arena_cluster_rank, Rank) of
        [#arena_cluster_rank{id = RoleId}] -> RoleId;
        _ -> null 
    end.

%% @doc 根据排名获取角色竞技信息
-spec rank_role(pos_integer()) -> {ok, #arena_cluster_role{}} | false.
rank_role(Rank) ->
    case rank_roleid(Rank) of 
        null -> false;
        RoleId -> get_role(RoleId)
    end.

%% @doc 获取角色日志
-spec get_log(role_id()) -> #role_arena_cluster_log{}.
get_log(RoleId) ->
    case ets:lookup(role_arena_cluster_log, RoleId) of
        [Log] -> Log;
        _ ->
            case dets:lookup(role_arena_cluster_log, RoleId) of
                [Log = #role_arena_cluster_log{list = List}] ->
                    NewLog = Log#role_arena_cluster_log{list = [log_ver(I) || I <- List]},
                    ets:insert(role_arena_cluster_log, NewLog),
                    NewLog;
                [] ->
                    Log = #role_arena_cluster_log{id = RoleId},
                    ets:insert(role_arena_cluster_log, Log),
                    Log
            end
    end.

log_ver({arena_cluster_log, Id, AtkId, AtkName, AtkFace, AtkLev, AtkRank, AtkScore, DefId, DefName, DefFace, DefLev, DefRank, DefScore, Ret, WinCount, LoseCount, CombatType, ReplayList, Time}) ->
    AtkFaceUpdateTime = 0,
    AtkFaceFile = <<>>,
    DefFaceUpdateTime = 0,
    DefFaceFile = <<>>,
    log_ver({arena_cluster_log, Id, AtkId, AtkName, AtkFace, AtkLev, AtkRank, AtkScore, DefId, DefName, DefFace, DefLev, DefRank, DefScore, Ret, WinCount, LoseCount, CombatType, ReplayList, Time, AtkFaceUpdateTime, AtkFaceFile, DefFaceUpdateTime, DefFaceFile});
log_ver(Log = #arena_cluster_log{}) ->
    Log.

%% @doc 获取指定玩家信息
-spec get_role(role_id()) -> {ok, #arena_cluster_role{}} | false.
get_role(RoleId) ->
    case ets:lookup(arena_cluster_role, RoleId) of
        [R] -> {ok, R};
        _ -> false 
    end.

%% 前三英雄殿数据
-spec hero_hall() -> [#arena_cluster_role{}].
hero_hall() ->
    arena_cluster_lib:list_rank(3).

%% @doc 获取指定排行榜信息
-spec list_rank(Num::pos_integer()) -> [#arena_cluster_role{}].
list_rank(Num) when Num > 0 ->
    list_rank(1, Num);
list_rank(_Num) ->
    list_rank(1, 100).

%% @doc 获取指定排行榜信息
-spec list_rank(StartRank::pos_integer(), EndRank::pos_integer()) -> [#arena_cluster_role{}].
list_rank(StartRank, EndRank) ->
    do_list_rank(StartRank, EndRank, []).
do_list_rank(StartRank, EndRank, L) when StartRank > EndRank ->
    lists:reverse(L);
do_list_rank(StartRank, EndRank, L) ->
    case rank_role(StartRank) of 
        {ok, R} -> do_list_rank(StartRank + 1, EndRank, [R | L]);
        _ -> lists:reverse(L)
    end.

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%% 以下为同名跨服调用接口 %%%%%%%%%%%%%%%%%%%%%%%%%%%
%% @doc 跨服获取英雄榜
-spec cluster_hero_hall() -> [#arena_cluster_role{}].
cluster_hero_hall() ->
    HistoryHall = sys_env:get(arena_cluster_hero_hall, []),
    case arena_cluster_mgr:is_open() orelse HistoryHall =:= [] of
        true ->
            case arena_cluster_mgr:send_call(arena_cluster_lib, hero_hall, []) of
                {false, Msg} ->
                    ?ERR("跨服竞技场获取英雄榜出错[~ts]", [Msg]),
                    [];
                L when is_list(L)-> L;
                _ -> []
            end;
        _ ->
            HistoryHall
    end.

%% @doc 跨服获取排行榜
-spec cluster_get_role(role_id()) -> [#arena_cluster_role{}].
cluster_get_role(RoleId) ->
    case arena_cluster_mgr:send_call(arena_cluster_lib, get_role, [RoleId]) of
        {false, Msg} ->
            ?ERR("跨服竞技场获取角色数据出错[~ts]", [Msg]),
            false;
        {ok, R}-> {ok, R};
        _ -> false
    end.

%% @doc 跨服获取排行榜
-spec cluster_list_rank(Num::pos_integer()) -> [#arena_cluster_role{}].
cluster_list_rank(Num) ->
    case arena_cluster_mgr:send_call(arena_cluster_lib, list_rank, [Num]) of
        {false, Msg} ->
            ?ERR("跨服竞技场获取排行榜出错[~ts]", [Msg]),
            [];
        L when is_list(L)-> L;
        _ -> []
    end.

%% @doc 跨服获取排名
-spec cluster_role_rank(role_id()) -> Rank::non_neg_integer().
cluster_role_rank(RoleId) ->
    case arena_cluster_mgr:send_call(arena_cluster_lib, role_rank, [RoleId]) of
        {false, Msg} ->
            ?INFO("跨服竞技场获取[~w]排名出错[~ts]", [RoleId, Msg]),
            0;
        Rank when is_integer(Rank) ->
            Rank;
        _ ->
            0
    end.

%% @doc 跨服获取排名
-spec cluster_role_score(role_id()) -> Rank::non_neg_integer().
cluster_role_score(RoleId) ->
    case arena_cluster_mgr:send_call(arena_cluster_lib, role_score, [RoleId]) of
        {false, Msg} ->
            ?INFO("跨服竞技场获取[~w]积分出错[~ts]", [RoleId, Msg]),
            arena_cluster_data:get_const(init_score);
        Score when is_integer(Score) ->
            Score;
        _ ->
            arena_cluster_data:get_const(init_score)
    end.

%% @doc 跨服获取日志
-spec cluster_get_log(role_id() | pos_integer()) -> #role_arena_cluster_log{}.
cluster_get_log(RoleId) ->
    case arena_cluster_mgr:send_call(arena_cluster_lib, get_log, [RoleId]) of
        {false, Msg} ->
            ?ERR("跨服竞技场获取[~w]日志出错[~ts]", [RoleId, Msg]),
            #role_arena_cluster_log{};
        L = #role_arena_cluster_log{} ->
            L;
        _ ->
            #role_arena_cluster_log{}
    end.

%% 推送日志
-spec push_log(#role{}, pos_integer()) -> ok.
push_log(#role{id = RoleId}, 1) ->
    #role_arena_cluster_log{list = L} = get_log(RoleId),
    sys_conn:pack_send(25616, {1, L}),
    ok;
push_log(#role{}, _) ->
    #role_arena_cluster_log{list = L} = cluster_get_log(0),
    sys_conn:pack_send(25616, {2, L}),
    ok.

%% @doc 获取日志详情
-spec push_log_info(#role{}, pos_integer(), pos_integer()) -> ok.
push_log_info(#role{id = Id}, Type, LogId) ->
    #role_arena_cluster_log{list = L} = case Type of
            1 -> get_log(Id);
            _ -> cluster_get_log(0)
        end,
    PushL =
        case lists:keyfind(LogId, #arena_cluster_log.id, L) of
            #arena_cluster_log{replay_list = Replays} ->
                [{Round, ReplayLog,[arena_elite_ver:do_partner_hurt_ver(T) || T <- list_util:keyfind(1, Ext, [])], list_util:keyfind(2, Ext, 0), list_util:keyfind(3, Ext, []), list_util:keyfind(4, Ext, 0), list_util:keyfind(5, Ext, [])} || {Round, ReplayLog = #arena_cluster_replay{ext = Ext}} <- Replays];
            _ -> []
        end,
    sys_conn:pack_send(25617, {Type, LogId, PushL}).

rank_role_to_cli(L) ->
    [do_rank_role_to_cli(I) || I <- L].
do_rank_role_to_cli(R = #arena_cluster_role{ext = Ext}) ->
    {FaceUpdateTime, FaceFile} = list_util:keyfind(?arena_cluster_role_ext_face, Ext, {0, <<>>}),
    {R, FaceUpdateTime, FaceFile}.
