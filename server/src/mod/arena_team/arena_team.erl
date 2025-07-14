%%----------------------------------------------------
%% 组队竞技场队伍管理进程
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(arena_team).
-behaviour(gen_server).
-export([call_apply/1, apply/1]).
-export([info/1, cast/1, call/1, start_link/1, cast/3]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-export([
    gm_add_count/0
]).
-include("common.hrl").
-include("arena_team.hrl").
-include("formation.hrl").
-include("role.hrl").
-include("partner.hrl").
-include("sprite.hrl").
-include("cluster_dynamic_group.hrl").
-include("combat.hrl").
-include("guild_skill.hrl").

%% 补足次数脚本
gm_add_count() ->
    L =ets:tab2list(arena_team_pid),
    [Pid ! gm_set_count_2020_04_04||{_, Pid} <- L].

%% @doc 同步操作处理
call_apply({M, F, A}) ->
    call({apply, M, F, A}).

%% @doc 异步操作处理
apply({M, F, A}) ->
    info({apply, M, F, A}).

%% @doc IFNO信息请求
info(Info) -> ?MODULE ! Info.

%% @doc CAST信息请求
cast(by_id, TeamId, Info) ->
    case arena_team_db:get_team_by_id(TeamId) of
        #arena_team{team_pid = Pid} when is_pid(Pid) ->
            Pid ! Info;
        _ -> ok
    end.
cast(Info) -> gen_server:cast(?MODULE, Info).

%% @doc CALL同步调用
call(Info) ->
    ?CALL(?MODULE, Info).

start_link(Team = #arena_team{id = {Tid,TSrvId}}) ->
    LocalName = list_to_atom(lists:concat(["arena_team_", Tid, "_", bitstring_to_list(TSrvId)])),
    gen_server:start_link({local, LocalName}, ?MODULE, [Team], []).

init([Team = #arena_team{team_name = TName, id = Tid,  team_members = TeamMembers}]) ->
    ?INFO("[~w] 队伍[~ts]正在启动...", [?MODULE, TName]),
    process_flag(trap_exit, true),
    [arena_team_member:add(RoleId, Tid) || #arena_team_member{id = RoleId} <- TeamMembers],
    NewTeam = Team#arena_team{team_pid = self()},
    arena_team_db:update_ets(arena_team_list, NewTeam),
    ets:insert(arena_team_pid, {Tid, self()}),
    ?INFO("[~w] 队伍[~ts]启动完成", [?MODULE, TName]),
    {ok, NewTeam}.

handle_call(Request, From, State) ->
    case catch do_handle_call(Request, From, State) of
        {reply, Reply, NewState} ->
            {reply, Reply, NewState};
        _Reason ->
            ?ERR("消息处理错误, 消息:~w, ~w", [Request, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理[~w]出现异常，需马上上线查看处理"), [Request]), _Reason),
            {reply, {false, ?T("执行出错")}, State}
    end.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(Info, State) ->
    case catch do_handle_info(Info, State) of
        {noreply, NewState} ->
            {noreply, NewState};
        {stop, Resean, NState} ->
            {stop, Resean, NState};
        _Reason ->
            ?ERR("消息处理错误, 消息:~w, ~w", [Info, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理[~w]出现异常，需马上上线查看处理"), [Info]), _Reason),
            {noreply, State}
    end.

terminate(_Reason, _State = #arena_team{id = TeamId, team_name = TeamName}) ->
    arena_team_lobby_mgr:info({team_quit, TeamId, TeamName}),
    ?INFO("队伍~ts关闭完成", [TeamName]),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% 执行同步方法
do_handle_call({apply, M, F, A}, _From, State) ->
    case util:exec_fun(M, F, [State | A]) of
        {ok, Reply, NewState} ->
            {reply, Reply, NewState};
        _Reason ->
            ?ERR("执行方法~w时，返回错误的格式~w", [{M, F}, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理[~w:~w]出现异常，需马上上线查看处理"), [M,F]), _Reason),
            {reply, {false, ?T("执行错误")}, State}
    end;

do_handle_call({join, TeamRoleT = #arena_team_member{id = RoleId, ext = Ext}}, _From, State = #arena_team{
    team_is_check = IsCheck, join_list = JoinList, leader_id = LeaderId, id = TeamId}) ->
    NewExt1 = lists:keystore(?arena_team_ext_date_1, 1, Ext, {?arena_team_ext_date_1, ?false}),
    NewExt = lists:keystore(?arena_team_ext_date_2, 1, NewExt1, {?arena_team_ext_date_2, date:unixtime()}),
    TeamRole = TeamRoleT#arena_team_member{ext = NewExt},
    case arena_team_condition:check_can_join(TeamRole, State) of
        true when IsCheck == ?false ->
            case do_join(TeamRole, State, join) of
                {ok, NewState} ->
                    role_lib:cast(by_id, LeaderId, {arena_team_member, point, []}),
                    {reply, join, NewState};
                {false, Msg} ->
                    {reply, {false, Msg}, State}
            end;
        true ->
            {NewJoinList, DelList} = list_util:split(50, [TeamRole | lists:keydelete(RoleId, #arena_team_member.id, JoinList)]),
            NewState = State#arena_team{join_list = NewJoinList},
            arena_team_db:update_ets(arena_team_list, NewState),

            %% 新的申请推送给队长
            role_lib:cast(by_id, LeaderId, {arena_team_member, apply_handle, [new_join_req]}),
            arena_team_db:update_team_join(RoleId, TeamId, add),
            [arena_team_db:update_team_join(IdTemp, TeamId, del) || #arena_team_member{id = IdTemp} <- DelList],
            role_lib:cast(by_id, LeaderId, {arena_team_member, point, []}),
            {reply, ok, NewState};
        {false, Msg} ->
            {reply, {false, Msg}, State}
    end;

do_handle_call(_Request, _From, State) ->
    {reply, ok, State}.

%% 执行异步方法
do_handle_info({stop, normal}, State) ->
    {stop, normal, State};

do_handle_info({apply, M, F, A}, State) ->
    case util:exec_fun(M, F, [State | A]) of
        {ok, NewState} ->
            {noreply, NewState};
        _Reason ->
            ?ERR("执行方法~w时，返回错误的格式~w", [{M, F}, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理[~w:~w]出现异常，需马上上线查看处理"), [M,F]), _Reason),
            {noreply, State}
    end;

%% 申请入队
do_handle_info({join, TeamRoleT = #arena_team_member{id = RoleId, ext = Ext}, ConnPid}, State = #arena_team{
    team_is_check = IsCheck, join_list = JoinList, leader_id = LeaderId, id = TeamId = {Tid, TSid}}) ->
    NewExt1 = lists:keystore(?arena_team_ext_date_1, 1, Ext, {?arena_team_ext_date_1, ?false}),
    NewExt = lists:keystore(?arena_team_ext_date_2, 1, NewExt1, {?arena_team_ext_date_2, date:unixtime()}),
    TeamRole = TeamRoleT#arena_team_member{ext = NewExt},
    case arena_team_condition:check_can_join(TeamRole, State) of
        true when IsCheck == ?false ->
            case do_join(TeamRole, State, join) of
                {ok, NewState} ->
                    sys_conn:pack_send(ConnPid, 27202, {?true, ?T("已加入队伍"), Tid, TSid}),
                    role_lib:cast(by_id, LeaderId, {arena_team_member, point, []}),
                    {noreply, NewState};
                {false, Msg} ->
                    sys_conn:pack_send(ConnPid, 27202, {?false, Msg, Tid, TSid}),
                    {noreply, State}
            end;
        true ->
            {NewJoinList, DelList} = list_util:split(50, [TeamRole | lists:keydelete(RoleId, #arena_team_member.id, JoinList)]),
            NewState = State#arena_team{join_list = NewJoinList},
            arena_team_db:update_ets(arena_team_list, NewState),

            %% 新的申请推送给队长
            role_lib:cast(by_id, LeaderId, {arena_team_member, apply_handle, [new_join_req]}),
            sys_conn:pack_send(ConnPid, 27202, {?true, ?T("入队申请已提交，请耐心等待审核"), Tid, TSid}),
            arena_team_db:update_team_join(RoleId, TeamId, add),
            [arena_team_db:update_team_join(IdTemp, TeamId, del) || #arena_team_member{id = IdTemp} <- DelList],
            role_lib:cast(by_id, LeaderId, {arena_team_member, point, []}),
            {noreply, NewState};
        {false, Msg} ->
            sys_conn:pack_send(ConnPid, 27202, {?false, Msg, Tid, TSid}),
            {noreply, State}
    end;
%% 同意邀请入队
do_handle_info({apply_join, TeamRoleT = #arena_team_member{ext = Ext}, ConnPid}, State = #arena_team{leader_id = LeaderId}) ->
    case arena_team_condition:check_can_join(TeamRoleT, State) of
        true ->
            NewExt1 = lists:keystore(?arena_team_ext_date_1, 1, Ext, {?arena_team_ext_date_1, ?false}),
            NewExt = lists:keystore(?arena_team_ext_date_2, 1, NewExt1, {?arena_team_ext_date_2, date:unixtime()}),
            TeamRole = TeamRoleT#arena_team_member{ext = NewExt},
            case do_join(TeamRole, State, apply_join) of
                {ok, NewState} ->
                    sys_conn:pack_send(ConnPid, 27207, {?true, ?T("已加入队伍")}),
                    role_lib:cast(by_id, LeaderId, {arena_team_member, point, []}),
                    {noreply, NewState};
                {false, Msg} ->
                    sys_conn:pack_send(ConnPid, 27207, {?false, Msg}),
                    {noreply, State}
            end;
        {false, Msg} ->
            sys_conn:pack_send(ConnPid, 27207, {?false, Msg}),
            {noreply, State}
    end;

%% 入队申请审批
do_handle_info({team_join_apply, TarRoleId = {Rid, Sid}, Type, ConnPid}, State = #arena_team{leader_id = LeaderId, join_list = JoinList}) ->
    case lists:keytake(TarRoleId, #arena_team_member.id, JoinList) of
        {value, TeamRoleT = #arena_team_member{ext = Ext}, Other} when Type == ?true ->
            NewExt1 = lists:keystore(?arena_team_ext_date_1, 1, Ext, {?arena_team_ext_date_1, ?false}),
            NewExt = lists:keystore(?arena_team_ext_date_2, 1, NewExt1, {?arena_team_ext_date_2, date:unixtime()}),
            TeamRole = TeamRoleT#arena_team_member{ext = NewExt},
            case do_join(TeamRole, State, team_join_apply) of
                {ok, NewState} ->
                    sys_conn:pack_send(ConnPid, 27204, {?true, <<>>, Rid, Sid}),
                    role_lib:cast(by_id, LeaderId, {arena_team_member, point, []}),
                    {noreply, NewState};
                {false, Msg} ->
                    NewJoinList = lists:keydelete(TarRoleId, #arena_team_member.id, JoinList),
                    NewState = State#arena_team{join_list = NewJoinList},
                    sys_conn:pack_send(ConnPid, 27204, {?false, Msg, Rid, Sid}),
                    arena_team_db:update_ets(arena_team_list, NewState),
                    role_lib:cast(by_id, LeaderId, {arena_team_member, point, []}),
                    {noreply, NewState}
            end;
        {value, _TeamRole, Other} ->
            NewState = State#arena_team{join_list = Other},
            arena_team_db:update_ets(arena_team_list, NewState),
            role_lib:cast(by_id, LeaderId, {arena_team_member, point, []}),
            sys_conn:pack_send(ConnPid, 27204, {?true, <<>>, Rid, Sid}),
            {noreply, NewState};
        _ ->
            {noreply, State}
    end;

%% 退出队伍
do_handle_info({team_quit, TeamId, RoleId, Name, ConnPid}, State = #arena_team{id = TeamId, team_match_power = MaxPower, is_sign = IsSign, team_name = TeamName, leader_id = LeaderId, team_members = Members}) ->
    {_, _, _, StateName} = sys_env:get(arena_team_state, {0, 0, 0, idle}),
    NewMembers = lists:keydelete(RoleId, #arena_team_member.id, Members),
    if
        StateName == open_combat andalso IsSign == ?true ->
            sys_conn:pack_send(ConnPid, 27211, {?false, ?T("报名参赛状态的队伍不可进行人员变动")}),
            {noreply, State};
        NewMembers == [] -> %% 成员为[]，解散队伍处理
            arena_team_lobby_mgr:info({team_quit, TeamId, TeamName}),
            arena_team_member:del(RoleId),
            role_lib:cast(by_id, RoleId, {arena_team_member, apply_handle, [team_quit]}),
            {stop, normal, State};
        RoleId == LeaderId -> %% 队长退出，队长转移为战力最高?
            IsHide = case [?true || #arena_team_member{is_hide = ?true} <- NewMembers] of
                         [] -> ?true;
                         _ -> ?false
                     end,
            [TeamRole = #arena_team_member{id = NewLeaderId, is_hide = IsHide2, name = NewLeaderName, ext = Ext} | Other] = lists:keysort(#arena_team_member.power, NewMembers),
            NewTeamRole = TeamRole#arena_team_member{is_hide = max(IsHide, IsHide2), ext = lists:keystore(?arena_team_ext_date_1, 1, Ext, {?arena_team_ext_date_1, ?true})},
            NewMembers2 = [NewTeamRole | Other],

            TeamPower = lists:sum([Power || #arena_team_member{power = Power} <- NewMembers]),
            NewMaxPower = max(MaxPower, TeamPower),

            NewState = State#arena_team{is_sign = ?false,  team_power = TeamPower, team_match_power = NewMaxPower, leader_id = NewLeaderId, leader_name = NewLeaderName, team_members = NewMembers2, join_num = length(NewMembers2)},
            arena_team_db:update_ets(arena_team_list, NewState),
            arena_team_member:del(RoleId),
            [role_lib:cast(by_id, TId, {arena_team_member, apply_handle, [new_member]}) || #arena_team_member{id = TId} <- NewMembers2],
            role_lib:cast(by_id, RoleId, {arena_team_member, apply_handle, [team_quit]}),

            case IsSign == ?true of
                true ->
                    arena_team_mgr:cluster_cast_main(arena_team_mgr, info, [{team_no_sign, TeamId}]);
                _ -> skip
            end,

            Data = {[], 512, 0, util:fbin("~ts退出队伍", [Name]), date:unixtime()},
            self() ! {say, Data},
            {noreply, NewState};
        true ->
            TeamPower = lists:sum([Power || #arena_team_member{power = Power} <- NewMembers]),
            NewMaxPower = max(MaxPower, TeamPower),
            NewState = State#arena_team{is_sign = ?false, team_power = TeamPower, team_match_power = NewMaxPower, team_members = NewMembers, join_num = length(NewMembers)},
            arena_team_db:update_ets(arena_team_list, NewState),
            arena_team_member:del(RoleId),
            [role_lib:cast(by_id, TId, {arena_team_member, apply_handle, [new_member]}) || #arena_team_member{id = TId} <- NewMembers],
            role_lib:cast(by_id, RoleId, {arena_team_member, apply_handle, [team_quit]}),
            role_lib:cast(by_id, LeaderId, {arena_team_member, point, []}),
            case IsSign == ?true of
                true ->
                    arena_team_mgr:cluster_cast_main(arena_team_mgr, info, [{team_no_sign, TeamId}]);
                _ -> skip
            end,

            Data = {[], 512, 0, util:fbin("~ts退出队伍", [Name]), date:unixtime()},
            self() ! {say, Data},
            {noreply, NewState}
    end;

%% 踢人
do_handle_info({team_out_role, RoleId, Name, ConnPid}, State = #arena_team{id = TeamId, team_match_power = MaxPower, leader_id = LeaderId, team_members = Members, is_sign = IsSign}) ->
    {_, _, _, StateName} = sys_env:get(arena_team_state, {0, 0, 0, idle}),
    case IsSign == ?true andalso StateName == open_combat of
        true ->
            sys_conn:pack_send(ConnPid, 27212, {?false, ?T("报名参赛状态的队伍不可进行人员变动")}),
            {noreply, State};
        _ ->
            [TeamRole1 | Other] = NewMembersT = lists:keydelete(RoleId, #arena_team_member.id, Members),
            NewMembers =
            case [?true || #arena_team_member{is_hide = ?true} <- NewMembersT] of
                [] -> [TeamRole1#arena_team_member{is_hide = ?true} | Other];
                _ -> NewMembersT
            end,
            TeamPower = lists:sum([Power || #arena_team_member{power = Power} <- NewMembers]),
            NewMaxPower = max(MaxPower, TeamPower),
            NewState = State#arena_team{team_members = NewMembers, join_num = length(NewMembers), is_sign = ?false,  team_power = TeamPower, team_match_power = NewMaxPower},

            case IsSign == ?true of
                true ->
                    arena_team_mgr:cluster_cast_main(arena_team_mgr, info, [{team_no_sign, TeamId}]);
                _ -> skip
            end,

            arena_team_db:update_ets(arena_team_list, NewState),
            arena_team_member:del(RoleId),
            sys_conn:pack_send(ConnPid, 27212, {?true, ?T("已踢出该玩家")}),
            Data = {[], 512, 0, util:fbin("~ts退出队伍", [Name]), date:unixtime()},
            self() ! {say, Data},
            role_lib:cast(by_id, RoleId, {arena_team_member, apply_handle, [team_out_role]}),
            [role_lib:cast(by_id, TId, {arena_team_member, apply_handle, [new_member]}) || #arena_team_member{id = TId} <- NewMembers],
            role_lib:cast(by_id, LeaderId, {arena_team_member, point, []}),
            {noreply, NewState}
    end;

%% 移交队长
do_handle_info({team_change_leader, RoleId}, State = #arena_team{leader_id = OldId, team_members = Members}) ->
    case lists:keyfind(RoleId, #arena_team_member.id, Members) of
        TeamMenberT = #arena_team_member{id = LeaderId, name = LeaderName, ext = Ext} ->
            TeamMenber = TeamMenberT#arena_team_member{ext = lists:keystore(?arena_team_ext_date_1, 1, Ext, {?arena_team_ext_date_1, ?true})},
            OldLeaderMember = lists:keyfind(OldId, #arena_team_member.id, Members),
            NewMembers1 = lists:keystore(OldId, #arena_team_member.id, Members, OldLeaderMember#arena_team_member{ext = lists:keystore(?arena_team_ext_date_1, 1, Ext, {?arena_team_ext_date_1, ?false})}),
            NewMembers = lists:keystore(LeaderId, #arena_team_member.id, NewMembers1, TeamMenber),
            NewState = State#arena_team{leader_id = LeaderId, leader_name = LeaderName, team_members = NewMembers},
            arena_team_db:update_ets(arena_team_list, NewState),
            [role_lib:cast(by_id, TId, {arena_team_member, apply_handle, [new_member]}) || #arena_team_member{id = TId} <- Members],
            {noreply, NewState};
        _ ->
            {noreply, State}
    end;

%% 修改队伍信息
do_handle_info({team_update_info, {LimitLev, LimitPower, IsCheck}}, State = #arena_team{team_members = Members}) ->
    NewState = State#arena_team{
        team_limit_power = LimitPower
        ,team_limit_lev = LimitLev
        ,team_is_check = IsCheck
    },
    arena_team_db:update_ets(arena_team_list, NewState),
    [role_lib:cast(by_id, TId, {arena_team_member, apply_handle, [new_member]}) || #arena_team_member{id = TId} <- Members],
    {noreply, NewState};

%% 修改队伍名
do_handle_info({team_rename, Name, ConnPid}, State = #arena_team{team_name = OldName, team_members = Members}) ->
    case  Name == OldName of
        true ->
            sys_conn:pack_send(ConnPid, 27226, {?true, ?T("已修改")}),
            {noreply, State};
        _ ->
            case  arena_team_lobby_mgr:call({rename, Name, OldName}) of
                {false, Msg} ->
                    sys_conn:pack_send(ConnPid, 27226, {?false, Msg}),
                    {noreply, State};
                _ ->
                    NewState = State#arena_team{team_name = Name},
                    arena_team_db:update_ets(arena_team_list, NewState),
                    [role_lib:cast(by_id, TId, {arena_team_member, apply_handle, [new_member]}) || #arena_team_member{id = TId} <- Members],
                    sys_conn:pack_send(ConnPid, 27226, {?true, ?T("已修改")}),
                    {noreply, NewState}
            end
    end;

%% 报名参赛
do_handle_info({team_sign, ConnPid}, State = #arena_team{team_members = Members, is_sign = IsSign}) ->
    {_, _, _, StateName} = sys_env:get(arena_team_state, {0, 0, 0, idle}),
    case StateName == open_combat orelse StateName == open_team of
        false ->
            sys_conn:pack_send(ConnPid, 27240, {?false, ?T("组队阶段或者开战阶段才能报名参赛")}),
            {noreply, State};
        _ ->
            MaxNum = ?arena_team_max_num,
            case length(Members) >= MaxNum of
                true when IsSign == ?false ->
                    NewState = State#arena_team{
                        is_sign = ?true
                    },
                    arena_team_db:update_ets(arena_team_list, NewState),
                    Msg = case StateName of
                              open_combat -> ?T("报名成功，已直接进入挑战");
                              _ -> ?T("报名成功，等待正式开赛")
                          end,
                    sys_conn:pack_send(ConnPid, 27240, {?true, Msg}),
                    [role_lib:cast(by_id, TId, {arena_team_member, apply_handle, [update_team]}) || #arena_team_member{id = TId} <- Members],
                    CAreanTeam = to_arean_team(NewState),
                    arena_team_mgr:cluster_cast_main(arena_team_mgr, info, [{team_sign, CAreanTeam}]),
%%                    cluster_dynamic_group:cast_main(?cluster_group_type_normal, arena_team_mgr, info, [{team_sign, CAreanTeam}]),
                    case StateName == open_combat of
                        true ->
                            self() ! start_count_time;
                        _ ->
                            skip
                    end,
                    {noreply, NewState};
                _ when IsSign == ?true->
                    sys_conn:pack_send(ConnPid, 27240, {?false, ?T("已报名")}),
                    {noreply, State};
                _ ->
                    sys_conn:pack_send(ConnPid, 27240, {?false, ?T("人数不足")}),
                    {noreply, State}
            end
    end;

%% 取消报名参赛
do_handle_info({team_no_sign, ConnPid}, State = #arena_team{team_members = Members, is_sign = IsSign, id = TeamId}) ->
    {_, _, _, StateName} = sys_env:get(arena_team_state, {0, 0, 0, idle}),
    case StateName == open_team of
        false ->
            sys_conn:pack_send(ConnPid, 27241, {?false, ?T("已进入挑战，不可取消报名")}),
            {noreply, State};
        _ ->
            case IsSign == ?true of
                true ->
                    NewState = State#arena_team{
                        is_sign = ?false
                    },
                    arena_team_db:update_ets(arena_team_list, NewState),
                    sys_conn:pack_send(ConnPid, 27241, {?true, ?T("取消报名成功")}),
                    [role_lib:cast(by_id, TId, {arena_team_member, apply_handle, [update_team]}) || #arena_team_member{id = TId} <- Members],
                    arena_team_mgr:cluster_cast_main(arena_team_mgr, info, [{team_no_sign, TeamId}]),
%%            cluster_dynamic_group:cast_main(?cluster_group_type_normal, arena_team_mgr, info, [{team_no_sign, TeamId}]),
                    {noreply, NewState};
                _ ->
                    sys_conn:pack_send(ConnPid, 27241, {?true, ?T("取消报名成功")}),
                    {noreply, State}
            end
    end;

%% 设置出站顺序
do_handle_info({team_set_pos, ConnPid, PosInfo}, State = #arena_team{team_members = Members}) ->
    case arena_team_condition:check_set_pos(PosInfo, State) of
        {false, Msg} ->
            sys_conn:pack_send(ConnPid, 27242, {?false, Msg}),
            {noreply, State};
        _ ->
            case role_set_pos(Members, PosInfo, []) of
                {ok, NewMembers} ->
                    NewState = State#arena_team{
                        team_members = NewMembers
                    },
                    arena_team_db:update_ets(arena_team_list, NewState),
                    sys_conn:pack_send(ConnPid, 27242, {?true, ?T("设置成功")}),
                    [role_lib:cast(by_id, TId, {arena_team_member, apply_handle, [update_team]}) || #arena_team_member{id = TId} <- Members],
                    {noreply, NewState};
                _ ->
                    sys_conn:pack_send(ConnPid, 27242, {?true, ?T("设置失败")}),
                    {noreply, State}
            end
    end;

%% 匹配到对手处理
do_handle_info({match, MatchInfo}, State = #arena_team{team_members = Members}) ->
    RivalInfo = [Data || Data <- [to_rival_info(Info) || Info <- MatchInfo], Data =/= undefined],
    NewState = State#arena_team{rival_info = RivalInfo},
    arena_team_db:update_ets(arena_team_list, NewState),
    [role_lib:cast(by_id, TId, {arena_team_member, apply_handle, [{update_rival_info, RivalInfo}]}) || #arena_team_member{id = TId} <- Members],
    {noreply, NewState};
do_handle_info({match_robot, {RobotIds, MinLev, MaxLev, Score, Flag}}, State = #arena_team{team_members = Members}) ->
    ScorePer = case Flag of
                    ?true -> arena_team_data:get_const(integral_higher);
                    _ -> arena_team_data:get_const(integral_low)
                end,
    TeamScore = max(1000, util:rand(util:uround(Score * (1000 - ScorePer)/1000), util:uround(Score * (1000 + ScorePer)/1000))),
    RivalInfo = [to_robot_rival_info(RobotIds, MinLev, MaxLev, TeamScore)],
    NewState = State#arena_team{rival_info = RivalInfo},
    arena_team_db:update_ets(arena_team_list, NewState),
    [role_lib:cast(by_id, TId, {arena_team_member, apply_handle, [{update_rival_info, RivalInfo}]}) || #arena_team_member{id = TId} <- Members],
    {noreply, NewState};

%% 排名/积分变化
do_handle_info({change_rank, NewRank, Score}, State = #arena_team{team_members = Members}) ->
    [role_lib:cast(by_id, TId, {arena_team_member, apply_handle, [{change_rank, NewRank, Score}]}) || #arena_team_member{id = TId} <- Members],
    {noreply, State};

%% 战斗结算
do_handle_info({combat_over, Maps}, State = #arena_team{team_members = Members, combat_count = CombatCount}) ->
    NewState = State#arena_team{combat_count = CombatCount, rival_info = []},
    arena_team_db:update_ets(arena_team_list, NewState),
    [role_lib:cast(by_id, TId, {arena_team_member, apply_handle, [{combat_over}]}) || #arena_team_member{id = TId} <- Members],
    [room_feat_mgr:info({arena_team_do_feat, TId, Maps}) || #arena_team_member{id = TId} <- Members],   %% 成就触发
    {noreply, NewState};

%% 战斗结算
do_handle_info({def_combat_over, Maps}, State = #arena_team{team_members = Members}) ->
    [role_lib:cast(by_id, TId, {arena_team_member, apply_handle, [{combat_over}]}) || #arena_team_member{id = TId} <- Members],
    [room_feat_mgr:info({arena_team_do_feat_def, TId, Maps}) || #arena_team_member{id = TId} <- Members],   %% 被挑战方成就触发
    {noreply, State};

%% 战斗结算
do_handle_info({rank_award, Rank, Award}, State = #arena_team{team_members = Members}) ->
    Title = ?T("组队竞技场排行奖励"),
    {MailAssets, MailItems} = format:split_assets_items(Award),
    Content = color:msg(?T("亲爱的冒险者，您在上赛季的组队竞技场结算排名中获得了第~ts名的好名次，为您发放如下奖励，请继续加油"), [{green,Rank}]),
    Mail = {Title, Content, MailAssets, MailItems, util:fbin(?LS("组队竞技场排行奖励"), [])},
    [mail:send(TId, Mail) || #arena_team_member{id = TId} <- Members],
    [room_feat_mgr:info({arena_team_do_feat_rank, TId, Rank}) || #arena_team_member{id = TId} <- Members],  %% 结算成就触发
    {noreply, State};

%% 聊天
do_handle_info({say, SayData}, State = #arena_team{id = TeamId, team_members = Members}) ->
    [role_lib:cast(by_id, TId, {arena_team_member, apply_handle, [{say, SayData}]}) || #arena_team_member{id = TId} <- Members],
    do_save_msg(TeamId, SayData),
    {noreply, State};
do_handle_info({translate_broadcast, SayData}, State = #arena_team{id = TeamId, team_members = Members}) ->
    [role_lib:cast(by_id, TId, {arena_team_member, apply_handle, [{translate_broadcast, SayData}]}) || #arena_team_member{id = TId} <- Members],
    do_save_msg(TeamId, SayData),
    {noreply, State};

%% 开启增加次数定时器
do_handle_info(combat_action, State = #arena_team{id = TeamId, count = Count, combat_count = CombatCount, add_time = AddTime}) ->
    TimeOut = arena_team_data:get_const(recovery_time),
    MaxCount = arena_team_data:get_const(limit_number),
    NCombatCount = CombatCount + 1,
    NCount = Count - 1,
    NAddTime = case NCount >= MaxCount of
                   true -> AddTime;
                   _ when Count >= MaxCount ->
                       util:set_timer(team_add_count, TimeOut, add_count),
                       date:unixtime() + TimeOut;
                   _ -> AddTime
               end,
    NewState = State#arena_team{
        add_time = NAddTime
        ,combat_count = NCombatCount
        ,count = NCount
    },
    arena_team_db:update_ets(arena_team_count, {TeamId, NCombatCount}),
    arena_team_db:update_ets(arena_team_list, NewState),
    {noreply, NewState};
%% 关闭增加次数定时器
do_handle_info(del_count_time, State = #arena_team{}) ->
    util:unset_timer(team_add_count),
    {noreply, State};

do_handle_info(gm_set_count_2020_04_04, State = #arena_team{id = TeamId, count = Count, is_sign = IsSign, add_time = AddTime, team_members = Members, combat_count = CombatCount}) ->
    case get(gm_set_count_2020_04_04_1) of
        undefined when IsSign == ?true ->
            %% 修复定时器
            TimeOut = arena_team_data:get_const(recovery_time),
            MaxCount = arena_team_data:get_const(limit_number),
            NAddTime = case Count >= MaxCount of
                           true ->
                               ?INFO("组队竞技场次数已满,无需设置定时器:~w", [TeamId]),
                               AddTime;
                           _ ->
                               case util:has_timer(team_add_count) of
                                   true ->
                                       ?INFO("组队竞技场次数修复,已有定时器:~w", [TeamId]),
                                       AddTime;
                                   _ ->
                                       ?INFO("组队竞技场次数修复,重新设置定时器:~w", [TeamId]),
                                       util:set_timer(team_add_count, TimeOut, add_count),
                                       date:unixtime() + TimeOut
                               end
                       end,

            %% 设置已挑战次数
            NCombatCount = max(17 - (Count + CombatCount) + CombatCount, CombatCount),
            ?INFO("组队竞技场次数修复,新次数:~w", [{TeamId, NCombatCount}]),
            NewState = State#arena_team{
                combat_count = NCombatCount
                ,add_time = NAddTime
            },
            arena_team_db:update_ets(arena_team_count, {TeamId, NCombatCount}),
            arena_team_db:update_ets(arena_team_list, NewState),
            put(gm_set_count_2020_04_04_1, NCombatCount),

            Title = ?T("组队竞技场特殊补偿"),
            MaillLog = ?LS("组队竞技场特殊补偿"),
            Msg = ?T("冒险大陆服务器于<div fontcolor=#8b0715>4月5日3：10</div>对组队竞技场玩法进行了特别维护，请冒险者大人重新开启玩法界面，以便体验最新内容，具体内容如下：\n      1、组队竞技场补回【挑战奖励进度】，补回的进度 = 正常最大挑战次数-（剩余未使用次数+已挑战次数）\n      2、修复了特殊情况下组队竞技场次数恢复倒计时显示有误的情况\n      小助手祝各位大人欧气满满！游戏愉快！"),
            [mail:send(TId, {Title, Msg, [], [], MaillLog}) || #arena_team_member{id = TId} <- Members],
            [role_lib:cast(by_id, TId, {arena_team_member, apply_handle, [{update_combat_count, NCombatCount}]}) || #arena_team_member{id = TId} <- Members],
            {noreply, NewState};
        undefined ->
            ?INFO("组队竞技场次数修复时，该队伍未报名参赛:~w", [TeamId]),
            {noreply, State};
        _ ->
            {noreply, State}
    end;

do_handle_info({gm_set_count, Count}, State = #arena_team{}) ->
    NewState = State#arena_team{
        count = Count
    },
    arena_team_db:update_ets(arena_team_list, NewState),
    {noreply, NewState};

%% 开启增加次数定时器
do_handle_info(start_count_time, State = #arena_team{is_sign = ?false}) ->
    {noreply, State};
do_handle_info(start_count_time, State = #arena_team{count = Count, add_time = AddTime, is_sign = ?true}) ->
    TimeOut = arena_team_data:get_const(recovery_time),
    NAddTime = case Count >= arena_team_data:get_const(limit_number) of
                   true ->
                       AddTime;
                   _ ->
                       util:set_timer(team_add_count, TimeOut, add_count),
                       date:unixtime() + TimeOut
               end,
    NewState = State#arena_team{
        add_time = NAddTime
    },
    arena_team_db:update_ets(arena_team_list, NewState),
    {noreply, NewState};
%% 增加次数
do_handle_info(add_count, State = #arena_team{count = Count, add_time = AddTime, team_members = Members, combat_count = CombatCount}) ->
    MaxCount = arena_team_data:get_const(limit_number),
    TimeOut = arena_team_data:get_const(recovery_time),
    Now = date:unixtime(),
    NewState =
    if
        Count >= MaxCount -> State;
        Count == (MaxCount - 1) ->
            State#arena_team{
                count = Count + 1
            };
        true ->
            NextAddTime = util:if_true(AddTime == 0, Now + TimeOut, AddTime + TimeOut),
            util:set_timer(team_add_count, max(1, NextAddTime - Now), add_count),
            State#arena_team{
                count = Count + 1
                ,add_time = NextAddTime
            }
    end,
    arena_team_db:update_ets(arena_team_list, NewState),
    [role_lib:cast(by_id, TId, {arena_team_member, apply_handle, [update_count]}) || #arena_team_member{id = TId} <- Members],
    {noreply, NewState};

%% 2020-2-23脚本自动补发次数
do_handle_info(gm_add_count, State = #arena_team{leader_id = LeaderId, count = Count, add_time = AddTime, team_members = Members, combat_count = CombatCount}) ->
    %% （已挑战次数+剩余次）-当前可累积的最大次数
    case get(gm_add_count_2020_2_23) of
        undefined ->
            NeedCount = util:abs(CombatCount + Count - 22),
            AddCount =
                if
                    NeedCount > 1 -> 2;
                    NeedCount == 1 -> 1;
                    true -> 0
                end,
            NewState = State#arena_team{
                count = Count + AddCount
            },
            ?INFO("组队竞技场补偿次数：~w", [{State#arena_team.id, AddCount}]),

            case AddCount > 0 of
                true ->
                    mail:send(LeaderId, {?T("组队竞技场次数问题修复"), ?T("亲爱的冒险者：\n        由于网络波动，部分玩家在今日内出现登录异常的情况并导致组队竞技场挑战次数无法消耗，从而达到上限不再增加。我们已针对存在问题的玩家作了次数补偿处理（补偿后次数可能有溢出的情况），请进入玩法查看，给您造成不便我们深感歉意，祝您游戏愉快！"), [], [], ?LS("组队竞技场次数问题修复")});
                _ -> ok
            end,
            put(gm_add_count_2020_2_23, AddCount),
            arena_team_db:update_ets(arena_team_list, NewState),
            [role_lib:cast(by_id, TId, {arena_team_member, apply_handle, [update_count]}) || #arena_team_member{id = TId} <- Members],
            {noreply, NewState};
        _ ->
            {noreply, State}
    end;

%% 刷新成员数据
do_handle_info({update_member, TeamRole = #arena_team_member{id = Id, ext = Ext1}}, State = #arena_team{team_match_power = MaxPower, team_members = Members}) ->
    case lists:keytake(Id, #arena_team_member.id, Members) of
        {value, #arena_team_member{pos = Pos, is_hide = IsHide, ext = Ext}, Other} ->
            HallowsLookId = list_util:keyfind(?arena_team_ext_date_5, Ext1, 0),
            NTeamRole = TeamRole#arena_team_member{pos = Pos, is_hide = IsHide, ext = lists:keystore(?arena_team_ext_date_5, 1, Ext, {?arena_team_ext_date_5, HallowsLookId})},
            NewMembers = [NTeamRole | Other],
            TeamPower = lists:sum([Power || #arena_team_member{power = Power} <- NewMembers]),
            NewMaxPower = max(MaxPower, TeamPower),
            NewState = State#arena_team{team_members = NewMembers,  team_power = TeamPower, team_match_power = NewMaxPower},
            arena_team_db:update_ets(arena_team_list, NewState),
            [role_lib:cast(by_id, TId, {arena_team_member, apply_handle, [update_team]}) || #arena_team_member{id = TId} <- Members],
            {noreply, NewState};
        _ ->
            {noreply, State}
    end;

do_handle_info(_Info, State) ->
    {noreply, State}.

%% 保存聊天数据
do_save_msg(TeamId, SayData) ->
    SayHistory = arena_team_db:get_team_msg(TeamId),
    Now = date:unixtime(),
    L1 = SayHistory ++ [{Now, SayData}],
    NewSayHistory = case length(L1) > 30 of
                        true -> %% 限制最大保存记录数
                            [_ | L2] = L1,
                            L2;
                        _ -> L1
                    end,
    arena_team_db:update_ets(arena_team_msg, {TeamId, NewSayHistory}, ets).

%% 新成员加入队伍处理
do_join(TeamRole = #arena_team_member{id = RoleId, name = Name}, State = #arena_team{team_members = TemMembers, team_match_power = MaxPower, join_list = JoinList, id = TeamId}, Type) ->
    MaxNum = ?arena_team_max_num,
    NowNum = length(TemMembers),
    case NowNum >= MaxNum of
        false ->
            case catch arena_team_lobby_mgr:call({check_join, RoleId, TeamId, Type}) of
                ok ->
                    Pos = calc_pos(TemMembers, MaxNum),
                    NewTeamRole = TeamRole#arena_team_member{pos = Pos},
                    NewTemMembers = [NewTeamRole | TemMembers],

                    NewNum = length(NewTemMembers),
                    NewJoinList = lists:keydelete(RoleId, #arena_team_member.id, JoinList),

                    TeamPower = lists:sum([Power || #arena_team_member{power = Power} <- NewTemMembers]),
                    NewMaxPower = max(MaxPower, TeamPower),

                    NewState = State#arena_team{team_members = NewTemMembers, team_power = TeamPower, team_match_power = NewMaxPower, join_num = NewNum, join_list = NewJoinList},
                    arena_team_db:update_ets(arena_team_list, NewState),
                    arena_team_db:update_ets(arena_team_invite, RoleId, del),

                    Data = {[], 512, 0, util:fbin("~ts加入队伍", [Name]), date:unixtime()},
                    self() ! {say, Data},

                    %% 新成员广播给队员
                    [role_lib:cast(by_id, TId, {arena_team_member, apply_handle, [update_team]}) || #arena_team_member{id = TId} <- TemMembers],
                    role_lib:cast(by_id, RoleId, {arena_team_member, apply_handle, [{new_team, TeamId}]}),
                    arena_team_member:add(RoleId, TeamId),

                    {ok, NewState};
                {false, Msg} ->
                    {false, Msg};
                _ ->
                    {false, ?T("网络繁忙")}
            end;
        _ ->
            {false, ?T("队伍已满员")}
    end.

%% 转换为最新的
to_robot_rival_info(RobotIds, MinLev, MaxLev, TeamScore) ->
    NamePrefix = util:rand_list(random_name_data:arena_list(1)),
    NameMiddle = util:rand_list(random_name_data:arena_list(2)),
    NameSuffix = util:rand_list(random_name_data:arena_list(3)),
    TeamName = <<NamePrefix/binary, NameMiddle/binary, NameSuffix/binary>>,

    {LeaderId, Members, DefenseT} = to_rival_robot_role(RobotIds, MinLev, MaxLev, 1, {0, <<>>}, [], []),
    TeamPower = lists:sum([Power || #arena_team_member{power = Power} <- Members]),
    Defense = to_rival_Defense(Members, DefenseT, []),
    #arena_team_rival{
        id = {1, <<"robot">>}
        ,leader_id = LeaderId
        ,team_name = TeamName
        ,team_power = TeamPower
        ,team_rank = 0
        ,team_score = TeamScore
        ,team_members = Members
        ,defense = Defense
    }.
to_rival_Defense([], _DefenseT, L) -> L;
to_rival_Defense([#arena_team_member{id = RoleId, lev  = Lev, formation_type = FormationType, hallows_id = HallowsId, pos = Order, ext = Ext,
    sprite_lev = SpriteLev, sprites = Sprites, break_groups = BreakGroups} | Other], DefenseT, L) ->

    HallowsLev = list_util:keyfind(?arena_team_ext_date_3, Ext, 1),
    HallowsSkillLev = list_util:keyfind(?arena_team_ext_date_4, Ext, 1),
    HallowslookId = list_util:keyfind(?arena_team_ext_date_5, Ext, 0),
    Defense = case lists:keyfind(RoleId, 1, DefenseT) of
                   {_, Teamp} -> Teamp;
                   _ -> []
               end,
    Def =
    #arena_team_defense{
        order = Order,
        role_id = RoleId,
        role_lev = Lev,
        formation_type = FormationType,
        hallows_id = HallowsId,
        hallows_lev = HallowsLev,
        hallows_skill_lev = HallowsSkillLev,
        partner_infos = Defense,
        hallows_look_id = HallowslookId,
        hallows_all_look_ids = [],
        hallows_lucky = 0,
        hallows_seal = 0,
        hallows_refine = 0,
        sprite_lev = SpriteLev,
        sprites_attr = #attr{},
        sprites = Sprites,
        break_groups = BreakGroups
    },
    to_rival_Defense(Other, DefenseT, [Def | L]).
to_rival_robot_role([], _MinLev, _MaxLev, _Pos, LeaderId, L, L2) -> {LeaderId, L, L2};
to_rival_robot_role([RobotId | RobotIds], MinLev, MaxLev, Pos, LeaderId, L, L2) ->
    NamePrefix = util:rand_list(random_name_data:arena_list(1)),
    NameMiddle = util:rand_list(random_name_data:arena_list(2)),
    NameSuffix = util:rand_list(random_name_data:arena_list(3)),
    Name = <<NamePrefix/binary, NameMiddle/binary, NameSuffix/binary>>,
    FaceId = util:rand_list(arena_team_data:get_const(robot_headicon)),
    Role0 = role_data:first_init(#role{id = {1, sys_env:get(server_id)}, type = robot}),
    Lev = util:rand(MinLev, MaxLev),
    Role = Role0#role{lev = Lev},
    {IsHide, IsLeader} = util:if_true(Pos == 1, {?true, ?true}, {?false, ?false}),
    {SpriteLev, Sprites} = util:if_true(Lev >= sprite_data:get_const(sprite_unlocked_lv), {1, [{1, 0}]}, {0, []}),
    #{partners := Partners, formation := FormationType, hallows :={HallowsId, HallowsStep, HallowsSkill}} = robot:get(Role, RobotId, #{}),
    TeamPartners = [#arena_team_partner{pos = PId, id = PId, bid = PBId, lev = PLev, star = PStar, break_lev = BreakLev, power = PowerT } || #partner{id = PId, bid = PBId, lev = PLev, star = PStar, break_lev = BreakLev, power = PowerT} <- Partners],
    DefenseT = [#arena_term_partners_info{pos = PId, id = PId, bid = PBId, lev = PLev, star = PStar, break_lev = BreakLev, power = PowerT,
        attr = Attr, set_skill = SetSkills} || #partner{id = PId, bid = PBId, lev = PLev, star = PStar, break_lev = BreakLev, power = PowerT, all_attr = Attr, set_skills = SetSkills} <- Partners],
    AllPower = lists:sum([Power ||#partner{power = Power} <- Partners]),
    Member = #arena_team_member{id = {RobotId, <<"robot">>}, name = Name, lev = Lev,
        face_id = FaceId, pos = Pos, is_hide = IsHide, team_partner = TeamPartners, formation_type = FormationType, power = AllPower,
        hallows_id = HallowsId, sprite_lev = SpriteLev, sprites = Sprites, ext = [{?arena_team_ext_date_1, IsLeader}, {?arena_team_ext_date_3, HallowsStep}, {?arena_team_ext_date_4, HallowsSkill}]
    },
    to_rival_robot_role(RobotIds, MinLev, MaxLev, Pos + 1, util:if_true(Pos == 1, {RobotId, <<"robot">>}, LeaderId), [Member | L], [{{RobotId, <<"robot">>}, DefenseT} | L2]).
to_rival_info(#c_arena_team{id = Id, rank = TeamRank, score = TeamScore}) ->
    case arena_team_db:get_team_by_id(Id) of
        #arena_team{leader_id = LeaderId,team_name = TeamName,team_power = TeamPower, team_members = TeamMembers} ->
            {Defense, Members} = to_rival_role(TeamMembers, [], []),
            #arena_team_rival{
                id = Id
                ,leader_id = LeaderId
                ,team_name = TeamName
                ,team_power = TeamPower
                ,team_rank = TeamRank
                ,team_score = TeamScore
                ,team_members = Members
                ,defense = Defense
            };
        _ ->
            undefined
    end.
to_rival_role([], Defense, Members) -> {Defense, Members};
to_rival_role([Member | TeamMembers], Defense, Members) ->
    case to_rival_role(Member) of
        Def = #arena_team_defense{partner_infos = PartnerInfo} ->
            NMember = Member#arena_team_member{team_partner = partner_to_team_partner(PartnerInfo, [])},
            to_rival_role(TeamMembers, [Def | Defense], [NMember | Members]);
        _ ->
            to_rival_role(TeamMembers, Defense, Members)
    end.
to_rival_role(#arena_team_member{id = TarRoleId, pos = Pos}) ->
    case role_robot:get_role(TarRoleId) of
        {ok, Robot} ->
            to_rival_role_defense(Robot, Pos);
        _Err ->
            ?ERR("找不到机器人数据~w err=~w", [TarRoleId, _Err]),
            {false, ?T("找不到该对手")}
    end.
to_rival_role_defense(R = #role_robot{id = RoleId, lev = Lev, partners = PList, m_sprite_tree = #m_sprite_tree{all_attr = Attr}, m_guild_skill = #m_guild_skill{break_groups = BreakGroups}}, Order) ->
    #formation_sys{pos_info = NewPosInfo, type = FormationType, hallows_id = HallowsId} = formation:get_sys_formation(R, ?FORMATION_SYS_TYPE_ARENA_TEAM),
    {HallowsId, HallowsLev, HallowsSkillLev, HallowsLookId, HallowsLookIds, HallowsLucky, HallowsSeal} = hallows_lib:get_hallows_info2(R, HallowsId),
    HallowRefine = hallows_lib:get_hallows_refine(R, HallowsId),
    DefenseT = [to_arena_team_partner(Pos, lists:keyfind(PartnerId, #partner.id, PList)) || #formation_pos{pos = Pos, id = PartnerId} <- NewPosInfo],
    {SpriteLev, Sprites} = sprite_tree:get_sprite_lev(R, ?FORMATION_SYS_TYPE_ARENA_TEAM),
    #arena_team_defense{
        order = Order,
        role_id = RoleId,
        role_lev = Lev,
        formation_type = FormationType,
        hallows_id = HallowsId,
        hallows_lev = HallowsLev,
        hallows_skill_lev = HallowsSkillLev,
        partner_infos = DefenseT,
        hallows_look_id = HallowsLookId,
        hallows_all_look_ids = HallowsLookIds,
        hallows_lucky = HallowsLucky,
        hallows_seal = HallowsSeal,
        hallows_refine = HallowRefine,
        sprite_lev = SpriteLev,
        sprites_attr = Attr,
        sprites = Sprites,
        break_groups = BreakGroups
    }.
to_arena_team_partner(Pos, P = #partner{resonate_lev = ResonateLev, use_skin = SkinId, all_attr = Attr, set_skills = SetSkills}) ->
    #arena_term_partners_info{
        pos = Pos
        ,id = P#partner.id
        ,bid = P#partner.bid
        ,lev = P#partner.lev
        ,star = P#partner.star
        ,break_lev = P#partner.break_lev
        ,power = P#partner.power
        ,skin_id = SkinId
        ,attr = Attr
        ,set_skill = SetSkills
        ,extra = [{?FIGHT_OBJECT_EXTRA_RESNATE_LEV, ResonateLev}]
    }.
partner_to_team_partner([], L) -> L;
partner_to_team_partner([P = #arena_term_partners_info{extra = Extra} | PartnerInfo], L) ->
    ResonateLev = list_util:keyfind(?FIGHT_OBJECT_EXTRA_RESNATE_LEV, Extra, 0),
    TeamPartner = #arena_team_partner{
        pos = P#arena_term_partners_info.pos
        ,id = P#arena_term_partners_info.id
        ,bid = P#arena_term_partners_info.bid
        ,lev = P#arena_term_partners_info.lev
        ,star = P#arena_term_partners_info.star
        ,break_lev = P#arena_term_partners_info.break_lev
        ,power = P#arena_term_partners_info.power
        ,skin_id = P#arena_term_partners_info.skin_id
        ,ext = [{?FIGHT_OBJECT_EXTRA_RESNATE_LEV, ResonateLev}]
    },
    partner_to_team_partner(PartnerInfo, [TeamPartner | L]).


%% 计算新成员站位
calc_pos(TemMembers, MaxNum) ->
    PosList = [Pos || #arena_team_member{pos = Pos} <- TemMembers],
    AllList = lists:seq(1, MaxNum),
    case AllList -- PosList of
        [PosT | _] ->
            PosT;
        _ ->
            0
    end.

to_arean_team(Team = #arena_team{team_members = Members}) ->
    #c_arena_team{
        id = Team#arena_team.id
        ,score = 1000
        ,team_match_power = Team#arena_team.team_match_power
        ,members = [Id || #arena_team_member{id = Id} <- Members]
    }.

role_set_pos([], _PosInfo, L) -> {ok, L};
role_set_pos([M = #arena_team_member{id = Id} | Members], PosInfo, L) ->
    case lists:keyfind(Id, 1, PosInfo) of
        {_, Pos, IsHide} when Pos < 4 andalso (IsHide == ?false orelse IsHide == ?true) andalso Pos > 0 ->
            case lists:keyfind(Pos, #arena_team_member.pos, L) of
                #arena_team_member{} ->
                    {false, ?T("同一位置不能上阵多个单位")};
                _ when IsHide == ?true ->
                    case lists:keyfind(IsHide, #arena_team_member.is_hide, L) of
                        #arena_team_member{} ->
                            {false, ?T("不能设置多个单位为隐藏")};
                        _ ->
                            role_set_pos(Members, PosInfo, [M#arena_team_member{is_hide = IsHide, pos = Pos} | L])
                    end;
                _ ->
                    role_set_pos(Members, PosInfo, [M#arena_team_member{is_hide = IsHide, pos = Pos} | L])
            end;
        _ ->
            {false, ?T("参数错误")}
    end.
