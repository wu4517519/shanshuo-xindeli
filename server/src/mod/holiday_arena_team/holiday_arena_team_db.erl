%%----------------------------------------------------
%% 组队竞技场
%%
%% @author liufenglin/240039421@qq.com
%%----------------------------------------------------
-module(holiday_arena_team_db).
-export([
    get_teammate_info/1
    ,get_main_id/2
    ,get_team_role/1
    ,get_role_list/1
    ,has_team/1
    ,to_holiday_arena_team_role/1
    ,rank_id/1
    ,get_main_srv_list/0
    ,get_team_member_role/1
    ,update_join_list/2
    ,get_join_list/1

    ,get_role_log/1

    ,get_role_rank/1
    ,get_rank_roles/0
    ,get_rank_roles/1
    ,get_rank_roles/2
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday_arena_team.hrl").
-include("avatar.hrl").
-include("arena.hrl").
-include("formation.hrl").

%% @doc 获取队伍成员id
-spec get_teammate_info(role_id()) -> list().
get_teammate_info(RoleId) ->
    case ets:lookup(holiday_arena_role_team, RoleId) of
        [#holiday_arena_team_team{team_role_id = TeamRoleId, is_leader = IsLeader, pos = Pos} | _] ->
            [{RoleId, IsLeader, Pos}, {TeamRoleId, util:if_true(IsLeader == ?true, ?false, ?true), util:if_true(Pos == 1, 2, 1)}];
        _ ->
            [{RoleId, ?true, 1}]
    end.

%% @doc 获取同组的服务器id
-spec get_main_srv_list() -> list().
get_main_srv_list() ->
    case ets:lookup(holiday_arena_team_other, main_list) of
        [{_, L = [_ | _]} | _] -> L;
        _ -> [sys_lib:srv_id()]
    end.

%% @doc 是否存在队伍
-spec has_team(role_id()) -> false | role_id().
has_team(RoleId) ->
    case ets:lookup(holiday_arena_role_team, RoleId) of
        [#holiday_arena_team_team{team_role_id = TeamRoleId} | _] ->
            TeamRoleId;
        _ ->
            false
    end.

%% @doc 刷新已申请列表
-spec update_join_list(role_id(), term()) -> ok.
update_join_list(RoleId, {add, TarRoleId}) ->
    OldL = get_join_list(RoleId),
    NewL = [TarRoleId | lists:delete(TarRoleId, OldL)],
    ets:insert(holiday_arena_team_invite_join, {RoleId, NewL});
update_join_list(RoleId, {del, TarRoleId}) ->
    OldL = get_join_list(RoleId),
    NewL = lists:delete(TarRoleId, OldL),
    ets:insert(holiday_arena_team_invite_join, {RoleId, NewL}).

%% @doc 获取已申请列表
-spec get_join_list(role_id()) -> list().
get_join_list(RoleId) ->
    case ets:lookup(holiday_arena_team_invite_join, RoleId) of
        [{RoleId, L} | _] -> L;
        _ -> []
    end.

%% @doc 获取日志
-spec get_role_log(role_id()) -> #role_holiday_arena_team_log{}.
get_role_log(RoleId) ->
    case ets:lookup(holiday_arena_team_log, RoleId) of
        [Data | _] -> Data;
        _ ->
            case dets:lookup(holiday_arena_team_log, RoleId) of
                [Data | _] ->
                    ets:insert(holiday_arena_team_log, Data),
                    Data;
                _ ->
                    Data = #role_holiday_arena_team_log{},
                    ets:insert(holiday_arena_team_log, Data),
                    Data
            end
    end.

%% @doc 跨服获取参赛人员数据
-spec get_cluster_team_role(role_id()) -> #holiday_arena_team_role{}.
get_cluster_team_role(RoleId = {_, Sid}) ->
    MainId = get_main_id(RoleId, 1),
    case catch cluster_lib:call(MainId, ets, lookup, [holiday_arena_team_role, RoleId]) of
        [Data = #holiday_arena_team_role{}] -> Data;
        _ -> to_holiday_arena_team_role(RoleId)
    end.

%% @doc 获取参赛人员数据
-spec get_team_role(role_id()) -> #holiday_arena_team_role{}.
get_team_role(RoleId = {_, _}) ->
    case ets:lookup(holiday_arena_team_role, RoleId) of
        [Data = #holiday_arena_team_role{}] -> Data;
        _ ->
            get_cluster_team_role(RoleId)
    end;
get_team_role(_) -> false.

%% @doc 获取队员参赛人员数据
-spec get_team_member_role(role_id()) -> false | #holiday_arena_team_role{}.
get_team_member_role(RoleId) ->
    case ets:lookup(holiday_arena_role_team, RoleId) of
        [#holiday_arena_team_team{team_role_id =  TeamRoleId} | _] ->
            get_team_role(TeamRoleId);
        _ ->
            false
    end.

%% @doc 获取排行榜数据
-spec rank_id(pos_integer()) -> null | {ok, role_id()}.
rank_id(Rank) ->
    case ets:lookup(holiday_arena_team_rank, Rank) of
        [#holiday_arena_team_rank{id = Id}] -> {ok, Id};
        _ ->
            null
    end.

%% @doc 获取排行榜数据
-spec get_role_rank(role_id()) -> pos_integer().
get_role_rank(RoleId) ->
    case get_team_role(RoleId) of
        #holiday_arena_team_role{rank = Rank} -> Rank;
        _ -> 0
    end.

%% @doc 获取排行榜数据
-spec get_rank_roles(pos_integer()) -> list().
get_rank_roles(Num) ->
    get_rank_roles(1, Num).
get_rank_roles() ->
    get_rank_roles(1, 100).
get_rank_roles(StartNum, EndNum) when StartNum < 1->
    get_rank_roles(1, EndNum);
get_rank_roles(StartNum, EndNum) ->
    get_rank_roles(StartNum, EndNum, []).
get_rank_roles(StartNum, EndNum, L) when StartNum > EndNum -> L;
get_rank_roles(StartNum, EndNum, L) ->
    case ets:lookup(holiday_arena_team_rank, StartNum) of
        [#holiday_arena_team_rank{id = Id}] ->
            case get_team_role(Id) of
                Data = #holiday_arena_team_role{} ->
                    get_rank_roles(StartNum + 1, EndNum, [to_team_member(Data) | L]);
                _ ->
                    ?ERR("组队竞技场找不到队友段位、积分信息:~w", [Id]),
                    get_rank_roles(StartNum + 1, EndNum,  L)
            end;
        _ ->
            get_rank_roles(StartNum + 1, EndNum, L)
    end.

%% @doc 获取指定角色的排行、积分、段位信息
-spec get_role_list(list() | role_id()) -> list().
get_role_list(Ids) ->
    get_role_list(Ids, []).
get_role_list([], L) -> L;
get_role_list([Id | Ids], L) ->
    case get_team_role(Id) of
        Data = #holiday_arena_team_role{} ->
            get_role_list(Ids, [to_team_member(Data) | L]);
        _ ->
            ?ERR("组队竞技场找不到队友段位、积分信息:~w", [Id]),
            get_role_list(Ids, L)
    end.
to_team_member(#holiday_arena_team_role{id = RoleId, name = Name, face_id = FaceId, team_power = TeamPower, avatar_bid = AvatarBid,lev = Lev,
    face_update_time = FaceUpdateTime, face_file = FaceFile, is_online = IsOnline, rank = Rank, score_lev = ScoreLev, score = Score}) ->
    {IsLeader, Pos} =
    case ets:lookup(holiday_arena_role_team, RoleId) of
        [#holiday_arena_team_team{is_leader =  IsLeaderT, pos = PosT} | _] ->
            {IsLeaderT, PosT};
        _ ->
            {?true, 1}
    end,
    #holiday_arena_team_member{
        id = RoleId
        ,name = Name
        ,face_id = FaceId
        ,power = TeamPower
        ,avatar_bid = AvatarBid
        ,lev = Lev
        ,pos = Pos
        ,rank = Rank
        ,score = Score
        ,score_lev = ScoreLev
        ,face_update_time = FaceUpdateTime
        ,face_file = FaceFile
        ,is_online = IsOnline
        ,is_leader = IsLeader
    }.

%% @doc 获取主服id
-spec get_main_id(role_id(), pos_integer()) -> binary().
get_main_id({_, Sid}, Period) ->
    get_main_id(Sid, Period);
get_main_id(Sid, Period) ->
    case ets:lookup(holiday_arena_team_main_ids, {Sid, Period}) of
        [{_, MainId} | _] -> MainId;
        _ ->
            case catch cluster_lib:call(center, ets, lookup, [c_holiday_arena_team_main_ids, {Sid, Period}]) of
                [{_, MainId}] ->
                    ets:insert(holiday_arena_team_main_ids, {{Sid, Period}, MainId}),
                    MainId;
                _ -> Sid
            end
    end.

%% @doc 转换为参赛结构
-spec to_holiday_arena_team_role(#role{} | role_id() | #role_robot{}) -> #holiday_arena_team_role{}.
to_holiday_arena_team_role(Role = #role{m_avatar = #m_avatar{used = AvatarId}}) ->
    TeamPower = formation:get_sys_formation_power(Role, ?FORMATION_SYS_TYPE_HOLIDAY_ARENA_TEAM),
    {_, FaceFile, FaceUpdateTime} = role_face:face_info(Role),
    #holiday_arena_team_role{
        id = Role#role.id
        ,name = Role#role.name
        ,lev = Role#role.lev
        ,face_id = Role#role.face_id
        ,avatar_bid = AvatarId
        ,power = Role#role.max_power
        ,team_power = TeamPower
        ,face_update_time = FaceUpdateTime
        ,face_file = FaceFile
        ,is_online = ?true
    };
to_holiday_arena_team_role(Role = #role_robot{avatar_bid = AvatarId}) ->
    TeamPower = formation:get_sys_formation_power(Role, ?FORMATION_SYS_TYPE_HOLIDAY_ARENA_TEAM),
    {_, FaceFile, FaceUpdateTime} = role_face:face_info(Role),
    #holiday_arena_team_role{
        id = Role#role_robot.id
        ,name = Role#role_robot.name
        ,lev = Role#role_robot.lev
        ,face_id = Role#role_robot.face_id
        ,avatar_bid = AvatarId
        ,power = Role#role_robot.max_power
        ,team_power = TeamPower
        ,face_update_time = FaceUpdateTime
        ,face_file = FaceFile
        ,is_online = ?false
    };
to_holiday_arena_team_role(Role = #arena_role{}) ->
    #holiday_arena_team_role{
        id = Role#arena_role.id
        ,name = Role#arena_role.name
        ,lev = Role#arena_role.lev
        ,face_id = Role#arena_role.face
        ,avatar_bid = Role#arena_role.avatar_id
        ,power = Role#arena_role.max_power
        ,team_power = Role#arena_role.max_power
        ,face_update_time = Role#arena_role.face_update_time
        ,face_file = Role#arena_role.face_file
        ,is_online = ?false
    };
to_holiday_arena_team_role(RoleId) ->
    case role_robot:get_role(RoleId) of
        {ok, Robot} ->
            to_holiday_arena_team_role(Robot);
        _ ->
            ?ERR("找不到机器人数据：~w", [RoleId]),
            #holiday_arena_team_role{id = RoleId}
    end.
