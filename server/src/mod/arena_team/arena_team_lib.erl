%%----------------------------------------------------
%% 组队竞技场
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(arena_team_lib).
-export([
    push_team_list/1
    ,creat_team/2
    ,join_team/2
    ,init/0
    ,team_info/1
    ,team_all_info/1
    ,team_join_info/1
    ,team_join_apply/2
    ,team_invite/2
    ,team_invite_info/1
    ,team_invite_apply/3
    ,team_invite_clear/1

    ,join_team_list/2

    ,team_update_info/2
    ,team_rename/2
    ,team_change_leader/2

    ,search_team_by_name/2
    ,team_quit/1

    ,get_count_award/2

    ,rank_list/3
    ,apply_rank_list/3

    ,team_recommend_role/2
    ,team_recommend_list/1

    ,team_out_role/2

    ,is_leader/1

    ,to_team_member/1

    ,push_team_msg/1

    ,to_cli_rank/2

    ,gm_add_count/2
]).
-include("common.hrl").
-include("role.hrl").
-include("arena_team.hrl").
-include("formation.hrl").
-include("partner.hrl").
-include("role_match.hrl").
-include("avatar.hrl").
-include("sprite.hrl").
-include("gain.hrl").
-include("say.hrl").
-include("trigger.hrl").
-include("combat.hrl").
-include("guild_skill.hrl").

gm_add_count(#role{m_arena_team = #m_arena_team{team_id = TeamId}}, Count) ->
    case arena_team_db:get_team_by_id(TeamId) of
        #arena_team{team_pid = Pid} ->
            Pid ! {gm_set_count, Count};
        _ -> skip
    end,
    ok.

%% @doc 初始化
init() ->
    #m_arena_team{}.

%% @doc 请求队伍列表
-spec push_team_list(#role{}) -> ok.
push_team_list(Role = #role{id = Id}) ->
    List = arena_team_lobby_mgr:get_team_list(Role),
%%    put(arena_team_list, List),
    JoinList = arena_team_db:get_team_join(Id),
    sys_conn:pack_send(27200, {List, JoinList}).

%% @doc 请求是否队长
-spec is_leader(#role{}) -> ok.
is_leader(#role{id = RoleId, m_arena_team = #m_arena_team{team_id = TeamId}}) ->
    case arena_team_db:get_team_by_id(TeamId) of
        #arena_team{leader_id = RoleId} -> ?true;
        _ -> ?false
    end.

%% @doc 请求队伍推送队伍聊天列表
-spec push_team_msg(#role{}) -> ok.
push_team_msg(#role{id = RoleId, m_arena_team = #m_arena_team{team_id = TeamId}}) ->
    case arena_team_db:get_team_by_id(TeamId) of
        #arena_team{team_members = Members} ->
            case lists:keyfind(RoleId, #arena_team_member.id, Members) of
                #arena_team_member{ext = Ext} ->
                    JoinTime = list_util:keyfind(?arena_team_ext_date_2, Ext, 0),
                    SayHistory = arena_team_db:get_team_msg(TeamId),
                    case [{RInfo, Channel, Len, Msg, Time} || {Time, {RInfo, Channel, Len, Msg, _}} <- SayHistory, Time >= JoinTime] of
                        L = [_ | _] -> role:pack_send(12766, {?say_channel_team, L});
                        _ -> skip
                    end;
                _ -> skip
            end;
        _ -> skip
    end.

%% @doc 创建队伍
-spec creat_team(#role{}, tuple()) -> ok.
creat_team(Role = #role{m_arena_team = MTeam}, {Name, LimitLev, LimitPower, IsCheck}) ->
    case arena_team_condition:check_creat(Role, Name) of
        true ->
            Team = to_team(Role, {Name, LimitLev, LimitPower, IsCheck}),
            case  arena_team_lobby_mgr:call({creat, Team}) of
                {ok, _TeamPid, TeamId} ->
                    log:save(join, {Role, ?LS("功能玩法"), ?LS("组队竞技场创建队伍")}),
                    NewRole = role_trigger:fire([#evt_arena_team_season_found_team{}], Role),
                    {ok, NewRole#role{m_arena_team = MTeam#m_arena_team{team_id = TeamId}}};
                {false, Msg} ->
                    {false, Msg};
                _ ->
                    {false, ?T("创建队伍失败")}
            end;
        {false, Msg} ->
            {false, Msg}
    end.

%% @doc 申请加入队伍
join_team(#role{m_arena_team = #m_arena_team{team_id = TeamId}}, _) when TeamId =/= {0, <<>>} ->
    {false, ?T("您已经在队伍中")};
join_team(Role, TeamId) ->
    case arena_team_condition:check_can_join(Role, TeamId) of
        {false, Msg} ->
            {false, Msg};
        {true, TeamPid} ->
            log:save(join, {Role, ?LS("功能玩法"), ?LS("组队竞技场申请入队")}),
            TeamRole = to_team_member(Role),
            TeamPid ! {join, TeamRole, get('@conn_pid')},
            ok
    end.

%% @doc 一键申请加入队伍
join_team_list(#role{m_arena_team = #m_arena_team{team_id = TeamId}}, _) when TeamId =/= {0, <<>>} ->
    {false, ?T("您已经在队伍中")};
join_team_list(Role, TeamIds) ->
    TeamRole = to_team_member(Role),
    log:save(join, {Role, ?LS("功能玩法"), ?LS("组队竞技场申请入队")}),
    case join_team_list(Role, TeamRole, TeamIds, []) of
        {join, L} -> {ok, L};
        {_, []} ->
            notice:alert(?T("当前无可申请的队伍")),
            {ok, []};
        {_, L} ->
            notice:alert(?T("入队申请已提交，请耐心等待审核")),
            {ok, L}
    end.
join_team_list(_Role, _TeamRole, [], L) -> {ok, L};
join_team_list(Role, TeamRole, [TeamId | TeamIds], L) ->
    case arena_team_condition:check_can_join(Role, TeamId) of
        {false, _Msg} ->
            join_team_list(Role, TeamRole, TeamIds, L);
        {true, TeamPid} ->
            case ?CALL(TeamPid, {join, TeamRole}) of
                join ->
                    {join, [TeamId | L]};
                {false, Msg} ->
                    case Msg == ?T("您已经在队伍中") of
                        true ->
                            {join, L};
                        _ ->
                            join_team_list(Role, TeamRole, TeamIds, [TeamId | L])
                    end;
                _ ->
                    join_team_list(Role, TeamRole, TeamIds, [TeamId | L])
            end
    end.

%% @doc 入队申请审批
-spec team_join_apply(#role{}, tuple()) -> ok.
team_join_apply(#role{m_arena_team = #m_arena_team{team_id = {0, <<>>}}}, _) ->
    {false, ?T("当前没有队伍")};
team_join_apply(#role{id = RoleId, m_arena_team = #m_arena_team{team_id = TeamId}}, {TarRoleId, Type}) ->
    case arena_team_db:get_team_by_id(TeamId) of
        #arena_team{team_pid = TeamPid, leader_id = RoleId} ->
            TeamPid ! {team_join_apply, TarRoleId, Type, get('@conn_pid')},
            arena_team_db:update_team_join(TarRoleId, TeamId, del),
            ok;
        _ ->
            {false, ?T("只有队长才能审核")}
    end.

%% @doc 请求自己队伍申请列表
-spec team_join_info(#role{}) -> ok.
team_join_info(#role{m_arena_team = #m_arena_team{team_id = {0, <<>>}}}) -> [];
team_join_info(#role{m_arena_team = #m_arena_team{team_id = TeamId}}) ->
    case arena_team_db:get_team_by_id(TeamId) of
        #arena_team{join_list = JoinList} ->
            {NewJoinList, _} = list_util:split(50, JoinList),
            NewJoinList;
        _ -> []
    end.

%% @doc 邀请指定玩家入队
-spec team_invite(#role{}, tuple()) -> ok.
team_invite(#role{m_arena_team = #m_arena_team{team_id = {0, <<>>}}}, _) ->
    {false, ?T("当前没有队伍")};
team_invite(#role{id = RoleId, m_arena_team = #m_arena_team{team_id = TeamId}}, TarRoleId) ->
    TarTeamId = arena_team_db:get_role_team_id(TarRoleId),
    MaxNum = ?arena_team_max_num,
    case arena_team_db:get_team_by_id(TeamId) of
        _ when TarTeamId =/= {0, <<>>} ->
            {false, ?T("对方已有队伍")};
        #arena_team{join_num = JoinNum} when JoinNum >= MaxNum ->
            {false, ?T("队伍已满人")};
        #arena_team{leader_id = RoleId} ->
            arena_team_lobby_mgr:info({team_invite, TeamId, TarRoleId}),
            ok;
        _ ->
            {false, ?T("只有队长才能审核")}
    end.

%% @doc 邀请指定玩家入队
-spec rank_list(#role{}, pos_integer(), pos_integer()) -> [].
rank_list(#role{m_arena_team = #m_arena_team{team_id = TeamId}}, StartRank, EndRank) ->
    {_, _, _, StateName} = sys_env:get(arena_team_state, {0, 0, 0, idle}),
    case StateName == idle orelse StateName == combat_end of
        true ->
            L = sys_env:get(arena_team_old_rank, []),
            PushL = [{TemaName, TeamPower, TeamScore, TeamRank, arena_team_db:do_mem_ver(TeamMember)} || {TemaName, TeamPower, TeamScore, TeamRank, TeamMember} <- L],
            sys_conn:pack_send(27223, {0, 0, PushL}),
            ok;
        _ ->
            {AScore, ARank, L} = util:get(arena_team_rank_list, {?arena_base_score, 0, []}),
            case role_misc:check_cd(27223, 3000) of
                false when L =/= [] ->
                    sys_conn:pack_send(27223, {AScore, ARank, L});
                _ ->
                    case arena_team_mgr:cluster_cast_main(?MODULE, apply_rank_list, [{TeamId, get('@conn_pid')}, 1, 100]) of
                        ok -> ok;
                        true -> ok;
                        _Info ->
                            ?ERR("跨服请求数据失败:~w", [_Info]),
                            sys_conn:pack_send(27223, {0, 0, []})
                    end
            end
    end.
apply_rank_list({TeamId, ConnPid}, StartRank, EndRank) ->
    RankList = arena_team_db:list_rank(StartRank, EndRank),
    L = to_cli_rank(RankList, []),
    #c_arena_team{rank = ARank, score = AScore} = arena_team_mgr:get_info(TeamId),
    sys_conn:pack_send(ConnPid, 27223, {AScore, ARank, L}),
    put(arena_team_rank_list, {AScore, ARank, L}),
    ok.

%% @doc 领取次数奖励
-spec to_cli_rank(pos_integer(), pos_integer()) -> list().
to_cli_rank([], L) -> L;
to_cli_rank([#c_arena_team{id = TeamId, rank = Rank, score = Score} | Other], L) ->
    case arena_team_db:get_team_by_id(TeamId) of
        #arena_team{team_name = Name, team_power = Power, team_members = Members} ->
            to_cli_rank(Other, [{Name, Power, Score, Rank, Members} | L]);
        _ ->
            to_cli_rank(Other, [{<<>>, 0, Score, Rank, []} | L])
    end.

%% @doc 领取次数奖励
-spec get_count_award(#role{}, pos_integer()) -> ok.
get_count_award(Role = #role{m_arena_team = #m_arena_team{award_list = AwardList}}, AwardId) ->
    case lists:keyfind(AwardId, 1, AwardList) of
        {AwardId, ?arena_team_award_state_award} ->
            Award = arena_team_data:get_count_award(AwardId),
            Gain = format:val_to_gain(Award, arena_team_count_award),
            case role_gain:do_notice(Role, Gain) of
                {ok, NRole = #role{m_arena_team = MArenaTeam}} ->
                    log:log_gain(Gain, Role, NRole, ?LS("组队竞技场领取次数奖励"), util:fbin("id:~w", [AwardId])),
                    NewAwardList = lists:keystore(AwardId, 1, AwardList, {AwardId, ?arena_team_award_state_finish}),
                    NewMArenaTeam = MArenaTeam#m_arena_team{award_list = NewAwardList},
                    {ok, NRole#role{m_arena_team = NewMArenaTeam}};
                {false, #gain{msg = Msg}} ->
                    {false, Msg}
            end;
        {_, ?arena_team_award_state_finish} ->
            {false, ?T("奖励已领取")};
        {_, ?arena_team_award_state_none} ->
            {false, ?T("未达到领取条件")};
        _ ->
            {false, ?T("参数错误")}
    end.

%% @doc 获取邀请列表
-spec team_invite_info(#role{}) -> ok.
team_invite_info(#role{m_arena_team = #m_arena_team{team_id = TeamId}}) when TeamId =/= {0, <<>>} ->
    [];
team_invite_info(#role{id = RoleId}) ->
    TeamIds = arena_team_db:get_team_invite(RoleId),
    Fun = fun(Id, Acc) ->
        case arena_team_db:get_team_by_id(Id) of
            Team = #arena_team{} ->
                [Team | Acc];
            _ ->
                Acc
        end
    end,
    lists:reverse(lists:foldl(Fun, [], TeamIds)).

%% @doc 回应邀请入队信息
-spec team_invite_apply(#role{}, tuple(), pos_integer()) -> ok.
team_invite_apply(#role{m_arena_team = #m_arena_team{team_id = TeamId}}, _, _) when TeamId =/= {0, <<>>} ->
    {false, ?T("当前已加入队伍")};
team_invite_apply(Role, TeamId, ?true) ->
    case arena_team_condition:check_can_join(Role, TeamId) of
        {false, Msg} ->
            {false, Msg};
        {true, TeamPid} ->
            log:save(join, {Role, ?LS("功能玩法"), ?LS("组队竞技场同意邀请入队")}),
            TeamRole = to_team_member(Role),
            TeamPid ! {apply_join, TeamRole, get('@conn_pid')},
            ok;
        _ ->
            {false, ?T("该队伍不存在")}
    end;
team_invite_apply(#role{id = RoleId}, TeamId, _) ->
    arena_team_lobby_mgr:info({del_team_invite, RoleId, TeamId}),
    {ok, <<>>}.

%% @doc 回应邀请入队信息
-spec team_invite_clear(#role{}) -> ok.
team_invite_clear(#role{id = Id}) ->
    arena_team_db:update_ets(arena_team_invite, Id, del).

%% @doc 退队
-spec team_quit(#role{}) -> ok.
team_quit(#role{m_arena_team = #m_arena_team{team_id = {0, <<>>}}}) ->
    {false, ?T("当前没有队伍")};
team_quit(Role = #role{id = RoleId, name = Name, m_arena_team = #m_arena_team{team_id = TeamId}}) ->
    case arena_team_condition:check_can_quit(Role, TeamId) of
        {true, TeamPid} ->
            TeamPid ! {team_quit, TeamId, RoleId, Name, get('@conn_pid')},
            ok;
        {false, Msg} ->
            {false, Msg}
    end.

%% @doc 踢出玩家
-spec team_out_role(#role{}, role_id()) -> ok.
team_out_role(#role{m_arena_team = #m_arena_team{team_id = {0, <<>>}}}, _TarRoleId) ->
    {false, ?T("当前没有队伍")};
team_out_role(#role{id = RoleId, m_arena_team = #m_arena_team{team_id = TeamId}}, TarRoleId) ->
    {_, _, _, StateName} = sys_env:get(arena_team_state, {0, 0, 0, idle}),
    case arena_team_db:get_team_by_id(TeamId) of
        #arena_team{leader_id = RoleId, is_sign = ?true} when StateName == open_combat ->
            {false, ?T("开战阶段时已报名的队伍不能踢人")};
        #arena_team{team_pid = TeamPid, leader_id = RoleId, team_members = Members} ->
            case lists:keyfind(TarRoleId, #arena_team_member.id, Members) of
                #arena_team_member{name = Name} ->
                    TeamPid ! {team_out_role, TarRoleId, Name, get('@conn_pid')},
                    ok;
                _ ->
                    {false, ?T("对方不在队伍中")}
            end;
        #arena_team{} ->
            {false, ?T("只有队长才能踢人")};
        _ ->
            {false, ?T("网络繁忙")}
    end.

%% @doc 移交队长
-spec team_change_leader(#role{}, role_id()) -> ok.
team_change_leader(#role{m_arena_team = #m_arena_team{team_id = {0, <<>>}}}, _TarRoleId) ->
    {false, ?T("当前没有队伍")};
team_change_leader(#role{id = RoleId, m_arena_team = #m_arena_team{team_id = TeamId}}, TarRoleId) ->
    case arena_team_db:get_team_by_id(TeamId) of
        #arena_team{team_pid = TeamPid, leader_id = RoleId, team_members = Members} when is_pid(TeamPid) ->
            case lists:keyfind(TarRoleId, #arena_team_member.id, Members) of
                #arena_team_member{} ->
                    TeamPid ! {team_change_leader, TarRoleId},
                    ok;
                _ ->
                    {false, ?T("对方不在队伍中")}
            end;
        #arena_team{} ->
            {false, ?T("只有队长才能操作")};
        _ ->
            {false, ?T("网络繁忙")}
    end.

to_state_int(open_team) -> 1;
to_state_int(open_combat) -> 2;
to_state_int(finish_award) -> 4;
to_state_int(combat_end) -> 3;
to_state_int(_) -> 0.

%% @doc 请求自己队伍简易信息
-spec team_info(#role{}) -> ok.
team_info(#role{m_arena_team = #m_arena_team{team_id = {0, <<>>}, combat_count = DoCount, award_list = AwardList}}) ->
    {_Period, Ts, TimeOut, StateName} = sys_env:get(arena_team_state, {0, 0, 0, idle}),
    State = to_state_int(StateName),
    sys_conn:pack_send(27220, {{0, <<>>}, <<>>, 0, 0, [], State, max(1, (Ts+TimeOut - date:unixtime(ms)) div 1000), 0, 0, DoCount, 0, AwardList, 0});
team_info(#role{m_arena_team = #m_arena_team{team_id = TeamId, combat_count = DoCount, award_list = AwardList}}) ->
    {_Period, Ts, TimeOut, StateName} = sys_env:get(arena_team_state, {0, 0, 0, idle}),
    State = to_state_int(StateName),
    case arena_team_db:get_team_by_id(TeamId) of
        #arena_team{team_name = TeamName, team_power = TeamPower, team_members = TeamMembers, add_time = AddTime, count = Count, is_sign = IsSign} ->
            #c_arena_team{rank = ARank, score = AScore} = arena_team_mgr:cluster_get_info(TeamId),
            CliTeamMembers = set_is_online(TeamMembers, []),
            sys_conn:pack_send(27220, {TeamId, TeamName, TeamPower, AScore, CliTeamMembers, State, max(1, (Ts+TimeOut - date:unixtime(ms)) div 1000), ARank, Count, DoCount, AddTime, AwardList, IsSign});
        _ ->
            sys_conn:pack_send(27220, {{0, <<>>}, <<>>, 0, 0, [], State, max(1, (Ts+TimeOut - date:unixtime(ms)) div 1000), 0, 0, DoCount, 0, AwardList, 0})
    end.
%% 角色是否在线
set_is_online([], L) -> L;
set_is_online([TeamMember = #arena_team_member{id = Id, ext = Ext} | TeamMembers], L) ->
    IsOnline = case role_query:pid(by_id, Id) of
        {ok, Pid} when is_pid(Pid) -> ?true;
        _ -> ?false
    end,
    NewExt = lists:keystore(?arena_team_ext_date_6, 1, Ext, {?arena_team_ext_date_6, IsOnline}),
    set_is_online(TeamMembers, [TeamMember#arena_team_member{ext = NewExt} | L]).

%% @doc 请求自己队伍详细信息
-spec team_all_info(#role{}) -> ok.
team_all_info(#role{m_arena_team = #m_arena_team{team_id = {0, <<>>}}}) ->
    sys_conn:pack_send(27221, {{0, <<>>}, {0, <<>>}, <<>>, 0, 0, 0, 0, [], 0});
team_all_info(#role{m_arena_team = #m_arena_team{team_id = TeamId}}) ->
    case arena_team_db:get_team_by_id(TeamId) of
        #arena_team{team_name = TeamName, is_sign = IsSign, team_is_check = IsCheck, team_power = TeamPower, leader_id = LeaderId, team_members = TeamMembers, team_limit_power = LimitPower, team_limit_lev = LimitLev} ->
            sys_conn:pack_send(27221, {TeamId, LeaderId, TeamName, TeamPower, LimitPower, LimitLev, IsCheck, TeamMembers, IsSign});
        _ ->
            sys_conn:pack_send(27221, {{0, <<>>}, {0, <<>>}, <<>>, 0, 0, 0, 0, [], 0})
    end.

%% @doc 修改队伍信息
-spec team_update_info(#role{}, tuple()) -> ok.
team_update_info(#role{m_arena_team = #m_arena_team{team_id = {0, <<>>}}}, _) ->
    {false, ?T("当前没有队伍")};
team_update_info(#role{id = RoleId, m_arena_team = #m_arena_team{team_id = TeamId}}, {LimitLev, LimitPower, IsCheck}) ->
    case arena_team_db:get_team_by_id(TeamId) of
        #arena_team{leader_id = RoleId, team_limit_lev = LimitLev, team_limit_power = LimitPower, team_is_check = IsCheck} ->
            ok;
        #arena_team{team_pid = TeamPid, leader_id = RoleId} when is_pid(TeamPid) ->
            TeamPid ! {team_update_info, {LimitLev, LimitPower, IsCheck}},
            ok;
        #arena_team{} ->
            {false, ?T("队长才能修改队伍信息")};
        _ ->
            {false, ?T("网络繁忙")}
    end.

%% @doc 修改队伍名
-spec team_rename(#role{}, tuple()) -> ok.
team_rename(#role{m_arena_team = #m_arena_team{team_id = {0, <<>>}}}, _) ->
    {false, ?T("当前没有队伍")};
team_rename(#role{id = RoleId, m_arena_team = #m_arena_team{team_id = TeamId}}, Name) ->
    case arena_team_db:get_team_by_id(TeamId) of
        #arena_team{leader_id = RoleId, team_name = Name} -> {ok, ?T("已修改")};
        #arena_team{team_pid = TeamPid, leader_id = RoleId} ->
            NLen = string_util:string_width(Name),
            case keyword:check(name, Name) of
                false ->
                    {false, ?T("名字不合法")};
                _ when NLen =< 2 orelse NLen > 12 ->
                    {false, ?T("名字长度不对")};
                true ->
                    TeamPid ! {team_rename, Name, get('@conn_pid')},
                    ok
            end;
        #arena_team{} ->
            {false, ?T("队长才能修改队伍名")};
        _ ->
            {false, ?T("网络繁忙")}
    end.

%% @doc 搜索队伍
-spec search_team_by_name(#role{}, binary()) -> ok.
search_team_by_name(Role, TeamName) ->
    case role_misc:check_cd(rpc_27210, 2000) of
        true ->
            case arena_team_condition:check_arena_team_state(Role, search) of
                true ->
                    arena_team_db:search_team(TeamName);
                {false, Msg} ->
                    {false, Msg}
            end;
        _ ->
            {false, ?T("操作过于频繁")}
    end.

%% @doc 搜索指定玩家
-spec team_recommend_role(#role{}, binary()) -> ok.
team_recommend_role(#role{}, Name) ->
    OpenLev = ?arena_team_open_lev,
    case role_match:search(#{conds => [#{type => name, name => Name, min_lev => OpenLev}]}) of
        {ok, _, L} ->
            [to_team_member(Id) || #role_match{id = Id} <- L];
        _ ->
            []
    end.

%% @doc 获取推荐玩家
-spec team_recommend_list(#role{}) -> ok.
team_recommend_list(#role{id = RoleId, power = Power}) ->
    OldList = util:get(arena_team_recommend_list, []),
    case role_misc:check_cd(rpc_27210, 1000) of
        false -> OldList;
        _ ->
            OpenLev = ?arena_team_open_lev,
            ExcludeIds = [Id || {Id, _} <- ets:tab2list(arena_role_team)],
            L1 =
                case role_match:search(#{num => 30, exclude => [RoleId | ExcludeIds], conds => [#{type => power, min_lev => OpenLev,  max_lev => 1000, min_power => Power * 1.2, max_power => 99999999}]}) of
                    {ok, _, T1} -> T1;
                    _ -> []
                end,
            L2 =
                case role_match:search(#{num => 30, exclude => [RoleId | ExcludeIds], conds => [#{type => power, min_lev => OpenLev,  max_lev => 1000, min_power => Power * 0.8, max_power => Power * 1.2}]}) of
                    {ok, _, T2} -> T2;
                    _ -> []
                end,
            L3 =
                case role_match:search(#{num => 30, exclude => [RoleId | ExcludeIds], conds => [#{type => power, min_lev => OpenLev,  max_lev => 1000, min_power => 0, max_power => Power * 0.8}]}) of
                    {ok, _, T3} -> T3;
                    _ -> []
                end,
            N1 = 5,
            {S1, _} = list_util:split(N1, L1),
            N2 = 10 + N1 - length(S1),
            {S2, _} = list_util:split(N2, L2),
            N3 = 5 + N2 - length(S2),
            {S3, _} = list_util:split(N3, L3),
            S = S1 ++ S2 ++ S3,
            List = [to_team_member(Id) || #role_match{id = Id} <- S],
            put(arena_team_recommend_list, List),
            List
    end.

%% 格式转换
% 生成队伍格式
to_team(Role, {Name, LimitLev, LimitPower, IsCheck}) ->
    TeamMember = #arena_team_member{power = Power, ext = Ext} = to_team_member(Role),
    NewExt1 = lists:keystore(?arena_team_ext_date_1, 1, Ext, {?arena_team_ext_date_1, ?true}),
    NewExt = lists:keystore(?arena_team_ext_date_2, 1, NewExt1, {?arena_team_ext_date_2, date:unixtime()}),
    #arena_team{
        creat_id = Role#role.id
        ,leader_id = Role#role.id
        ,leader_name = Role#role.name

        ,team_name = Name
        ,team_limit_power = LimitPower
        ,team_limit_lev = LimitLev
        ,team_is_check = IsCheck
        ,team_power = Power
        ,team_match_power = Power
        ,team_members = [TeamMember#arena_team_member{pos = 1, is_hide = ?true, ext = NewExt}]

        ,join_num = 1
        ,count = arena_team_data:get_const(initial_number)
    }.
% 生成队伍成员格式
to_team_member(Role = #role{m_avatar = #m_avatar{used = AvatarBid}, m_guild_skill = #m_guild_skill{break_groups = BreakGroups}}) ->
    #formation_sys{type = FormationType, pos_info = PosInfo, hallows_id = HallowsId} = formation:get_sys_formation(Role, ?FORMATION_SYS_TYPE_ARENA_TEAM),
    TeamPartners = to_team_partner(Role, PosInfo),
    Power = lists:sum([PowerT || #arena_team_partner{power = PowerT} <- TeamPartners]),
    {SpriteLev, Sprites} = sprite_tree:get_sprite_lev(Role, ?FORMATION_SYS_TYPE_ARENA_TEAM),
    {HallowsId, _, _, HallowsLookId, _, _, _} =  hallows_lib:get_hallows_info2(Role, HallowsId),
    {_, FaceFile, FaceUpdateTime} = role_face:face_info(Role),
    #arena_team_member{
        id = Role#role.id
        ,name = Role#role.name
        ,lev = Role#role.lev
        ,face_id = util:if_true(holiday_return_new:is_return(Role#role.id) =:= ?true, Role#role.face_id * 10000, Role#role.face_id)
        ,power = Power
        ,team_partner = TeamPartners
        ,avatar_bid = AvatarBid
        ,formation_type = FormationType
        ,hallows_id = HallowsId
        ,sprite_lev = SpriteLev
        ,sprites = Sprites
        ,ext = [{?arena_team_ext_date_5, HallowsLookId}]
        ,face_update_time = FaceUpdateTime       %% 自定义头像更新时间
        ,face_file = FaceFile           %% 自定义头像
        ,break_groups = BreakGroups
    };
to_team_member(Role = #role_robot{avatar_bid = AvatarBid, face_update_time = FaceUpdateTime, face_file = FaceFile, m_guild_skill = #m_guild_skill{break_groups = BreakGroups}}) ->
    #formation_sys{pos_info = PosInfo, hallows_id = HallowsId} = formation:get_sys_formation(Role, ?FORMATION_SYS_TYPE_ARENA_TEAM),
    TeamPartners = to_team_partner(Role, PosInfo),
    Power = lists:sum([PowerT || #arena_team_partner{power = PowerT} <- TeamPartners]),
    {_, _, _, HallowsLookId, _, _, _} =  hallows_lib:get_hallows_info2(Role, HallowsId),
    #arena_team_member{
        id = Role#role_robot.id
        ,name = Role#role_robot.name
        ,lev = Role#role_robot.lev
        ,face_id = util:if_true(holiday_return_new:is_return(Role#role_robot.id) =:= ?true, Role#role_robot.face_id * 10000, Role#role_robot.face_id)
        ,power = Power
        ,team_partner = TeamPartners
        ,avatar_bid = AvatarBid
        ,ext = [{?arena_team_ext_date_5, HallowsLookId}]
        ,face_update_time = FaceUpdateTime       %% 自定义头像更新时间
        ,face_file = FaceFile           %% 自定义头像
        ,break_groups = BreakGroups
    };
to_team_member(Id) ->
    case role_robot:get_role(Id) of
        {ok, RoleRobot} ->
            to_team_member(RoleRobot);
        _ ->
            ?ERR("找不到机器人数据:~w", [Id]),
            #arena_team_member{}
    end.
% 生成队伍成员伙伴格式
to_team_partner(#role{partner_bag = #partner_bag{partner_list = PartnerList}}, PartnerId) ->
    to_team_partner(PartnerList, PartnerId);
to_team_partner(#role_robot{partners = PartnerList}, PartnerId) ->
    to_team_partner(PartnerList, PartnerId);
to_team_partner(PartnerList, PartnerIds) when is_list(PartnerIds) ->
    [begin
         #partner{bid = Bid, use_skin = SkinId, lev = Lev, break_lev = BreakLev, star = Star, power = Power, resonate_lev = ResonateLev} = lists:keyfind(Id, #partner.id, PartnerList),
         #arena_team_partner{id = Id, pos = Pos, bid = Bid, lev = Lev,  break_lev = BreakLev, star = Star, power = Power, skin_id = SkinId, ext = [{?FIGHT_OBJECT_EXTRA_RESNATE_LEV, ResonateLev}]}
     end || #formation_pos{id = Id, pos = Pos} <- PartnerIds].