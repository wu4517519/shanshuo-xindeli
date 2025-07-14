%%----------------------------------------------------
%% 组队竞技场管理进程
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(arena_team_mgr).
-behaviour(gen_fsm).
-export([
    m/0
    ,info/1
    ,cast/1
    ,call/1
    ,start_link/0
    ,get_info/1
    ,cluster_get_info/1
    ,save_log/1

    ,cluster_info/4
    ,cluster_cast_main/3
    ,cluster_call_main/3
]).
-export([
    gm_do_send/0
    ,gm_do_send2/0
    ,gm_update_quest/0
    ,gm_do_rank/0
]).
-export([init/1, handle_event/3, handle_sync_event/4, handle_info/3, terminate/3, code_change/4]).
-export([idle/2, open_team/2, open_combat/2, finish_award/2, combat_end/2]).
-record(state, {
          ts = 0
          ,timeout = 0
          ,switch = idle
          ,period = 0
          ,next_rank = 1
         }).
-include("common.hrl").
-include("role.hrl").
-include("arena_team.hrl").
-include("combat.hrl").
-include("mail.hrl").
-include("cluster_dynamic_group.hrl").
-include_lib("stdlib/include/ms_transform.hrl").

gm_update_quest() ->
    case catch ets:tab2list(gm_send_mail) of
        L = [_ | _] ->
            [room_feat_mgr:info({arena_team_do_feat_rank, TId, Rank}) || {TId, Rank, _} <- L],  %% 结算成就触发
            ?INFO("组队竞技场成就计算:~w", [length(L)]),
            ok;
        _ ->
            ok
    end.

gm_do_rank() ->
    Sid = sys_lib:srv_id(),
    case sys_env:get(arena_team_main_info, {local, sys_lib:srv_id()}) of
        {cluster, MainSrvId} ->
            L = sys_env:get(arena_team_old_rank, []),
            PushRank = [{Name, Power, Score, Rank, [M#arena_team_member{team_partner = []} || M = #arena_team_member{} <- Members]} || {Name, Power, Score, Rank, Members} <- L, Members =/= []],
            cluster_lib:cast(MainSrvId, ?MODULE, info, [{gm_update_arena_team_old_rank, Sid, PushRank}]);
        _ -> ok
    end.
gm_do_send() ->
    Sid = sys_lib:srv_id(),
    case sys_env:get(arena_team_main_info, {local, sys_lib:srv_id()}) of
        {cluster, MainSrvId} ->
            L = sys_env:get(arena_team_old_rank, []),
            PushRank = [{Rank, [RoleId || #arena_team_member{id = RoleId} <- Members]} || {Name, Power, Score, Rank, Members} <- L, Members =/= []],
            cluster_lib:cast(MainSrvId, ?MODULE, info, [{gm_update_send_rank, Sid, PushRank}]);
        _ -> ok
    end.
gm_do_send2() ->
    Sid = sys_lib:srv_id(),
    case sys_env:get(arena_team_main_info, {local, sys_lib:srv_id()}) of
        {cluster, Sid} ->
            info(gm_do_update_zone_rank),
            ok;
        _ -> ok
    end.

gm_calc_rank(PushRank, []) -> PushRank;
gm_calc_rank([], RankInfo) -> RankInfo;
gm_calc_rank([{Rank, Ids} | Other], RankInfo) ->
    case lists:keyfind(Rank, 1, RankInfo) of
        {_, [_|_]} ->
            gm_calc_rank(Other, RankInfo);
        _ ->
            gm_calc_rank(Other, lists:keystore(Rank, 1, RankInfo, {Rank, Ids}))
    end.

%% @doc 获取匹配数据
cluster_info(all, M, F, A) ->
    case sys_env:get(arena_team_main_info, {local, sys_lib:srv_id()}) of
        {cluster, _MainSrvId} -> cluster_dynamic_group:group_cast(1, M, F, A);
        _ -> apply(M, F, A)
    end;
cluster_info(Srv, M, F, A) ->
    cluster_lib:cast(Srv, M, F, A),
    ok.

%% @doc 获取匹配数据
cluster_cast_main(M, F, A) ->
    case sys_env:get(arena_team_main_info, {local, sys_lib:srv_id()}) of
        {cluster, _MainSrvId} ->  cluster_dynamic_group:cast_main(1, M, F, A);
        _ -> apply(M, F, A)
    end.

%% @doc 获取匹配数据
cluster_call_main(M, F, A) ->
    case sys_env:get(arena_team_main_info, {local, sys_lib:srv_id()}) of
        {cluster, _MainSrvId} ->  cluster_dynamic_group:call_main(1, M, F, A);
        _ -> apply(M, F, A)
    end.

%% @doc 保存日志
save_log({TeamId, CombatLog}) ->
    info({add_log, TeamId, CombatLog}).

%% @doc 获取匹配数据
cluster_get_info(TeamId) ->
    case catch cluster_call_main(?MODULE, get_info, [TeamId]) of
        T = #c_arena_team{} -> T;
        _ -> #c_arena_team{}
    end.
get_info(TeamId) ->
    case catch ets:lookup(arena_team_sign, TeamId) of
        [Team = #c_arena_team{} | _] ->
            Team;
        _ ->
            #c_arena_team{}
    end.

%% @doc GM指令
-spec m() -> ok.
m() ->
    ?INFO("有人输入了下阶段"),
    gen_fsm:send_event(?MODULE, timeout),
    [].

%% @doc INFO信息请求
info(Info) ->
    ?MODULE ! Info.

%% @doc cast异步请求
cast(Event) ->
    gen_fsm:send_all_state_event(?MODULE, Event).

%% @doc call同步请求
call(Event) ->
    ?GFCALL(?MODULE, Event).

start_link()->
    gen_fsm:start_link({local, ?MODULE}, ?MODULE, [], []).

init([])->
    ?INFO("开始启动"),
    process_flag(trap_exit, true),

    %% 已报名的队伍信息
    dets:open_file(arena_team_sign, [{file, "./dets/arena_team_sign.dets"}, {keypos, #c_arena_team.id}, {type, set}]),
    ets:new(arena_team_sign, [set, named_table, public, {keypos, #c_arena_team.id}]),
    ets:from_dets(arena_team_sign, arena_team_sign),

    %% 队伍已挑战次数
    dets:open_file(arena_team_count, [{file, "./dets/arena_team_count.dets"}, {keypos, 1}, {type, set}]),
    ets:new(arena_team_count, [set, named_table, public, {keypos, 1}]),
    ets:from_dets(arena_team_count, arena_team_count),

    ets:new(arena_team_rank, [set, named_table, public, {keypos, #c_arena_team.rank}]),

    Ms = date:unixtime(ms),
    {Period, Ts, Timeout, StateName} =
        case sys_env:get(arena_team_state) of
            {PeriodT, Tst, Timeoutt, StateNamet} -> {PeriodT, Tst, Timeoutt, StateNamet};
            _ -> {0, Ms, state_time(start_team_time), idle}
        end,
    sys_env:save(arena_team_state, {Period, Ts, Timeout, StateName}),

    NextRank = do_init(),
    State = #state{ts = Ts, timeout = Timeout, switch = StateName, next_rank = NextRank, period = Period},
    ?INFO("启动完成"),
    {ok, StateName, State, max(1, Ts + Timeout - Ms)}.

%% @doc 计算当前状态和超时时间
state_time(Key) ->
    Week = date:day_of_the_week(),
    {Hour, Minu, Sec} = time(),
    DaySec = Hour * 3600 + Minu * 60 + Sec,
    {StatWeek, StatSec} = get_time(Week, Key),
    StatTime = next_time(Week, DaySec, StatWeek, StatSec),
    StatTime * 1000.
next_time(Week, Sec, Week, Sec1) when Sec1 > Sec -> Sec1 - Sec; %% 同一天 时间未到
next_time(Week, Sec, Week1, Sec1) when Week1 > Week -> ?day_s(Week1 - Week) + Sec1 - Sec;
next_time(Week, Sec, Week1, Sec1) -> next_time(Week, Sec, Week1 + 7, Sec1).

%% 获取时间
get_time(_Week, Key) ->
    {W, H, M} = arena_team_data:get_const(Key),
    {W, H * 3600 + M * 60}.

handle_event(_Event, StateName, State) ->
    continue(StateName, State).

handle_sync_event(_Event, _From, StateName, State) ->
    Reply = ok,
    continue(StateName, Reply, State).

handle_info(gm_load_mail, StateName, State) ->
    erlang:send_after(util:rand(3,600000), self(), gm_load_mail2),
    continue(StateName, State);
handle_info(gm_load_mail2, StateName, State) ->
    case ets:info(gm_load_mail, size) of 
        undefined ->
            ets:new(gm_load_mail, [set, named_table, public, {keypos, 1}]);
        _ -> pass 
    end,
    case ets:info(gm_load_mail, size) of 
        0 ->
            case db:get_all("select to_rid, to_srv_id from log_mail where ctime > ? and subject = ? ", [date:unixtime() - 86400, <<"组队竞技场排行奖励"/utf8>>], 60000) of
                {ok, L} ->
                    [ets:insert(gm_load_mail, {{Rid,SrvId}}) || [Rid,SrvId] <- L];
                _ -> 
                    ?ERR("加载数据失败:gm_load_mail", [])
            end;
        _ -> pass 
    end,
    continue(StateName, State);

%% 开始控制
handle_info({switch, S}, StateName, State) when S =:= open orelse S =:= close ->
    continue(StateName, State#state{switch = S});

%% 启动队伍进程
handle_info(open_dets, StateName, State) ->
    dets:open_file(arena_team_count, [{file, "./dets/arena_team_count.dets"}, {keypos, 1}, {type, set}]),
    ets:new(arena_team_count, [set, named_table, public, {keypos, 1}]),
    ets:from_dets(arena_team_count, arena_team_count),
    continue(StateName, State);

%% 结束1-6服的组队竞技场
handle_info(stop_arena_team, _StateName, State) ->
    %% 清除排行榜
    ets:delete_all_objects(arena_team_rank),

    %% 清除已报名队伍
    ets:delete_all_objects(arena_team_sign),
    dets:delete_all_objects(arena_team_sign),

    %% 关闭所有的队伍
    arena_team_lobby_mgr:info(close_all_team),

    sys_env:save(arena_team_old_rank, []),

    %% 清除次数
    ets:delete_all_objects(arena_team_count),
    dets:delete_all_objects(arena_team_count),

    %% 清除战报
    Fun = fun({{_, Sid}, Logs}, Acc) ->
        [[cluster_lib:cast(Sid, combat_replay_mgr, dec_replay_reference, [Temp])||{_, #arena_team_replay_info{id = Temp}} <- ReplayListT] ||
            #arena_team_log{replay_list = ReplayListT} <- Logs],
        Acc
          end,
    ets:foldl(Fun, [], arena_team_log),
    ets:delete_all_objects(arena_team_log),
    dets:delete_all_objects(arena_team_log),

    ets:delete_all_objects(arena_role_team),

    Timeout = state_time(start_team_time),
    Ts = date:unixtime(ms),
    %% 这里赛季再+10 让角色赛季与这里的不一致
    NewPeriod = 100,
    sys_env:save(arena_team_state, {NewPeriod, Ts, Timeout, idle}),

    role_group:apply(world, {arena_team_member, apply_handle, [{change_state, idle, NewPeriod}]}),

    continue(idle, State#state{ts = Ts, timeout = Timeout, next_rank = 1, period = NewPeriod});

%% 重新计算排名
handle_info({gm_update_arena_team_old_rank, Sid, PushRank}, StateName, State) ->
    L = sys_env:get(arena_team_old_rank, []),
    sys_env:set(arena_team_old_rank3, []),

    Fun = fun({Name, Power, Score, Rank, Members}, Acc) ->
        case Members == [] of
            true ->
                case lists:keyfind(Rank, 4, PushRank) of
                    {NameT, PowerT, ScoreT, RankT, MembersT} ->
                        [{NameT, PowerT, ScoreT, RankT, MembersT} | Acc];
                    _ ->
                        [{Name, Power, Score, Rank, Members} | Acc]
                end;
            _ ->
                [{Name, Power, Score, Rank, Members} | Acc]
        end
    end,
    NewRank = lists:foldl(Fun, [], L),

    Srvs = util:get(arena_team_gm_srv_ids, []),
    put(arena_team_gm_srv_ids, [Sid | lists:delete(Sid, Srvs)]),
    sys_env:save(arena_team_old_rank, NewRank),
    continue(StateName, State);
handle_info(gm_update_arena_team_old_rank, StateName, State) ->
    L = sys_env:get(arena_team_old_rank, []),
    Srvs = util:get(arena_team_gm_srv_ids, []),
    [cluster_lib:cast(Sid, ?MODULE, info, [{gm_update_arena_team_old_rank, L}]) || Sid <- Srvs],
    continue(StateName, State);
handle_info({gm_update_arena_team_old_rank, PushRank}, StateName, State) ->
    L = sys_env:get(arena_team_old_rank, []),
    sys_env:set(arena_team_old_rank2, L),
    sys_env:save(arena_team_old_rank, PushRank),
    continue(StateName, State);

%% 重新计算排名
handle_info({gm_update_send_rank, Sid, PushRank}, StateName, State) ->
    ?INFO("游戏服上报了自身排名:~w", [{Sid, PushRank}]),
    Srvs = util:get(arena_team_gm_srv_ids, []),
    put(arena_team_gm_srv_ids, [Sid | lists:delete(Sid, Srvs)]),

    RankInfo = util:get(arena_team_gm_rank_info, []),
    NewRank = gm_calc_rank(PushRank, RankInfo),

    put(arena_team_gm_rank_info, NewRank),
    continue(StateName, State);

%% 重新计算排名
handle_info(gm_do_update_zone_rank, StateName, State) ->
    Srvs = util:get(arena_team_gm_srv_ids, []),
    [erlang:send_after(util:rand(3,600000), self(), {gm_do_update_zone_rank, Sid})|| Sid <- Srvs],
    continue(StateName, State);
handle_info({gm_do_update_zone_rank, Sid}, StateName, State) ->
    RankInfo = util:get(arena_team_gm_rank_info, []),
    cluster_lib:cast(Sid, ?MODULE, info, [{gm_update_zone_rank, RankInfo}]),
    continue(StateName, State);
handle_info({gm_update_zone_rank, PushRank}, StateName, State) ->
    ?INFO("游戏服同步了主服排名:~w", [PushRank]),
%%    Ret =
%%    case sys_env:get(gm_update_zone_rank) =/= undefined andalso sys_env:get(gm_update_zone_rank_do) =:= undefined of
%%        true -> %% 第一次补尝已经处理过了
%%            sys_env:save(gm_arena_team_rank_mail, true),
%%            true;
%%        _ ->
%%            sys_env:get(gm_arena_team_rank_mail)
%%    end,
    Ret = sys_env:get(gm_arena_team_10_28_rank_mail),
    case Ret of 
        undefined ->
            sys_env:save(gm_update_zone_rank2, PushRank),
            SrvRankList = [{Rank, [Id || Id <- RoleIds, sys_lib:is_local(Id)]} || {Rank, RoleIds} <- PushRank],
            ?INFO("本服玩家排名数据:~w", [SrvRankList]),
            case db:get_all("select to_rid, to_srv_id from log_mail where ctime > ? and subject = ? and gold <> 100", [date:unixtime() - 86400, <<"组队竞技场排行奖励"/utf8>>], 60000) of
                {ok, L} ->
                    DoList =[{Rid, Sid} || [Rid, Sid] <- L],
                    ?INFO("本服发玩家奖励3", []),
                    ?INFO("本服玩家已发玩家3:~w", [DoList]),
                    case ets:info(gm_send_mail, size) of 
                        undefined ->
                            ets:new(gm_send_mail, [set, named_table, public, {keypos, 1}]);
                        _ -> pass 
                    end,
                    gm_do_award(SrvRankList, DoList),
                    sys_env:save(gm_arena_team_rank_mail, true),
                    sys_env:save(gm_arena_team_10_28_rank_mail, true),
                    continue(StateName, State);
                _ ->
                    ?INFO("组队竞技场补发失败3:~w", [sys_lib:srv_id()]),
                    sys_env:save(gm_update_zone_rank_do2, false),
                    continue(StateName, State)
            end;
        _ ->
            ?INFO("组队竞技场已补发过，不再重复补发:~w", [sys_lib:srv_id()]),
            continue(StateName, State)
    end;

%% 队伍报名
handle_info({team_sign, CAreanTeam}, StateName, State) ->
    arena_team_db:update_ets(arena_team_sign, CAreanTeam),
    continue(StateName, State);

%% 队伍取消报名
handle_info({team_no_sign, TeamId}, StateName, State) ->
    arena_team_db:update_ets(arena_team_sign, TeamId, del),
    continue(StateName, State);
handle_info({team_no_sign, TeamId, ConnPid}, StateName, State) ->
    arena_team_db:update_ets(arena_team_sign, TeamId, del),
    sys_conn:pack_send(ConnPid, 27241, {?true, ?T("已取消报名")}),
    continue(StateName, State);

%% 队伍匹配对手
handle_info({match, TeamId, TeamPid}, StateName, State) ->
    case get_info(TeamId) of
        #c_arena_team{score = Score, team_match_power = Power, ext = Ext} ->
            IsLoss = list_util:keyfind(?c_arena_team_ext_date_1, Ext, ?true),
            case match(TeamId, IsLoss, Score, Power) of
                MatchInfo = [_ | _] -> TeamPid ! {match, MatchInfo};
                _ ->
                    Flag = util:if_true(Score > arena_team_data:get_const(guard_score), ?false, ?true),
                    {RobotIds, MinLev, MaxLev} = match_robot(Flag),
                    TeamPid ! {match_robot, {RobotIds, MinLev, MaxLev, Score, Flag}}
            end;
        _ ->
            []
    end,
    continue(StateName, State);

%% 排名奖励发放
handle_info(do_award, StateName, State) ->
%%    AwardList = arena_team_data:get_award_ranks(),
    ?INFO("开始处理排行奖励发放", []),
    do_award(),
    continue(StateName, State);

%% 排名奖励发放
handle_info(close_all_team, StateName, State) ->
    %% 关闭所有的队伍
    ?INFO("开始关闭所有的队伍", []),
    arena_team_lobby_mgr:info(close_all_team),
    continue(StateName, State);

%% 广播信息
handle_info({notice_msg, open_team}, StateName = open_team, State) ->
    NoticeMsg = color:msg(?T("组队竞技场已开放组队，将于周六零点正式开赛，敬请参加~"), [{href, {?click_type_arena_team, green, [], ?T("【点击前往】")}}]),
    notice:broadcast(rumor_left_top, NoticeMsg),
    util:set_timer(notice_msg, ?minu_s(60), {notice_msg, open_combat, NoticeMsg}),
    continue(StateName, State);
handle_info({notice_msg, open_combat}, StateName = open_combat, State) ->
    NoticeMsg = color:msg(?T("组队竞技场已开放组队，将于周六零点正式开赛，敬请参加~"), [{href, {?click_type_arena_team, green, [], ?T("【点击前往】")}}]),
    notice:broadcast(rumor_left_top, NoticeMsg),
    util:set_timer(notice_msg, ?minu_s(120), {notice_msg, open_combat, NoticeMsg}),
    continue(StateName, State);

%% 增加日志
handle_info({add_log, TeamId, CombatLog = #arena_team_log{atk_id = Id = {_, Sid}, replay_list = ReplayList}}, StateName, State = #state{}) ->
    Logs = arena_team_db:get_team_log(TeamId),
    LogId = case Logs of
                [#arena_team_log{id = LogId1} | _] when LogId1 < 30 -> LogId1 + 1;
                _ -> 1
            end,
    NewLogData = CombatLog#arena_team_log{id = LogId},

    case TeamId == Id of
        true -> skip;
        _ ->
            [cluster_lib:cast(Sid, combat_replay_mgr, acc_replay_reference, [Temp]) || {_, #arena_team_replay_info{id = Temp}} <- ReplayList]
    end,
    {NewLogs, DelLogs} = list_util:split(20, [NewLogData | Logs]),
    [[cluster_lib:cast(Sid, combat_replay_mgr, dec_replay_reference, [Temp])||{_, #arena_team_replay_info{id = Temp}} <- ReplayListT] || #arena_team_log{replay_list = ReplayListT} <- DelLogs],
    ets:insert(arena_team_log, {TeamId, NewLogs}),
    dets:insert(arena_team_log, {TeamId, NewLogs}),
    continue(StateName, State);

%% 战斗结算
handle_info({combat_over, RolePid, Arges = #arena_team_arge{result = Result, a_team_id = ATeamId, b_team_id = BTeamId = {_, BSid}, b_score = OldBScore}, AtkPos, APos}, StateName, State) ->

    ATeam = #c_arena_team{rank = ARank, score = AScore, ext = AExt} = get_info(ATeamId),
    NewAExt = lists:keystore(?c_arena_team_ext_date_1, 1, AExt, {?c_arena_team_ext_date_1, util:if_true(Result == ?COMBAT_RESULT_WIN, ?false, ?true)}),
    BTeam = #c_arena_team{rank = BRank, score = BScoreT} = get_info(BTeamId),
    BScore = util:if_true(BSid == <<"robot">>, OldBScore, BScoreT),
    {_, NewState} = calc_score(State, ATeam#c_arena_team{ext = NewAExt}, BTeam, Result, AScore, BScore),
    #c_arena_team{rank = ANewRank, score = ANewScore} = get_info(ATeamId),
    #c_arena_team{rank = BNewRank, score = BNewScoreT} = get_info(BTeamId),
    BNewScore = util:if_true(BSid == <<"robot">>, OldBScore, BNewScoreT),
    ?DEBUG("组队竞技场积分计算:~w", [{Result, ARank, AScore, ANewRank, ANewScore, BRank, BScore, BNewRank, BNewScore}]),
    NewArges = Arges#arena_team_arge{
        a_rank = ARank
        ,a_new_rank = ANewRank
        ,a_score = AScore
        ,a_new_score = ANewScore

        ,b_rank = BRank
        ,b_new_rank = BNewRank
        ,b_score = BScore
        ,b_new_score = BNewScore
    },
    role:apply(async, RolePid, {arena_team_action, combat_over, [NewArges, AtkPos, APos]}),

    continue(StateName, NewState);

handle_info(_Info, StateName, State) ->
    continue(StateName, State).

terminate(_Reason, _StateName, _State) ->
    ?INFO("开始关闭"),
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, StateName, State, _Extra) ->
    {ok, StateName, State}.
%%--------------------------------------------
%% 状态变化
%%--------------------------------------------

%% 继续下一个状态
continue(StateName, State = #state{ts = Ts, timeout = Timeout}) ->
    Ms = date:unixtime(ms),
    {next_state, StateName, State, max(1, Ts + Timeout - Ms)}.

continue(StateName, Reply, State = #state{ts = Ts, timeout = Timeout}) ->
    Ms = date:unixtime(ms),
    {reply, Reply, StateName, State, max(1, Ts + Timeout - Ms)}.

%% 空闲
idle(timeout, State = #state{period = Period}) ->
%%    Timeout = date:next_diff(arena_team_data:get_const(start_match_time)) * 1000,
    Timeout = state_time(start_match_time),
    ?INFO("组队竞技场开始进入组队阶段, 当前赛季周期:~w", [Period]),
    %% 等待上传的时候 先清除ets/dets表
    ets:delete_all_objects(arena_team_rank),
    ets:delete_all_objects(arena_team_sign),
    dets:delete_all_objects(arena_team_sign),
    arena_team_lobby_mgr:info(close_all_team),
    Ts = date:unixtime(ms),
    NewPeriod = Period + 1,
    sys_env:save(arena_team_state, {NewPeriod, Ts, Timeout, open_team}),

    role_group:apply(world, {arena_team_member, apply_handle, [{change_state, open_team, NewPeriod}]}),

    NoticeMsg = color:msg(?T("组队竞技场已开放组队，将于周六零点正式开赛，敬请参加~ts"), [{href, {?click_type_arena_team, green, [], ?T("【点击前往】")}}]),
    notice:broadcast(rumor_left_top, NoticeMsg),
    util:set_timer(notice_msg, ?minu_s(60), {notice_msg, open_team, NoticeMsg}),

    mail:global_send(#gmail{id = {arena_team, NewPeriod}, end_time = date:unixtime() + ?day_s(2), subject = ?T("组队竞技场已开启"),
        content = ?T("组队竞技场新赛季已开启，在周日23点前，您都能组队参赛，请叫上您的小伙伴们，组成最强军团，争夺属于你们的荣耀排名，以获取丰厚奖励~"),
        conds = [{minlev,arena_team_data:get_const(open_lev)}]}),

    case cluster_dynamic_group:get_group(1) of
        {true, #cluster_dynamic_local_group{main = MainSrvId}} when MainSrvId =/= undefined ->
            sys_env:save(arena_team_main_info, {cluster, MainSrvId});
        _ ->
            sys_env:save(arena_team_main_info, {local, sys_lib:srv_id()})
    end,

    self() ! {notify_state, NoticeMsg},

    continue(open_team, State#state{ts = Ts, timeout = Timeout, period = NewPeriod, next_rank = 1});
idle(_Any, State) ->
    continue(idle, State).

%% 组队阶段
open_team(timeout, State = #state{period = Period}) ->
    ?INFO("组队竞技场开始进入战斗阶段, 当前赛季周期:~w", [Period]),
%%    Timeout = date:next_diff(arena_team_data:get_const(end_time)) * 1000,
    Timeout = state_time(end_time),
    Ts = date:unixtime(ms),
    sys_env:save(arena_team_state, {Period, Ts, Timeout, open_combat}),

    role_group:apply(world, {arena_team_member, apply_handle, [{change_state, open_combat}]}),

    NoticeMsg = color:msg(?T("组队竞技场正在如火如荼的进行中，叫上您的小伙伴，强强联合，横扫千军,~ts"), [{href, {?click_type_arena_team, green, [], ?T("【点击前往】")}}]),
    notice:broadcast(rumor_left_top, NoticeMsg),
    util:set_timer(notice_msg, ?minu_s(120), {notice_msg, open_combat, NoticeMsg}),

    arena_team_lobby_mgr:info(start_count_time),


    continue(open_combat, State#state{ts = Ts, timeout = Timeout});
open_team(_Any, State) ->
    continue(open_team, State).

%% 战斗阶段
open_combat(timeout, State = #state{period = Period}) ->
    ?INFO("组队竞技场战斗结束，开始进入结算阶段, 当前赛季周期:~w", [Period]),
%%    Timeout = date:next_diff(arena_team_data:get_const(end_settlement_time)) * 1000,
    Timeout = state_time(end_settlement_time),
    Ts = date:unixtime(ms),

    sys_env:save(arena_team_state, {Period, Ts, Timeout, finish_award}),

    role_group:apply(world, {arena_team_member, apply_handle, [{change_state, finish_award}]}),

    arena_team_lobby_mgr:info(del_count_time),

    continue(finish_award, State#state{ts = Ts, timeout = Timeout});
open_combat(_Any, State) ->
    continue(open_combat, State).

%% 结算期
finish_award(timeout, State = #state{period = Period}) ->
    ?INFO("组队竞技场结算结束，开始进入空闲阶段, 当前赛季周期:~w", [Period]),
%%    Timeout = date:next_diff(arena_team_data:get_const(start_team_time)) * 1000,
    Timeout = state_time(start_team_time),
    Ts = date:unixtime(ms),

    %% 结算完就是新赛季 处理角色数据移除
    NewPeriod = Period,
    sys_env:save(arena_team_state, {NewPeriod, Ts, Timeout, combat_end}),

    %% 战斗完关闭所有的队伍数据
%%    arena_team_lobby_mgr:info(close_all_team),

    ?INFO("开始处理排行奖励发放", []),
    do_award(),
%%    self() ! do_award,

    %% 保存排行榜
    RankList = arena_team_mgr:cluster_call_main(arena_team_db, list_rank, [1, 100]),
    L = arena_team_lib:to_cli_rank(RankList, []),
    sys_env:save(arena_team_old_rank, L),


    erlang:send_after(300000, self(), close_all_team),

    role_group:apply(world, {arena_team_member, apply_handle, [{change_state, combat_end, NewPeriod}]}),

    continue(combat_end, State#state{ts = Ts, timeout = Timeout, next_rank = 1, period = NewPeriod});
finish_award(_Any, State) ->
    continue(finish_award, State).

%% 战斗阶段
combat_end(timeout, State = #state{period = Period}) ->
%%    Timeout = date:next_diff(arena_team_data:get_const(start_match_time)) * 1000,
    Timeout = state_time(start_match_time),
    ?INFO("组队竞技场开始进入组队阶段, 当前赛季周期:~w", [Period]),

    %% 开启新一轮 清除次数 清除排行 清除战报
    sys_env:save(arena_team_old_rank, []),

    %% 清除排行榜
    ets:delete_all_objects(arena_team_rank),

    %% 清除已报名队伍
    ets:delete_all_objects(arena_team_sign),
    dets:delete_all_objects(arena_team_sign),

    %% 清除次数
    ets:delete_all_objects(arena_team_count),
    dets:delete_all_objects(arena_team_count),

    %% 清除战报
    Fun = fun({{_, Sid}, Logs}, Acc) ->
        [[cluster_lib:cast(Sid, combat_replay_mgr, dec_replay_reference, [Temp])||{_, #arena_team_replay_info{id = Temp}} <- ReplayListT] ||
            #arena_team_log{replay_list = ReplayListT} <- Logs],
        Acc
          end,
    ets:foldl(Fun, [], arena_team_log),
    ets:delete_all_objects(arena_team_log),
    dets:delete_all_objects(arena_team_log),

    ets:delete_all_objects(arena_role_team),

    Ts = date:unixtime(ms),

    %% 这里赛季再+1 让角色赛季与这里的不一致
    NewPeriod = Period + 1,
    sys_env:save(arena_team_state, {NewPeriod, Ts, Timeout, open_team}),

    role_group:apply(world, {arena_team_member, apply_handle, [{change_state, open_team, NewPeriod}]}),

    case cluster_dynamic_group:get_group(1) of
        {true, #cluster_dynamic_local_group{main = MainSrvId}} when MainSrvId =/= undefined ->
            sys_env:save(arena_team_main_info, {cluster, MainSrvId});
        _ ->
            sys_env:save(arena_team_main_info, {local, sys_lib:srv_id()})
    end,

    NoticeMsg = color:msg(?T("组队竞技场已开放组队，将于周六零点正式开赛，敬请参加~ts"), [{href, {?click_type_arena_team, green, [], ?T("【点击前往】")}}]),
    notice:broadcast(rumor_left_top, NoticeMsg),
    util:set_timer(notice_msg, ?minu_s(60), {notice_msg, open_team, NoticeMsg}),

    mail:global_send(#gmail{id = {arena_team, NewPeriod}, end_time = date:unixtime() + ?day_s(2), subject = ?T("组队竞技场已开启"),
        content = ?T("组队竞技场新赛季已开启，在周日23点前，您都能组队参赛，请叫上您的小伙伴们，组成最强军团，争夺属于你们的荣耀排名，以获取丰厚奖励~"),
        conds = [{minlev,arena_team_data:get_const(open_lev)}]}),

    continue(open_team, State#state{ts = Ts, timeout = Timeout, next_rank = 1, period = NewPeriod});
combat_end(_Any, State) ->
    continue(combat_end, State).

%%--------------------------------------------
%% 内部方法
%%--------------------------------------------

%% 匹配机器人规则
match_robot(Flag) ->
    RobotIds = arena_team_data:get_robot_list(Flag),
    {RobotIds2, MinLev, MaxLev} = list_util:rand(RobotIds),
    {RobotIds2, MinLev, MaxLev}.

%% 匹配规则
match(TeamId, IsLoss, Score, Power) ->
    Flag = util:if_true(Score > arena_team_data:get_const(guard_score), ?false, ?true),
    Flag2 = util:if_true(Flag == ?true andalso IsLoss == ?true, ?true, ?false),
    MatchList = arena_team_data:get_match_info({Flag, Flag2}),
    do_match(MatchList, Score, Power, TeamId, []).
do_match([], _Score, _Power, _TeamId, L) -> L;
do_match([{_Pos, [], _PowerInfo} | MatchList], Score, Power, TeamId, L) ->
    do_match(MatchList, Score, Power, TeamId, L);
do_match([{Pos, [{MinScorePer, MaxScorePer} | ScoreInfo], PowerInfo} | MatchList], Score, Power, TeamId, L) ->
    MinScore = trunc(Score * MinScorePer / 1000),
    MaxScore = trunc(Score * MaxScorePer / 1000),
    case do_match2(Pos, MinScore, MaxScore, Power, TeamId, PowerInfo, L) of
        {ok, Team} -> do_match(MatchList, Score, Power, TeamId, [Team | L]);
        _ ->
            do_match([{Pos, ScoreInfo, PowerInfo} | MatchList], Score, Power, TeamId, L)
    end.
do_match2(_Pos, _MinScore, _MaxScore, _Power, _TeamId, [], _L) -> false;
do_match2(Pos, MinScore, MaxScore, Power, TeamId, [{MinPowrPer, MaxPowerPer} | PowerInfo], L) ->
    MinPowr = trunc(Power * MinPowrPer / 1000),
    MaxPowr = trunc(Power * MaxPowerPer / 1000),
    ?DEBUG("匹配:~w", [{MinScore, MaxScore, MinPowr, MaxPowr, Power}]),
    {TeamId1, TeamId2} =
    case L of
        [#c_arena_team{id = DId}] -> {DId, {0, <<>>}};
        [#c_arena_team{id = DId1}, #c_arena_team{id = DId2} | _] -> {DId1, DId2};
        _ -> {{0, <<>>}, {0, <<>>}}
    end,
    Fun1 = ets:fun2ms(fun(Team = #c_arena_team{id = Id, score = ScoreT, team_match_power = PowerT})
        when  Id =/= TeamId
        andalso ScoreT >= MinScore
        andalso ScoreT < MaxScore
        andalso PowerT >= MinPowr
        andalso PowerT < MaxPowr
        andalso Id =/= TeamId1
        andalso Id =/= TeamId2
        -> Team end),
    case ets:select(arena_team_sign, Fun1, 3) of
        {Teams = [_|_], _} ->
            Team = list_util:rand(Teams),
            {ok, Team};
        _ ->
            do_match2(Pos, MinScore, MaxScore, Power, TeamId, PowerInfo, L)
    end.

%% 战斗结算积分计算
calc_score(State, ATeam, BTeam = #c_arena_team{id = BTeamId}, ?COMBAT_RESULT_WIN, AScore, BScore) ->
    %% 基础分+(log(((敌方积分-我方积分+系数1)/系数1),系数2))*加分系数1*MAX(0,(1-(我方积分-1000)/系数3))
    %% 基础分+(log((系数1/(敌方积分-我方积分+系数1)),系数2))*扣分系数1
    AddScore = calc_add_score(AScore, BScore),
    DelScore = calc_del_score(AScore, BScore),
    NewAScore = max(?arena_base_score, AScore + AddScore),
    NewBScore = max(?arena_base_score, BScore - DelScore),
    ?DEBUG("==积分计算:~w", [{AScore, BScore, AddScore, DelScore}]),
    {_, NewState} = update_rank(ATeam#c_arena_team{score = NewAScore, score_time = date:unixtime()}, AddScore, State),
    NBTeam = get_info(BTeamId),
    update_rank(NBTeam#c_arena_team{score = NewBScore}, -DelScore, NewState);
calc_score(State, ATeam, _BTeam, _, AScore, BScore) ->
    DelScore = calc_del_score(BScore, AScore),
    NewAScore = max(?arena_base_score, AScore - DelScore),
    update_rank(ATeam#c_arena_team{score = NewAScore, score_time = date:unixtime()}, -DelScore, State).

calc_add_score(AScore, BScore) ->
    %% 基础分+(log(((敌方积分-我方积分+系数1)/系数1),系数2))*加分系数1*MAX(0,(1-(我方积分-1000)/系数3))
    Coefficient1 = arena_team_data:get_const(coefficient1),
    Coefficient2 = arena_team_data:get_const(coefficient2),
    Coefficient3= arena_team_data:get_const(coefficient3),
    AddArg1 = arena_team_data:get_const(add_coefficient1),
    BassAdd = arena_team_data:get_const(add_score),
    ?DEBUG("==积分计算:~w", [{BassAdd, math:log(Coefficient2),
        math:log(Coefficient1/max(1, BScore - AScore + Coefficient1 + 15)),
        math:log(Coefficient2) / math:log(Coefficient1/max(1, BScore - AScore + Coefficient1 + 15)),
        AddArg1, 1 - (AScore - 1000) / Coefficient3, max(0, (1 - (AScore - 1000) / Coefficient3))}]),
    case BScore - AScore == 15 of
        true ->
            BassAdd;
        _ ->
            min(max(15, trunc(BassAdd + (math:log(max(1, BScore - AScore + Coefficient1 + 15)/Coefficient1)/math:log(Coefficient2)) * AddArg1 * max(0, (1 - (AScore - 1000) / Coefficient3)))), 30)
    end.
calc_del_score(AScore, BScore) -> 0.
%%calc_del_score(AScore, BScore) ->
%%    %% 基础分+(log((系数1/(敌方积分-我方积分+系数1)),系数2))*扣分系数1
%%    Coefficient1 = arena_team_data:get_const(coefficient1),
%%    Coefficient2 = arena_team_data:get_const(coefficient2),
%%    BaseDel = arena_team_data:get_const(reduce_score),
%%    DelArg1 = arena_team_data:get_const(reduce_coefficient1),
%%
%%    case AScore == BScore of
%%        true ->
%%            BaseDel;
%%        _ ->
%%            min(max(4, trunc(BaseDel + ( math:log(Coefficient1/max(1, AScore - BScore + Coefficient1)) / math:log(Coefficient2)) * DelArg1)), 10)
%%    end.

%% @doc 更新竞技排行榜
update_rank(#c_arena_team{id = {0, <<>>}}, _ChangeScore, State) -> %% 机器人不上榜
    {noreply, State};
update_rank(#c_arena_team{id = {_, <<"robot">>}}, _ChangeScore, State) -> %% 机器人不上榜
    {noreply, State};
update_rank(ArenaRole = #c_arena_team{id = TeamId = {_, SrvId}, score = Score, rank = 0}, ChangeScore, State = #state{next_rank = NextRank}) -> %% 原来并不在榜上
    ?DEBUG("排行计算:~w", [{Score, NextRank}]),
    case Score =< arena_team_data:get_const(init_score) of
        true -> %% 之前没有上榜 现在也上不了榜
            arena_team_db:update_ets(arena_team_sign, ArenaRole),
            {noreply, State};
        false -> %% 之前没有上榜 现在可上榜
            {ok, #c_arena_team{rank = NewRank}} = do_update_rank(ArenaRole#c_arena_team{rank = NextRank}, ChangeScore),
            ?DEBUG("排行计算:~w", [{NewRank, ChangeScore}]),
            cluster_lib:cast(SrvId, arena_team, cast, [by_id, TeamId, {change_rank, NewRank, Score}]),
            {noreply, State#state{next_rank = NextRank + 1}}
    end;
update_rank(ArenaRole = #c_arena_team{id = TeamId = {_, SrvId}, score = Score}, ChangeScore, State = #state{next_rank = NextRank}) -> %% 原来就在榜上
    ?DEBUG("排行计算:~w", [{Score, NextRank}]),
    {ok, #c_arena_team{rank = NewRank}} = do_update_rank(ArenaRole, ChangeScore),
    NewNextRank = util:if_true(NewRank =:= 0, NextRank - 1, NextRank),
    cluster_lib:cast(SrvId, arena_team, cast, [by_id, TeamId, {change_rank, NewRank, Score}]),
    ?DEBUG("排行计算:~w", [{NewRank, ChangeScore}]),
    {noreply, State#state{next_rank = NewNextRank}}.

do_update_rank(ArenaRole = #c_arena_team{rank = 1}, ChangeScore) when ChangeScore >= 0 ->
    ets:insert(arena_team_rank, ArenaRole),
    arena_team_db:update_ets(arena_team_sign, ArenaRole),
    {ok, ArenaRole};
do_update_rank(ArenaRole = #c_arena_team{rank = Rank, score = Score}, ChangeScore) when ChangeScore >= 0 -> %% 加分 排名向上尝试
    ?DEBUG("排行计算:~w", [{Rank, ChangeScore}]),
    case ets:lookup(arena_team_rank, Rank - 1) of
        [R = #c_arena_team{score = Score2}] when Score > Score2 ->
            ?DEBUG("排行计算:~w", [{Rank, ChangeScore}]),
            ets:insert(arena_team_rank, R#c_arena_team{rank = Rank}),
            arena_team_db:update_ets(arena_team_sign, R#c_arena_team{rank = Rank}),
            do_update_rank(ArenaRole#c_arena_team{rank = Rank - 1}, ChangeScore);
        _ ->
            ?DEBUG("排行计算:~w", [{Rank, ChangeScore}]),
            ets:insert(arena_team_rank, ArenaRole),
            arena_team_db:update_ets(arena_team_sign, ArenaRole),
            {ok, ArenaRole}
    end;
do_update_rank(ArenaRole = #c_arena_team{rank = Rank, score = Score}, ChangeScore) -> %% 扣分 排名向下尝试
    case ets:lookup(arena_team_rank, Rank + 1) of
        [R = #c_arena_team{score = Score2}] when Score < Score2 ->
            ets:insert(arena_team_rank, R#c_arena_team{rank = Rank}),
            arena_team_db:update_ets(arena_team_sign, R#c_arena_team{rank = Rank}),
            do_update_rank(ArenaRole#c_arena_team{rank = Rank + 1}, ChangeScore);
        _ ->
            case Score > arena_team_data:get_const(init_score) of
                true ->
                    ets:insert(arena_team_rank, ArenaRole),
                    arena_team_db:update_ets(arena_team_sign, ArenaRole),
                    {ok, ArenaRole};
                false -> %% 不能继续在榜上了
                    ets:delete(arena_team_rank, Rank),
                    arena_team_db:update_ets(arena_team_sign, ArenaRole#c_arena_team{rank = 0}),
                    {ok, ArenaRole#c_arena_team{rank = 0}}
            end
    end.

%% @doc 初始化处理
do_init() ->
    Fun = fun(R = #c_arena_team{rank = Rank}, Rank1) ->
        case Rank > 0 of
            true -> ets:insert(arena_team_rank, R);
            _ -> skip
        end,
        max(Rank, Rank1)
    end,
    ets:foldl(Fun, 0, arena_team_sign) + 1.

%% @doc 发放结算奖励
do_award() ->
    AwardRankList = lists:keysort(1, arena_team_data:get_ward_ranks()),
    do_award(AwardRankList).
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
    case  arena_team_db:rank_team(StartRank) of
        {ok, #c_arena_team{members = Ids}} ->
            Title = ?T("组队竞技场排行奖励"),
            {MailAssets, MailItems} = format:split_assets_items(Award),
            Content = color:msg(?T("亲爱的冒险者，您在上赛季的组队竞技场结算排名中获得了第~ts名的好名次，为您发放如下奖励，请继续加油"), [{green,StartRank}]),
            Mail = {Title, Content, MailAssets, MailItems, util:fbin(?LS("组队竞技场排行奖励"), [])},
            [mail:send(TId, Mail) || TId <- Ids],
            [catch cluster_lib:cast(Sid, room_feat_mgr, info, [{arena_team_do_feat_rank, TId, StartRank}]) || TId = {_, Sid} <- Ids],  %% 结算成就触发
            [catch cluster_lib:cast(Sid, role_weekly_mgr, info, [{arena_team_rank, TId, StartRank}]) || TId = {_, Sid} <- Ids],  %% 结算成就触发
            ?INFO("组队竞技场发放奖励:~w", [{StartRank, Ids}]),
%%            arena_team:cast(by_id, TeamId, {rank_award, StartRank, Award}),
            do_award(StartRank + 1, EndRank, Award);
        _ ->
            ?INFO("开始处理排行奖励发放结束~w", [StartRank]),
            finish
    end.

gm_do_award(SrvRankList, DoList) ->
    L = gm_do_award(SrvRankList, DoList, []),
    ?INFO("组队竞技场已补发：~w", [L]).
gm_do_award([], _DoList, L) -> L;
gm_do_award([{Rank, Ids} | Others], DoList, L) ->
    Award = arena_team_data:get_rank_award(Rank),
    Title = ?T("组队竞技场排行奖励补发"),
    {MailAssets, MailItems} = format:split_assets_items(Award),
    Content = color:msg(?T("亲爱的冒险者大人：您在上赛季的组队竞技场结算排名中获得了第~ts名的好名次，为您发放如下奖励，请继续加油。目前组队竞技场奖励发放异常已修复，排行榜结算奖励已重新给各位冒险者大人发放，异常发放的奖励将不作回收，感谢冒险者大人们的热心反馈，祝游戏愉快。"), [{green,Rank}]),
    Mail = {Title, Content, MailAssets, MailItems, util:fbin(?LS("组队竞技场排行奖励补发"), [])},
    Fun = fun(Id, Acc) ->
        case lists:member(Id, DoList) of
            true -> Acc;
            _ ->
                case lists:member(Id, Acc) of
                    true -> Acc;
                    _ ->
                        ets:insert(gm_send_mail, {Id, Rank, Award}),
                        mail:send(Id, Mail),
                        [Id | Acc]
                end
        end
    end,
    NewL = lists:foldl(Fun, L, Ids),
    gm_do_award(Others, DoList, NewL).
