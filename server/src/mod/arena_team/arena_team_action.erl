%%----------------------------------------------------
%% 组队竞技场战斗相关
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(arena_team_action).
-export([
    team_sign/1
    ,team_no_sign/1
    ,set_pos/2
    ,get_pos_info/1
    ,match/1
    ,get_rival_info/1
    ,combat/3
    ,do_combat2/1
    ,do_next_combat/4
    ,combat_over/4

    ,speak/2
    ,translate_broadcast/2
]).
-include("common.hrl").
-include("role.hrl").
-include("arena_team.hrl").
-include("combat.hrl").
-include("formation.hrl").
-include("partner.hrl").
-include("cluster_dynamic_group.hrl").
-include("trigger.hrl").
-include("hallows.hrl").

%% @doc 队伍内聊天
-spec speak(#role{}, tuple()) -> ok.
speak(#role{m_arena_team = #m_arena_team{team_id = {0, <<>>}}}, _SayData) ->
    {false, ?T("你没有队伍")};
speak(#role{m_arena_team = #m_arena_team{team_id = TeamId}}, SayData) ->
    case arena_team_db:get_team_by_id(TeamId) of
        #arena_team{team_pid = TeamPid} when is_pid(TeamPid) ->
            TeamPid ! {say, SayData},
            ok;
        _ ->
            {false, ?T("你没有队伍")}
    end.

%% @doc 翻译结果广播
-spec translate_broadcast(#role{}, tuple()) -> ok.
translate_broadcast(#role{m_arena_team = #m_arena_team{team_id = {0, <<>>}}}, _SayData) ->
    notice:alert(?T("你没有队伍")),
    ok;
translate_broadcast(#role{m_arena_team = #m_arena_team{team_id = TeamId}}, SayData) ->
    case arena_team_db:get_team_by_id(TeamId) of
        #arena_team{team_pid = TeamPid} when is_pid(TeamPid) ->
            TeamPid ! {translate_broadcast, SayData},
            ok;
        _ ->
            notice:alert(?T("你没有队伍")),
            ok
    end.

%% @doc 报名参赛
-spec team_sign(#role{}) -> ok.
team_sign(#role{m_arena_team = #m_arena_team{team_id = {0, <<>>}}}) ->
    sys_conn:pack_send(27240, {?false, ?T("当前没有队伍")});
team_sign(#role{id = RoleId, m_arena_team = #m_arena_team{team_id = TeamId}}) ->
    {_, _, _, StateName} = sys_env:get(arena_team_state, {0, 0, 0, idle}),
    case StateName == open_combat orelse StateName == open_team of
        true ->
            case arena_team_db:get_team_by_id(TeamId) of
                #arena_team{is_sign = ?true} ->
                    sys_conn:pack_send(27240, {?false, ?T("已报名参赛")});
                #arena_team{team_pid = TeamPid, leader_id = RoleId} ->
                    TeamPid ! {team_sign, get('@conn_pid')};
                #arena_team{} ->
                    sys_conn:pack_send(27240, {?false, ?T("队长才能报名")});
                _ ->
                    sys_conn:pack_send(27240, {?false, ?T("网络繁忙")})
            end;
        _ ->
            sys_conn:pack_send(27240, {?false, ?T("组队阶段或者开战阶段才能报名参赛")})
    end.

%% @doc 取消报名参赛
-spec team_no_sign(#role{}) -> ok.
team_no_sign(#role{m_arena_team = #m_arena_team{team_id = {0, <<>>}}}) ->
    sys_conn:pack_send(27241, {?false, ?T("当前没有队伍")});
team_no_sign(#role{id = RoleId, m_arena_team = #m_arena_team{team_id = TeamId}}) ->
    case arena_team_db:get_team_by_id(TeamId) of
        #arena_team{is_sign = ?false} ->
            sys_conn:pack_send(27241, {?false, ?T("已取消报名")});
        #arena_team{team_pid = TeamPid, leader_id = RoleId} ->
            TeamPid ! {team_no_sign, get('@conn_pid')};
        #arena_team{} ->
            sys_conn:pack_send(27241, {?false, ?T("队长才能取消报名")});
        _ ->
            sys_conn:pack_send(27241, {?false, ?T("网络繁忙")})
    end.

%% @doc 调整队伍布阵数据
-spec set_pos(#role{}, list()) -> ok.
set_pos(#role{m_arena_team = #m_arena_team{team_id = {0, <<>>}}}, _PosInfo) ->
    {false, ?T("当前没有队伍")};
set_pos(Role = #role{id = RoleId, m_arena_team = #m_arena_team{team_id = TeamId}}, PosInfo) ->
    case arena_team_db:get_team_by_id(TeamId) of
        Team = #arena_team{team_pid = TeamPid, leader_id = RoleId} ->
            case arena_team_condition:check_set_pos(PosInfo, Team) of
                true ->
                    TeamPid ! {team_set_pos, get('@conn_pid'), PosInfo};
                {false, <<>>} ->
                    role:redirect(Role, 27243, {}),
                    {false, ?T("队员信息已发生变更")};
                {false, Msg} ->
                    {false, Msg}
            end;
        #arena_team{} ->
            {false, ?T("队长才能调整队伍布阵")};
        _ ->
            {false, ?T("网络繁忙")}
    end.

%% @doc 查询队伍布阵数据
-spec get_pos_info(#role{}) -> ok.
get_pos_info(#role{m_arena_team = #m_arena_team{team_id = {0, <<>>}}}) -> [];
get_pos_info(Role = #role{id = MyId, m_arena_team = #m_arena_team{team_id = TeamId}}) ->
    case arena_team_db:get_team_by_id(TeamId) of
        #arena_team{team_members = Members} ->
            Members;
%%            Fun = fun(M = #arena_team_member{id = RoleId, hallows_id = HallowsId, ext = Ext}, Acc) ->
%%                case RoleId == MyId of
%%                    true ->
%%                        case hallows:get_hallows(Role, HallowsId) of
%%                            #hallows{look_id = LookId} ->
%%                                NewM = M#arena_team_member{ext = lists:keystore(5, 1, Ext, {5, LookId})},
%%                                [NewM | Acc];
%%                            _ ->
%%                                [M | Acc]
%%                        end;
%%                    _ ->
%%                        case role_robot:get_role(RoleId) of
%%                            {ok, R = #role_robot{}} ->
%%                                case hallows:get_hallows(R, HallowsId) of
%%                                    #hallows{look_id = LookId} ->
%%                                        NewM = M#arena_team_member{ext = lists:keystore(5, 1, Ext, {5, LookId})},
%%                                        [NewM | Acc];
%%                                    _ ->
%%                                        [M | Acc]
%%                                end;
%%                            _ -> [M | Acc]
%%                        end
%%                end
%%            end,
%%            lists:foldl(Fun, [], Members);
        _ -> []
    end.

%% @doc 匹配对手
-spec match(#role{}) -> list().
match(#role{m_arena_team = #m_arena_team{team_id = {0, <<>>}}}) ->
    {false, ?T("当前没有队伍")};
match(#role{id = RoleId, m_arena_team = #m_arena_team{team_id = TeamId}}) ->
    case role_misc:check_cd(rpc_27250, 10000) of
        false -> {false, ?T("操作过于频繁")};
        _ ->
            {_, _, _, StateName} = sys_env:get(arena_team_state, {0, 0, 0, idle}),
            case arena_team_db:get_team_by_id(TeamId) of
                #arena_team{team_pid = TeamPid, leader_id = RoleId, is_sign = ?true} when StateName == open_combat ->
                    arena_team_mgr:cluster_cast_main(arena_team_mgr, info, [{match, TeamId, TeamPid}]),
                    ok;
%%                    cluster_dynamic_group:cast_main(?cluster_group_type_normal, arena_team_mgr, info, [{match, TeamId, TeamPid}]);
                #arena_team{leader_id = RoleId, is_sign = ?true} ->
                    {false, ?T("开战阶段才能匹配对手")};
                #arena_team{leader_id = RoleId, is_sign = ?false} ->
                    {false, ?T("队伍报名后才能匹配对手")};
                #arena_team{} ->
                    {false, ?T("队长才能匹配对手")};
                _ ->
                    {false, ?T("网络繁忙")}
            end
    end.

%% @doc 请求对手数据
-spec get_rival_info(#role{}) -> list().
get_rival_info(#role{m_arena_team = #m_arena_team{team_id = {0, <<>>}}}) ->
    notice:alert(?T("当前没有队伍")),
    sys_conn:pack_send(27251, {[]});
get_rival_info(#role{m_arena_team = #m_arena_team{team_id = TeamId, point_info = PointInfo}}) ->
    Now = date:unixtime(),
    OutTime = arena_team_data:get_const(list_validity_time),
    RefineTime = list_util:keyfind(1, PointInfo, 0),
    case arena_team_db:get_team_by_id(TeamId) of
        #arena_team{team_pid = TeamPid, is_sign = ?true, rival_info = []} ->
            arena_team_mgr:cluster_cast_main(arena_team_mgr, info, [{match, TeamId, TeamPid}]);
%%            cluster_dynamic_group:cast_main(?cluster_group_type_normal, arena_team_mgr, info, [{match, TeamId, TeamPid}]);
        #arena_team{team_pid = TeamPid, is_sign = ?true} when RefineTime > 0 andalso (Now - RefineTime) >= OutTime ->
            arena_team_mgr:cluster_cast_main(arena_team_mgr, info, [{match, TeamId, TeamPid}]);
        #arena_team{is_sign = ?true, rival_info = List} ->
            sys_conn:pack_send(27251, {List});
        #arena_team{} ->
            notice:alert(?T("当前队伍未报名")),
            sys_conn:pack_send(27251, {[]});
        _ ->
            notice:alert(?T("找不到队伍")),
            sys_conn:pack_send(27251, {[]})
    end.

%% @doc 挑战对手
-spec combat(#role{}, role_id(), 0 |  1) -> list().
combat(#role{m_arena_team = #m_arena_team{team_id = {0, <<>>}}}, _TarTeamId, _IsAuto) ->
    {false, ?T("当前没有队伍")};
combat(Role = #role{id = RoleId, m_arena_team = #m_arena_team{team_id = TeamId, point_info = PointInfo}}, TarTeamId, IsAuto) ->
    {_, _, _, StateName} = sys_env:get(arena_team_state, {0, 0, 0, idle}),
    Now = date:unixtime(),
    OutTime = arena_team_data:get_const(list_validity_time),
    RefineTime = list_util:keyfind(1, PointInfo, 0),
    case arena_team_db:get_team_by_id(TeamId) of
        #arena_team{count = Count} when Count =< 0 ->
            {false, ?T("挑战次数不足")};
        #arena_team{leader_id = RoleId, team_pid = TeamPid, is_sign = ?true} when RefineTime > 0 andalso (Now - RefineTime) >= OutTime ->
            arena_team_mgr:cluster_cast_main(arena_team_mgr, info, [{match, TeamId, TeamPid}]),
            {false, ?T("挑战列表已失效，请重新选择")};
        #arena_team{leader_id = RoleId, team_pid = TeamPid, is_sign = ?true, rival_info = RivalInfo, count = Count, combat_count = DoCount, team_name = ATeamName, team_members = TeamMembers} when StateName == open_combat andalso Count > 0 ->
            case lists:keyfind(TarTeamId, #arena_team_rival.id, RivalInfo) of
                #arena_team_rival{defense = Defense, team_name = BTeamName, team_members = BTeamMembers, team_score = BTeamScore} ->
                    AtkPos = [{Pos, AtkId} || #arena_team_member{pos = Pos, id = AtkId}<- TeamMembers, Pos > 0 andalso Pos =< ?arena_team_max_num],
                    Arges = #arena_team_arge{
                        a_team_id = TeamId
                        ,a_team_members = TeamMembers
                        ,a_team_name = ATeamName

                        ,b_team_id = TarTeamId
                        ,b_team_members = BTeamMembers
                        ,b_team_name = BTeamName
                        ,b_score = BTeamScore
                    },
                    Flag = util:if_true(DoCount >= 3, ?true, ?false),
                    case do_combat(Role, Flag, AtkPos, Defense, 1, 1, 1, [], [], Arges, new_combat, IsAuto) of
                        {false, Reason} ->
                            {false, Reason};
                        {ok, _ComPid} ->
                            log:save(join, {Role, ?LS("功能玩法"), ?LS("组队竞技场战斗")}),
                            NewRole = role_trigger:fire([#evt_arena_team_leader_join{}], Role),
                            holiday_return_new:send_return(NewRole, TeamMembers, arena_team),      %% 回归活动任务奖励
                            TeamPid ! combat_action,
                            {ok, NewRole}
                    end;
                _ ->
                    {false, ?T("对手信息已变更")}
            end;
        #arena_team{leader_id = RoleId, is_sign = ?true} ->
            {false, ?T("开战阶段才能挑战对手")};
        #arena_team{leader_id = RoleId, is_sign = ?false} ->
            {false, ?T("队伍报名后才能挑战对手")};
        #arena_team{} ->
            {false, ?T("队长才能挑战对手")};
        _ ->
            {false, ?T("网络繁忙")}
    end.

do_combat(#role{pid = RolePid}, _Flag, AtkPos, _Defense, _Round, APos, BPos, _AStatInfo, _BStatInfo, Arges, Result, _IsAuto) when APos> 3 orelse BPos > 3 ->
    do_combat_over(RolePid, Result, Arges, AtkPos, APos);
do_combat(RoleT = #role{name = Name, combat_type_list = CombatTypeList}, Flag, AtkPos, Defense, Round, APos, BPos, AStatInfo, BStatInfo, Arges = #arena_team_arge{b_team_name = TeamName, a_team_members = ATeamMbers, b_team_members = TeamMenbers}, Result, IsAuto) ->
    CombatType = ?COMBAT_TYPE_ARENA_TEAM,
    Role = util:if_true(Round == 1, RoleT, RoleT#role{combat_pid = 0, combat_type_list = lists:keydelete(CombatType, 1, CombatTypeList)}),
    {ACombatId, FormationType, AtkList, APartnerObjs} = get_atk_fight_object(APos, AtkPos, AStatInfo),
    {BComabtId, BFormationType, DefList, BPartnerObjs} = get_def_fight_object(Role, BPos, Defense, BStatInfo),
    {WinCount, LoseCount} = util:get(arena_team_win_count, {0, 0}),
    if
        APartnerObjs == [], BPartnerObjs == [] ->
            do_combat(Role, Flag, AtkPos, Defense, Round, APos + 1, BPos + 1, AStatInfo, BStatInfo, Arges, Result, IsAuto);
        APartnerObjs == [] -> %% 进攻方没有下一场战斗的数据 则本轮输
            put(arena_team_win_count, {WinCount, LoseCount + 1}),
            do_combat(Role, Flag, AtkPos, Defense, Round, APos + 1, BPos, AStatInfo, BStatInfo, Arges, Result, IsAuto);
        BPartnerObjs == [] -> %% 防守方没有下一场战斗的数据 则本轮赢
            put(arena_team_win_count, {WinCount + 1, LoseCount}),
            do_combat(Role, Flag, AtkPos, Defense, Round, APos, BPos + 1, AStatInfo, BStatInfo, Arges, Result, IsAuto);
        true ->
            %% 客户端字段:能否跳过1队战斗 (0不能  1:能)
            TarName = case lists:keyfind(BPos, #arena_team_member.pos, TeamMenbers) of
                          #arena_team_member{name = NameT} -> NameT;
                          _ -> TeamName
                      end,
            AName = case lists:keyfind(APos, #arena_team_member.pos, ATeamMbers) of
                          #arena_team_member{name = NameT2} -> NameT2;
                          _ -> Name
                      end,
            {ok, CRole0} = role_convert:do(combat_role, Role),
            CRole = CRole0#combat_role{name = AName, conn_pid = 0, group = ?COMBAT_GROUP_A, is_auto = true, is_offline = true, auto_watch_model = ?COMBAT_AUTO_WATCH_MODEL_IN_UI, watching = ?false},
            Args = #{
                on_role_combat_end => {?MODULE, do_next_combat, [{Flag, AtkPos, Defense, Round, APos, BPos,  FormationType, BFormationType, ACombatId, BComabtId, Arges, IsAuto}]}
                ,ext_args => [{cli_ext_args, [Flag]}, {is_show_panel, false}]
                ,formation => [{?COMBAT_GROUP_A, FormationType, 0}, {?COMBAT_GROUP_B, BFormationType, 0}]
                ,target_role_name => TarName, combat_role => CRole, is_robot => IsAuto
            },
            put('is_multiple_combat', ?true),
            case combat_lib:start_combat(Role, CombatType, AtkList, [DefList], Args) of
                {ok, _CombatPid} ->
                    ?DEBUG("do_combat==~ts====~w ~w ~w", [Role#role.name, Round, CombatType, Role#role.combat_type_list]),
                    {ok, Role};
                {false, Err} ->
                    case Result == new_combat of
                        true ->
                            ?ERR("组队竞技场副本进战斗失败:~w", [{Arges#arena_team_arge.b_team_id, Round, APos, BPos, Err}]),
                            erase('is_multiple_combat'),
                            {false, Err};
                        _ ->
                            do_combat(Role, Flag, AtkPos, Defense, Round, APos + 1, BPos + 1, AStatInfo, BStatInfo, Arges, Result, IsAuto)
                    end
            end
    end.

do_combat_over(_RolePid, new_combat, _Arge, _AtkPos, _APos) ->
    erase('is_multiple_combat'),
    ?ERR("组队竞技场副本进战斗失败:~w", [_Arge]),
    {false, ?T("发起挑战失败")};
do_combat_over(RolePid, Result, Arges, AtkPos, APos) ->
    HurtStatistics = case erase(arena_team_hurt_statistics) of
         L = [_ | _] -> L;
         _ -> []
     end,
    {WinCount, LoseCount} = case erase(arena_team_win_count) of
         {WinCountT, LoseT} -> {WinCountT, LoseT};
         _ -> {0, 0}
     end,
    NewArges = Arges#arena_team_arge{
        result = Result
        ,win_count = WinCount
        ,lose_count = LoseCount
        ,all_hurt_statistics = HurtStatistics
    },
    arena_team_mgr:cluster_cast_main(arena_team_mgr, info, [{combat_over, RolePid, NewArges, AtkPos, APos}]),
%%    cluster_dynamic_group:cast_main(?cluster_group_type_normal, arena_team_mgr, info, [{combat_over, RolePid, NewArges, AtkPos, APos}]),
    ok.

do_combat2(Role) ->
    case erase(arena_team_do_combat_arge) of
        {Flag, AtkPos, Defense, Round, APos, BPos, AStatInfo, BStatInfo, Arges, ResultT, IsAuto} ->
            case do_combat(Role, Flag, AtkPos, Defense, Round, APos, BPos, AStatInfo, BStatInfo, Arges, ResultT, IsAuto) of
                {ok, NRole} ->
                    {ok, NRole};
                {ok, NRole, _} ->
                    {ok, NRole};
                _ERR ->
                    ?ERR("[~ts]组队竞技场进战斗失败~w", [Role#role.name, _ERR]),
                    ok
            end;
        _Err ->
            ?ERR("~ts组队竞技场进下一场战斗失败~w", [Role#role.name, _Err]),
            ok
    end.

%% @doc 战斗结束
-spec do_next_combat(#role{}, #combat_result{}, #combat{}, tuple()) -> {ok, #role{}}.
%% @doc 战斗结算处理
do_next_combat(Role = #role{pid = Pid, ui_combat_type = UiCombatType}, CombatResult = #combat_result{hurt_statistics = HurtStatistics, a_stat_info = AStatInfo, b_stat_info = BStatInfo, result = ResultT}, _Combat,
        {Flag, AtkPos, Defense, Round,  APos, BPos, FormationType, BFormationType, ACombatId, BComabtId, Arges, IsAuto}) ->
    put(arena_team_hurt_statistics, [{Round, APos, BPos, HurtStatistics} | util:get(arena_team_hurt_statistics, [])]),

    {OldWinCount, OldLose} = util:get(arena_team_win_count, {0, 0}),
    {WinCount, Lose} =
        case ResultT == ?COMBAT_RESULT_WIN of
            true ->
                put(arena_team_win_count, {OldWinCount + 1, OldLose}),
                {OldWinCount + 1, OldLose};
            _ ->
                put(arena_team_win_count, {OldWinCount, OldLose + 1}),
                {OldWinCount, OldLose + 1}
        end,

    OldRoundLog = util:get(arena_team_round_log, []),
    RoundLog = to_round_log(ACombatId, CombatResult, APos, BPos, BComabtId, FormationType, BFormationType, HurtStatistics),
    put(arena_team_round_log, [{Round, RoundLog} | OldRoundLog]),
    {NewAPos, NewBPos} = util:if_true(ResultT == ?COMBAT_RESULT_WIN, {APos, BPos + 1}, {APos + 1, BPos}),
    case UiCombatType == ?COMBAT_TYPE_ARENA_TEAM of
        true ->
            put(arena_team_do_combat_arge, {Flag, AtkPos, Defense, Round + 1, NewAPos, NewBPos, AStatInfo, BStatInfo, Arges, ResultT, IsAuto}),
%%            sys_conn:pack_send(25216, {?COMBAT_TYPE_ARENA_TEAM, ?true}),
            role:apply(async, Pid, {?MODULE, do_combat2, []}),
            {ok, Role};
        _ ->
            do_combat(Role, Flag, AtkPos, Defense, Round + 1, NewAPos, NewBPos, AStatInfo, BStatInfo, Arges, ResultT, IsAuto)
    end.

%% @doc 战斗结束
-spec combat_over(#role{}, tuple(), tuple(), integer()) -> {ok, #role{}}.
%% @doc 战斗结算处理
combat_over(Role = #role{m_arena_team = #m_arena_team{team_id = TeamId}}, Arges = #arena_team_arge{result = Result, win_count = TeamWinCount}, AtkPos, APos) ->

    sys_conn:pack_send(27253, {Arges}),
    arena_team:cast(by_id, TeamId, {combat_over, #{is_win => Result, atk_pos => AtkPos, a_pos => APos, win_count => TeamWinCount}}),

    {WinCount, LoseCount} = util:get(arena_team_win_count, {0, 0}),
    ReplayList = util:get(arena_team_round_log, []),
    CombatLog = #arena_team_log{b_team_id = TarId = {_, TarSrvId}} = to_combat_log(Role, ReplayList, Arges, WinCount, LoseCount),
    arena_team_mgr:save_log({TeamId, CombatLog}),
    cluster_lib:cast(TarSrvId, arena_team_mgr, save_log, [{TarId, CombatLog}]),
    DefResult = util:if_true(Result =:= ?true, ?false, ?true),
    cluster_lib:cast(TarSrvId, arena_team, cast, [by_id, TarId, {def_combat_over, #{is_win => DefResult}}]),
    erase(arena_team_round_log),
    erase(arena_team_win_count),
    erase(arena_team_hurt_statistics),
    erase(arena_team_do_combat_arge),


    {ok, Role}.

to_round_log(#role{id = RoleId}, CombatResult, ARound, BRound, TarId, FormationType, BFormationType, HurtStatistics) ->
    to_round_log(RoleId, CombatResult, ARound, BRound, TarId, FormationType, BFormationType, HurtStatistics);
to_round_log(RoleId, #combat_result{action_count = ActionCount, replay_id = ReplayId, a_stat_info = AStatInfo, b_stat_info = BStatInfo, result = ResultT}
        , ARound, BRound, TarId, FormationType, BFormationType, HurtStatistics) ->
    {APower, APlist, AEndHp} = to_p_list(AStatInfo),
    {BPower, BPlist, BEndHp} = to_p_list(BStatInfo),
    %% @todo 这里加个录像id引起,因为录像模块在录像id30秒内没引用会删除 lfl.2019.8.31
    combat_replay_mgr:acc_replay_reference(ReplayId),
    #arena_team_replay_info{
        id = ReplayId
        ,round = ActionCount
        ,ret = ResultT
        ,time = date:unixtime()

        ,a_id = RoleId
        ,a_power = APower
        ,a_formation_type = FormationType
        ,a_order = ARound
        ,a_end_hp = AEndHp

        ,b_id = TarId
        ,b_power = BPower
        ,b_formation_type = BFormationType
        ,b_order = BRound
        ,b_end_hp = BEndHp

        ,a_plist = APlist
        ,b_plist = BPlist
        ,ext = [{1, HurtStatistics}]
    }.
to_p_list(StatInfo) ->
    Fun = fun(#{pos := Pos, extra_data:= ExtraData, star := Star, power := Power, lev := Lev, object_bid := ObjectBid, hp := Hp, hp_max := HpMax}, {Acc1, Acc2, Acc3, Acc4}) ->
        ReplayP =
            #arena_team_replay_partner{
                pos = combat_target:logic_pos(Pos)
                ,bid = ObjectBid
                ,lev = Lev
                ,star = Star
                ,skin_id = list_util:keyfind(?FIGHT_OBJECT_EXTRA_SKIN, ExtraData, 0)
                ,ext = [{?FIGHT_OBJECT_EXTRA_RESNATE_LEV, list_util:keyfind(?FIGHT_OBJECT_EXTRA_RESNATE_LEV, ExtraData, 0)}]
            },
        {Acc1+Power, [ReplayP|Acc2], Acc3+Hp, Acc4+HpMax}
          end,
    {AllPower, PList, AllHp, AllMaxHp} = lists:foldl(Fun, {0, [], 0, 0}, StatInfo),
    {AllPower, PList, util:ceil(AllHp*100/AllMaxHp)}.
to_combat_log(_, ReplayList, Arge, WinCount, LoseCount) ->
    ATeamMembers = Arge#arena_team_arge.a_team_members,
    APower = lists:sum([APowerT || #arena_team_member{power = APowerT} <- ATeamMembers]),
    BTeamMembers = Arge#arena_team_arge.b_team_members,
    BPower = lists:sum([BPowerT || #arena_team_member{power = BPowerT} <- BTeamMembers]),
    #arena_team_log{
        atk_id = Arge#arena_team_arge.a_team_id
        ,atk_name = Arge#arena_team_arge.a_team_name
        ,a_score = Arge#arena_team_arge.a_score
        ,a_new_score = Arge#arena_team_arge.a_new_score
        ,a_rank = Arge#arena_team_arge.a_rank
        ,a_new_rank = Arge#arena_team_arge.a_new_rank
        ,a_team_members = ATeamMembers
        ,a_team_power = APower

        ,b_team_id = Arge#arena_team_arge.b_team_id
        ,b_team_name = Arge#arena_team_arge.b_team_name
        ,b_score = Arge#arena_team_arge.b_score
        ,b_new_score = Arge#arena_team_arge.b_new_score
        ,b_rank = Arge#arena_team_arge.b_rank
        ,b_new_rank = Arge#arena_team_arge.b_new_rank
        ,b_team_power = BPower
        ,b_team_members = BTeamMembers

        ,ret = Arge#arena_team_arge.result
        ,win_count = Arge#arena_team_arge.win_count
        ,lose_count = Arge#arena_team_arge.lose_count

        ,replay_list = ReplayList
        ,time = date:unixtime()
    }.

%% 生成战斗数据
get_def_fight_object(Role, BPos, Defense, BStatInfo) ->
    case lists:keyfind(BPos, #arena_team_defense.order, Defense) of
        ArenaTeamDefense = #arena_team_defense{
            formation_type = FormationType
            ,role_lev = RoleLev
            ,role_id = RoleId
            ,hallows_id = HallowsId
            ,hallows_lev = HallowsLev
            ,hallows_skill_lev = HallowsSkillLev
            ,hallows_look_id = HallowsLookId
            ,hallows_lucky = HallowsLucky
            ,hallows_seal = HallowsSeal
            ,hallows_all_look_ids = AllLooksIds
            ,hallows_refine = HallowsRefine

            ,sprite_lev = SpriteLev
            ,sprites = Sprites
            ,sprites_attr = SpriteAttr
            ,partner_infos = PartnerInfo
        } ->
            SpriteObj = sprite_tree:gen_fight_object(RoleLev, SpriteLev, SpriteAttr, Sprites),
            HallowsObj = hallows_lib:gen_def_fight_object(HallowsId, HallowsLev, HallowsSkillLev, HallowsLookId, AllLooksIds, HallowsLucky, HallowsSeal, HallowsRefine),
            PartnerObj = [gen_def_fight_objects_(Info, FormationType, RoleId, Role) || Info <- PartnerInfo],
            PartnerObj1 = combat_attr:calc(PartnerObj, ?COMBAT_TYPE_ARENA_TEAM, ArenaTeamDefense),
            NPartnerObj = add_star_info(BStatInfo, PartnerObj1),
            OtherDefendList = combat_attr:calc(SpriteObj ++ HallowsObj, ?COMBAT_TYPE_ARENA_TEAM, ArenaTeamDefense),
            {RoleId, FormationType, OtherDefendList ++ NPartnerObj , NPartnerObj};
        _ ->
            {{0, <<>>}, 1, [], []}
    end.
gen_def_fight_objects_(#arena_term_partners_info{
        pos = Pos
        ,id = Id
        ,bid = Bid
        ,lev = Lev
        ,star = Star
        ,break_lev = BreakLev
        ,dower_skill = DowerSkill
        ,power = Power

        ,attr = Attr
        ,set_skill = SetSkill
        ,extra = Extra
        ,skin_id = SkinId
    },FormationType, RoleId, Role) ->
    #formation_data{pos = FightPos} = formation_data:get_formation(FormationType),
    Pos1 = list_util:keyfind(Pos, FightPos),
    BaseData = #partner_base_data{} = partner_data:get_base(Bid),
    P0 = partner:init_partner(Role, BaseData, Id, Lev, Star),
    P = partner_lib:calc_attr(Role, P0#partner{break_lev = BreakLev, dower_skill = DowerSkill}),
    P1 = P#partner{use_skin = SkinId, all_attr = Attr, power = Power, lev = Lev, star = Star, break_lev = BreakLev, set_skills = SetSkill, resonate_lev = list_util:keyfind(?FIGHT_OBJECT_EXTRA_RESNATE_LEV, Extra, 0)},
    FO1 = partner_lib:gen_fight_object(RoleId, 0, P1, combat_lib:is_leader(Pos), RoleId, ?true),
    FO1#fight_object{pos = Pos1}.
get_atk_fight_object(APos, AtkPos, AStatInfo) ->
    case lists:keyfind(APos, 1, AtkPos) of
        {APos, RoleId} ->
            case role_robot:get_role(RoleId) of
                {ok, Robot = #role_robot{partners = Partners}} ->
                    #formation_sys{type = FormationType, pos_info = PosInfo, hallows_id = HallowsId} = formation:get_sys_formation(Robot, ?FORMATION_SYS_TYPE_ARENA_TEAM),
                    #formation_data{pos = FightPos} = formation_data:get_formation(FormationType),
                    Fun = fun(#formation_pos{id = Id, pos = Pos}) ->
                        P = lists:keyfind(Id, #partner.id, Partners),
                        FO1 = partner_lib:gen_fight_object(Robot, 0, P, combat_lib:is_leader(Pos), RoleId, ?true),
                        Pos1 = list_util:keyfind(Pos, FightPos),
                        FO1#fight_object{pos = Pos1}
                     end,
                    PartnerObj = [Fun(P) || P <- PosInfo],
                    PartnerObj1 = combat_attr:calc(PartnerObj, ?COMBAT_TYPE_ARENA_TEAM, Robot),
                    NPartnerObj = add_star_info(AStatInfo, PartnerObj1),
                    OtherDefendList = combat_attr:calc(sprite_tree:gen_fight_object_type(Robot, ?FORMATION_SYS_TYPE_ARENA_TEAM) ++ hallows_lib:gen_fight_object(Robot, HallowsId), ?COMBAT_TYPE_ARENA_TEAM, Robot),
                    {RoleId, FormationType,  OtherDefendList ++ NPartnerObj, NPartnerObj};
                _Err ->
                    ?ERR("找不到机器人数据~w err=~w", [RoleId, _Err]),
                    {{0, <<>>}, 1, [], []}
            end;
        _ ->
            {{0, <<>>}, 1, [], []}
    end.

%% 合并上一轮战斗数据
add_star_info([], DefendList) -> DefendList;
add_star_info([#{master_id := MasterId, object_id := Id, hp := Hp, hp_max := HpMax} | T], DefendList) ->
    Fun = fun(FO = #fight_object{object_type = ?FIGHT_TYPE_HALLOWS}) ->
        {true, FO};
        (FO = #fight_object{object_type = ?FIGHT_TYPE_SPRITE}) ->
            {true, FO};
        (FO = #fight_object{master_id = MasterIdT, object_id = IdT, hp_max = HpMax2}) ->
            case  MasterIdT == MasterId andalso IdT == Id of
                true ->
                    {true, FO#fight_object{hp = round(Hp * HpMax2 / HpMax)}};
                _ ->
                    {true, FO}
            end
    end,
    NDefendList = lists:filtermap(Fun, DefendList),
    add_star_info(T, NDefendList).