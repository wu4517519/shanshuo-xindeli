%%----------------------------------------------------
%% 巅峰冠军赛
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(arena_peak_champion_mgr).
-behaviour(gen_fsm).
-export(
   [
    m/0
    ,info/1
    ,cast/1
    ,call/1
    ,start_link/0
   ]
  ).
-export([call_apply/1, apply/1]).
-export([continue/2, continue/3]).
-export([init/1, handle_event/3, handle_sync_event/4, handle_info/3, terminate/3, code_change/4]).
-export([idle/2, score_guess/2, score_fight/2, score_ready/2, champion_guess/2, champion_fight/2, champion_ready/2]).
-export([async_fun_combat_over/7, calc_bet_ratio/2, cluster_cast/3]).
-export([gm_update_data/0]).
-export([gm_send_mail_2019_12_16/0, gm_update/0]).
-record(state, {
          ts = 0
          ,timeout = 0
          ,switch = open
         }).
-include("common.hrl").
-include("role.hrl").
-include("arena_cluster.hrl").
-include("cluster_dynamic_group.hrl").
-include("arena_peak_champion.hrl").
-include("sprite.hrl").
-include("arena_champion.hrl").
-include("replay_hall.hrl").
-include("combat.hrl").
-include("log.hrl").
-include("assets.hrl").
-include("var.hrl").
-include("mail.hrl").
-include("activity.hrl").

%%gm同步信息
gm_update() ->
    info(update_role_defense).

%% @doc gm补发第一期漏计算进参赛人员的3个服补偿奖励
gm_send_mail_2019_12_16() ->
    L = sys_env:get(arena_peak_champione_old_data, []),
    Fun = fun(#arena_cluster_role{id = RoleId, rank = Rank}, Acc) ->
        Award = get_gm_mail_award(Rank),
        {MailAssets, MailItems} = format:split_assets_items(Award),
        Content = color:msg(?T("亲爱的冒险者大人：\n     在12月1日「巅峰冠军赛」开启时，由于网络波动，您的参赛信息未能及时上报，错过了巅峰赛的预选赛阶段。\n    在这里小助手向冒险者大人致以诚挚的道歉，大人当时「跨服竞技场」的排名为~ts，现发放补偿奖励。\n
            具体的补偿规则如下：\n    【1-3名】巅峰斗者头像框*1，巅峰币*9000，金币*90w\n   【4-10名】巅峰勇者头像框*1，巅峰币*7000，金币*70w\n  【11-100】巅峰币*6000，金币*60w\n   在今后的工作中小助手会更加谨慎、细心，做好风险预防措施，尽量避免这类问题给大人带来的不良体验。\n   补偿奖励已随信附上，希望大人可以谅解并继续支持我们。"), [{string, {red, Rank}}]),
        Mail = {?T("巅峰冠军赛补偿奖励"), Content, MailAssets, MailItems,  ?T("巅峰冠军赛补偿奖励")},
        mail:send(RoleId, Mail),
        ?INFO("巅峰冠军赛补偿奖励发放,id:~w, 排行:~w", [RoleId, Rank]),
        Acc
    end,
    lists:foldl(Fun, [], L).
get_gm_mail_award(Rank) when Rank >= 1 andalso Rank =< 3 -> [{50026,1},{38,9000},{1,900000}];
get_gm_mail_award(Rank) when Rank >= 4 andalso Rank =< 10 -> [ {50027,1},{38,7000},{1,700000}];
get_gm_mail_award(_Rank) -> [{38,6000},{1,600000}].

%% @doc arena_peak_champion_role配置的初始积分只到800，赛区超出部分取值为undefined，执行这里修复
gm_update_data() ->
    L = ets:tab2list(arena_peak_champion_role),
    Fun = fun(R = #arena_peak_champion_role{id = RoleId, score = Score, rank = Rank}, Acc) ->
        case Score of
            undefined ->
                #champion_role_log{logs = Logs} = arena_peak_champion_db:get_log(RoleId),
                Fun2 = fun(N, Sum) ->
                    case arena_peak_champion_db:get_pk({RoleId, N}) of
                        {ok, #peak_champion_pk{score = AddScore}} -> Sum + AddScore;
                        _ -> Sum
                    end
                end,
                AddScore = lists:foldl(Fun2, 0, Logs),
                ?INFO("巅峰冠军赛修复积分显示异常:~w", [{RoleId, Rank, Score, AddScore}]),
                case ets:lookup(arena_peak_champion_rank, Rank) of
                    [R2 = #arena_champion_rank{id = RoleId, score = Score2} | _] when Score2 == undefined ->
                        ?INFO("巅峰冠军赛修复积分显示异常,排名数据:~w", [{RoleId, Rank, Score, AddScore}]),
                        R3 = R2#arena_champion_rank{score = AddScore},
                        ets:insert(arena_peak_champion_rank, R3),
                        ok;
                    _ ->
                        ?INFO("巅峰冠军赛修复积分显示异常,排名数据异常:~w", [{RoleId, Rank, Score, AddScore}]),
                        ok
                end,
                NR = R#arena_peak_champion_role{score = AddScore},
                [NR | Acc];
            _ ->
                Acc
        end
    end,
    L2 = lists:foldl(Fun, [], L),
    case L2 == [] of
        true ->
            ?INFO("巅峰冠军赛修复积分显示异常， 无异常:~w", [L2]);
        _ ->
            ?INFO("巅峰冠军赛修复积分显示异常， 修复数量:~w", [length(L2)]),
            ets:insert(arena_peak_champion_role, L2),
            dets:insert(arena_peak_champion_role, L2)
    end,
    ok.

%% @doc 赛区内消息广播
cluster_cast(M, F, A) ->
    SrvList = arena_peak_champion_db:get_ext(zone_all_srvs, []),
    [cluster_lib:cast(Sid, M, F, A) || Sid <- SrvList].


%% @doc 计算下注赠率
-spec calc_bet_ratio(non_neg_integer(), non_neg_integer()) -> non_neg_integer().
calc_bet_ratio(Val, Val) -> 1750;
calc_bet_ratio(Val1, Val2) when Val1 > Val2 -> %% 热门
    round((2 - Val1 / (Val1 + Val2) * 0.49) * 1000);
calc_bet_ratio(Val1, Val2) -> %% 冷门
    round((1.51 + Val2 / (Val1 + Val2) * 0.5) * 1000).

%% @doc GM指令
-spec m() -> ok.
m() ->
    ?INFO("有人输入了下阶段"),
    gen_fsm:send_event(?MODULE, timeout).

%% @doc 同步操作处理
call_apply({M, F, A}) ->
    call({apply, M, F, A}).

%% @doc 异步操作处理
apply({M, F, A}) ->
    info({apply, M, F, A}).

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

    %% 保存历史赛季信息
    d_ets_lib:new_d_ets(arena_peak_champion_old_info, "dets/arena_peak_champion_old_info.dets", 1, set),
    d_ets_lib:load_dets_to_ets(arena_peak_champion_old_info, undefined),

    %% 保存当前赛季主服对应 {ZoneId, MainId}
    d_ets_lib:new_ets(arena_peak_champion_main_id, 1, set),
    %% 保存当前赛季赛区对应 {sid, zone_id}
    d_ets_lib:new_ets(arena_peak_champion_zone_info, 1, set),

    %% 录像引用记录 方便后面清理数据
    d_ets_lib:new_d_ets(arena_peak_champion_replay, "dets/arena_peak_champion_replay.dets", 1, set),
    d_ets_lib:load_dets_to_ets(arena_peak_champion_replay, undefined),
    %% 个人押注信息
    d_ets_lib:new_d_ets(arena_peak_champion_bet, "dets/arena_peak_champion_bet.dets", #champion_bet.id, set),
    d_ets_lib:load_dets_to_ets(arena_peak_champion_bet, undefined),
    %% 额外信息
    d_ets_lib:new_d_ets(arena_peak_champion_ext, "dets/arena_peak_champion_ext.dets", 1, set),
    d_ets_lib:load_dets_to_ets(arena_peak_champion_ext, undefined),
    %% 结果信息
    d_ets_lib:new_d_ets(arena_peak_champion_result, "dets/arena_peak_champion_result.dets", #champion_result.id, set),
    d_ets_lib:load_dets_to_ets(arena_peak_champion_result, undefined),
    %% PK 战斗信息
    d_ets_lib:new_d_ets(arena_peak_champion_pk, "dets/arena_peak_champion_pk.dets", #peak_champion_pk.id, set),
%%    d_ets_lib:load_dets_to_ets(arena_peak_champion_pk, undefined),
    arena_peak_champion_ver:do_init_peak_champion_pk(arena_peak_champion_pk),
    %% 角色PK 战斗日志信息
    d_ets_lib:new_d_ets(arena_peak_champion_role_log, "dets/arena_peak_champion_role_log.dets", #champion_role_log.id, set),
    d_ets_lib:load_dets_to_ets(arena_peak_champion_role_log, undefined),
    %% 参战角色信息
    d_ets_lib:new_d_ets(arena_peak_champion_role, "dets/arena_peak_champion_role.dets", #arena_peak_champion_role.id, set),
%%    d_ets_lib:load_dets_to_ets(arena_peak_champion_role, undefined),
    arena_peak_champion_ver:do_init_peak_champion_role(arena_peak_champion_role),
    %% 实时排行榜
    d_ets_lib:new_ets(arena_peak_champion_rank, #arena_champion_rank.rank, set),
    ets:foldl(fun(#arena_peak_champion_role{id = Id, rank = Rank, old_rank = OldRank, score = Score, score_32 = Score32}, _) ->
        ets:insert(arena_peak_champion_rank, #arena_champion_rank{rank = Rank, old_rank = OldRank, id = Id, score = Score, score_32 = Score32})
              end, 0, arena_peak_champion_role),

    %% 旧赛季排行榜
    d_ets_lib:new_ets(arena_peak_champion_old_rank, 1, set),

    GuessInfo = {_Group, _Pos, Id, _} = arena_peak_champion_db:get_ext(guess_info, {0, 0, 0, {0, <<>>}}),
    RoleId = arena_peak_champion_db:get_ext(guess_roleid, {0, <<>>}),
    GuessABet = arena_peak_champion_db:get_ext(guess_a_bet, 0),
    GuessBBet = arena_peak_champion_db:get_ext(guess_b_bet, 0),
    GuessList = arena_peak_champion_db:get_ext(guess_list, []),
    put(guess_roleid, RoleId),
    put(guess_id, Id),
    put(guess_info, GuessInfo),
    put(guess_a_bet, GuessABet),
    put(guess_b_bet, GuessBBet),
    put(guess_list, GuessList),

    %% 每天早上5点30开始更新玩家布阵数据
    util:set_timer(update_role_defense, date:next_diff({5, 30, 0}), update_role_defense),
    %% 每天早上6点开始清楚角色红点
    util:set_timer(six_reset_time, date:next_diff({6, 0, 0}), six_reset_time),

    Ms = date:unixtime(ms),
    {StateName, State} = init_state(Ms),
    ?INFO("启动完成"),
    {ok, StateName, State, max(1, State#champion_state.state_end_time - Ms)}.

%% 初始化状态
init_state(Ms) ->
    StateInfo = arena_peak_champion_db:get_ext(arena_champion_state, #{}),
    Now = date:unixtime(),
    {Week, H, M} = arena_peak_champion_data:get_constant(season_start),
    TimeOut = date:week_next_diff([Week], {H, M, 0}),
    State = #champion_state{
        season_start_time = maps:get(season_start_time, StateInfo, Now + TimeOut)
        ,season_end_time = maps:get(season_end_time, StateInfo, Now + TimeOut + ?day_s(arena_peak_champion_data:get_constant(open_time)))
        ,state_start_time = maps:get(state_start_time, StateInfo, Ms)
        ,state_end_time = maps:get(state_end_time, StateInfo, Ms + 864000000)
        ,step = maps:get(step, StateInfo, 0)
        ,step_status = maps:get(step_status, StateInfo, 0)
        ,step_status_time = maps:get(step_status_time, StateInfo, 0)
        ,round = maps:get(round, StateInfo, 0)
        ,round_status = maps:get(round_status, StateInfo, 0)
    },
    StateName = maps:get(state_name, StateInfo, idle),
    if
        StateName == champion_guess; StateName == score_guess ->
            util:set_timer(do_open_ico, max(10, date:next_diff({20, 0, 0})), open_ico),
            util:set_timer(do_notice, date:next_diff({20, 25, 0}), {notify_state, 3});
        StateName == champion_ready; StateName == score_ready ->
            [];
        true ->
            skip
    end,
    {StateName, State}.

%% 状态保存
save_state(StateName, #champion_state{state_start_time = StateStartTime, state_end_time = StateEndTime, season_start_time = SeasonStartTime, season_end_time = SeasonEndTime, step = Step, step_status = StepStatus, step_status_time = StepStatusTime, round = Round, round_status = RoundStatus}) ->
    d_ets_lib:save_d_ets(arena_peak_champion_ext, {arena_champion_state, #{season_start_time => SeasonStartTime, season_end_time => SeasonEndTime, state_name => StateName, state_start_time => StateStartTime, state_end_time => StateEndTime, step => Step, step_status => StepStatus, step_status_time => StepStatusTime, round => Round, round_status => RoundStatus}}).

handle_event(_Event, StateName, State) ->
    continue(StateName, State).

%% 同步信息操作处理
handle_sync_event(Request, From, StateName, State) ->
    case catch do_handle_sync_event(Request, From, StateName, State) of
        {reply, Reply, NewStateName, NewState} ->
            continue(NewStateName, Reply, NewState);
        _Reason ->
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理[~w]出现异常，需马上上线查看处理"), [Request]), _Reason),
            ?ERR("状态机消息处理错误, 消息:~w, 状态:~w, ~w", [Request, StateName, _Reason]),
            continue(StateName, {false, ?T("执行出错")}, State)
    end.

%% 开始控制
handle_info({switch, S}, StateName, State) when S =:= open orelse S =:= close ->
    continue(StateName, State#state{switch = S});

handle_info(Info, StateName, State) ->
    case catch do_handle_info(Info, StateName, State) of
        {noreply, NewStateName, NewState} ->
            continue(NewStateName, NewState);
        _Reason ->
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理[~w]出现异常，需马上上线查看处理"), [Info]), _Reason),
            ?ERR("状态机消息处理错误, 消息:~w, 状态:~w, ~w", [Info, StateName, _Reason]),
            continue(StateName, State)
    end.

terminate(_Reason, StateName, State) ->
    ?INFO("开始关闭"),
    save_state(StateName, State),
    dets:insert(arena_peak_champion_role_log, ets:tab2list(arena_peak_champion_role_log)),
    dets:insert(arena_peak_champion_replay, ets:tab2list(arena_peak_champion_replay)),
    dets:insert(arena_peak_champion_bet, ets:tab2list(arena_peak_champion_bet)),
    dets:insert(arena_peak_champion_ext, ets:tab2list(arena_peak_champion_ext)),
    dets:insert(arena_peak_champion_result, ets:tab2list(arena_peak_champion_result)),
    dets:insert(arena_peak_champion_pk, ets:tab2list(arena_peak_champion_pk)),
    dets:insert(arena_peak_champion_role, ets:tab2list(arena_peak_champion_role)),
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, StateName, State, _Extra) ->
    {ok, StateName, State}.

do_handle_sync_event(_Request, _From, StateName, State) ->
    {reply, ok, StateName, State}.

%% 修复显示问题
do_handle_info(gm_update_time, StateName, State) ->
    ?DEBUG("巅峰冠军赛保存重要数据:~w", [State]),
    Now = date:unixtime(),
    {Week, H, M} = arena_peak_champion_data:get_constant(season_start),
    TimeOut = date:week_next_diff([Week], {H, M, 0}),
    NState = State#champion_state{
        season_start_time = Now + TimeOut
        ,season_end_time = Now + TimeOut + ?day_s(arena_peak_champion_data:get_constant(open_time))
    },
    {noreply, StateName, NState};

%% 清除红点
do_handle_info(six_reset_time, StateName, State) ->
    ?INFO("6点重置红点数据:~w", [State]),
    role_group:apply(world, {arena_peak_champion, reset_point, []}),
    {noreply, StateName, State};

%% 开启图标
do_handle_info(open_ico, StateName, State) ->
    ?INFO("广播开启图标:~w", [State]),
    cluster_cast(arena_peak_champion_mgr, info, [do_open_ico]),
    {noreply, StateName, State};
do_handle_info(do_open_ico, StateName, State) ->
    WorldLev = world_lev:get_world_lev(),
    LimitWorldLev = arena_peak_champion_data:get_constant(open_world_lev_limit),
    case WorldLev >= LimitWorldLev of
        true ->
            ?INFO("收到广播开启图标:~w", [State]),
            Now = date:unixtime(),
            TimeOut = date:next_diff({21, 0, 0}),
            activity_global:set_and_push(?activity_arena_peak_champion, 1, [Now + TimeOut]),
            util:set_timer(do_close_ico, TimeOut, close_ico);
        _ ->
            ?INFO("收到广播开启图标,但是世界等级不足:~w", [{WorldLev, State}]),
            skip
    end,
    {noreply, StateName, State};
do_handle_info(close_ico, StateName, State) ->
    ?INFO("收到广播开启图标:~w", [State]),
    activity_global:set_and_push(?activity_arena_peak_champion, ?activity_status_end, [0]),
    {noreply, StateName, State};

%% 通知合服开始
do_handle_info({merge_move_finish, NewMainSrvId}, _StateName, _State) ->
    %% 刷新排行榜数据
    ets:foldl(fun(#arena_peak_champion_role{id = Id, rank = Rank, old_rank = OldRank, score = Score, score_32 = Score32}, _) ->
        ets:insert(arena_peak_champion_rank, #arena_champion_rank{rank = Rank, old_rank = OldRank, id = Id, score = Score, score_32 = Score32})
              end, 0, arena_peak_champion_role),

    GuessInfo = {_Group, _Pos, Id, _} = arena_peak_champion_db:get_ext(guess_info, {0, 0, 0, {0, <<>>}}),
    RoleId = arena_peak_champion_db:get_ext(guess_roleid, {0, <<>>}),
    GuessABet = arena_peak_champion_db:get_ext(guess_a_bet, 0),
    GuessBBet = arena_peak_champion_db:get_ext(guess_b_bet, 0),
    GuessList = arena_peak_champion_db:get_ext(guess_list, []),
    put(guess_roleid, RoleId),
    put(guess_id, Id),
    put(guess_info, GuessInfo),
    put(guess_a_bet, GuessABet),
    put(guess_b_bet, GuessBBet),
    put(guess_list, GuessList),

    %% 每天早上5点30开始更新玩家布阵数据
    util:set_timer(update_role_defense, date:next_diff({5, 30, 0}), update_role_defense),

    %% 广播所有服同步最新的主服数据 (可能会有延时，不好把控, 每次合服后都会重启，所以影响不大，后续视情况修改)
    cluster_cast(arena_peak_champion_mgr, info, [cluster_ready]),

    Ms = date:unixtime(ms),
    {NewSStateName, NewState} = init_state(Ms),
    ?INFO("新主服合服数据完成"),
    {noreply, NewSStateName, NewState};
do_handle_info({move_to_new_main, NewMainSrvId}, _StateName, State) ->

    move_ets_to_new_main(arena_peak_champion_replay, NewMainSrvId),
    move_ets_to_new_main(arena_peak_champion_ext, NewMainSrvId),
    move_ets_to_new_main(arena_peak_champion_bet, NewMainSrvId),
    move_ets_to_new_main(arena_peak_champion_pk, NewMainSrvId),
    move_ets_to_new_main(arena_peak_champion_role_log, NewMainSrvId),
    move_ets_to_new_main(arena_peak_champion_role, NewMainSrvId),
%%    move_ets_to_new_main(arena_peak_champion_rank, NewMainSrvId),
    move_ets_to_new_main(arena_peak_champion_result, NewMainSrvId),
    cluster_lib:cast(NewMainSrvId, ?MODULE, info, [{merge_move_finish, NewMainSrvId}]),

    %% 转移数据后不删  等周期结束自然删除
%%    d_ets_lib:clear_d_ets(arena_peak_champion_replay),
%%    [d_ets_lib:clear_d_ets(arena_peak_champion_ext, {champion_256, Group}) || Group <- lists:seq(1, 16)],
%%    [d_ets_lib:clear_d_ets(arena_peak_champion_ext, {champion_64, Group}) || Group <- lists:seq(1, 8)],
%%    d_ets_lib:clear_d_ets(arena_peak_champion_ext, champion_4),
%%    d_ets_lib:clear_d_ets(arena_peak_champion_ext, zone_all_srvs),
%%    d_ets_lib:clear_d_ets(arena_peak_champion_bet),
%%    d_ets_lib:clear_d_ets(arena_peak_champion_pk),
%%    d_ets_lib:clear_d_ets(arena_peak_champion_role_log),
%%    d_ets_lib:clear_d_ets(arena_peak_champion_role),
%%    ets:delete_all_objects(arena_peak_champion_rank),
%%    ets:delete_all_objects(arena_peak_champion_main_id),
%%    ets:delete_all_objects(arena_peak_champion_zone_info),

    util:unset_timer(update_role_defense),
    Timeout = date:next_diff(arena_peak_champion_data:get_constant(time_score_fight)),
    NewState = set_state_timeout(State#champion_state{
        round = 0
        ,round_status = 0
        ,step_status = 0
        ,step = 0
%%        ,step_status_time = Now + ?day_s(CloseDay)
%%        ,season_start_time = Now + ?day_s(CloseDay)
%%        ,season_end_time = Now + ?day_s(CloseDay + OpenDay)
    }, Timeout * 1000),
    save_state(idle, NewState),
    {noreply, idle, NewState};

%% 保存神器幻化数据
do_handle_info({sync_peak_local_hallows_look, RoleId, Rank, EndTime}, StateName, State) ->
    Now = date:unixtime(),
    List0 = sys_env:get(arena_peak_champion_hallows_look, []),
    List1 = [T ||T =  {_, _, EndTime0} <- List0, EndTime0 > Now],   %% 新数据则保留，老数据则清除
    List = lists:keystore(RoleId, 1, List1, {RoleId, Rank, EndTime}),
    sys_env:save(arena_peak_champion_hallows_look, List),
    ?INFO("巅峰冠军赛神器幻化数据变化前 ~w 变化后 ~w", [List0, List]),
    role_lib:cast(by_id, RoleId, {hallows_look, arena_peak_champion_activate, []}),
    {noreply, StateName, State};

%% 保存重要数据
do_handle_info(save_data, StateName, State) ->
    ?DEBUG("巅峰冠军赛保存重要数据:~w", [State]),
    dets:insert(arena_peak_champion_pk, ets:tab2list(arena_peak_champion_pk)),
    dets:insert(arena_peak_champion_role, ets:tab2list(arena_peak_champion_role)),
    {noreply, StateName, State};

do_handle_info(cluster_ready, StateName, State) ->
    SrvId = sys_lib:srv_id(),
    AllSrvs = lists:usort([SrvId | lists:delete(SrvId, sys_lib:srv_full_id())]),
    cluster_lib:cast(center, c_arena_peak_champion_mgr, info, [{update_all_period_info, SrvId, AllSrvs, self()}]),
    {noreply, StateName, State};

do_handle_info({update_all_period_info, L, ZoneInfo, MainIds, SrvLists}, StateName, State) ->
    sys_env:save(arena_peak_champion_period, L),
    ets:insert(arena_peak_champion_main_id, MainIds),
    ets:insert(arena_peak_champion_zone_info, ZoneInfo),
    d_ets_lib:save_d_ets(arena_peak_champion_ext, {zone_all_srvs, SrvLists}),
    {noreply, StateName, State};

do_handle_info(sys_old_rank, StateName, State) ->
    case arena_peak_champion_db:list_rank2(10) of
        Ranks = [_ | _] ->
            ?INFO("本服前10名:~w", [Ranks]),
            cluster_lib:cast(center, c_arena_peak_champion_mgr, info, [{sys_rank_data, sys_lib:srv_id(), Ranks}]);
        _ ->
            skip
    end,
    {noreply, StateName, State};

%% 有新服加入赛区
do_handle_info({synv_srv_join, Sid}, StateName, State) ->
    SrvList = arena_peak_champion_db:get_ext(zone_all_srvs, []),
    d_ets_lib:save_d_ets(arena_peak_champion_ext, {zone_all_srvs, [Sid | lists:delete(Sid, SrvList)]}),
    {noreply, StateName, State};

%% 检查期 上传游戏服数据，分为本服数据和组数据
%% 本服数据：世界等级、合服数据
%% 组数据：由主服/合服后的主服上传
do_handle_info(update_zone_info, StateName, State) ->
    SrvId = sys_lib:srv_id(),
    MergeSrvs = sys_lib:srv_full_id(),
    WorldLev = world_lev:get_world_lev(),
    OPenTime = sys_env:get(open_timestamp),
    ?INFO("===同步游戏服活跃人数~w", [{SrvId, WorldLev, OPenTime, MergeSrvs}]),
    cluster_lib:cast(center, c_arena_peak_champion_mgr, info, [{update_zone_info, {SrvId, WorldLev, OPenTime, MergeSrvs}}]),

    %% 判断是跨服竞技场主服则上传组信息和排行人数
    case sys_env:get(arena_cluster_info) of
        #{is_main := ?true} ->
            GroupSrvs = case cluster_dynamic_group:get_group(1) of
                            {true, #cluster_dynamic_local_group{list = List}} -> List;
                            _ -> [SrvId]
                        end,
            RankList = sys_env:get(arena_peak_champione_data, []),
            cluster_lib:cast(center, c_arena_peak_champion_mgr, info, [{update_zone_group_info, {SrvId, GroupSrvs, length(RankList)}}]);
%%            cluster_lib:cast(center, c_arena_peak_champion_mgr, info, [{update_zone_group_info, {SrvId, GroupSrvs, 3}}]);
        _ ->
            skip
    end,
%%    %% 判断是跨服竞技场主服则上传组信息和排行人数 %% todo 测试服测试多赛区
%%    GroupSrvs = [SrvId],
%%    RankList = [R ||R = #arena_cluster_role{id = {_, STemp}}<- arena_cluster_lib:cluster_list_rank(100), STemp == SrvId],
%%    sys_env:save(arena_peak_champione_data, RankList),
%%    cluster_lib:cast(center, c_arena_peak_champion_mgr, info, [{update_zone_group_info, {SrvId, GroupSrvs, length(RankList)}}]),

    {noreply, StateName, State};

%% 新赛季开启，所有服同步新赛季信息
do_handle_info({{synv_period_info, check_close}}, StateName, State) ->
    [combat_replay_mgr:dec_replay_reference(ReplayId) || {ReplayId} <- ets:tab2list(arena_peak_champion_replay)],
    d_ets_lib:clear_d_ets(arena_peak_champion_replay),
    [d_ets_lib:clear_d_ets(arena_peak_champion_ext, {champion_256, Group}) || Group <- lists:seq(1, 16)],
    [d_ets_lib:clear_d_ets(arena_peak_champion_ext, {champion_64, Group}) || Group <- lists:seq(1, 8)],
    d_ets_lib:clear_d_ets(arena_peak_champion_ext, champion_4),
    d_ets_lib:clear_d_ets(arena_peak_champion_ext, zone_all_srvs),
    d_ets_lib:clear_d_ets(arena_peak_champion_bet),
    d_ets_lib:clear_d_ets(arena_peak_champion_pk),
    d_ets_lib:clear_d_ets(arena_peak_champion_role_log),
    d_ets_lib:clear_d_ets(arena_peak_champion_role),
    ets:delete_all_objects(arena_peak_champion_rank),
    ets:delete_all_objects(arena_peak_champion_main_id),
    ets:delete_all_objects(arena_peak_champion_zone_info),

    erase(guess_roleid),
    erase(guess_id),
    erase(guess_info),
    erase(guess_a_bet),
    erase(guess_b_bet),
    erase(guess_list),
    d_ets_lib:clear_d_ets(arena_peak_champion_ext, guess_roleid),
    d_ets_lib:clear_d_ets(arena_peak_champion_ext, guess_id),
    d_ets_lib:clear_d_ets(arena_peak_champion_ext, guess_info),
    d_ets_lib:clear_d_ets(arena_peak_champion_ext, guess_a_bet),
    d_ets_lib:clear_d_ets(arena_peak_champion_ext, guess_b_bet),
    d_ets_lib:clear_d_ets(arena_peak_champion_ext, guess_list),

    {noreply, StateName, State};
do_handle_info({synv_period_info, Period, MaxZoneId, MainInfo}, StateName, State) ->

    L = sys_env:get(arena_peak_champion_period, []),
    sys_env:save(arena_peak_champion_period, lists:keystore(Period, 1, L, {Period, MaxZoneId})),

    [combat_replay_mgr:dec_replay_reference(ReplayId) || {ReplayId} <- ets:tab2list(arena_peak_champion_replay)],
    d_ets_lib:clear_d_ets(arena_peak_champion_replay),
    [d_ets_lib:clear_d_ets(arena_peak_champion_ext, {champion_256, Group}) || Group <- lists:seq(1, 16)],
    [d_ets_lib:clear_d_ets(arena_peak_champion_ext, {champion_64, Group}) || Group <- lists:seq(1, 8)],
    d_ets_lib:clear_d_ets(arena_peak_champion_ext, champion_4),
    d_ets_lib:clear_d_ets(arena_peak_champion_ext, zone_all_srvs),
    d_ets_lib:clear_d_ets(arena_peak_champion_role),
    d_ets_lib:clear_d_ets(arena_peak_champion_bet),
    d_ets_lib:clear_d_ets(arena_peak_champion_pk),
    d_ets_lib:clear_d_ets(arena_peak_champion_role_log),
    ets:delete_all_objects(arena_peak_champion_rank),
    ets:delete_all_objects(arena_peak_champion_main_id),
    ets:delete_all_objects(arena_peak_champion_zone_info),
    erase(guess_roleid),
    erase(guess_id),
    erase(guess_info),
    erase(guess_a_bet),
    erase(guess_b_bet),
    erase(guess_list),
    d_ets_lib:clear_d_ets(arena_peak_champion_ext, guess_roleid),
    d_ets_lib:clear_d_ets(arena_peak_champion_ext, guess_id),
    d_ets_lib:clear_d_ets(arena_peak_champion_ext, guess_info),
    d_ets_lib:clear_d_ets(arena_peak_champion_ext, guess_a_bet),
    d_ets_lib:clear_d_ets(arena_peak_champion_ext, guess_b_bet),
    d_ets_lib:clear_d_ets(arena_peak_champion_ext, guess_list),

    ets:insert(arena_peak_champion_main_id, MainInfo),
%%    ets:insert(arena_peak_champion_zone_info, ZoneInfo),
    info(cluster_ready),

    case lists:keyfind(sys_lib:srv_id(), 2, MainInfo) of
        {_, _} ->
            cluster_lib:cast(center, c_arena_peak_champion_mgr, info, [{synv_zone_info, sys_lib:srv_id()}]);
        _ ->
            skip
    end,
%%    cluster_lib:cast(center, c_arena_peak_champion_mgr, info, [{synv_zone_info, sys_lib:srv_id()}]),
    {noreply, StateName, State};
do_handle_info({synv_zone_info, Period, #c_arena_zone_info{zone_id = ZoneId, main_id = MainId, main_list = MainList, srv_lists = SrvLists}}, StateName, State) ->
    case sys_lib:srv_id() == MainId andalso StateName == idle of
        true ->
            ?INFO("巅峰冠军赛今天开始,距离开启时间, 正在准备数据~w", [{Period, ZoneId}]),
            extract_join_role(MainList, SrvLists);
        _ ->
            skip
    end,
    {noreply, StateName, State};

%% GM关闭所有赛季
do_handle_info(gm_close, StateName, State) ->
%%            ?INFO("周冠军赛今天开始,距离开启时间, 正在准备数据~w", [{Period, ZoneId}]),

    [combat_replay_mgr:dec_replay_reference(ReplayId) || {ReplayId} <- ets:tab2list(arena_peak_champion_replay)],
    d_ets_lib:clear_d_ets(arena_peak_champion_replay),
    [d_ets_lib:clear_d_ets(arena_peak_champion_ext, {champion_256, Group}) || Group <- lists:seq(1, 16)],
    [d_ets_lib:clear_d_ets(arena_peak_champion_ext, {champion_64, Group}) || Group <- lists:seq(1, 8)],
    d_ets_lib:clear_d_ets(arena_peak_champion_ext, champion_4),
    d_ets_lib:clear_d_ets(arena_peak_champion_ext, zone_all_srvs),
    d_ets_lib:clear_d_ets(arena_peak_champion_bet),
    d_ets_lib:clear_d_ets(arena_peak_champion_pk),
    d_ets_lib:clear_d_ets(arena_peak_champion_role_log),
    d_ets_lib:clear_d_ets(arena_peak_champion_role),
    ets:delete_all_objects(arena_peak_champion_rank),
    ets:delete_all_objects(arena_peak_champion_main_id),
    ets:delete_all_objects(arena_peak_champion_zone_info),

    erase(guess_roleid),
    erase(guess_id),
    erase(guess_info),
    erase(guess_a_bet),
    erase(guess_b_bet),
    erase(guess_list),
    d_ets_lib:clear_d_ets(arena_peak_champion_ext, guess_roleid),
    d_ets_lib:clear_d_ets(arena_peak_champion_ext, guess_id),
    d_ets_lib:clear_d_ets(arena_peak_champion_ext, guess_info),
    d_ets_lib:clear_d_ets(arena_peak_champion_ext, guess_a_bet),
    d_ets_lib:clear_d_ets(arena_peak_champion_ext, guess_b_bet),
    d_ets_lib:clear_d_ets(arena_peak_champion_ext, guess_list),

    save_state(idle, State),
    {noreply, idle, State};

do_handle_info(gm_re_ready, StateName, State) ->
%%            ?INFO("周冠军赛今天开始,距离开启时间, 正在准备数据~w", [{Period, ZoneId}]),

    [combat_replay_mgr:dec_replay_reference(ReplayId) || {ReplayId} <- ets:tab2list(arena_peak_champion_replay)],
    d_ets_lib:clear_d_ets(arena_peak_champion_replay),
    [d_ets_lib:clear_d_ets(arena_peak_champion_ext, {champion_256, Group}) || Group <- lists:seq(1, 16)],
    [d_ets_lib:clear_d_ets(arena_peak_champion_ext, {champion_64, Group}) || Group <- lists:seq(1, 8)],
    d_ets_lib:clear_d_ets(arena_peak_champion_ext, champion_4),
    d_ets_lib:clear_d_ets(arena_peak_champion_ext, zone_all_srvs),
    d_ets_lib:clear_d_ets(arena_peak_champion_bet),
    d_ets_lib:clear_d_ets(arena_peak_champion_pk),
    d_ets_lib:clear_d_ets(arena_peak_champion_role_log),
    d_ets_lib:clear_d_ets(arena_peak_champion_role),
    ets:delete_all_objects(arena_peak_champion_rank),
    ets:delete_all_objects(arena_peak_champion_main_id),
    ets:delete_all_objects(arena_peak_champion_zone_info),

    erase(guess_roleid),
    erase(guess_id),
    erase(guess_info),
    erase(guess_a_bet),
    erase(guess_b_bet),
    erase(guess_list),
    d_ets_lib:clear_d_ets(arena_peak_champion_ext, guess_roleid),
    d_ets_lib:clear_d_ets(arena_peak_champion_ext, guess_id),
    d_ets_lib:clear_d_ets(arena_peak_champion_ext, guess_info),
    d_ets_lib:clear_d_ets(arena_peak_champion_ext, guess_a_bet),
    d_ets_lib:clear_d_ets(arena_peak_champion_ext, guess_b_bet),
    d_ets_lib:clear_d_ets(arena_peak_champion_ext, guess_list),

    extract_join_role([sys_lib:srv_id()], [sys_lib:srv_id()]),
    save_state(idle, State),
    {noreply, idle, State};
do_handle_info(open, StateName, State) ->
    case StateName == idle of
        true ->
            Now = date:unixtime(),
            Timeout = date:next_diff(arena_peak_champion_data:get_constant(time_score_fight)),
%%            Timeout = arena_peak_champion_data:get_constant(time_score_fight),
            util:set_timer(do_notice, max(1, Timeout - ?minu_s(5)), {notify_state, 3}),
            util:set_timer(do_open_ico, max(10, date:next_diff({20, 0, 0})), open_ico),
            NewState = set_state_timeout(State#champion_state{
                round = 1
                ,round_status = 2
                ,step = ?arena_peak_champion_step_score
                ,step_status = 1
                ,step_status_time = Now + Timeout
                ,season_start_time = Now
                ,season_end_time = Now + ?day_s(arena_peak_champion_data:get_constant(open_time))
            }, Timeout * 1000),
            arena_peak_champion_lib:score_match(NewState, init),
%%            guess_score_supply(arena_peak_champion_data:get_constant(guess_number1), NewState),
            select_guess(NewState),
            save_state(score_guess, NewState),
            self() ! {notify_state, 1},
            cluster_cast(arena_peak_champion_mgr, info, [send_open_mail]),
            say_subtitle:clear(103),
            {noreply, score_guess, NewState};
        _ ->
            ?INFO("巅峰冠军赛今天开始,距离开启时间, 赛区主服数据不同步，注意查看", []),
            {noreply, StateName, State}
    end;

do_handle_info(send_merge_open_mail, StateName, State) ->
    WorldLev = world_lev:get_world_lev(),
    LimitWorldLev = arena_peak_champion_data:get_constant(open_world_lev_limit),
    case WorldLev >= LimitWorldLev of
        true ->
            Now = date:unixtime(),
            {{_Y, _Month, Day}, {_Hour, _Minu, _}} = date:seconds_to_datetime(Now),
            LimitLev = arena_peak_champion_data:get_constant(open_lev_limit),
            Subject = ?T("巅峰冠军赛开放通知"),
            Content = ?T("致冒险者大人：\n     【巅峰冠军赛】入口已经重新开启！欢迎继续前往参与"),
            mail:global_send(#gmail{id = {arena_peak_champion_merge_open_mail,Day}, end_time = Now + ?day_s(1), subject = Subject, content = Content, conds = [{minlev, LimitLev}]}),
            ok;
        _ ->
            skip
    end,

    {noreply, StateName, State};
do_handle_info(send_open_mail, StateName, State) ->
    WorldLev = world_lev:get_world_lev(),
    LimitWorldLev = arena_peak_champion_data:get_constant(open_world_lev_limit),
    case WorldLev >= LimitWorldLev of
        true ->
            Now = date:unixtime(),
            {{_Y, Month, Day}, {_Hour, _Minu, _}} = date:seconds_to_datetime(Now),
            DataMsg = {string, {green, util:fbin(?T("~w月~w日06：00"), [Month, Day])}},
            StrMsg = {string, {green, ?T("每日竞猜")}},
            LimitLev = arena_peak_champion_data:get_constant(open_lev_limit),
            Subject = ?T("巅峰冠军赛开启"),
            Content = color:msg(?T("致冒险者大人：\n     巅峰冠军赛新赛季已经在~ts拉开帷幕，请各位玩家留意自己的赛程。\n     未能参赛的玩家也可前往参与~ts，一同关注这场月度的顶级赛事，更有丰厚奖励等你来拿。\n     究竟谁能获得冠军头衔，让我们拭目以待。"), [DataMsg, StrMsg]),
            mail:global_send(#gmail{id = {arena_peak_champion,Day}, end_time = Now + ?day_s(3), subject = Subject, content = Content, conds = [{minlev, LimitLev}]}),
            ok;
        _ ->
            skip
    end,

    {noreply, StateName, State};
do_handle_info({sync_role_init_data, L}, StateName, State) ->
    d_ets_lib:save_d_ets(arena_peak_champion_role, L),
    {noreply, StateName, State};

%% 机器人加分
do_handle_info({add_score, _Id, 0}, StateName = score_fight, State) ->
    dec_combat_num(),
    {noreply, StateName, State};
do_handle_info({add_score, Id, AddScore}, StateName = score_fight, State) ->
    dec_combat_num(),
    case arena_peak_champion_db:get_role(Id) of
        {ok, R = #arena_peak_champion_role{score = Score}} ->
            update_rank(R#arena_peak_champion_role{score = Score + AddScore});
        _ ->
            ?ERR("获取竞技冠军参战者信息失败:~w, ~w", [Id, AddScore])
    end,
    {noreply, StateName, State};

%% 战斗计算
do_handle_info({do_combat, MainId, IsGuess, R, ApplyArge}, StateName, State) ->
    arena_peak_champion_lib:do_combat(R, MainId, IsGuess, ApplyArge),
    {noreply, StateName, State};

%% 角色请求基本信息
do_handle_info({push_state, ConnPid}, StateName, State) ->
    sys_conn:pack_send(ConnPid, 27700, pack_state(0, State)),
    {noreply, StateName, State};

%% 广播状态信息
do_handle_info({notify_state, 3}, StateName, State) ->
    Data = pack_state(3, State),
    cluster_cast(?MODULE, info, [{do_notify_state, 3, Data}]),
    {noreply, StateName, State};
do_handle_info({notify_state, Flag}, StateName, State) ->
    Data = pack_state(Flag, State),
    cluster_cast(?MODULE, info, [{do_notify_state, Data}]),
    {noreply, StateName, State};

%% 状态变化广播
do_handle_info({do_notify_state, 3, Data}, StateName, State) ->
    ?INFO("巅峰冠军赛广播弹窗:~w", [StateName]),
    Now = date:unixtime(),
    case Now > util:get(do_notify_state_3_cd, 0) of
        true ->
            put(do_notify_state_3_cd, Now + 3),
            ?INFO("巅峰冠军赛广播弹窗执行:~w", [StateName]),
            role_group:send(world, proto_lib:pack(27700, Data));
        _ ->
            ?INFO("巅峰冠军赛广播弹窗执行失败:~w", [StateName]),
            skip
    end,
    {noreply, StateName, State};
do_handle_info({do_notify_state, Data}, StateName, State) ->
%%    Now = date:unixtime(),
%%    case Now > util:get(do_notify_state_cd, 0) of
%%        true ->
%%            put(do_notify_state_cd, Now + 3),
%%            role_group:send(world, proto_lib:pack(27700, Data));
%%        _ ->
%%            skip
%%    end,
    role_group:send(world, proto_lib:pack(27700, Data)),
    {noreply, StateName, State};

%% 竞猜数据变更广播
do_handle_info({do_notify_state_guess}, StateName, State) ->
%%    Now = date:unixtime(),
%%    %% 存放的srvlist 有合服的数据  所以加了3秒的CD
%%    case Now > util:get(do_notify_state_guess_cd, 0) of
%%        true ->
%%            put(do_notify_state_guess_cd, Now + 3),
%%            role_group:send(world, proto_lib:pack(27716, {}));
%%        _ ->
%%            skip
%%    end,
    role_group:send(world, proto_lib:pack(27716, {})),
    {noreply, StateName, State};

%% 战斗结束状态通知
do_handle_info({combat_end_notify, Flag}, StateName, State) ->
    self() ! {notify_state, 2},
    ?INFO("所有战斗计算结束，通知前端刷新UI进入录像观战:~w", [Flag]),
    {noreply, StateName, State};

%% GM修复定时器和缓存数据
do_handle_info(gm_set_timer, StateName, State) ->
    ?INFO("巅峰冠军赛修复刷新布阵定时器:~w", [StateName]),
    util:set_timer(update_role_defense, date:next_diff({5, 30, 0}), update_role_defense),
    RankList = sys_env:get(arena_peak_champione_data, []),
    sys_env:save(arena_peak_champione_old_data, RankList),
    {noreply, StateName, State};

%% 刷新角色布阵数据
do_handle_info(update_role_defense, StateName, State) ->
    ?INFO("巅峰冠军赛刷新布阵数据:~w", [StateName]),
    put(all_roles, ets:tab2list(arena_peak_champion_role)),
    util:set_ms_timer(do_update_role_defense, util:rand(1, 200), do_update_role_defense),
    {noreply, StateName, State};
do_handle_info(do_update_role_defense, StateName, State) ->
    case get(all_roles) of
        [R | Other] ->
            arena_peak_champion_lib:update_role_defense(R),
            put(all_roles, Other),
            util:set_ms_timer(do_update_role_defense, util:rand(200, 800), do_update_role_defense);
        _ ->
            ?INFO("巅峰冠军赛刷新布阵数据完成", []),
            util:set_timer(update_role_defense, date:next_diff({5, 30, 0}), update_role_defense),
            erase(all_roles),
            skip
    end,
    {noreply, StateName, State};


do_handle_info({apply, undefined, F, A}, StateName, State) ->
    erlang:apply(F, [StateName, State | A]),
    {noreply, StateName, State};
do_handle_info({apply, M, F, A}, StateName, State) ->
    try
        erlang:apply(M, F, [StateName, State | A])
%%        util:exec_fun(M, F, [StateName, State | A])
    catch
        X:E -> ?ERR("~w 执行方法:~w:~w, ~w, 出错:~w:~w ~w, state:~w", [StateName, M, F, A, X, E, erlang:get_stacktrace(), State])
    end,
    {noreply, StateName, State};

do_handle_info(_Info, StateName, State) ->
    {noreply, StateName, State}.

%% 打包状态信息
pack_state(Flag, #champion_state{step = Step, step_status = StepStatus, step_status_time = StepStatusTime, round = Round, round_status = RoundStatus, season_start_time = SeasonStartTime, season_end_time = SeasonEndTime, state_end_time = StateEndTime}) ->
    RoundStatusTime = date:unixtime() + (StateEndTime - date:unixtime(ms)) div 1000,
    L = sys_env:get(arena_peak_champion_period, []),
    {Period, MaxZoneId} = case L of
        [] -> {1, 1};
        _ ->
            case lists:reverse(lists:keysort(1, L)) of
                [{PeriodT, MaxZoneIdT} | _] -> {PeriodT, MaxZoneIdT};
                _ -> {1, 1}
            end
    end,
    ZoneId =
    case ets:lookup(arena_peak_champion_zone_info, sys_lib:srv_id()) of
        [{_, ZoneIdT} | _] -> ZoneIdT;
        _ -> 1
    end,
    {SeasonStartTime, SeasonEndTime, Step, StepStatus, StepStatusTime, Round, RoundStatus, RoundStatusTime, Flag, Period, ZoneId, MaxZoneId}.
%%--------------------------------------------
%% 状态变化
%%--------------------------------------------

%% 设置设置超时时间
set_state_timeout(State, Timeout) ->
    Ms = date:unixtime(ms),
    State#champion_state{state_start_time = Ms, state_end_time = Ms + Timeout}.

%% 继续下一个状态
continue(StateName, State = #champion_state{state_end_time = EndTime}) ->
    {next_state, StateName, State, max(1, EndTime - date:unixtime(ms))}.

continue(StateName, Reply, State = #champion_state{state_end_time = EndTime}) ->
    {reply, Reply, StateName, State, max(1, EndTime - date:unixtime(ms))}.

%% 空闲期（初始阶段:到期时通知游戏服上传数据）
idle(timeout, State) ->
    case catch do_state_handle(timeout, idle, State) of
        {noreply, NewStateName, NewState} ->
            save_state(NewStateName, NewState),
            continue(NewStateName, NewState);
        _Reason ->
            ?ERR("状态机消息处理错误, 消息:~w, 状态:~w, ~w", [timeout, State, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理出现异常，需马上上线查看处理"), []), _Reason),
            continue(idle, State#champion_state{state_end_time = date:unixtime(ms) + ?day_ms})
    end;
idle(_Any, State) ->
    continue(idle, State).

%% 选拔赛 竞猜下注
score_guess(timeout, State) ->
    case catch do_state_handle(timeout, score_guess, State) of
        {noreply, NewStateName, NewState} ->
            save_state(NewStateName, NewState),
            self() ! {notify_state, 0},
            continue(NewStateName, NewState);
        _Reason ->
            ?ERR("状态机消息处理错误, 消息:~w, 状态:~w, ~w", [timeout, State, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理出现异常，需马上上线查看处理"), []), _Reason),
            continue(score_guess, State#champion_state{state_end_time = date:unixtime(ms) + ?day_ms})
    end;
score_guess(_Any, State) ->
    continue(score_guess, State).

%% 选拔赛 战斗
score_fight(timeout, State) ->
    case catch do_state_handle(timeout, score_fight, State) of
        {noreply, NewStateName, NewState} ->
            self() ! {notify_state, 1},
            save_state(NewStateName, NewState),
            continue(NewStateName, NewState);
        _Reason ->
            ?ERR("状态机消息处理错误, 消息:~w, 状态:~w, ~w", [timeout, State, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理出现异常，需马上上线查看处理"), []), _Reason),
            continue(score_fight, State#champion_state{state_end_time = date:unixtime(ms) + ?day_ms})
    end;
score_fight(_Any, State) ->
    continue(score_fight, State).

%% 选拔赛 准备
score_ready(timeout, State) ->
    case catch do_state_handle(timeout, score_ready, State) of
        {noreply, NewStateName, NewState} ->
            self() ! {notify_state, 1},
            save_state(NewStateName, NewState),
            continue(NewStateName, NewState);
        _Reason ->
            ?ERR("状态机消息处理错误, 消息:~w, 状态:~w, ~w", [timeout, State, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理出现异常，需马上上线查看处理"), []), _Reason),
            continue(score_ready, State#champion_state{state_end_time = date:unixtime(ms) + ?day_ms})
    end;
score_ready(_Any, State) ->
    continue(score_ready, State).

%% 32强冠军赛 竞猜下注
champion_guess(timeout, State) ->
    case catch do_state_handle(timeout, champion_guess, State) of
        {noreply, NewStateName, NewState} ->
            self() ! {notify_state, 0},
            save_state(NewStateName, NewState),
            continue(NewStateName, NewState);
        _Reason ->
            ?ERR("状态机消息处理错误, 消息:~w, 状态:~w, ~w", [timeout, State, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理出现异常，需马上上线查看处理"), []), _Reason),
            continue(champion_guess, State#champion_state{state_end_time = date:unixtime(ms) + ?day_ms})
    end;
champion_guess(_Any, State) ->
    continue(champion_guess, State).

%% 32强冠军赛 战斗
champion_fight(timeout, State) ->
    case catch do_state_handle(timeout, champion_fight, State) of
        {noreply, NewStateName, NewState} ->
            self() ! {notify_state, 1},
            save_state(NewStateName, NewState),
            continue(NewStateName, NewState);
        _Reason ->
            ?ERR("状态机消息处理错误, 消息:~w, 状态:~w, ~w", [timeout, State, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理出现异常，需马上上线查看处理"), []), _Reason),
            continue(champion_fight, State#champion_state{state_end_time = date:unixtime(ms) + ?day_ms})
    end;
champion_fight(_Any, State) ->
    continue(champion_fight, State).

%% @doc 冠军赛结束
champion_ready(timeout, State) ->
    case catch do_state_handle(timeout, champion_ready, State) of
        {noreply, NewStateName, NewState} ->
            self() ! {notify_state, 1},
            save_state(NewStateName, NewState),
            continue(NewStateName, NewState);
        _Reason ->
            ?ERR("状态机消息处理错误, 消息:~w, 状态:~w, ~w", [timeout, State, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理出现异常，需马上上线查看处理"), []), _Reason),
            continue(champion_ready, State#champion_state{state_end_time = date:unixtime(ms) + ?day_ms})
    end;
champion_ready(_Any, State) ->
    continue(champion_ready, State).

do_state_handle(timeout, idle, State = #champion_state{}) ->
    ?INFO("巅峰冠军赛空闲超时", []),
    {noreply, idle, set_state_timeout(State, 86400000)};
do_state_handle(timeout, score_guess, State = #champion_state{round = Round}) ->
    ?INFO("巅峰冠军赛进入预选赛战斗阶段:~w", [State]),
    score_combat(Round),
    TimeOut = date:next_diff(arena_peak_champion_data:get_constant(time_score_ready)),
%%    TimeOut = arena_peak_champion_data:get_constant(time_score_ready),
    {noreply, score_fight, set_state_timeout(State#champion_state{round_status = ?arena_champion_round_status_fight}, TimeOut * 1000)};
do_state_handle(timeout, score_fight, State = #champion_state{}) ->
    ?INFO("选拔赛进入预选赛休整阶段:~w", [State]),
    guess_stat(0, State),
    Timeout = date:next_diff(arena_peak_champion_data:get_constant(time_score_guess)),
%%    Timeout = arena_peak_champion_data:get_constant(time_score_guess),
    {noreply, score_ready, set_state_timeout(State#champion_state{round_status = ?arena_champion_round_status_ready}, Timeout * 1000)};
do_state_handle(timeout, score_ready, State = #champion_state{round = Round}) ->
    ?INFO("选拔赛对战完成:~w", [State]),
    Timeout = date:next_diff(arena_peak_champion_data:get_constant(time_score_fight)),
%%    Timeout = arena_peak_champion_data:get_constant(time_score_fight),
    util:set_timer(do_notice, max(1, Timeout - ?minu_s(5)), {notify_state, 3}),
    util:set_timer(do_open_ico, max(10, date:next_diff({20, 0, 0})), open_ico),
    util:set_ms_timer(save_data_timer, util:rand(1, 60000), save_data), %% 打散时间保存ets
    say_subtitle:clear(103),
    case Round of
        ?arena_peak_champion_max_round_score -> %% 选拔赛结束
            ?INFO("选拔赛结束，进入256强竞猜时间:~w", [Round]),
            NewState = State#champion_state{round = 1, round_status = ?arena_champion_round_status_guess, step = ?arena_peak_champion_step_256, step_status = 1},

            L = arena_peak_champion_lib:champion_match3(256, 1, NewState),
            [d_ets_lib:save_d_ets(arena_peak_champion_ext, {{champion_256, Group}, L1}) || {Group, L1} <- L],
            [d_ets_lib:save_d_ets(arena_peak_champion_ext, {{champion_256_temp, Group}, L1}) || {Group, L1} <- L],
            [[ets:update_element(arena_peak_champion_role, RoleId, {#arena_peak_champion_role.group256, Group}) || #peak_champion_32_pk{id = RoleId} <- L1] || {Group, L1} <- L],
            util:set_ms_timer(save_data_timer, util:rand(1, 60000), save_data),
            guess_score_supply(arena_peak_champion_data:get_constant(guess_number1), NewState),
            select_guess(NewState),
            self() ! sync_status_to_zone,
            {noreply, champion_guess, set_state_timeout(NewState, Timeout * 1000)};
        _ -> %% 选拔赛下一场
            ?INFO("选拔赛匹配对手完成, 进入回合：~w", [Round + 1]),
            NewState = State#champion_state{round = Round + 1, round_status = ?arena_champion_round_status_guess},
            arena_peak_champion_lib:score_match(NewState, skip),
            guess_score_supply(arena_peak_champion_data:get_constant(guess_number1), NewState),
            select_guess(NewState),
            {noreply, score_guess, set_state_timeout(NewState, Timeout * 1000)}
    end;
do_state_handle(timeout, champion_guess, State) ->
    ?INFO("32强进入战斗阶段:~w", [State]),
    put(combat_num, 0),
    champion_combat(State),
    TimeOut = date:next_diff(arena_peak_champion_data:get_constant(time_score_ready)),
%%    TimeOut = arena_peak_champion_data:get_constant(time_score_ready),
    self() ! sync_status_to_zone,
    {noreply, champion_fight, set_state_timeout(State#champion_state{round_status = ?arena_champion_round_status_fight}, TimeOut * 1000)};
do_state_handle(timeout, champion_fight, State) ->
    ?INFO("32强进入休整阶段:~w", [State]),
    champion_combat_check(State),
    guess_stat(0, State),
    TimeOut = date:next_diff(arena_peak_champion_data:get_constant(time_score_guess)),
%%    TimeOut = arena_peak_champion_data:get_constant(time_score_ready),
    self() ! sync_status_to_zone,
    {noreply, champion_ready, set_state_timeout(State#champion_state{round_status = ?arena_champion_round_status_ready}, TimeOut * 1000)};
do_state_handle(timeout, champion_ready, State = #champion_state{round = Round, step = Step}) ->
    ?INFO("32强对战完成:~w", [State]),
    Timeout = date:next_diff(arena_peak_champion_data:get_constant(time_score_fight)),
%%    Timeout = arena_peak_champion_data:get_constant(time_score_fight),
    util:set_ms_timer(save_data_timer, util:rand(1, 60000), save_data), %% 打散时间保存ets
    case {Step, Round} of
        {?arena_peak_champion_step_256, ?arena_peak_champion_max_round_256} ->
            ?INFO("256强比赛结束，进入64强"),
            NewState = State#champion_state{round = 1, round_status = ?arena_champion_round_status_guess, step = ?arena_peak_champion_step_64, step_status = 1},
            L = arena_peak_champion_lib:champion_match2(64, 1, NewState),
            [d_ets_lib:save_d_ets(arena_peak_champion_ext, {{champion_64, Group}, L1}) || {Group, L1} <- L],
            [d_ets_lib:save_d_ets(arena_peak_champion_ext, {{champion_64_temp, Group}, L1}) || {Group, L1} <- L],
            [[ets:update_element(arena_peak_champion_role, RoleId, {#arena_peak_champion_role.group64, Group}) || #peak_champion_32_pk{id = RoleId} <- L1] || {Group, L1} <- L],
            guess_score_supply(arena_peak_champion_data:get_constant(guess_number1), NewState),
            select_guess(NewState),
%%            dets:insert(arena_peak_champion_role, ets:tab2list(arena_peak_champion_role)),
            util:set_timer(do_notice, max(1, Timeout - ?minu_s(5)), {notify_state, 3}),
            util:set_timer(do_open_ico, max(10, date:next_diff({20, 0, 0})), open_ico),
            say_subtitle:clear(103),
            self() ! sync_status_to_zone,
            {noreply, champion_guess, set_state_timeout(NewState, Timeout * 1000)};
        {?arena_peak_champion_step_64, ?arena_peak_champion_max_round_64} ->
            ?INFO("64强比赛结束，进入8强"),
            NewState = State#champion_state{round = 1, round_status = ?arena_champion_round_status_guess, step = ?arena_peak_champion_step_8, step_status = 1},
            [{_, L}] = arena_peak_champion_lib:champion_match(8, 0, NewState),
            d_ets_lib:save_d_ets(arena_peak_champion_ext, {champion_4, L}),
            d_ets_lib:save_d_ets(arena_peak_champion_ext, {champion_4_temp, L}),
%%            [d_ets_lib:clear_d_ets(arena_cluster_champion_ext, {champion_32_temp, Group}) || Group <- lists:seq(1, 8)],
            guess_score_supply(arena_peak_champion_data:get_constant(guess_number1), NewState),
            select_guess(NewState),
            self() ! sync_status_to_zone,
            util:set_timer(do_notice, max(1, Timeout - ?minu_s(5)), {notify_state, 3}),
            util:set_timer(do_open_ico, max(10, date:next_diff({20, 0, 0})), open_ico),
            say_subtitle:clear(103),
            {noreply, champion_guess, set_state_timeout(NewState, Timeout * 1000)};
        {?arena_peak_champion_step_8, ?arena_peak_champion_max_round_8} ->
            ?INFO("8强比赛结束", []),
            Now = date:unixtime(),
            CloseDay = arena_peak_champion_data:get_constant(close_time),
            OpenDay = arena_peak_champion_data:get_constant(open_time),

%%            NeedTime = date:next_time_correction(Now, ?day_s(Day)),
            self() ! sync_status_to_zone,

            MaxNum = ets:info(arena_peak_champion_role, size),
            rank_reward(1, MaxNum),
            save_result(1, MaxNum),
            mail_bet(),
            NewState = set_state_timeout(State#champion_state{
                round = 0
                ,round_status = 0
                ,step_status = 2
                ,step_status_time = Now + ?day_s(CloseDay)
                ,season_start_time = Now + ?day_s(CloseDay)
                ,season_end_time = Now + ?day_s(CloseDay + OpenDay)
            }, Timeout * 1000),

            util:set_ms_timer(sys_old_rank_timer, util:rand(1, 10 * 60000), sys_old_rank), %% 打散时间保存ets

            {noreply, idle, NewState};
        _ ->
            ?INFO("32强进入下回合,step:~w, round:~w", [Step, Round + 1]),
            NewState = State#champion_state{round = Round + 1, round_status = ?arena_champion_round_status_guess},
            arena_peak_champion_lib:gen_next_champion_pk(NewState),
            guess_score_supply(arena_peak_champion_data:get_constant(guess_number2), NewState),
            select_guess(NewState),
            self() ! sync_status_to_zone,
            util:set_timer(do_notice, max(1, Timeout - ?minu_s(5)), {notify_state, 3}),
            util:set_timer(do_open_ico, max(10, date:next_diff({20, 0, 0})), open_ico),
            say_subtitle:clear(103),
            {noreply, champion_guess, set_state_timeout(NewState, Timeout * 1000)}
    end;
do_state_handle(_Info, StateName, State) ->
    {noreply, StateName, State}.


%% @doc 抽取参与角色信息
-spec extract_join_role(list(), list()) -> ok.
extract_join_role(MainList, SrvLists) ->
    [combat_replay_mgr:dec_replay_reference(ReplayId) || {ReplayId} <- ets:tab2list(arena_peak_champion_replay)],
    d_ets_lib:clear_d_ets(arena_peak_champion_replay),
    [d_ets_lib:clear_d_ets(arena_peak_champion_ext, {champion_256, Group}) || Group <- lists:seq(1, 16)],
    [d_ets_lib:clear_d_ets(arena_peak_champion_ext, {champion_64, Group}) || Group <- lists:seq(1, 8)],
    d_ets_lib:clear_d_ets(arena_peak_champion_ext, champion_4),
    d_ets_lib:clear_d_ets(arena_peak_champion_role),
    d_ets_lib:clear_d_ets(arena_peak_champion_bet),
    d_ets_lib:clear_d_ets(arena_peak_champion_pk),
    d_ets_lib:clear_d_ets(arena_peak_champion_role_log),
    ets:delete_all_objects(arena_peak_champion_rank),

    d_ets_lib:save_d_ets(arena_peak_champion_ext, {zone_all_srvs, SrvLists}),

    erase(guess_roleid),
    erase(guess_id),
    erase(guess_info),
    erase(guess_a_bet),
    erase(guess_b_bet),
    erase(guess_list),
    d_ets_lib:clear_d_ets(arena_peak_champion_ext, guess_roleid),
    d_ets_lib:clear_d_ets(arena_peak_champion_ext, guess_id),
    d_ets_lib:clear_d_ets(arena_peak_champion_ext, guess_info),
    d_ets_lib:clear_d_ets(arena_peak_champion_ext, guess_a_bet),
    d_ets_lib:clear_d_ets(arena_peak_champion_ext, guess_b_bet),
    d_ets_lib:clear_d_ets(arena_peak_champion_ext, guess_list),



    [cluster_lib:cast(Sid, arena_peak_champion_lib, do_extract_join_role, [sys_lib:srv_id()])|| Sid <- MainList],
    info({notify_score_start}).

%% 竞猜币补给处理
guess_score_supply(_BaseVal, #champion_state{step = ?arena_peak_champion_step_score, round = 1}) -> ok;
%% guess_score_supply(BaseVal, #champion_state{step = ?arena_cluster_champion_step_32, round = 1}) ->
%%     L = ets:match(arena_cluster_champion_bet, #champion_bet{id = '$1', _ = '_'}),
%%     [ets:update_element(arena_cluster_champion_bet, RoleId, {#champion_bet.bet, BaseVal}) || [RoleId] <- L];
guess_score_supply(BaseVal, _State) ->
    [ets:update_counter(arena_peak_champion_bet, RoleId, {#champion_bet.bet, BaseVal}) || {RoleId, _, _} <- util:get(guess_list, [])],
    dets:insert(arena_peak_champion_bet, ets:tab2list(arena_peak_champion_bet)).

%% @doc 选择竞猜对象
select_guess(#champion_state{step = Step, round = Round}) ->
    L1 = ets:match_object(arena_peak_champion_pk, #peak_champion_pk{ret = 0, step = Step, round = Round, _ = '_'}),
    {BaseMinPower, BaseMaxPower} = arena_peak_champion_data:get_constant(battel_guess),
    ?DEBUG("竞技信息min_power=~w, max_power=~w, len=~w size=~w", [BaseMinPower, BaseMaxPower, length(L1), ets:info(arena_peak_champion_role, size)]),
    #peak_champion_pk{a_id = RoleId, group = Group, a_pos = Pos, a_power = APower, b_power = BPower, diff_power = DiffPower} =
        case [PK || PK = #peak_champion_pk{is_guess = 1, diff_power = DiffPower} <- L1, BaseMinPower =< DiffPower andalso DiffPower =< BaseMaxPower] of
            [] -> do_select_guess_min_power(L1, BaseMinPower, BaseMaxPower, 9999999999, null);
            L2 ->
                case [PK || PK = #peak_champion_pk{a_id = Aid, b_id = Bid} <- L2, not_robot(Aid) orelse not_robot(Bid)] of
                    L3 = [_ | _] -> util:rand_list(L3);
                    _ -> util:rand_list(L2)
                end
        end,
    Id = Step * 10 + Round,
    GuessInfo = {Group, Pos, Id, RoleId},
    %% todo 时间跨服太长 永久保存处理
    d_ets_lib:save_d_ets(arena_peak_champion_ext, {guess_info, GuessInfo}),
    d_ets_lib:save_d_ets(arena_peak_champion_ext, {guess_roleid, RoleId}),
    d_ets_lib:save_d_ets(arena_peak_champion_ext, {guess_a_bet, 0}),
    d_ets_lib:save_d_ets(arena_peak_champion_ext, {guess_b_bet, 0}),
    d_ets_lib:save_d_ets(arena_peak_champion_ext, {guess_list, []}),
    put(guess_roleid, RoleId),
    put(guess_id, Id),
    put(guess_info, GuessInfo),
    put(guess_a_bet, 0),
    put(guess_b_bet, 0),
    put(guess_list, []),
    d_ets_lib:save_d_ets(arena_peak_champion_ext, {guess_id, [RoleId, Id]}),
    ?DEBUG("本次竞猜信息:~w diff_power:~w, a_power:~w, b_power:~w", [GuessInfo, DiffPower, APower, BPower]).

%% @doc 获取最小战力差pk信息
do_select_guess_min_power([], _MinPower, _MaxPower, _DiffPower, R) ->
    R;
do_select_guess_min_power([R1 = #peak_champion_pk{is_guess = 1, diff_power = Power} | T], MinPower, MaxPower, DiffPower, R) ->
    DiffPower1 = min(abs(Power - MinPower), abs(Power - MaxPower)),
    case DiffPower1 =< DiffPower of
        true -> do_select_guess_min_power(T, MinPower, MaxPower, DiffPower1, R1);
        _ -> do_select_guess_min_power(T, MinPower, MaxPower, DiffPower, R)
    end;
do_select_guess_min_power([_ | T], MinPower, MaxPower, DiffPower, R) ->
    do_select_guess_min_power(T, MinPower, MaxPower, DiffPower, R).

not_robot(<<>>) -> false;
not_robot(<<"robot">>) -> false;
not_robot(_) -> true.

%% @doc 选拔赛战斗
score_combat(Round) ->
    GuessId = get(guess_roleid),
    L = ets:match_object(arena_peak_champion_pk, #peak_champion_pk{ret = 0, round = Round, _ = '_'}),
    put(combat_num, length(L)),
    ?INFO("选拔赛打几场:~w", [get(combat_num)]),
    GmCmd = get(gm_combat_info),
    [spawn(fun() -> do_score_combat_(R, GuessId, Round, GmCmd) end) || R <- L].
do_score_combat_(#peak_champion_pk{a_id = {_, ?arena_cluster_champion_robot_srvid} = Id}, GuessId, Round, _GmCmd) when Id =/= GuessId -> %% 机器人战斗 不是竞猜对象 直接随机结算
    ets:delete(arena_peak_champion_pk, Id),
    case util:rand(1, 1000) > 500 of
        true ->
            info({add_score, Id, 0});
        _ ->
            #{score := AddScoreT} = arena_peak_champion_data:get_score_match({Round, 1}),
            AddScore = round(AddScoreT * arena_peak_champion_data:get_constant(robot_win_score) * 0.001),
            info({add_score, Id, AddScore})
    end;
do_score_combat_(#peak_champion_pk{a_id = Id = {_, Sid}, b_id = {_, Sid2}, a_name = Name}, GuessId, Round, win) -> %% 敲了Gm
    arena_peak_champion_mgr:apply({arena_peak_champion_mgr, async_fun_combat_over, [?COMBAT_RESULT_WIN, [], [], [], {score, Id, Name}]});
do_score_combat_(R = #peak_champion_pk{a_id = Id = {_, Sid}, b_id = {_, Sid2}, a_name = Name}, _GuessId, Round, GmCmd) ->
    IsGuess = Id =:= get(guess_roleid),
    MainId = sys_lib:srv_id(),
    if
        Sid == ?arena_cluster_champion_robot_srvid, Sid2 == ?arena_cluster_champion_robot_srvid  ->

%%            spawn(fun() -> arena_peak_champion_lib:do_combat(R, sys_lib:srv_id(), Id =:= get(guess_roleid), {score, Id, Name}) end);

            info({do_combat, MainId, IsGuess, R, {score, Id, Name}});
        Sid == ?arena_cluster_champion_robot_srvid ->
%%            cluster_lib:cast(Sid2, arena_peak_champion_lib, do_combat, [R, sys_lib:srv_id(), Id =:= get(guess_roleid), {score, Id, Name}]);
            cluster_lib:cast(Sid2, ?MODULE, info, [{do_combat, MainId, IsGuess, R, {score, Id, Name}}]);
        true ->
%%            cluster_lib:cast(Sid, arena_peak_champion_lib, do_combat, [R, sys_lib:srv_id(), Id =:= get(guess_roleid), {score, Id, Name}])
            cluster_lib:cast(Sid, ?MODULE, info, [{do_combat, MainId, IsGuess, R, {score, Id, Name}}])
    end.

%% 32强、4强战斗处理
champion_combat(State = #champion_state{step = ?arena_peak_champion_step_256}) ->
    [do_champion_combat(Group, arena_peak_champion_db:get_ext({champion_256_temp, Group}, []), State) || Group <- lists:seq(1, 16)];
champion_combat(State = #champion_state{step = ?arena_peak_champion_step_64}) ->
    [do_champion_combat(Group, arena_peak_champion_db:get_ext({champion_64_temp, Group}, []), State) || Group <- lists:seq(1, 8)];
champion_combat(State) ->
    do_champion_combat(0, arena_peak_champion_db:get_ext(champion_4_temp, []), State).
do_champion_combat(Group, L, #champion_state{step = Step, round = Round}) ->
    PosL = arena_peak_champion_lib:step_round_combat_pos(Step, Round),
    put(combat_num, get(combat_num) + length(PosL)),
    GmCmd = get(gm_combat_info),
    [spawn(fun() -> do_champion_combat_(Group, Step, Round, lists:keyfind(Pos1, #peak_champion_32_pk.pos, L), lists:keyfind(Pos2, #peak_champion_32_pk.pos, L), GmCmd) end) || {Pos1, Pos2} <- PosL].
do_champion_combat_(Group, Step, Round, R1 = #peak_champion_32_pk{pos = Pos1, id = Id1 = {_, Sid1}, name = Name1, max_power = Power1}, R2 = #peak_champion_32_pk{pos = Pos2, id = Id2 = {_, Sid2}, name = Name2, max_power = Power2}, win) -> %% 敲了Gm
    arena_peak_champion_mgr:apply({arena_peak_champion_mgr, async_fun_combat_over, [?COMBAT_RESULT_WIN, [], [], [], {champion, Group, Pos1, Pos2}]});
do_champion_combat_(Group, Step, Round, R1 = #peak_champion_32_pk{pos = Pos1, id = Id1 = {_, Sid1}, name = Name1, max_power = Power1}, R2 = #peak_champion_32_pk{pos = Pos2, id = Id2 = {_, Sid2}, name = Name2, max_power = Power2}, GmCmd) ->
    IsGuess = lists:member(get(guess_roleid), [Id1,Id2]),
    MainId = sys_lib:srv_id(),
    case arena_peak_champion_db:get_pk([Id1, Id2]) of
        {ok, PK = #peak_champion_pk{}} ->
            if
                Sid1 == ?arena_cluster_champion_robot_srvid, Sid2 == ?arena_cluster_champion_robot_srvid  ->
%%                    spawn(fun() -> arena_peak_champion_lib:do_combat(PK, sys_lib:srv_id(), IsGuess, {champion, Group, Pos1, Pos2}) end);
                    info({do_combat, MainId, IsGuess, PK, {champion, Group, Pos1, Pos2}});
                Sid1 == ?arena_cluster_champion_robot_srvid ->
%%                    cluster_lib:cast(Sid2, arena_peak_champion_lib, do_combat, [PK, sys_lib:srv_id(), IsGuess, {champion, Group, Pos1, Pos2}]);
                    cluster_lib:cast(Sid2, ?MODULE, info, [{do_combat, MainId, IsGuess, PK, {champion, Group, Pos1, Pos2}}]);
                true ->
%%                    cluster_lib:cast(Sid1, arena_peak_champion_lib, do_combat, [PK, sys_lib:srv_id(), IsGuess, {champion, Group, Pos1, Pos2}])
                    cluster_lib:cast(Sid1, ?MODULE, info, [{do_combat, MainId, IsGuess, PK, {champion, Group, Pos1, Pos2}}])
            end;
        _ ->
            ?ERR("发起战斗失败：group:~w step:~w round:~w ~w pk ~w", [Group, Step, Round, R1, R2])
    end;
do_champion_combat_(_Group, _Step, _Round, _R1, _R2, _GmCmd) ->
    ?ERR("发起战斗失败：group:~w step:~w round:~w ~w pk ~w", [_Group, _Step, _Round, _R1, _R2]).

%% 32强、4强战斗结束检查处理(预防战斗异常中止，不能正常继续)
champion_combat_check(State = #champion_state{step = ?arena_peak_champion_step_256}) ->
    [do_champion_combat_check(Group, State, arena_peak_champion_db:get_ext({champion_256_temp, Group}, []), State) || Group <- lists:seq(1, 16)],
    [d_ets_lib:save_d_ets(arena_peak_champion_ext, {{champion_256, Group}, arena_peak_champion_db:get_ext({champion_256_temp, Group}, [])}) || Group <- lists:seq(1, 16)];
champion_combat_check(State = #champion_state{step = ?arena_peak_champion_step_64}) ->
    [do_champion_combat_check(Group, State, arena_peak_champion_db:get_ext({champion_64_temp, Group}, []), State) || Group <- lists:seq(1, 8)],
    [d_ets_lib:save_d_ets(arena_peak_champion_ext, {{champion_64, Group}, arena_peak_champion_db:get_ext({champion_64_temp, Group}, [])}) || Group <- lists:seq(1, 8)];
champion_combat_check(State) ->
    do_champion_combat_check(0, State, arena_peak_champion_db:get_ext(champion_4_temp, []), State),
    d_ets_lib:save_d_ets(arena_peak_champion_ext, {champion_4, arena_peak_champion_db:get_ext(champion_4_temp, [])}).
do_champion_combat_check(Group, State, L, #champion_state{step = Step, round = Round}) ->
    PosL = arena_peak_champion_lib:step_round_combat_pos(Step, Round),
    [do_champion_combat_check_(Group, State, lists:keyfind(Pos1, #peak_champion_32_pk.pos, L), lists:keyfind(Pos2, #peak_champion_32_pk.pos, L)) || {Pos1, Pos2} <- PosL].
do_champion_combat_check_(Group, State, #peak_champion_32_pk{pos = Pos1, ret = 0, max_power = Power1}, #peak_champion_32_pk{pos = Pos2, ret = 0, max_power = Power2}) ->
    Result = util:if_true(Power1 >= Power2, ?COMBAT_RESULT_WIN, ?COMBAT_RESULT_LOSE),
    ?ERR("战斗异常结束，不能正常结算,group=~w, pos1=~w, pos2=~w, power1=~w, power2=~w, ret=~w", [Group, Pos1, Pos2, Power1, Power2, Result]),
    async_fun_combat_over(champion_fight, State, Result, [], [], [], {champion, Group, Pos1, Pos2});
do_champion_combat_check_(_Group, _State, _R1, _R2) ->
    ok.

%% 战斗结束统计
dec_combat_num() ->
    case put(combat_num, util:get(combat_num, 0) - 1) of
        1 ->
            ?INFO("战斗统计完成"),
            util:set_ms_timer(save_data_timer, util:rand(1, 60000), save_data), %% 打散时间保存ets
            util:set_ms_timer(combat_end_notify, 100, {combat_end_notify, finish});
        _ -> pass
    end.

%% @doc 更新竞技排行榜
update_rank(ArenaRole = #arena_peak_champion_role{rank = 1 = Rank, old_rank = OldRank, id = RoleId, score = Score, score_32 = Score32}) ->
    d_ets_lib:save_ets(arena_peak_champion_role, ArenaRole),
    ets:insert(arena_peak_champion_rank, #arena_champion_rank{rank = Rank, old_rank = OldRank, id = RoleId, score = Score, score_32 = Score32});
update_rank(ArenaRole = #arena_peak_champion_role{rank = Rank, old_rank = OldRank, score = Score, score_32 = Score32, id = RoleId}) ->
    case ets:lookup(arena_peak_champion_rank, Rank - 1) of
        [#arena_champion_rank{id = RoleId2, score = Score2, score_32 = Score32_2, old_rank = OldRank2}] when Score + Score32 > Score2 + Score32_2 orelse (Score + Score32 =:= Score2 + Score32_2 andalso OldRank2 > OldRank) -> %% 名次向前进
            ets:insert(arena_peak_champion_rank, #arena_champion_rank{rank = Rank, id = RoleId2, old_rank = OldRank2, score = Score2, score_32 = Score32_2}),
            ets:update_element(arena_peak_champion_role, RoleId2, {#arena_peak_champion_role.rank, Rank}),
            update_rank(ArenaRole#arena_peak_champion_role{rank = Rank - 1});
        _ ->
            d_ets_lib:save_ets(arena_peak_champion_role, ArenaRole),
            ets:insert(arena_peak_champion_rank, #arena_champion_rank{rank = Rank, old_rank = OldRank, id = RoleId, score = Score, score_32 = Score32})
    end.

%% @doc 竞猜结算
guess_stat(BaseVal, State) ->
    erase(guess_roleid),
    d_ets_lib:clear_d_ets(arena_peak_champion_ext, guess_roleid),
    case arena_peak_champion_db:get_pk(get(guess_id)) of
        {ok, #peak_champion_pk{ret = Ret}} ->
            ?DEBUG("结算竞猜信息:guess_id=~w, a_bet=~w, b_bet=~w", [get(guess_id), get(guess_a_bet), get(guess_b_bet)]),
            ABetRatio = calc_bet_ratio(get(guess_a_bet), get(guess_b_bet)),
            BBetRatio = calc_bet_ratio(get(guess_b_bet), get(guess_a_bet)),
            [do_guess_stat(I, Ret, BaseVal, ABetRatio, BBetRatio, State) || I <- get(guess_list)];
        _ ->
            ?ERR("查找不到竞猜对象信息:~w", [get(guess_id)])
    end.
do_guess_stat({RoleId, Target, Val}, Ret, BaseVal, ABetRatio, BBetRatio, #champion_state{step = Step, round = Round}) ->
    ValTime = util:if_true(Target =:= 1, ABetRatio, BBetRatio),
    GetVal = util:if_true(Target =:= Ret, round(Val * ValTime / 1000), 0),
    Bet = #champion_bet{bet = CanBet, logs = Logs} = arena_peak_champion_db:get_bet(RoleId),
    Log = lists:keyfind(get(guess_id), #champion_bet_log.id, Logs),
    Log1 = Log#champion_bet_log{get_bet = GetVal},
    NewLogs = lists:keyreplace(get(guess_id), #champion_bet_log.id, Logs, Log1),
%%    NewBet = Bet#champion_bet{bet = CanBet + GetVal + BaseVal, logs = NewLogs},
    NewBet = Bet#champion_bet{bet = 0, logs = NewLogs},
    MailVal = CanBet + GetVal + BaseVal,

    GuessWinCount = length([win || #champion_bet_log{get_bet = GetValTemp} <- NewLogs, GetValTemp > 0]),
    catch cluster_lib:cast(element(2, RoleId), room_feat_mgr, info, [{evt_peak_championships_bet_cont_win_season, RoleId, GuessWinCount}]),

    case GetVal > 0 of
        true ->
            Items =
            case arena_peak_champion_data:get_constant(guess_reward) of
                ItemsT when is_list(ItemsT) ->
                    [{?assets_peak_guess_cent, MailVal} | ItemsT];
                _ ->
                    [{?assets_peak_guess_cent, MailVal}]
            end,
            {MailAssets, MailItems} = format:split_assets_items(Items),
            mail:send(RoleId, {?T("巅峰冠军赛竞猜奖励"), ?T("致足智多谋的冒险者：\n恭喜本轮巅峰冠军赛竞猜成功！赢得的竞猜币已全部结算为巅峰币，同时还有丰厚的额外奖励，请查收！"), MailAssets, MailItems, ?mail_arena_peak_champion});

%%            mail:send(RoleId, {?T("巅峰冠军赛竞猜奖励"), ?T("亲爱的冒险者大人：\n您在本次巅峰冠军赛中累计获得的巅峰竞猜币，已全部转化为巅峰币！欢迎前往【巅峰商店】兑换珍稀道具噢!"), items, Items, ?mail_arena_peak_champion}),
%%             role:pack_send(RoleId, 12742, {[{?assets_peak_guess_coin, 0, GetVal, 0, 0}], 3});
        _ ->
            skip
    end,
    d_ets_lib:save_d_ets(arena_peak_champion_bet, NewBet).

%% @doc 排名奖励
rank_reward(Rank, MaxNum) when Rank =< MaxNum ->
    case arena_peak_champion_data:rank_reward(Rank) of
        Items = [_ | _] ->
            case arena_peak_champion_db:rank_role(Rank) of
                {ok,#arena_peak_champion_role{id = {_, ?arena_cluster_champion_robot_srvid}}} -> pass;
                {ok,#arena_peak_champion_role{id = RoleId = {_, Sid}}} ->
%%                    var:update_role_var_list(RoleId, other, [{min, ?var_role_var_arena_cluster_champion_best_rank, Rank}]),
                    catch cluster_lib:cast(Sid, var, update_role_var_list, [RoleId, other, [{min, ?var_role_var_arena_peak_champion_best_rank, Rank}]]),
%%                    catch cluster_lib:cast(Sid, room_feat_mgr, info, [{arena_cluster_champion_do_feat, RoleId, Rank}]),
%%                    catch cluster_lib:cast(Sid, role_weekly_mgr, info, [{cluster_champion_rank, RoleId, Rank}]),
                    catch cluster_lib:cast(Sid, room_feat_mgr, info, [{arena_peak_champion_do_feat, RoleId, Rank}]),
                    case Rank > 0 andalso Rank =< arena_peak_champion_data:get_constant(hallowskin_reward_rank) of
                        true ->

                            EndTime = date:unixtime() + ?day_s(28),  %% 持续七天到下一次结算期，可能每个人会有几秒钟偏差
                            catch cluster_lib:cast(Sid, ?MODULE, info, [{sync_peak_local_hallows_look, RoleId, Rank, EndTime}]),
                            ?INFO("~w领取了巅峰冠军赛~w名的幻化皮肤", [RoleId, Rank]),
                            ok;
                        _ ->
                            skip
                    end,
                    mail:send(RoleId, {?T("巅峰冠军赛赛季奖励"), color:msg(?T("亲爱的冒险者大人：\n \n恭喜您在本次巅峰冠军赛中取得~ts名的成绩。以下是您的排名奖励"), [{binary,Rank}]), items, Items, ?mail_arena_peak_champion});
                _ -> pass
            end;
        _ -> pass
    end,
    rank_reward(Rank + 1, MaxNum);
rank_reward(_Rank, _MaxNum) -> pass.

%% @doc 保存冠军赛结果信息
save_result(Rank, MaxNum) when Rank =< MaxNum ->
    case arena_peak_champion_db:rank_role(Rank) of
        {ok,#arena_peak_champion_role{id = {_, ?arena_cluster_champion_robot_srvid}}} -> pass;
        {ok,#arena_peak_champion_role{id = RoleId, combat_num = CNum, win = Win}} ->
            d_ets_lib:save_d_ets(arena_peak_champion_result, #champion_result{id = RoleId, rank = Rank, cnum = CNum, win = Win});
        _ -> pass
    end,
    save_result(Rank + 1, MaxNum);
save_result(_Rank, _MaxNum) -> pass.

%% 竞猜邮件发放
mail_bet() ->
    [do_mail_bet(I) || I <- ets:tab2list(arena_peak_champion_bet)],
    dets:insert(arena_peak_champion_bet, ets:tab2list(arena_peak_champion_bet)).
do_mail_bet(#champion_bet{id = RoleId, bet = Bet}) when Bet > 0 ->
%%    Items = [{?assets_peak_guess_cent, Bet}],
%%    mail:send(RoleId, {?T("巅峰冠军赛巅峰币领取"), ?T("亲爱的冒险者大人：\n您在本次巅峰冠军赛中累计获得的巅峰竞猜币，已全部转化为巅峰币！欢迎前往【巅峰商店】兑换珍稀道具噢!"), items, Items, ?mail_arena_peak_champion}),
    ets:update_element(arena_peak_champion_bet, RoleId, {#champion_bet.bet, 0});
do_mail_bet(_) ->
    ok.


%% 战斗结束回调处理
async_fun_combat_over(score_fight, #champion_state{round = Round}, Result, ReplayLists, AStatInfo, BStatInfo, {score, Id, Name}) ->
    dec_combat_num(),
    d_ets_lib:save_d_ets(arena_peak_champion_replay, [{ReplayId} || {_, _, ReplayId} <- ReplayLists]),
%%    catch do_fire_after_combat(Id, a, Combat, CombatResult),
    case arena_peak_champion_db:get_role(Id) of
        {ok, R = #arena_peak_champion_role{robot_id = RobotId, score = Score, win = Win, combat_num = CombatNum}} when Result =:= ?COMBAT_RESULT_WIN ->
            #{score := AddScoreT} = arena_peak_champion_data:get_score_match({Round, 1}),
            AddScore = util:if_true(RobotId == 0, AddScoreT, round(AddScoreT * arena_peak_champion_data:get_constant(robot_win_score) * 0.001)),
            ?DEBUG("对战结束 AddScore:~w, RobotId:~w, AddScoreT:~w, robot_win_score:~w, ~w", [AddScore, RobotId, AddScoreT, arena_peak_champion_data:get_constant(robot_win_score), round(AddScoreT * arena_peak_champion_data:get_constant(robot_win_score) * 0.001)]),
            update_pk_ret_info(Id, 1, ReplayLists, 0, AStatInfo, BStatInfo, AddScore),
            update_rank(R#arena_peak_champion_role{score = Score + AddScore, win = Win + 1, combat_num = CombatNum + 1});
        {ok, _R} ->
            ets:update_counter(arena_peak_champion_role, Id, [{#arena_peak_champion_role.combat_num, 1}, {#arena_peak_champion_role.lose, 1}]),
            update_pk_ret_info(Id, 2, ReplayLists, 0, AStatInfo, BStatInfo, 0),
            ?DEBUG("战斗结束:~w", [Id]);
        _ ->
            ?INFO("战斗结束,查找不到参赛成员信息:~w, ~ts", [Id, Name])
    end;
async_fun_combat_over(champion_fight, #champion_state{step = ?arena_peak_champion_step_8}, Result, ReplayLists, AStatInfo, BStatInfo, {champion, Group, Pos1, Pos2}) ->
    ?DEBUG("4强对战结束 pos1:~w, pos2:~w, ret:~w", [Pos1, Pos2, Result]),
    dec_combat_num(),
    L = arena_peak_champion_db:get_ext(champion_4_temp, []),
    PK1 = #peak_champion_32_pk{id = Id1} = lists:keyfind(Pos1, #peak_champion_32_pk.pos, L),
    PK2 = #peak_champion_32_pk{id = Id2} = lists:keyfind(Pos2, #peak_champion_32_pk.pos, L),
%%    [{_, ReplayId} | _] = ReplayInfo,
%%    catch do_fire_after_combat(Id1, a, Combat, CombatResult),
%%    catch do_fire_after_combat(Id2, b, Combat, CombatResult),

    d_ets_lib:save_d_ets(arena_peak_champion_replay, [{ReplayId} || {_, _, ReplayId} <- ReplayLists]),
%%    combat_replay_mgr:acc_replay_reference(ReplayId),
    NewPos = case Pos1 of
                 1 -> 9;
                 3 -> 10;
                 5 -> 11;
                 7 -> 12;
                 9 -> 13;
                 11 -> 13;
                 10 -> 14;
                 12 -> 14;
                 13 -> 15;
                 14 -> 15
             end,
    BReplayLists = [R#arena_peak_result_info{ret = util:if_true(Temp == 2, 1, 2), a_end_hp = BTemp, b_end_hp = ATemp} ||
        R = #arena_peak_result_info{ret = Temp, a_end_hp = ATemp, b_end_hp = BTemp} <- ReplayLists],
    {NewPK1, NewPK2, NewPK} =
        case Result of
            ?COMBAT_RESULT_WIN ->
                update_pk_ret_info(Id1, 1, ReplayLists, 10000 + Group * 1000 + NewPos, AStatInfo, BStatInfo, 0),
                update_pk_ret_info(Id2, 2, BReplayLists, 0, BStatInfo, AStatInfo, 0),
                {ok, R1 = #arena_peak_champion_role{score_32 = Score1, win = Win, combat_num = CombatNum}} = arena_peak_champion_db:get_role(Id1),
                update_rank(R1#arena_peak_champion_role{score_32 = Score1 + 10000, win = Win + 1, combat_num = CombatNum + 1}),
                ets:update_counter(arena_peak_champion_role, Id2, [{#arena_peak_champion_role.combat_num, 1}, {#arena_peak_champion_role.lose, 1}]),
                {PK1#peak_champion_32_pk{ret = 1}, PK2#peak_champion_32_pk{ret = 2}, PK1};
            _ ->
                update_pk_ret_info(Id1, 2, ReplayLists, 10000 + Group * 1000 + NewPos, AStatInfo, BStatInfo, 0),
                update_pk_ret_info(Id2, 1, BReplayLists, 0, BStatInfo, AStatInfo, 0),
                {ok, R2 = #arena_peak_champion_role{score_32 = Score2, win = Win2, combat_num = CombatNum2}} = arena_peak_champion_db:get_role(Id2),
                update_rank(R2#arena_peak_champion_role{score_32 = Score2 + 10000, win = Win2 + 1, combat_num = CombatNum2 + 1}),
                ets:update_counter(arena_peak_champion_role, Id1, [{#arena_peak_champion_role.combat_num, 1}, {#arena_peak_champion_role.lose, 1}]),
                {PK1#peak_champion_32_pk{ret = 2}, PK2#peak_champion_32_pk{ret = 1}, PK2}
        end,
    L1 = lists:keyreplace(Pos1, #peak_champion_32_pk.pos, L, NewPK1),
    L2 = lists:keyreplace(Pos2, #peak_champion_32_pk.pos, L1, NewPK2),
%%    NewPos = case Pos1 of
%%        1 -> 5;
%%        3 -> 6;
%%        5 -> 7
%%    end,
    L3 = [NewPK#peak_champion_32_pk{pos = NewPos} | L2],
    d_ets_lib:save_d_ets(arena_peak_champion_ext, {champion_4_temp, L3});
async_fun_combat_over(champion_fight, #champion_state{step = ?arena_peak_champion_step_64}, Result, ReplayLists, AStatInfo, BStatInfo, {champion, Group, Pos1, Pos2}) ->
    ?DEBUG("64强对战结束 group:~w, pos1:~w, pos2:~w, ret:~w", [Group, Pos1, Pos2, Result]),
    dec_combat_num(),
    L = arena_peak_champion_db:get_ext({champion_64_temp, Group}, []),
    PK1 = #peak_champion_32_pk{id = Id1} = lists:keyfind(Pos1, #peak_champion_32_pk.pos, L),
    PK2 = #peak_champion_32_pk{id = Id2} = lists:keyfind(Pos2, #peak_champion_32_pk.pos, L),
%%    catch do_fire_after_combat(Id1, a, Combat, CombatResult),
%%    catch do_fire_after_combat(Id2, b, Combat, CombatResult),

%%    [{_, ReplayId} | _] = ReplayInfo,
    d_ets_lib:save_d_ets(arena_peak_champion_replay, [{ReplayId} || {_, _, ReplayId} <- ReplayLists]),
%%    combat_replay_mgr:acc_replay_reference(ReplayId),
    NewPos = case Pos1 of
                 1 -> 9;
                 3 -> 10;
                 5 -> 11;
                 7 -> 12;
                 9 -> 13;
                 11 -> 13;
                 10 -> 14;
                 12 -> 14;
                 13 -> 15;
                 14 -> 15
             end,
    BReplayLists = [R#arena_peak_result_info{ret = util:if_true(Temp == 2, 1, 2), a_end_hp = BTemp, b_end_hp = ATemp} ||
        R = #arena_peak_result_info{ret = Temp, a_end_hp = ATemp, b_end_hp = BTemp} <- ReplayLists],
    {NewPK1, NewPK2, NewPK} =
        case Result of
            ?COMBAT_RESULT_WIN ->
                update_pk_ret_info(Id1, 1, ReplayLists, 100000 + Group * 1000 + NewPos, AStatInfo, BStatInfo, 0),
                update_pk_ret_info(Id2, 2, BReplayLists, 0, BStatInfo, AStatInfo, 0),
                {ok, R1 = #arena_peak_champion_role{score_32 = Score1, win = Win, combat_num = CombatNum}} = arena_peak_champion_db:get_role(Id1),
                update_rank(R1#arena_peak_champion_role{score_32 = Score1 + 10000, win = Win + 1, combat_num = CombatNum + 1}),
                ets:update_counter(arena_peak_champion_role, Id2, [{#arena_peak_champion_role.combat_num, 1}, {#arena_peak_champion_role.lose, 1}]),
                {PK1#peak_champion_32_pk{ret = 1}, PK2#peak_champion_32_pk{ret = 2}, PK1};
            _ ->
                update_pk_ret_info(Id1, 2, ReplayLists, 100000 + Group * 1000 + NewPos, AStatInfo, BStatInfo, 0),
                update_pk_ret_info(Id2, 1, BReplayLists, 0, BStatInfo, AStatInfo, 0),
                {ok, R2 = #arena_peak_champion_role{score_32 = Score2, win = Win2, combat_num = CombetNum2}} = arena_peak_champion_db:get_role(Id2),
                update_rank(R2#arena_peak_champion_role{score_32 = Score2 + 10000, win = Win2 + 1, combat_num = CombetNum2 + 1}),
                ets:update_counter(arena_peak_champion_role, Id1, [{#arena_peak_champion_role.combat_num, 1}, {#arena_peak_champion_role.lose, 1}]),
                {PK1#peak_champion_32_pk{ret = 2}, PK2#peak_champion_32_pk{ret = 1}, PK2}
        end,
    L1 = lists:keyreplace(Pos1, #peak_champion_32_pk.pos, L, NewPK1),
    L2 = lists:keyreplace(Pos2, #peak_champion_32_pk.pos, L1, NewPK2),
    L3 = [NewPK#peak_champion_32_pk{pos = NewPos} | L2],
    d_ets_lib:save_d_ets(arena_peak_champion_ext, {{champion_64_temp, Group}, L3});
async_fun_combat_over(champion_fight, #champion_state{}, Result, ReplayLists, AStatInfo, BStatInfo, {champion, Group, Pos1, Pos2}) ->
    ?DEBUG("256强对战结束 group:~w, pos1:~w, pos2:~w, ret:~w", [Group, Pos1, Pos2, Result]),
    dec_combat_num(),
    L = arena_peak_champion_db:get_ext({champion_256_temp, Group}, []),
    PK1 = #peak_champion_32_pk{id = Id1} = lists:keyfind(Pos1, #peak_champion_32_pk.pos, L),
    PK2 = #peak_champion_32_pk{id = Id2} = lists:keyfind(Pos2, #peak_champion_32_pk.pos, L),
%%    catch do_fire_after_combat(Id1, a, Combat, CombatResult),
%%    catch do_fire_after_combat(Id2, b, Combat, CombatResult),

%%    [{_, ReplayId} | _] = ReplayInfo,
    d_ets_lib:save_d_ets(arena_peak_champion_replay, [{ReplayId} || {_, _, ReplayId} <- ReplayLists]),
%%    combat_replay_mgr:acc_replay_reference(ReplayId),
    NewPos = case Pos1 of
                 1 -> 17;
                 3 -> 18;
                 5 -> 19;
                 7 -> 20;
                 9 -> 21;
                 11 -> 22;
                 13 -> 23;
                 15 -> 24;
                 17 -> 25;
                 18 -> 26;
                 19 -> 27;
                 20 -> 28
             end,
    BReplayLists = [R#arena_peak_result_info{ret = util:if_true(Temp == 2, 1, 2), a_end_hp = BTemp, b_end_hp = ATemp} ||
        R = #arena_peak_result_info{ret = Temp, a_end_hp = ATemp, b_end_hp = BTemp} <- ReplayLists],
    {NewPK1, NewPK2, NewPK} =
        case Result of
            ?COMBAT_RESULT_WIN ->
                update_pk_ret_info(Id1, 1, ReplayLists, 1000000 + Group * 1000 + NewPos, AStatInfo, BStatInfo, 0),
                update_pk_ret_info(Id2, 2, BReplayLists, 0, BStatInfo, AStatInfo, 0),
                {ok, R1 = #arena_peak_champion_role{score_32 = Score1, win = Win, combat_num = CombatNum}} = arena_peak_champion_db:get_role(Id1),
                update_rank(R1#arena_peak_champion_role{score_32 = Score1 + 10000, win = Win + 1, combat_num = CombatNum + 1}),
                ets:update_counter(arena_peak_champion_role, Id2, [{#arena_peak_champion_role.combat_num, 1}, {#arena_peak_champion_role.lose, 1}]),
                {PK1#peak_champion_32_pk{ret = 1}, PK2#peak_champion_32_pk{ret = 2}, PK1};
            _ ->
                update_pk_ret_info(Id1, 2, ReplayLists, 1000000 + Group * 1000 + NewPos, AStatInfo, BStatInfo, 0),
                update_pk_ret_info(Id2, 1, BReplayLists, 0, BStatInfo, AStatInfo, 0),
                {ok, R2 = #arena_peak_champion_role{score_32 = Score2, win = Win2, combat_num = CombetNum2}} = arena_peak_champion_db:get_role(Id2),
                update_rank(R2#arena_peak_champion_role{score_32 = Score2 + 10000, win = Win2 + 1, combat_num = CombetNum2 + 1}),
                ets:update_counter(arena_peak_champion_role, Id1, [{#arena_peak_champion_role.combat_num, 1}, {#arena_peak_champion_role.lose, 1}]),
                {PK1#peak_champion_32_pk{ret = 2}, PK2#peak_champion_32_pk{ret = 1}, PK2}
        end,
    L1 = lists:keyreplace(Pos1, #peak_champion_32_pk.pos, L, NewPK1),
    L2 = lists:keyreplace(Pos2, #peak_champion_32_pk.pos, L1, NewPK2),
    L3 = [NewPK#peak_champion_32_pk{pos = NewPos} | L2],
    d_ets_lib:save_d_ets(arena_peak_champion_ext, {{champion_256_temp, Group}, L3});
async_fun_combat_over(_StateName, _ChampionState, _Result, _ReplayLists, _AStatInfo, _BStatInfo, _Arg) ->
    ?ERR("战斗结束处理失败，state_name=~w, _Arg:~w", [_StateName, _Arg]).

%% @doc 更新PK结果信息
update_pk_ret_info(Id, Ret, ReplayLists, CopyId, AStatInfo, BStatInfo, GetScore) ->
    case arena_peak_champion_db:get_pk(Id) of
        {ok, PK = #peak_champion_pk{a_defense = APList, b_defense = BPList}} ->
            NewAPList = merge_partner_combat_info(APList, AStatInfo, []),
            NewBPList = merge_partner_combat_info(BPList, BStatInfo, []),
            PK1 = PK#peak_champion_pk{score = GetScore, ret = Ret, result_info = ReplayLists, a_defense = NewAPList, b_defense = NewBPList},
            ?DEBUG("更新PK结果信息:id:~w, ret=~w, replay_id=~w, copy_id=~w", [Id, Ret, ReplayLists, CopyId]),
            case Id of
                {_, ?arena_cluster_champion_robot_srvid} -> %% 机器人 清理数据
                    ets:delete(arena_peak_champion_pk, Id);
                _ ->
                    Log = #champion_role_log{logs = Logs} = arena_peak_champion_db:get_log(Id),
                    N = length(Logs) + 1,
                    NewLog = Log#champion_role_log{logs = [N | Logs]},
                    d_ets_lib:save_ets(arena_peak_champion_role_log, NewLog),
                    d_ets_lib:save_ets(arena_peak_champion_pk, PK1#peak_champion_pk{id = {Id,N}}),
                    d_ets_lib:save_ets(arena_peak_champion_pk, PK1)
            end,
            case Id =:= get(guess_roleid) of %% 当前是竞猜对象复制一个备份 供日志查看
                true ->
                    d_ets_lib:save_d_ets(arena_peak_champion_ext, {guess_id, [get(guess_id)]}),
                    d_ets_lib:save_ets(arena_peak_champion_pk, PK1#peak_champion_pk{id = get(guess_id)});
                _ ->
                    pass
            end,
            case CopyId > 0 of
                true -> %% 32强、4强需要备份
                    d_ets_lib:save_ets(arena_peak_champion_pk, PK1#peak_champion_pk{id = CopyId});
                _ ->
                    pass
            end;
        _ ->
            ?ERR("更新PK结果失败:~w", [Id])
    end.
%% @doc 合并伙伴战斗信息
merge_partner_combat_info([], _, List) ->
    lists:reverse(List);
merge_partner_combat_info([P = #arena_peak_role_defense{plist = PList} | T], StatInfo, List) ->
    NewPList = [merge_partner_combat_info(PT, StatInfo)|| PT <- PList],
    merge_partner_combat_info(T, StatInfo, [P#arena_peak_role_defense{plist = NewPList} | List]).
merge_partner_combat_info(P = #arena_peak_role_partner{id = Id}, StatInfo) ->
    case maps_util:keyfind(StatInfo, object_id, Id) of
        {ok, #{hurt := Hurt, curt := Curt, be_hurt := BeHurt}} ->
            P#arena_peak_role_partner{hurt = Hurt, curt = Curt, behurt = BeHurt};
        _ ->
%%            ?ERR("查找不到伙伴战斗信息,id=~w, bid=~w StatInfo=~w", [Id, Bid, StatInfo]),
            P#arena_peak_role_partner{hurt = 0, curt = 0, behurt = 0}
    end.



%% 把某个ETS表的数据全数迁移
move_ets_to_new_main(EtsName, NewMainSrvId) ->
    ?INFO("名字~w 开始时间 ~w", [EtsName, date:unixtime(ms)]),
    L = ets:tab2list(EtsName),
    move_ets_to_new_main(L, EtsName, NewMainSrvId),
    ?INFO("名字~w 结束时间 ~w", [EtsName, date:unixtime(ms)]),
    ok.
move_ets_to_new_main([], _EtsName, _NewMainSrvId) ->
    ok;
move_ets_to_new_main(List, EtsName, NewMainSrvId) ->
    {MoveList, NextMoveList} = list_util:split(50, List),  %% 每次只取50个数据迁移，以免发送时数据量过大
    cluster_lib:cast(NewMainSrvId, d_ets_lib, save_d_ets, [EtsName, MoveList]),
    move_ets_to_new_main(NextMoveList, EtsName, NewMainSrvId).