%%----------------------------------------------------
%% 组队竞技场存储模块
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(arena_team_db).
-export([
    update_ets/2
    ,update_ets/3

    ,get_role_team_id/1
    ,get_team_by_id/1
    ,get_team_invite/1
    ,get_team_by_pid/1

    ,get_team_combat_count/1

    ,get_team_msg/1
    ,get_team_log/1
    ,get_team_log_by_role/1

    ,get_team_join/1
    ,update_team_join/3

    ,list_rank/1
    ,list_rank/2
    ,rank_team/1

    ,do_mem_ver/1

    ,search_team/1
]).
-include("common.hrl").
-include("role.hrl").
-include("arena_team.hrl").
-include_lib("stdlib/include/ms_transform.hrl").

%% @doc 获取排行榜
list_rank(Num) when Num > 0 ->
    list_rank(1, Num);
list_rank(_Num) ->
    list_rank(1, 100).

%% @doc 获取指定排行榜信息
-spec list_rank(StartRank::pos_integer(), EndRank::pos_integer()) -> [#c_arena_team{}].
list_rank(StartRank, EndRank) ->
    do_list_rank(StartRank, EndRank, []).
do_list_rank(StartRank, EndRank, L) when StartRank > EndRank ->
    lists:reverse(L);
do_list_rank(StartRank, EndRank, L) ->
    case rank_team(StartRank) of
        {ok, Team} -> do_list_rank(StartRank + 1, EndRank, [Team | L]);
        _ -> lists:reverse(L)
    end.

%% @doc 根据排名获取队伍id
-spec rank_team(pos_integer()) -> role_id() | null.
rank_team(Rank) ->
    case ets:lookup(arena_team_rank, Rank) of
        [Team = #c_arena_team{}] -> {ok, Team};
        _ -> null
    end.

%% @doc 获取玩家的队伍id
-spec get_role_team_id(tuple()) -> integer().
get_role_team_id(RoleId) ->
    case catch ets:lookup(arena_role_team, RoleId) of
        [{_, TeamId} | _] ->
            TeamId;
        _ ->
            {0, <<>>}
    end.

%% @doc 获取玩家的队伍id
-spec search_team(binary()) -> list().
search_team(TeamName) ->
    Fun = ets:fun2ms(fun(Team = #arena_team{team_name = Name})
        when  Name == TeamName
        -> Team end),
    case ets:select(arena_team_list, Fun, 1) of
        {MatchL = [_ | _], _} ->
            MatchL;
        _ ->
            []
    end.

%% @doc 获取队伍数据(角色进程调用小取进程字典，没有的再从主服取)
-spec get_team_by_id(tuple()) -> {false, binary()} | #arena_team{}.
get_team_by_id({0, <<>>}) ->
    {false, ?T("不存在的队伍")};
get_team_by_id(TeamId = {_, Sid}) ->
    case cluster_lib:call(Sid, ets, lookup, [arena_team_list, TeamId]) of
%%    case ets:lookup(arena_team_list, TeamId) of
        [Team = #arena_team{}] ->
            Team;
        _ ->
            {false, ?T("找不到该队伍")}
    end.

%% @doc 获取队伍已挑战次数
-spec get_team_combat_count(tuple()) -> {false, binary()} | #arena_team{}.
get_team_combat_count({0, <<>>}) -> 0;
get_team_combat_count(TeamId = {_, Sid}) ->
    case cluster_lib:call(Sid, ets, lookup, [arena_team_count, TeamId]) of
        [{_, Count}|_] -> Count;
        _ -> 0
    end.

%% @doc 通过pid获取队伍数据(在队伍进程异常退出时使用,其余调用要注意性能)
-spec get_team_by_pid(tuple()) -> {false, binary()} | #arena_team{}.
get_team_by_pid(Pid) ->
    case ets:match_object(arena_team_list, #arena_team{team_pid = Pid, _ = '_'}) of
        [Team = #arena_team{}] -> {ok, Team};
        [] -> {error, arena_team_not_exists};
        _ -> {error, fail}
    end.

%% @doc 获取队伍邀请数据
-spec get_team_invite(tuple()) -> {false, binary()} | #arena_team{}.
get_team_invite(RoleId) ->
    case ets:lookup(arena_team_invite, RoleId) of
        [{_, L} | _] -> L;
        _ ->
            case dets:lookup(arena_team_invite, RoleId) of
                [{_, L} | _] ->
                    update_ets(arena_team_invite,{RoleId, L}, ets),
                    L;
                _ -> []
            end
    end.

%% @doc 获取已申请队伍数据
-spec get_team_join(tuple()) -> list().
get_team_join(RoleId) ->
    case ets:lookup(arena_team_join, RoleId) of
        [{_, L} | _] -> L;
        _ ->
            case dets:lookup(arena_team_join, RoleId) of
                [{_, L} | _] ->
                    update_ets(arena_team_join,{RoleId, L}, ets),
                    L;
                _ -> []
            end
    end.

%% @doc 更新已申请队伍数据
-spec update_team_join(tuple(), tuple(), atom()) -> ok.
update_team_join(RoleId, TeamId, add) ->
    L = get_team_join(RoleId),
    NewL = [TeamId | lists:delete(TeamId, L)],
    update_ets(arena_team_join,{RoleId, NewL}, ets);
update_team_join(RoleId, TeamId, _) ->
    L = get_team_join(RoleId),
    NewL = lists:delete(TeamId, L),
    update_ets(arena_team_join,{RoleId, NewL}, ets).

%% @doc 获取队伍聊天数据
-spec get_team_msg(tuple()) -> {false, binary()} | #arena_team{}.
get_team_msg(#role{m_arena_team = #m_arena_team{team_id = {0, <<>>}}}) -> [];
get_team_msg(#role{m_arena_team = #m_arena_team{team_id = TeamId}}) ->
    get_team_msg(TeamId);
get_team_msg(TeamId) ->
    case ets:lookup(arena_team_msg, TeamId) of
        [{_, L} | _] -> do_msg_ver(L);
        _ ->
            case dets:lookup(arena_team_msg, TeamId) of
                [{_, L} | _] ->
                    update_ets(arena_team_msg, {TeamId, L}, ets),
                    do_msg_ver(L);
                _ -> []
            end
    end.

%% @doc 获取队伍战报
-spec get_team_log(tuple()) -> {false, binary()} | #arena_team{}.
get_team_log(TeamId) ->
    case ets:lookup(arena_team_log, TeamId) of
        [{_, L} | _] -> do_log_ver(L);
        _ ->
            case dets:lookup(arena_team_log, TeamId) of
                [{_, L} | _] ->
                    update_ets(arena_team_log, {TeamId, L}, ets),
                    do_log_ver(L);
                _ -> []
            end
    end.

%% @doc 获取队伍战报
-spec get_team_log_by_role(#role{}) -> {false, binary()} | #arena_team{}.
get_team_log_by_role(#role{id = RoleId}) ->
    TeamId = get_role_team_id(RoleId),
    case ets:lookup(arena_team_log, TeamId) of
        [{_, L} | _] -> do_log_ver(L);
        _ ->
            case dets:lookup(arena_team_log, TeamId) of
                [{_, L} | _] ->
                    update_ets(arena_team_log, {TeamId, L}, ets),
                    do_log_ver(L);
                _ -> []
            end
    end.

do_msg_ver(L) ->
    [{Time, {do_do_msg_ver(RInfo), Channel, Len, Msg, Time1}} || {Time, {RInfo, Channel, Len, Msg, Time1}} <- L].

do_do_msg_ver([{Rid, SrvId, Name, FaceId, Lev, Sex, Career, VipLev, NewIsShowVip, Province, City, Capacity, AvatarUsed, ChatBubbleBid, ExtList, GuildId, GuildName}]) ->
    FaceUpdateTime = 0,
    FaceFile = <<>>,
    do_do_msg_ver([{Rid, SrvId, Name, FaceId, Lev, Sex, Career, VipLev, NewIsShowVip, Province, City, Capacity, AvatarUsed, ChatBubbleBid, ExtList, GuildId, GuildName, FaceUpdateTime, FaceFile}]);
do_do_msg_ver(Data = [{Rid, SrvId, Name, FaceId, Lev, Sex, Career, VipLev, NewIsShowVip, Province, City, Capacity, AvatarUsed, ChatBubbleBid, ExtList, GuildId, GuildName, FaceUpdateTime, FaceFile}]) ->
    Data;
do_do_msg_ver(Data) ->
    ?ERR("聊天存在未知的数据格式:~w", [Data]),
    Data.

do_log_ver(L) ->
    [Log#arena_team_log{a_team_members = do_mem_ver(AM), b_team_members = do_mem_ver(BM)}|| Log = #arena_team_log{a_team_members = AM, b_team_members = BM} <- L].

do_mem_ver(M) when is_list(M) ->
    [do_mem_ver(Data) || Data<- M];
do_mem_ver({arena_team_member, Id, Name, Lev, FaceId, AdvatarBid, Power, Pos, IsHide, TeamPartner, FormationType, HallowsId, SpriteLev, Sprites, Ext}) ->
    FaceUpdateTime = 0,
    FaceFile = <<>>,
    do_mem_ver({arena_team_member, Id, Name, Lev, FaceId, AdvatarBid, Power, Pos, IsHide, TeamPartner, FormationType, HallowsId, SpriteLev, Sprites, Ext, FaceUpdateTime, FaceFile});
do_mem_ver({arena_team_member, Id, Name, Lev, FaceId, AdvatarBid, Power, Pos, IsHide, TeamPartner, FormationType, HallowsId, SpriteLev, Sprites, Ext, FaceUpdateTime, FaceFile}) ->
    BreakGroups = [],
    do_mem_ver({arena_team_member, Id, Name, Lev, FaceId, AdvatarBid, Power, Pos, IsHide, TeamPartner, FormationType, HallowsId, SpriteLev, Sprites, Ext, FaceUpdateTime, FaceFile, BreakGroups});
do_mem_ver(Data = #arena_team_member{}) ->
    Data;
do_mem_ver(Data = []) ->
    Data;
do_mem_ver(Data) ->
    ?ERR("队伍成员存在未知的数据格式:~w", [Data]),
    Data.

%% @doc 更新ets/dets信息
-spec update_ets(atom(), tuple()) -> ok.
update_ets(Tab, Data) ->
    update_ets(Tab, Data, all).
update_ets(Tab, Data, reset_all) ->
    ets:delete_all_objects(Tab),
    dets:delete_all_objects(Tab),
    update_ets(Tab, Data, ets),
    update_ets(Tab, Data, dets);
update_ets(Tab, Data, reset_ets) ->
    ets:delete_all_objects(Tab),
    update_ets(Tab, Data, ets);
update_ets(Tab, _Data, clear) ->
    ets:delete_all_objects(Tab),
    dets:delete_all_objects(Tab);
update_ets(Tab, Data, del) ->
    ets:delete(Tab, Data),
    dets:delete(Tab, Data);
update_ets(Tab, Data, del_ets) ->
    ets:delete(Tab, Data);
update_ets(Tab, Data, del_dets) ->
    dets:delete(Tab, Data);
update_ets(Tab, Data, del_object_ets) ->
    ets:delete_object(Tab, Data);
update_ets(Tab, Data, del_object) ->
    ets:delete_object(Tab, Data),
    dets:delete_object(Tab, Data);
update_ets(Tab, Data, all) ->
    update_ets(Tab, Data, ets),
    update_ets(Tab, Data, dets);
update_ets(Tab, Data, ets) ->
    ets:insert(Tab, Data);
update_ets(Tab, Data, dets) ->
    dets:insert(Tab, Data).
