%%----------------------------------------------------
%% 新版组队竞技场
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(holiday_arena_team_mgr).
-behaviour(gen_server).
-export([call_apply/1, apply/1]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {next_rank = 0}).
-export([
    sync_role/2
    ,do_sync_role/1
    ,update_ets/3
    ,do_apply_quit_team/1
    ,do_apply_team_change_leader/1
]).
-include("common.hrl").
-include("holiday_arena_team.hrl").
-include("cluster_dynamic_group.hrl").
-include("arena.hrl").
-include("role.hrl").
-include("activity.hrl").

%% @doc 同步信息角色
-spec do_apply_quit_team(#role{}) -> ok.
do_apply_quit_team(RoleId) ->
    update_ets(holiday_arena_role_team, RoleId, del_all),
    role_lib:cast(by_id, RoleId, {holiday_arena_team_lib, push_base, []}),
    ok.

%% @doc 同步信息角色
-spec do_apply_team_change_leader(#role{}) -> ok.
do_apply_team_change_leader(NData = #holiday_arena_team_team{id = RoleId}) ->
    update_ets(holiday_arena_role_team, NData, all),
    role_lib:cast(by_id, RoleId, {holiday_arena_team_lib, push_base, []}),
    ok.

%% @doc 同步信息角色
-spec sync_role(#role{}, atom()) -> ok.
sync_role(Role = #role{id = {_, Sid}}, Flag) ->
    case holiday_arena_team_lib:is_open(Role) of
        {true, Period, _} ->
            HolidayRole = holiday_arena_team_db:to_holiday_arena_team_role(Role),
            IsOnline = util:if_true(Flag == off_line, ?false, ?true),
            MainId = holiday_arena_team_db:get_main_id(Sid, Period),
%%            cluster_lib:cast(MainId, ?MODULE, do_sync_role, [HolidayRole#holiday_arena_team_role{is_online = IsOnline}]),
            cluster_lib:cast(MainId, ?MODULE, info, [{do_sync_role, HolidayRole#holiday_arena_team_role{is_online = IsOnline}}]),
            ok;
        _ ->
            skip
    end.
do_sync_role(HolidayRole = #holiday_arena_team_role{id = RoleId, is_online = IsOnline, power = Power, team_power = TeamPower, lev = Lev, name = Name, avatar_bid = AvatarId, face_id = FaceId, face_update_time = FaceUpdateTime, face_file = FaceFile}) ->
    case ets:lookup(holiday_arena_team_role, RoleId) of
        [Data = #holiday_arena_team_role{}] ->
            NData = Data#holiday_arena_team_role{
                lev = Lev
                ,name = Name
                ,power = Power
                ,face_id = FaceId
                ,avatar_bid = AvatarId
                ,team_power = TeamPower
                ,face_update_time = FaceUpdateTime
                ,face_file = FaceFile
                ,is_online = IsOnline
            },
            ets:insert(holiday_arena_team_role, NData),
%%            dets:insert(holiday_arena_team_role, NData),
%%            ets:insert(holiday_arena_team_rank, #holiday_arena_team_rank{rank = Rank, id = RoleId, score = Score, score_lev = ScoreLev, power = Power, score_time = ScoreTime1}),
            ok;
        _ ->
            ets:insert(holiday_arena_team_role, HolidayRole)
    end.

%% @doc  更新ets|dets信息
-spec update_ets(atom(), any(), ets | dets | all) -> ok.
update_ets(Tab, Key, del_all) ->
    ets:delete(Tab, Key),
    dets:delete(Tab, Key);
update_ets(Tab, Data, ets) ->
    ets:insert(Tab, Data);
update_ets(Tab, Data, dets) ->
    dets:insert(Tab, Data);
update_ets(Tab, Data, all) ->
    ets:insert(Tab, Data),
    dets:insert(Tab, Data).

%% @doc 同步操作处理
call_apply({M, F, A}) ->
    call({apply, M, F, A}).

%% @doc 异步操作处理
apply({M, F, A}) ->
    info({apply, M, F, A}).

%% @doc IFNO信息请求
info(Info) -> ?MODULE ! Info.

%% @doc CAST信息请求
cast(Info) -> gen_server:cast(?MODULE, Info).

%% @doc CALL同步调用
call(Info) ->
    ?CALL(?MODULE, Info).

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

init([]) ->
    ?INFO("[~w] 正在启动...", [?MODULE]),
    process_flag(trap_exit, true),

    %% sid-main_id对应表 {{Sid, Period}, MainId}
    d_ets_lib:new_d_ets(holiday_arena_team_main_ids, "dets/holiday_arena_team_main_ids.dets", 1, set),
    d_ets_lib:load_dets_to_ets(holiday_arena_team_main_ids, undefined),

    %% 角色被邀请入队 {role_id， role_id2}
    d_ets_lib:new_ets(holiday_arena_team_invite, 1, bag),

    %% 排行榜
    d_ets_lib:new_ets(holiday_arena_team_rank, #holiday_arena_team_rank.rank, set),

    %% 队员关系:保存保存队友 {role_id, team_role_id, is_leader, is_lock}
    d_ets_lib:new_d_ets(holiday_arena_role_team, "dets/holiday_arena_role_team.dets", #holiday_arena_team_team.id, set),
    d_ets_lib:load_dets_to_ets(holiday_arena_role_team, undefined),

    %% 参赛角色数据
    d_ets_lib:new_d_ets(holiday_arena_team_role, "dets/holiday_arena_team_role.dets", #holiday_arena_team_role.id, set),
    d_ets_lib:load_dets_to_ets(holiday_arena_team_role, undefined),

    %% 角色已申请列表
    d_ets_lib:new_d_ets(holiday_arena_team_invite_join, "dets/holiday_arena_team_invite_join.dets", 1, set),
    d_ets_lib:load_dets_to_ets(holiday_arena_team_invite_join, undefined),

    %% 角色已申请列表
    d_ets_lib:new_d_ets(holiday_arena_team_log, "dets/holiday_arena_team_log.dets", #holiday_arena_team_log.id, set),

    %% 杂项
    d_ets_lib:new_d_ets(holiday_arena_team_other, "dets/holiday_arena_team_other.dets", 1, set),
    d_ets_lib:load_dets_to_ets(holiday_arena_team_other, undefined),

    NextRank = do_init(),

    holiday_arena_team_match_mgr:do_open_match_pro(),

    State = #state{next_rank = NextRank},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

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
        _Reason ->
            ?ERR("消息处理错误, 消息:~w, ~w", [Info, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理[~w]出现异常，需马上上线查看处理"), [Info]), _Reason),
            {noreply, State}
    end.

terminate(_Reason, _State) ->
    dets:insert(holiday_arena_team_main_ids, ets:tab2list(holiday_arena_team_main_ids)),
    dets:insert(holiday_arena_role_team, ets:tab2list(holiday_arena_role_team)),
    dets:insert(holiday_arena_team_role, ets:tab2list(holiday_arena_team_role)),
    dets:insert(holiday_arena_team_invite_join, ets:tab2list(holiday_arena_team_invite_join)),
    dets:insert(holiday_arena_team_log, ets:tab2list(holiday_arena_team_log)),
    dets:insert(holiday_arena_team_other, ets:tab2list(holiday_arena_team_other)),
    ?INFO("关闭完成"),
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

do_handle_call(_Request, _From, State) ->
    {reply, ok, State}.

%% 执行异步方法
do_handle_info({apply, M, F, A}, State) ->
    case util:exec_fun(M, F, [State | A]) of
        {ok, NewState} ->
            {noreply, NewState};
        _Reason ->
            ?ERR("执行方法~w时，返回错误的格式~w", [{M, F}, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理[~w:~w]出现异常，需马上上线查看处理"), [M,F]), _Reason),
            {noreply, State}
    end;

%% gm重新计算排行榜
do_handle_info(gm_calc_rank, State) ->
    List = ets:tab2list(holiday_arena_team_role),
    L2 = util:keys_sort([#holiday_arena_team_role.power, #holiday_arena_team_role.score], [Data|| Data = #holiday_arena_team_role{score_time = TimeTemp} <- List, TimeTemp > 0]),
    L3 = do_calc_rank(L2, 1, []),
    ets:insert(holiday_arena_team_role, L3),
    dets:insert(holiday_arena_team_role, L3),
    ets:delete_all_objects(holiday_arena_team_rank),
    NextRank = do_init(),
    {noreply, State#state{next_rank = NextRank}};

%% 同步角色数据
do_handle_info({do_sync_role, HolidayRole = #holiday_arena_team_role{id = RoleId, is_online = IsOnline, power = Power, team_power = TeamPower, lev = Lev, name = Name, avatar_bid = AvatarId, face_id = FaceId, face_update_time = FaceUpdateTime, face_file = FaceFile}}, State) ->
    case ets:lookup(holiday_arena_team_role, RoleId) of
        [Data = #holiday_arena_team_role{}] ->
            NData = Data#holiday_arena_team_role{
                lev = Lev
                ,name = Name
                ,power = Power
                ,face_id = FaceId
                ,avatar_bid = AvatarId
                ,team_power = TeamPower
                ,face_update_time = FaceUpdateTime
                ,face_file = FaceFile
                ,is_online = IsOnline
            },
            ets:insert(holiday_arena_team_role, NData),
            ok;
        _ ->
            ets:insert(holiday_arena_team_role, HolidayRole)
    end,
    {noreply, State};

%% 中央服连接成功
do_handle_info(cluster_ready, State) ->
    ?INFO("中央服连接成功, 同步赛季周期和状态"),
    cluster_lib:cast(center, c_holiday_arena_team_mgr, info, [{update_period_info, self()}]),
    {noreply, State};

%% 中央服同步周期、状态
do_handle_info({update_period_info, StateName, Period}, State) ->
    ?INFO("中央服同步赛季周期和状态:~w", [{Period, StateName}]),
    LimitOpenDay = holiday_arena_team_data:get_const(team_open_day),
    SrvOpenDay = date:open_srv_day(),
    case SrvOpenDay >= LimitOpenDay of
        true when StateName == open ->
            SrvOpenTime = sys_env:get(open_timestamp),
            LimitOpenSrvTime = date:parse_time(holiday_arena_team_data:get_const(team_service_time)),
            case SrvOpenTime > LimitOpenSrvTime of
                true ->
                    ?INFO("不符合开启条件:~w", [{SrvOpenTime, LimitOpenSrvTime}]),
                    activity_global:set_and_push(?activity_icon_holiday_arena_team, ?activity_status_end, []),
                    sys_env:save(holiday_arena_team_info, {Period, idle, 0}),
                    {noreply, State};
                _ ->
                    EndTime = case StateName == open of
                                  true -> get_end_time(Period);
                                  _ -> 0
                              end,
                    sys_env:save(holiday_arena_team_info, {Period, StateName, EndTime}),
                    case StateName of
                        open ->
                            activity_global:set_and_push(?activity_icon_holiday_arena_team, ?activity_status_start, []);
                        _ ->
                            activity_global:set_and_push(?activity_icon_holiday_arena_team, ?activity_status_end, [])
                    end,
                    {noreply, State}
            end;
        _ ->
            activity_global:set_and_push(?activity_icon_holiday_arena_team, ?activity_status_end, []),
            SrvOpenTime = sys_env:get(open_timestamp),
            LimitOpenSrvTime = date:parse_time(holiday_arena_team_data:get_const(team_service_time)),
            case SrvOpenTime =< LimitOpenSrvTime of
                true ->
                    case holiday_arena_team_data:get_period_info(Period) of
                        {StartTimeT, EndTimeT} ->
                            StartTime = date:parse_time(StartTimeT),
                            EndTime = date:parse_time(EndTimeT),
                            Now = date:unixtime(),
                            case Now >= StartTime andalso Now =< EndTime of
                                true ->
                                    NextTime = date:next_diff({23,30,0}),
                                    ?INFO("本赛季要开启 设置下一个23点30分0秒进行再次判断:~w", [{SrvOpenDay, LimitOpenDay}]),
                                    util:set_ms_timer(day_check_open, NextTime * 1000, {day_check_open, Period});
                                _ ->
                                    ?INFO("不在活动时间内，不开启:~w", [{Period, SrvOpenDay, LimitOpenDay, StartTime, EndTime}]),
                                    skip
                            end;
                        _ ->
                            ?INFO("找不到活动配置，不开启:~w", [{Period, SrvOpenDay, LimitOpenDay}]),
                            skip
                    end;
                _ ->
                    ?INFO("不符合活动开启条件，不开启:~w", [{Period, SrvOpenDay, LimitOpenDay}]),
                    skip
            end,
            sys_env:save(holiday_arena_team_info, {Period, StateName, 0}),
            {noreply, State}
    end;

%% 组队校验
do_handle_info({apply_invite, RoleId, TarRoleId}, State) ->
    HasTeam1 = holiday_arena_team_db:has_team(RoleId),
    HasTeam2 = holiday_arena_team_db:has_team(TarRoleId),
    if
        HasTeam1 == true ->
            role_lib:cast(by_id, RoleId, {holiday_arena_team_lib, handle_apply_invite, [{false, ?T("已有队伍")}]});
        HasTeam2 == true ->
            role_lib:cast(by_id, RoleId, {holiday_arena_team_lib, handle_apply_invite, [{false, ?T("对方已有队伍")}]});
        true ->
            Team1 = #holiday_arena_team_team{id = RoleId, team_role_id = TarRoleId, is_leader = ?false, pos = 2},
            update_ets(holiday_arena_role_team, Team1, all),
            Team2 = #holiday_arena_team_team{id = TarRoleId, team_role_id = RoleId, is_leader = ?true, pos = 1},
            update_ets(holiday_arena_role_team, Team2, all),
            cluster_lib:cast(element(2, RoleId), ?MODULE, update_ets, [holiday_arena_role_team, Team1, all]),
            cluster_lib:cast(element(2, TarRoleId), ?MODULE, update_ets, [holiday_arena_role_team, Team2, all]),
            cluster_lib:cast(element(2, TarRoleId), ?MODULE, update_ets, [holiday_arena_role_team, Team2, all]),

            catch cluster_lib:cast(element(2, RoleId), room_feat_mgr, info, [{holiday_arena_team_join_team, RoleId}]),  %% 结算成就触发
            catch cluster_lib:cast(element(2, TarRoleId), room_feat_mgr, info, [{holiday_arena_team_join_team, TarRoleId}]),  %% 结算成就触发

            role_lib:cast(by_id, TarRoleId, {holiday_arena_team_lib, handle_apply_invite, [{tar_true, RoleId}]}),
            role_lib:cast(by_id, RoleId, {holiday_arena_team_lib, handle_apply_invite, [{true, TarRoleId}]})
    end,
    {noreply, State};

%% 开始匹配 锁定队伍
do_handle_info({match_lock, RoleId, TimeOut}, State) ->
    case ets:lookup(holiday_arena_role_team, RoleId) of
        [Data = #holiday_arena_team_team{team_role_id = TarRoleId} | _] ->
            case ets:lookup(holiday_arena_role_team, TarRoleId) of
                [TarData = #holiday_arena_team_team{} | _] ->
                    Now = date:unixtime(),
                    EndTime = Now + TimeOut,
                    NData = Data#holiday_arena_team_team{is_lock = ?true, match_time = EndTime},
                    update_ets(holiday_arena_role_team, NData, all),
                    NTarData = TarData#holiday_arena_team_team{is_lock = ?true, match_time = EndTime},
                    update_ets(holiday_arena_role_team, NTarData, all),
                    cluster_lib:cast(element(2, RoleId), ?MODULE, update_ets, [holiday_arena_role_team, NData, all]),
                    cluster_lib:cast(element(2, TarRoleId), ?MODULE, update_ets, [holiday_arena_role_team, NTarData, all]),
                    ok;
                _ ->
                    ?ERR("队伍数据异常,找不到队友的数据:~w", [{RoleId, TarRoleId}]),
                    ok
            end;
        _ ->
            ok
    end,
    {noreply, State};

%% 队伍解锁
do_handle_info({match_unlock, RoleId}, State) ->
    case ets:lookup(holiday_arena_role_team, RoleId) of
        [Data = #holiday_arena_team_team{team_role_id = TarRoleId} | _] ->
            case ets:lookup(holiday_arena_role_team, TarRoleId) of
                [TarData = #holiday_arena_team_team{} | _] ->
                    NData = Data#holiday_arena_team_team{is_lock = ?false, match_time = 0},
                    update_ets(holiday_arena_role_team, NData, all),
                    NTarData = TarData#holiday_arena_team_team{is_lock = ?false, match_time = 0},
                    update_ets(holiday_arena_role_team, NTarData, all),
                    cluster_lib:cast(element(2, RoleId), ?MODULE, update_ets, [holiday_arena_role_team, NData, all]),
                    cluster_lib:cast(element(2, TarRoleId), ?MODULE, update_ets, [holiday_arena_role_team, NTarData, all]),
                    ok;
                _ ->
                    ?ERR("队伍数据异常,找不到队友的数据:~w", [{RoleId, TarRoleId}]),
                    ok
            end;
        _ ->
            ok
    end,
    {noreply, State};

%% 离队校验
do_handle_info({quit_team, RoleId, ConnPid, RolePid}, State) ->
    Now = date:unixtime(),
    case ets:lookup(holiday_arena_role_team, RoleId) of
        [#holiday_arena_team_team{is_lock = ?true, match_time = EndTime} | _] when EndTime >= Now ->
            sys_conn:pack_send(ConnPid, 29006, {?false, ?T("队伍正在匹配中或战斗中，暂时无法退出队伍，请稍后再试！")}),
            ok;
        [#holiday_arena_team_team{team_role_id = TarRoleId} | _] ->
            update_ets(holiday_arena_role_team, RoleId, del_all),
            update_ets(holiday_arena_role_team, TarRoleId, del_all),
            cluster_lib:cast(element(2, RoleId), ?MODULE, do_apply_quit_team, [RoleId]),
            cluster_lib:cast(element(2, TarRoleId), ?MODULE, do_apply_quit_team, [TarRoleId]),
%%            cluster_lib:cast(element(2, RoleId), ?MODULE, update_ets, [holiday_arena_role_team, RoleId, del_all]),
%%            cluster_lib:cast(element(2, TarRoleId), ?MODULE, update_ets, [holiday_arena_role_team, TarRoleId, del_all]),
%%            role_lib:cast(by_pid, RolePid, {holiday_arena_team_lib, push_base, []}),
%%            role_lib:cast(by_id, TarRoleId, {holiday_arena_team_lib, push_base, []}),
            sys_conn:pack_send(ConnPid, 29006, {?false, ?T("已退出组队")}),
            ok;
        _ ->
            sys_conn:pack_send(ConnPid, 29006, {?false, ?T("当前没有队伍")}),
            ok
    end,
    {noreply, State};

%% 转让队长
do_handle_info({team_change_leader, RoleId, TarRoleId, ConnPid, RolePid}, State) ->
    Now = date:unixtime(),
    case ets:lookup(holiday_arena_role_team, RoleId) of
        [#holiday_arena_team_team{is_lock = ?true, match_time = EndTime} | _] when EndTime >= Now ->
            sys_conn:pack_send(ConnPid, 29007, {?false, ?T("队伍正在匹配中或战斗中，暂时无法转让队长，请稍后再试！")}),
            ok;
        [#holiday_arena_team_team{is_leader = ?false} | _] ->
            sys_conn:pack_send(ConnPid, 29007, {?false, ?T("只有队长才能转让")}),
            ok;
        [Data = #holiday_arena_team_team{team_role_id = TarRoleId} | _] ->
            case ets:lookup(holiday_arena_role_team, TarRoleId) of
                [TarData = #holiday_arena_team_team{} | _] ->
                    NData = Data#holiday_arena_team_team{is_leader = ?false, is_lock = ?false},
                    update_ets(holiday_arena_role_team, NData, all),
                    NTarData = TarData#holiday_arena_team_team{is_leader = ?true, is_lock = ?false},
                    update_ets(holiday_arena_role_team, NTarData, all),
                    cluster_lib:cast(element(2, RoleId), ?MODULE, do_apply_team_change_leader, [NData]),
                    cluster_lib:cast(element(2, TarRoleId), ?MODULE, do_apply_team_change_leader, [NTarData]),
%%                    cluster_lib:cast(element(2, RoleId), ?MODULE, update_ets, [holiday_arena_role_team, NData, all]),
%%                    cluster_lib:cast(element(2, TarRoleId), ?MODULE, update_ets, [holiday_arena_role_team, NTarData, all]),
                    sys_conn:pack_send(ConnPid, 29007, {?false, ?T("已转让队长")}),
%%                    role_lib:cast(by_pid, RolePid, {holiday_arena_team_lib, push_base, []}),
%%                    role_lib:cast(by_id, TarRoleId, {holiday_arena_team_lib, push_base, []}),

                    ok;
                _ ->
                    ?ERR("队伍信息异常, 找不到队友的队伍关系数据:~w", [{RoleId, TarRoleId}]),
                    sys_conn:pack_send(ConnPid, 29007, {?false, ?T("转让队长失败")}),
                    ok
            end;
        [_ | _] ->
            sys_conn:pack_send(ConnPid, 29007, {?false, ?T("参数错误")}),
            ok;
        _ ->
            sys_conn:pack_send(ConnPid, 29007, {?false, ?T("当前没有队伍")}),
            ok
    end,
    {noreply, State};

%% 每天定时判断是否将要开启，如果是则进行数据准备
do_handle_info({day_check_open, Period}, State) ->
    LimitOpenDay = holiday_arena_team_data:get_const(team_open_day),
    SrvOpenDay = date:open_srv_day(),
    case SrvOpenDay == (LimitOpenDay - 1) of
        true ->
            case holiday_arena_team_data:get_period_info(Period) of
                {StartTimeT, EndTimeT} ->
                    StartTime = date:parse_time(StartTimeT),
                    EndTime = date:parse_time(EndTimeT),
                    Now = date:unixtime(),
                    case Now >= StartTime andalso Now =< EndTime of
                        true ->
                            ?INFO("符合开服条件判断, 进行数据采集, 本服将在下一个0点开启活动:~w", [{SrvOpenDay, LimitOpenDay}]),
                            NextTime = date:next_diff({0, 0, 1}),
                            do_calc_data(),
                            util:set_ms_timer(do_open, NextTime * 1000, {synv_period_info, open, Period});
                        _ ->
                            ?INFO("错误的消息，活动不开启:~w", [{Period, SrvOpenDay, LimitOpenDay, StartTime, EndTime}]),
                            skip
                    end;
                _ ->
                    ?INFO("错误的消息，活动不开启:~w", [{Period, SrvOpenDay, LimitOpenDay}]),
                    skip
            end;
        _ ->
            NextTime = date:next_diff({23,30,0}),
            ?INFO("不符合开服条件判断, 设置下一个23点30分0秒进行再次判断:~w", [{SrvOpenDay, LimitOpenDay}]),
            util:set_ms_timer(day_check_open, NextTime * 1000, {day_check_open, Period})
    end,
    {noreply, State};

%% 中央服广播周期变化:空闲期
do_handle_info({synv_period_info, idle, Period}, State) ->
    ?INFO("活动组队竞技场已结束:~w", [Period]),
    Sid = sys_lib:srv_id(),
    %% 执行一次结算
    case sys_env:get({holiday_arena_team_is_award, Period}) of
        true ->
            ?INFO("活动组队竞技场已结算过奖励"),
            skip;
        _ ->
%%            do_award(),
            sys_env:save({holiday_arena_team_is_award, Period}, true)
    end,
    activity_global:set_and_push(?activity_icon_holiday_arena_team, ?activity_status_end, []),
    sys_env:save(holiday_arena_team_info, {Period, idle, 0}),
    role_group:apply(world, {holiday_arena_team_lib, do_close_fire, []}),
    {noreply, State};

%% 中央服广播周期变化:数据准备期
do_handle_info({synv_period_info, check, Period}, State) ->
    ?INFO("活动组队竞技场进入数据采集期:~w", [Period]),
    do_init_data(),
    SrvOpenTime = sys_env:get(open_timestamp),
    LimitOpenSrvTime = date:parse_time(holiday_arena_team_data:get_const(team_service_time)),
    case SrvOpenTime > LimitOpenSrvTime of
        true ->
            ?INFO("不符合开启条件:~w", [{SrvOpenTime, LimitOpenSrvTime}]),
            skip;
        _ ->
            LimitOpenDay = holiday_arena_team_data:get_const(team_open_day),
            SrvOpenDay = date:open_srv_day(),

            %% 计算主服 并且把主服数据同步到中央服
            Sid = sys_lib:srv_id(),
            FullIds = sys_lib:srv_full_id(),
            AllSids = [Sid | lists:delete(Sid, FullIds)],
            {MainId, MainList} = case SrvOpenDay >= LimitOpenDay of
                         true ->
                             case cluster_dynamic_group:get_group(1) of
                                 {true, #cluster_dynamic_local_group{main = MainSrvId, list = MainListT}} when MainSrvId =/= undefined ->
                                     {MainSrvId, MainListT};
                                 _ ->
                                     {Sid, [Sid]}
                             end;
                         _ ->
                             {Sid, [Sid]}
                     end,
            sys_env:save(holiday_arena_team_info, {Period, check, 0}),
            MainInfo = [{{SidT, Period}, MainId} || SidT <- AllSids],
            ets:insert(holiday_arena_team_main_ids, MainInfo),
            dets:insert(holiday_arena_team_main_ids, MainInfo),
            cluster_lib:cast(center, c_holiday_arena_team_mgr, update_ets, [c_holiday_arena_team_main_ids, MainInfo, all]),
            ets:insert(holiday_arena_team_other, {main_list, MainList}),        %% 用于匹配/查找时 从这几个服中查找
            dets:insert(holiday_arena_team_other, {main_list, MainList}),       %% 用于匹配/查找时 从这几个服中查找
            ?INFO("主服为:~w", [MainId]),

            case SrvOpenDay >= LimitOpenDay of
                true ->
                    ?INFO("符合开服条件判断, 进行数据采集:~w", [{SrvOpenDay, LimitOpenDay}]),
                    do_calc_data();
                _ ->
                    NextTime = date:next_diff({23,30,0}),
                    ?INFO("不符合开服条件判断, 设置下一个23点30分0秒进行再次判断:~w", [{SrvOpenDay, LimitOpenDay}]),
                    util:set_ms_timer(day_check_open, NextTime * 1000, {day_check_open, Period})
            end
    end,
    {noreply, State};
%% 中央服广播周期变化:开启阶段
do_handle_info({synv_period_info, open, Period}, State) ->
    ?INFO("活动组队竞技场开启赛季新周期:~w", [Period]),
    SrvOpenTime = sys_env:get(open_timestamp),
    LimitOpenSrvTime = date:parse_time(holiday_arena_team_data:get_const(team_service_time)),
    case SrvOpenTime > LimitOpenSrvTime of
        true ->
            ?INFO("不符合开启条件:~w", [{SrvOpenTime, LimitOpenSrvTime}]),
            {noreply, State};
        _ ->
            LimitOpenDay = holiday_arena_team_data:get_const(team_open_day),
            SrvOpenDay = date:open_srv_day(),
            case SrvOpenDay >= LimitOpenDay of
                true ->
                    List = ets:tab2list(holiday_arena_team_role),
                    ets:insert(holiday_arena_team_role, List),
                    dets:insert(holiday_arena_team_role, List),

                    BasePower = calc_base_power(List),
                    ets:insert(holiday_arena_team_other, {base_power, BasePower}),
                    dets:insert(holiday_arena_team_other, {base_power, BasePower}),

                    NextRank = 1,

                    EndTime = get_end_time(Period),
                    sys_env:save(holiday_arena_team_info, {Period, open, EndTime}),
                    role_group:apply(world, {holiday_arena_team_lib, do_open_fire, []}),
                    activity_global:set_and_push(?activity_icon_holiday_arena_team, ?activity_status_start, []),
                    {noreply, State#state{next_rank = NextRank}};
                _ ->
                    ?INFO("不符合开服条件判断, 忽略本次开启信息:~w", [{SrvOpenDay, LimitOpenDay}]),
                    {noreply, State}
            end
    end;

%% 保存参赛人员数据
do_handle_info({update_role, HolidayArenaTeamRole, InitScore, InitScoreLev}, State) ->
    ets:insert(holiday_arena_team_role, HolidayArenaTeamRole#holiday_arena_team_role{score = InitScore, score_lev = InitScoreLev}),
    {noreply, State};

%% 上报初始化数据
do_handle_info(do_init_role_data, State) ->
    case get(do_init_role_data) of
        [R = #arena_role{id = RoleId, rank = Rank} | Other] ->
            HolidayArenaTeamRole = holiday_arena_team_db:to_holiday_arena_team_role(R),
            Sid = sys_lib:srv_id(),
            {Period, _, _} = sys_env:get(holiday_arena_team_info),
            MainId = holiday_arena_team_db:get_main_id(Sid, Period),
            {InitScore, InitScoreLev} = holiday_arena_team_data:get_init_score(Rank),
            cluster_lib:cast(MainId, ?MODULE, info, [{update_role, HolidayArenaTeamRole, InitScore, InitScoreLev}]),
            put(do_init_role_data, Other),
            put(do_init_role_score_data, [{RoleId, {InitScore, InitScoreLev}} | util:get(do_init_role_score_data, [])]),
            util:set_ms_timer(do_init_role_data, util:rand(200, 800), do_init_role_data);
        _ ->
            ?INFO("活动组队竞技场初始化数据完成"),
            erase(do_init_role_data),
            L = util:get(do_init_role_score_data, []),
            erase(do_init_role_score_data),
            ets:insert(holiday_arena_team_other, {init_role_score_data, L}),
            dets:insert(holiday_arena_team_other, {init_role_score_data, L}),
            skip
    end,
    {noreply, State};

%% 玩家战斗结算
do_handle_info({combat_over, ArgMaps = #{is_win := Result,  team_role_id := TeamRoleId, all_power := AllPower, role_pid := RolePid, id := RoleId, tar_role_id := TarRoleId, tar_score_info := {TarRank, TarScore, TarScoreLev}}}, State) ->
    HolidayRole = #holiday_arena_team_role{rank = ARank, score = Score, score_lev = ScoreLev} = holiday_arena_team_db:get_team_role(RoleId),
    #holiday_arena_team_role{rank = BRank, score = BScore} = case TarRoleId of
                                                                 {_, <<"robot">>} -> #holiday_arena_team_role{};
                                                                 _ -> holiday_arena_team_db:get_team_role(TarRoleId)
                                                             end,

    {_, NewState} = calc_score_change(HolidayRole, State, TarScore, Result, AllPower),
    {NewState2, TeamRank, TeamRankScore} =
    case holiday_arena_team_db:get_team_role(TeamRoleId) of
        HolidayRole2 = #holiday_arena_team_role{id = TeamRoleId, rank = TeamRankT, score = TeamRankScoreT} ->
            catch cluster_lib:cast(element(2, TeamRoleId), room_feat_mgr, info, [{holiday_arena_team_combat_over, TeamRoleId, Result}]),  %% 结算成就触发
            {_, NewStateT} = calc_score_change(HolidayRole2, NewState, TarScore, Result, AllPower),
            {NewStateT, TeamRankT, TeamRankScoreT};
        _ -> {NewState, 0, 1000}
    end,
    {NewTeamRank, NewTeamRankScore} =
        case holiday_arena_team_db:get_team_role(TeamRoleId) of
            #holiday_arena_team_role{rank = TeamRankT2, score = TeamRankScoreT2} ->
                {TeamRankT2, TeamRankScoreT2};
            _ -> {0, 1000}
        end,

    do_save_update(),

    #holiday_arena_team_role{rank = NewRank, score = NewScore, score_lev = NewScoreLev} = holiday_arena_team_db:get_team_role(RoleId),
    #holiday_arena_team_role{rank = NewBRank, score = NewBScore} = case TarRoleId of
                                                                       {_, <<"robot">>} -> #holiday_arena_team_role{};
                                                                       _ -> holiday_arena_team_db:get_team_role(TarRoleId)
                                                                   end,
    ?DEBUG("组队竞技场积分计算:~w", [{Result, ARank, Score, ScoreLev, TarScore, NewRank, NewScore, NewScoreLev}]),
    role:apply(async, RolePid, {holiday_arena_team_lib, apply_do_combat_over, [ArgMaps#{my_score_info => {ARank, Score, ScoreLev},
        my_new_score_info => {NewRank, NewScore, NewScoreLev}, tar_new_score_info => {BRank, NewBRank, BScore, NewBScore},
        team_role_score_info => {TeamRank, NewTeamRank, TeamRankScore, NewTeamRankScore}}]}),

    catch cluster_lib:cast(element(2, RoleId), room_feat_mgr, info, [{holiday_arena_team_combat_over, RoleId, Result}]),  %% 结算成就触发

    {noreply, NewState2};

%% 增加日志
do_handle_info({add_log, RoleId, LogData = #holiday_arena_team_log{atk_id = Id = {_, Sid}, replay_list = ReplayList}}, State) ->
    #role_holiday_arena_team_log{list = Logs} = holiday_arena_team_db:get_role_log(RoleId),
    LogId = case Logs of
                [#holiday_arena_team_log{id = LogId1} | _] when LogId1 < 100 -> LogId1 + 1;
                _ -> 1
            end,
    NewLogData = LogData#holiday_arena_team_log{id = LogId},
    case RoleId == Id of
        true -> skip;
        _ ->
            [cluster_lib:cast(Sid, combat_replay_mgr, acc_replay_reference, [Temp]) || {_, #holiday_arena_team_log_info{id = Temp}} <- ReplayList]
    end,
    {NewLogs, DelLogs} = list_util:split(100, [NewLogData | Logs]),
    [[big_world_lib:cast({big_world, Sid2}, combat_replay_mgr, dec_replay_reference, [Temp])||{_, #holiday_arena_team_log_info{id = Temp}} <- ReplayListT] || #holiday_arena_team_log{atk_id = {_, Sid2}, replay_list = ReplayListT} <- DelLogs],
    ets:insert(holiday_arena_team_log, #role_holiday_arena_team_log{id = RoleId, list = NewLogs}),
    {noreply, State};

do_handle_info(_Info, State) ->
    ?DEBUG("被忽略的消息:~w", [_Info]),
    {noreply, State}.

%% 赛季数据初始化
do_init_data() ->
    ?INFO("活动组队竞技场清除旧数据"),
    ets:delete_all_objects(holiday_arena_team_invite),
    ets:delete_all_objects(holiday_arena_team_rank),
    ets:delete_all_objects(holiday_arena_role_team),
    dets:delete_all_objects(holiday_arena_role_team),
    ets:delete_all_objects(holiday_arena_team_role),
    dets:delete_all_objects(holiday_arena_team_role),
    ets:delete_all_objects(holiday_arena_team_invite_join),
    dets:delete_all_objects(holiday_arena_team_invite_join),
    ets:delete_all_objects(holiday_arena_team_log),
    dets:delete_all_objects(holiday_arena_team_log),
    ok.

%% 采集初始数据 获取竞技场前X名的数据 同步到主服和本地服
do_calc_data() ->
    RankList = arena_lib:list_rank(holiday_arena_team_data:get_const(team_people_number)),
    ets:insert(holiday_arena_team_other, {init_role_data, RankList}),
    dets:insert(holiday_arena_team_other, {init_role_data, RankList}),
    put(do_init_role_data, RankList),
    ?INFO("活动组队竞技场开始初始化数据:~w", [length(RankList)]),
    util:set_ms_timer(do_init_role_data, util:rand(1, 200), do_init_role_data).

%% 获取结束时间
get_end_time(Period) ->
    {_, EndTime} = holiday_arena_team_data:get_period_info(Period),
    date:parse_time(EndTime).

%% @doc 初始化处理
do_init() ->
    Fun = fun(#holiday_arena_team_role{id = RoleId, rank = Rank, score = Score, score_lev = ScoreLev, score_time = ScoreTime, power = Power}, Rank1) ->
        case Rank > 0 of
            true -> ets:insert(holiday_arena_team_rank, #holiday_arena_team_rank{rank = Rank, score = Score, score_lev = ScoreLev, id = RoleId, power = Power, score_time = ScoreTime});
            _ -> skip
        end,
        max(Rank, Rank1)
    end,
    ets:foldl(Fun, 0, holiday_arena_team_role) + 1.

%% @doc 更新竞技排行榜
update_rank(ArenaRole = #holiday_arena_team_role{rank = 0}, ChangeScore, State = #state{next_rank = NextRank}) -> %% 原来并不在榜上
    {ok, #holiday_arena_team_role{rank = NewRank}} = do_update_rank(ArenaRole#holiday_arena_team_role{rank = NextRank}, 0),
    {noreply, State#state{next_rank = NextRank + 1}};
update_rank(ArenaRole = #holiday_arena_team_role{id = RoleId, name = Name, rank = OldRank}, ChangeScore, State = #state{next_rank = NextRank}) -> %% 原来就在榜上
    {ok, #holiday_arena_team_role{rank = NewRank}} = do_update_rank(ArenaRole, ChangeScore),
    NewNextRank = util:if_true(NewRank =:= 0, NextRank - 1, NextRank),
    {noreply, State#state{next_rank = NewNextRank}}.

do_update_rank(ArenaRole = #holiday_arena_team_role{rank = 1, id = RoleId2, power = Power, score = Score2, score_time = ScoreTime, score_lev = ScoreLev}, ChangeScore) when ChangeScore >= 0 ->
    ets:insert(holiday_arena_team_role, ArenaRole),
    ets:insert(holiday_arena_team_rank, #holiday_arena_team_rank{rank = 1, id = RoleId2, score = Score2, score_time = ScoreTime, score_lev = ScoreLev, power = Power}),
    put(holiday_arena_team_update_role, [RoleId2 | util:get(holiday_arena_team_update_role, [])]),
    {ok, ArenaRole};
do_update_rank(ArenaRole = #holiday_arena_team_role{rank = Rank, id = RoleId, score = Score, score_lev = ScoreLev, power = Power1, score_time = ScoreTime1}, ChangeScore) when ChangeScore >= 0 -> %% 加分 排名向上尝试
    case ets:lookup(holiday_arena_team_rank, Rank - 1) of
        [#holiday_arena_team_rank{id = RoleId2, score = Score2, score_lev = ScoreLev2, power = Power2, score_time = ScoreTime2}] when Score > Score2 orelse (Score == Score2 andalso Power1 > Power2)->
            ets:insert(holiday_arena_team_rank, #holiday_arena_team_rank{rank = Rank, id = RoleId2, score = Score2, score_lev = ScoreLev2, power = Power2, score_time = ScoreTime2}),
            ets:update_element(holiday_arena_team_role, RoleId2, {#holiday_arena_team_role.rank, Rank}),
            put(holiday_arena_team_update_role, [RoleId2 | util:get(holiday_arena_team_update_role, [])]),
            do_update_rank(ArenaRole#holiday_arena_team_role{rank = Rank - 1}, ChangeScore);
        _ ->
            ets:insert(holiday_arena_team_role, ArenaRole),
            ets:insert(holiday_arena_team_rank, #holiday_arena_team_rank{rank = Rank, id = RoleId, score = Score, score_lev = ScoreLev, power = Power1, score_time = ScoreTime1}),
            put(holiday_arena_team_update_role, [RoleId | util:get(holiday_arena_team_update_role, [])]),
            {ok, ArenaRole}
    end;
do_update_rank(ArenaRole = #holiday_arena_team_role{rank = Rank, id = RoleId, score = Score, score_lev = ScoreLev, power = Power1, score_time = ScoreTime1}, ChangeScore) -> %% 扣分 排名向下尝试
    case ets:lookup(holiday_arena_team_rank, Rank + 1) of
        [#holiday_arena_team_rank{id = RoleId2, score = Score2, score_lev = ScoreLev2, power = Power2, score_time = ScoreTime2}] when Score < Score2 orelse (Score == Score2 andalso Power1 < Power2) ->
            ets:insert(holiday_arena_team_rank, #holiday_arena_team_rank{rank = Rank, id = RoleId2, score = Score2, score_lev = ScoreLev2, power = Power2, score_time = ScoreTime2}),
            ets:update_element(holiday_arena_team_role, RoleId2, {#holiday_arena_team_role.rank, Rank}),
            put(holiday_arena_team_update_role, [RoleId2 | util:get(holiday_arena_team_update_role, [])]),
            do_update_rank(ArenaRole#holiday_arena_team_role{rank = Rank + 1}, ChangeScore);
        _ ->
            ets:insert(holiday_arena_team_role, ArenaRole),
            ets:insert(holiday_arena_team_rank, #holiday_arena_team_rank{rank = Rank, id = RoleId, score = Score, score_lev = ScoreLev, power = Power1, score_time = ScoreTime1}),
            put(holiday_arena_team_update_role, [RoleId | util:get(holiday_arena_team_update_role, [])]),
            {ok, ArenaRole}
    end.

%% @doc 发放结算奖励
do_award() ->
    AwardRankList = lists:keysort(1, holiday_arena_team_data:get_ward_ranks()),
    do_award(AwardRankList).
do_award([]) -> [];
do_award([{StartRank, EndRank, Award} | AwardRankList]) ->
    case do_award(StartRank, EndRank, Award) of
        finish ->
            ok;
        _ ->
            ?INFO("开始处理排行奖励发放~w", [{StartRank, EndRank}]),
            do_award(AwardRankList)
    end.
do_award(StartRank, EndRank, _Award) when StartRank > EndRank -> ok;
do_award(StartRank, EndRank, Award) ->
    case  holiday_arena_team_db:rank_id(StartRank) of
        {ok, Id} ->
            Title = ?T("协力段位赛排行奖励发放"),
            {MailAssets, MailItems} = format:split_assets_items(Award),
            Content = color:msg(?T("亲爱的冒险者大人，您在本次的协力段位赛中取得了第~ts名的好成绩，以下是您的排名奖励，期待您在下次的活动中取得更好的成绩！"), [{green,StartRank}]),
            Mail = {Title, Content, MailAssets, MailItems, util:fbin(?LS("协力段位赛排行奖励发放"), [])},
            mail:send(Id, Mail),
            ?INFO("组队竞技场发放奖励:~w", [{StartRank, Id}]),
%%            arena_team:cast(by_id, TeamId, {rank_award, StartRank, Award}),
            do_award(StartRank + 1, EndRank, Award);
        _ ->
            ?INFO("开始处理排行奖励发放结束~w", [StartRank]),
            finish
    end.

%% @doc 计算初始排名
do_init_rank(L2, Rank, MaxRank, L) when Rank > MaxRank -> L ++ L2;
do_init_rank([], _Rank, _MaxRank, L) -> L;
do_init_rank([Data | L2], Rank, MaxRank, L) ->
    NewData = Data#holiday_arena_team_role{rank = Rank},
    do_init_rank(L2, Rank, MaxRank, [NewData | L]).

%% @doc 计算标准战力
calc_base_power([]) -> 0;
calc_base_power(L) ->
    L1 = lists:reverse(lists:keysort(#holiday_arena_team_role.power, L)),
    {L2, _} = list_util:split(50, L1),
    {_, L3} = list_util:split(20, L2),
    AllPower = lists:sum([Power || #holiday_arena_team_role{power = Power} <- L3]),
    AllNum = length(L3),
    case AllNum == 0 of
        true -> 0;
        _ ->
            util:floor((AllPower/AllNum) * 3 * holiday_arena_team_data:get_const(team_effectiveness_coefficient))
    end.

%% @doc 获取标准战力
get_base_power(Power) ->
    case ets:lookup(holiday_arena_team_other, base_power) of
        [{_, BasePower} | _] when BasePower > 0 -> BasePower;
        _ -> Power
    end.

%% @doc 计算积分变动
%% 得分公式：int(min(((max(对方积分-我方积分+得分系数1,0)/得分系数2)+段位基础分+战力差距分),40))
%% 扣分公式：int(min(((max(我方积分-对方积分+扣分系数1,0)/扣分系数2)+扣分基础分),15))
calc_score(1, AScore, TarScore, ScoreLev, Power) ->
    BaseScore = max(1, get_base_power(Power)),
    PowerScore = holiday_arena_team_data:get_power_score(util:floor(util:abs(Power - BaseScore)/BaseScore)),
    Arge1 = holiday_arena_team_data:get_const(team_score_constant1),
    Arge2 = holiday_arena_team_data:get_const(team_score_constant2),
    LevBaseScore = holiday_arena_team_data:get_score_lev_base_score(ScoreLev),
    Score1 = util:floor(max(TarScore - AScore + Arge1, 0) / Arge2),
    Score = min(Score1 + LevBaseScore + PowerScore, 40),
    Score;
calc_score(_Result, AScore, TarScore, ScoreLev, Power) ->
    Arge1 = holiday_arena_team_data:get_const(team_deduction_constant1),
    Arge2 = holiday_arena_team_data:get_const(team_deduction_constant2),
    Score1 = util:floor(max(AScore - TarScore + Arge1, 0) / Arge2),
    BaseScore = holiday_arena_team_data:get_const(team_deduction_basics),
    Score = min(Score1 + BaseScore, 15),
    -Score.

%% 战斗结算积分计算
calc_score_change(HolidayRole = #holiday_arena_team_role{id = RoleId = {_, Sid}, score = Score, score_lev = ScoreLev}, State, TarScore, Result, AllPower) ->
    AddScore = calc_score(Result, Score, TarScore, ScoreLev, AllPower),
    NewScore = max(1000, Score + AddScore),
    NewScoreLev = holiday_arena_team_data:get_lev(NewScore),
    case NewScoreLev > ScoreLev of
        true ->
            catch cluster_lib:cast(Sid, room_feat_mgr, info, [{holiday_arena_team_lev_up, RoleId}]),  %% 结算成就触发
            ok;
        _ -> skip
    end,
    cluster_lib:cast(Sid, holiday_arena_team_lib, set_max_score, [RoleId, NewScore, NewScoreLev]),
    update_rank(HolidayRole#holiday_arena_team_role{score = NewScore, score_lev = NewScoreLev, score_time = date:unixtime()}, AddScore, State).

%% @doc 重新计算排名
do_calc_rank([], _Rank, L) -> L;
do_calc_rank([Data | L2], Rank, L) ->
    NewData = Data#holiday_arena_team_role{rank = Rank},
    do_calc_rank(L2, Rank + 1, [NewData | L]).

%% 保存变化数据
do_save_update() ->
    ?DEBUG("竞技场数据保存:~w", [util:get(holiday_arena_team_update_role, [])]),
    catch do_save_update(util:get(holiday_arena_team_update_role, [])),
    erase(holiday_arena_team_update_role).
do_save_update([]) -> skip;
do_save_update([RoleId | T]) ->
    case ets:lookup(holiday_arena_team_role, RoleId) of
        [ArenaRole = #holiday_arena_team_role{} | _] ->
            dets:insert(holiday_arena_team_role, ArenaRole);
        _ -> skip
    end,
    do_save_update(T).

