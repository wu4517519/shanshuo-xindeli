%%----------------------------------------------------
%% 跨服竞技场
%%
%% @author yzq
%%----------------------------------------------------
-module(arena_cluster_mgr).
-behaviour(gen_server).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-export([
    gm/2
    ,lock_target/2
    ,unlock_target/1
    ,sync_role/1
    ,save_log/1
    ,is_open/0
    ,is_opening/0
    ,update_role/2
    ,env_info/0
    ,send_info/3
    ,send_call/3
    ,notice_cont_win/3
    ,notice_first_rank/3
    ,merge_main_role_move_back/1
    ,move_to_new_main/1
]).
-record(state, {next_rank = 0, last_time = 0, is_main = 0, status = 0}).
-include("common.hrl").
-include("role.hrl").
-include("arena_cluster.hrl").
-include("cluster_dynamic_group.hrl").
-include("log.hrl").
-include("rank.hrl").

-define(arena_cluster_status_close, 0).  %% 赛季关闭中
-define(arena_cluster_status_open, 1).   %% 赛季开启中
-define(arena_cluster_status_idle, 2).   %% 赛季空闲期

%% 跨服缓存变量
-define(arena_cluster_info_env, arena_cluster_info).
-define(arena_cluster_info_env_def_val, #{is_main => ?false, season_start_time => 0, season_end_time => 0, temp_end_time => 0, status => ?arena_cluster_status_close, server_type => none, is_upload => ?false}).

gm(_Role, {open, Status}) ->
    case Status =:= 1 of
        true ->
            arena_cluster_mgr:send_info(?MODULE, info, [gm_open]);
        _ ->
            arena_cluster_mgr:send_info(?MODULE, info, [gm_close])
    end,
    ok.

%% @doc 同步信息角色
-spec sync_role(#role{}) -> ok.
sync_role(Role = #role{lev = Lev}) ->
    case Lev >= arena_cluster_data:get_const(lev_limt) of
        true ->  %% 若等级足够，则先在本地服保存数据
            {ok, AR} = role_convert:do(arena_cluster_role, Role),
            ets:insert(arena_cluster_role_bak, AR),
            case world_lev:get_world_lev() >= arena_cluster_data:get_const(world_lev_open) of
                true ->  %% 若世界等级足够，则直接上传到主服更新
                    send_info(?MODULE, info, [{update_main_robot, AR}]),
                    ok;
                _ ->
                    skip
            end;
        _ ->
            skip
    end.

%% @doc 保存录像
save_log({RoleId, CombatLog}) ->
    info({add_log, RoleId, CombatLog, false});
save_log({RoleId, _Power, _TarPower, CombatLog = #arena_cluster_log{}}) ->
    info({add_log, RoleId, CombatLog, false});
save_log(CombatLog = #arena_cluster_log{atk_id = Id}) ->
    info({add_log, Id, CombatLog, false}).

%% @doc 加锁处理
lock_target({_, <<>>}, _TarRoleId) -> true;
lock_target(RoleId, TarRoleId) ->
    send_call(?MODULE, call, [{arena_cluster_pk, RoleId, TarRoleId}]).

%% 解锁处理
unlock_target({_, <<>>}) -> true;
unlock_target(RoleId) ->
    send_info(?MODULE, info, [{unlock_arena_cluster_pk, RoleId}]).

%% @doc 更新角色信息
-spec update_role(role_id() | #arena_cluster_role{}, pos_integer()) -> ok.
update_role({_, <<>>}, _AddScore) ->  %% 机器人，踢除处理
    ok;
update_role(ArenaRole, AddScore) ->
    send_info(?MODULE, info, [{update_role, ArenaRole, AddScore}]).

%% @doc 更新ets数据
update_ets(Data = #arena_cluster_role{id = RoleId, rank = Rank, score = Score}, all) ->
    ets:insert(arena_cluster_rank, #arena_cluster_rank{rank = Rank, id = RoleId, score = Score}),
    ets:insert(arena_cluster_role, Data),
    dets:insert(arena_cluster_role, Data);
update_ets(Data = #arena_cluster_role{id = RoleId, rank = Rank, score = Score}, ets) ->
    ets:insert(arena_cluster_rank, #arena_cluster_rank{rank = Rank, id = RoleId, score = Score}),
    ets:insert(arena_cluster_role, Data),
    ets:insert(arena_cluster_update, {RoleId}).

%% 计算开始结束时间
calc_time() ->
    StartTime = date:unixtime() + date:week_next_diff([2], {0, 0, 0}),   %% 开启时间周二0点
    EndTime = date:unixtime() + date:week_next_diff([6], {23, 0, 0}),     %% 结束时间周六23点
    {StartTime, EndTime}.

%% @doc 是否开启信息
-spec is_open() -> true | false.
is_open() ->
    case env_info() of
        #{status := ?arena_cluster_status_open} -> true;
        _ -> false
    end.

%% 是否开启（包括暂停判断）
-spec is_opening() -> true | false.
is_opening() ->
    case env_info() of
        Map = #{status := ?arena_cluster_status_open} ->
            Day = date:day_of_the_week(),
            case lists:member(Day, arena_cluster_data:get_const(season_time)) of
                true -> true;
                _ ->
                    TempEndTime = maps:get(temp_end_time, Map, 0),  %% 是否临时开启了跨服竞技场
                    Now = date:unixtime(),
                    case TempEndTime =/= 0 andalso TempEndTime > Now of
                        true -> true;
                        _ -> false
                    end
            end;
        _ -> false
    end.

%% 状态
env_info() ->
    sys_env:get(?arena_cluster_info_env, ?arena_cluster_info_env_def_val).

%% @doc 保存七天排行信息
save_env_info(Val) ->
    sys_env:save(?arena_cluster_info_env, Val).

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
    dets:open_file(arena_cluster_role, [{file, "./dets/arena_cluster_role.dets"}, {keypos, #arena_cluster_role.id}, {type, set}]),
    dets:open_file(arena_cluster_role_bak, [{file, "./dets/arena_cluster_role_bak.dets"}, {keypos, #arena_cluster_role.id}, {type, set}]), %% 用于存储每个服满足条件的数据
    dets:open_file(role_arena_cluster_log, [{file, "./dets/role_arena_cluster_log.dets"}, {keypos, #role_arena_cluster_log.id}, {type, set}]),
    ets:new(arena_cluster_role, [set, named_table, public, {keypos, #arena_cluster_role.id}]),
    ets:new(arena_cluster_role_bak, [set, named_table, public, {keypos, #arena_cluster_role.id}]),
    ets:new(arena_cluster_rank, [set, named_table, public, {keypos, #arena_cluster_rank.rank}]),
    ets:new(arena_cluster_update, [set, named_table, public, {keypos, 1}]),
    ets:new(role_arena_cluster_log, [set, named_table, public, {keypos, #role_arena_cluster_log.id}]),
    ets:new(arena_cluster_fight_lock, [set, named_table, public, {keypos, #arena_cluster_fight_lock.id}]),
    dets:to_ets(arena_cluster_role_bak, arena_cluster_role_bak),
    util:set_timer(update_save_timer, util:rand(300, 380), update_save),
    NextDelDiff = date:week_next_diff([1, 3, 5, 7], {2, 0, 0}),  %% 选择非开放期的空闲时间进行日志清理
    util:set_timer(del_overdue_log_timer, NextDelDiff + util:rand(100, 1000), del_overdue_log),
    State = #state{},
    NewState = init_merge(State),
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, NewState}.

init_merge(State) ->
    Now = date:unixtime(),
    {_StartTime, EndTime} = calc_time(),
    case env_info() of
        Info = #{season_start_time := OldStartTime, season_end_time := OldEndTime, server_type := merge} when OldStartTime =/= 0 ->
            case Now >= OldStartTime andalso OldEndTime > Now of
                true ->  %% 在活动期间
                    NewEndTime = util:if_true(EndTime =/= OldEndTime, EndTime, OldEndTime),  %% 活动结束时间更改过，假如是在周六23~周日0点这段时间版更，可能会有问题
                    NewInfo = Info#{status => ?arena_cluster_status_open, is_main => ?true, season_end_time => NewEndTime},
                    save_env_info(NewInfo),
                    NextRank = do_init(),
                    util:set_timer(do_reward_timer, NewEndTime - Now, end_season),
                    util:set_timer(update_save_timer, util:rand(300, 380), update_save),
                    State#state{is_main = ?true, status = ?true, next_rank = NextRank};
                _ ->
                    NewEndTime = util:if_true(EndTime =/= OldEndTime, EndTime, OldEndTime),
                    NewInfo = Info#{status => ?arena_cluster_status_close, is_main => ?true, season_end_time => NewEndTime},
                    save_env_info(NewInfo),
                    NextRank = do_init(),
                    util:set_timer(do_init_timer, OldStartTime - Now, init_season),
                    State#state{is_main = ?true, next_rank = NextRank}
            end;
        _ ->
            State
    end.

handle_call({arena_cluster_pk, RoleId, TarRoleId}, _From, State = #state{status = ?arena_cluster_status_open}) ->
    Reply = case ets:lookup(arena_cluster_fight_lock, RoleId) of
                [#arena_cluster_fight_lock{}] ->
                    false;
                _ ->
                    ets:insert(arena_cluster_fight_lock, #arena_cluster_fight_lock{id = RoleId, is_fight = ?true, fight_rid = TarRoleId}),
                    true
            end,
    {reply, Reply, State};

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

%% @doc 更新角色信息
handle_info({update_role, ArenaRole = #arena_cluster_role{id = RoleId, name = Name}, AddScore}, State = #state{is_main = ?true, status = ?arena_cluster_status_open}) ->
    case arena_cluster_lib:get_role(RoleId) of
        {ok, #arena_cluster_role{score = NowScore, rank = OldRank, cont_win = ContWin}} ->
            NewScore = max(NowScore + AddScore, arena_cluster_data:get_const(min_score)),
            NewContWin = util:if_true(AddScore > 0, ContWin + 1, 0),
            cluster_dynamic_group:group_cast(?cluster_group_type_normal, ?MODULE, notice_cont_win, [RoleId, Name, NewContWin]),
            update_rank(ArenaRole#arena_cluster_role{score = NewScore, rank = OldRank, cont_win = NewContWin}, NewScore - NowScore, State);
        false -> %% 之前没有登记信息 首次登记处理
            update_rank(ArenaRole, AddScore, State)
    end;
handle_info({update_role, RoleId = {_, _}, AddScore}, State = #state{is_main = ?true, status = ?arena_cluster_status_open}) ->
    case arena_cluster_lib:get_role(RoleId) of
        {ok, ArenaRole = #arena_cluster_role{score = NowScore, rank = OldRank, cont_win = ContWin}} when OldRank > 0 ->
            NewScore = max(NowScore + AddScore, arena_cluster_data:get_const(min_score)),
            NewContWin = util:if_true(AddScore >= 0, ContWin, 0),
            update_rank(ArenaRole#arena_cluster_role{score = NewScore, cont_win = NewContWin}, NewScore - NowScore, State);
        {ok, ArenaRole = #arena_cluster_role{score = NowScore}} ->
            ?DEBUG("~w角色ID因为没有打过所以没有上榜", [RoleId]),
            NewScore = max(NowScore + AddScore, arena_cluster_data:get_const(min_score)),
            update_ets(ArenaRole#arena_cluster_role{score = NewScore}, ets),
            {noreply, State};
        false -> %% 之前没有登记信息
            ?ERR("查找不到角色信息:~w==~w", [RoleId, AddScore]),
            {noreply, State}
    end;

%% 增加日志
handle_info({add_log, RoleId, CombatLog = #arena_cluster_log{atk_id = Id = {_, Sid}, def_id = Id2, replay_list = ReplayList}, Flag}, State) ->
    #role_arena_cluster_log{list =  Logs} = arena_cluster_lib:get_log(RoleId),
    LogId = case Logs of
                [#arena_cluster_log{id = LogId1} | _] when LogId1 < 30 -> LogId1 + 1;
                _ -> 1
            end,
    ARank = arena_cluster_lib:cluster_role_rank(Id),
    BRank = arena_cluster_lib:cluster_role_rank(Id2),
    NewLogData = CombatLog#arena_cluster_log{id = LogId, atk_rank = ARank, def_rank = BRank},

    case RoleId == Id of
        true -> skip;
        _ ->
            [cluster_lib:cast(Sid, combat_replay_mgr, acc_replay_reference, [Temp]) || {_, #arena_cluster_replay{id = Temp}} <- ReplayList, Temp =/= 0]
    end,
    {NewLogs, DelLogs} = list_util:split(15, [NewLogData | Logs]),
    [[cluster_lib:cast(DelSid, combat_replay_mgr, dec_replay_reference, [Temp])||{_, #arena_cluster_replay{id = Temp}} <- ReplayListT, Temp =/= 0] || #arena_cluster_log{atk_id = {_, DelSid}, replay_list = ReplayListT} <- DelLogs],
    ets:insert(role_arena_cluster_log, #role_arena_cluster_log{id = RoleId, list = NewLogs}),
    dets:insert(role_arena_cluster_log, #role_arena_cluster_log{id = RoleId, list = NewLogs}),
    %% 判断是否保存在大神风采录像(目前保存双方日志, 只在进攻方处理)
    case Flag of
        true ->
            send_info(?MODULE, info, [{add_highlight, NewLogData}]);
        _ -> ok
    end,
    {noreply, State};

%% 清除日志
handle_info({del_log, RoleId}, State) ->
    #role_arena_cluster_log{list =  Logs} = arena_cluster_lib:get_log(RoleId),
    {NewLogs, DelLogs} = case Logs of
                [LogData = #arena_cluster_log{} | Other] -> {Other, [LogData]};
                _ -> {Logs, []}
            end,

    [[cluster_lib:cast(DelSid, combat_replay_mgr, dec_replay_reference, [Temp])||{_, #arena_cluster_replay{id = Temp}} <- ReplayListT, Temp =/= 0] || #arena_cluster_log{atk_id = {_, DelSid}, replay_list = ReplayListT} <- DelLogs],
    ets:insert(role_arena_cluster_log, #role_arena_cluster_log{id = RoleId, list = NewLogs}),
    dets:insert(role_arena_cluster_log, #role_arena_cluster_log{id = RoleId, list = NewLogs}),
    {noreply, State};

%% 增加亮眼表现
handle_info({add_highlight, NewLogData = #arena_cluster_log{atk_id =  {_, Sid}, replay_list = ReplayList}}, State = #state{is_main = ?true, status = ?arena_cluster_status_open}) ->
    ?DEBUG("跨服竞技场新增亮眼表现"),
    #role_arena_cluster_log{list = Logs} = arena_cluster_lib:get_log(0),
    {NewLogs, DelLogs} = list_util:split(30, [NewLogData | Logs]),
    [cluster_lib:cast(Sid, combat_replay_mgr, acc_replay_reference, [Temp]) || {_, #arena_cluster_replay{id = Temp}} <- ReplayList],
    [[cluster_lib:cast(DelSid, combat_replay_mgr, dec_replay_reference, [Temp])||{_, #arena_cluster_replay{id = Temp}} <- ReplayListT] || #arena_cluster_log{atk_id = {_, DelSid}, replay_list = ReplayListT} <- DelLogs],
    ets:update_element(role_arena_cluster_log, 0, [{#role_arena_cluster_log.list, NewLogs}]),
    {noreply, State};

%% 删除过期的录像文件
handle_info(del_overdue_log, State) ->
    try
        Now = date:unixtime(),
        Fun = fun(RL = #role_arena_cluster_log{list = LogsT}, Acc) ->
                    Logs = [arena_cluster_lib:log_ver(I) || I <- LogsT],
                    {NewLogs, DelLogs} = lists:partition(fun(#arena_cluster_log{time = Time}) -> Now - Time < ?day_s(14) end, Logs), %% 两周以上的录像清除
                    [[cluster_lib:cast(DelSid, combat_replay_mgr, dec_replay_reference, [Temp])||{_, #arena_cluster_replay{id = Temp}} <- ReplayListT, Temp =/= 0] || #arena_cluster_log{atk_id = {_, DelSid}, replay_list = ReplayListT} <- DelLogs],
                    case NewLogs of
                        [_ | _] ->
                            NewRL = RL#role_arena_cluster_log{list = NewLogs},
                            [NewRL | Acc];
                        _ ->
                            Acc
                    end;
                (_, Acc) ->
                    Acc
            end,
        L = dets:foldl(Fun, [], role_arena_cluster_log),
        dets:delete_all_objects(role_arena_cluster_log),
        ets:delete_all_objects(role_arena_cluster_log),
        dets:insert(role_arena_cluster_log, L),
        NextDiff = date:week_next_diff([1, 3, 5, 7], {2, 0, 0}),
        util:set_timer(del_overdue_log_timer, NextDiff + util:rand(100, 1000), del_overdue_log)
    catch
        _TryC:_TryE ->
            ?ERR("出错啦:~w : ~w error:~w", [_TryC, _TryE, erlang:get_stacktrace()])
    end,
    {noreply, State};

%% 剔除正在战斗的状态
handle_info({unlock_arena_cluster_pk, RoleId}, State) ->
    ets:delete(arena_cluster_fight_lock, RoleId),
    {noreply, State};

%% 跨服开启
handle_info(cluster_open, State) ->
    Now = date:unixtime(),
    case env_info() of
        Info = #{server_type := merge, status := ?arena_cluster_status_close, season_start_time := OldStartTime} ->
            case cluster_dynamic_group:is_main(?cluster_group_type_normal) of
                true ->
                    ?INFO("跨服竞技场由合服形式转换为跨服形式，本服为主服"),
                    NewInfo = Info#{status => ?arena_cluster_status_close, is_main => ?true, server_type => cluster},
                    save_env_info(NewInfo),
                    NextRank = do_init(),
                    util:set_timer(do_init_timer, OldStartTime - Now, init_season),
                    {noreply, State#state{is_main = ?true, next_rank = NextRank}};
                _ ->
                    ?INFO("跨服竞技场由合服形式转换为跨服形式，本服为非主服"),
                    NewInfo = Info#{status => ?arena_cluster_status_close, is_main => ?false, server_type => cluster},
                    save_env_info(NewInfo),
                    {noreply, State#state{is_main = ?false}}
            end;
        Info = #{server_type := merge} -> %% 假如正在开启中，则本赛季依旧沿用本地版本，下赛季启用跨服版本
            ?INFO("跨服竞技场由合服换为待跨服模式"),
            NewInfo = Info#{server_type => ready_cluster},
            save_env_info(NewInfo),
            {noreply, State};
        #{server_type := ready_cluster} ->
            ?INFO("跨服竞技待跨服模式时收到通知，不做处理"),
            {noreply, State};
        _ ->
            ?INFO("跨服竞技跨服模式开启"),
            case cluster_dynamic_group:is_main(?cluster_group_type_normal) of
                true ->
                    {StartTime, EndTime} = calc_time(),
                    case env_info() of
                        Info = #{season_start_time := 0} ->
                            case StartTime > EndTime of
                                true -> %% 已经在活动开启时间段了
                                    NewInfo = Info#{season_start_time => Now, season_end_time => EndTime, status => ?arena_cluster_status_open, is_main => ?true, server_type => cluster},
                                    save_env_info(NewInfo),
                                    NextRank = do_init(),
                                    util:set_timer(do_reward_timer, EndTime - Now, end_season),
                                    util:set_timer(update_save_timer, util:rand(300, 380), update_save),
                                    cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, ?MODULE, info, [{sync_cluster_info, NewInfo}]),
                                    ?INFO("跨服竞技跨服模式开启:~w", [NewInfo]),
                                    {noreply, State#state{is_main = ?true, status = ?arena_cluster_status_open, next_rank = NextRank}};
                                _ -> %% 活动尚未开启
                                    NewInfo = Info#{season_start_time => StartTime, season_end_time => EndTime, status => ?arena_cluster_status_close, is_main => ?true, server_type => cluster},
                                    save_env_info(NewInfo),
                                    NextRank = do_init(),
                                    util:set_timer(do_init_timer, StartTime - Now, init_season),
                                    cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, ?MODULE, info, [{sync_cluster_info, NewInfo}]),
                                    ?INFO("跨服竞技跨服模式开启:~w", [NewInfo]),
                                    {noreply, State#state{is_main = ?true, status = ?arena_cluster_status_close, next_rank = NextRank}}
                            end;
                        Info = #{season_start_time := OldStartTime, season_end_time := OldEndTime}->
                            case Now >= OldStartTime andalso OldEndTime > Now of
                                true ->  %% 在活动期间
                                    NewEndTime = util:if_true(EndTime =/= OldEndTime, EndTime, OldEndTime),  %% 活动结束时间更改过，假如是在周六23~周日0点这段时间版更，可能会有问题
                                    NewInfo = Info#{status => ?arena_cluster_status_open, is_main => ?true, server_type => cluster, season_end_time => NewEndTime},
                                    save_env_info(NewInfo),
                                    NextRank = do_init(),
                                    util:set_timer(do_reward_timer, NewEndTime - Now, end_season),
                                    util:set_timer(update_save_timer, util:rand(300, 380), update_save),
                                    cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, ?MODULE, info, [{sync_cluster_info, NewInfo}]),
                                    ?INFO("跨服竞技跨服模式开启:~w", [NewInfo]),
                                    {noreply, State#state{is_main = ?true, status = ?true, next_rank = NextRank}};
                                _ ->
                                    NewEndTime = util:if_true(EndTime =/= OldEndTime, EndTime, OldEndTime),
                                    NewInfo = Info#{status => ?arena_cluster_status_close, is_main => ?true, server_type => cluster, season_end_time => NewEndTime},
                                    save_env_info(NewInfo),
                                    NextRank = do_init(),
                                    util:set_timer(do_init_timer, OldStartTime - Now, init_season),
                                    cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, ?MODULE, info, [{sync_cluster_info, NewInfo}]),
                                    ?INFO("跨服竞技跨服模式开启:~w", [NewInfo]),
                                    {noreply, State#state{is_main = ?true, status = ?arena_cluster_status_close, next_rank = NextRank}}
                            end
                    end;
                _ ->
                    {noreply, State}
            end
    end;

handle_info({sync_cluster_info, Info}, State) when is_map(Info)->
    ?DEBUG("sync_cluster_info ~w",[Info]),
    case env_info() of
        #{server_type := ServerType} when ServerType == merge orelse ServerType == ready_cluster ->
            ?INFO("跨服竞技同步状态时不满足状态 ~w", [ServerType]),
            {noreply, State};
        _ ->
            case cluster_dynamic_group:is_main(?cluster_group_type_normal) of
                false ->
                    util:unset_timer(do_init_timer),
                    util:unset_timer(do_reward_timer),
                    save_env_info(Info#{is_main => ?false, server_type => cluster}),
                    role_group:apply(world, {arena_cluster, push_open, []}),
                    {noreply, State#state{is_main = ?false}};
                _ ->
                    {noreply, State}
            end
    end;

handle_info({sync_hero_hall, HeroHall}, State)->
    case cluster_dynamic_group:is_main(?cluster_group_type_normal) of
        false ->
            sys_env:save(arena_cluster_hero_hall, HeroHall),
            {noreply, State};
        _ ->
            {noreply, State}
    end;

%% 重新开启赛季时初始化状态
handle_info(init_season, State = #state{is_main = ?true, status = ?arena_cluster_status_close}) ->
    Info = #{season_end_time := EndTime} = env_info(),
    NewInfo = Info#{status => ?arena_cluster_status_open},
    save_env_info(NewInfo),
    cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, ?MODULE, info, [{sync_cluster_info, NewInfo}]),
    Now = date:unixtime(),
    util:unset_timer(do_init_timer),
    util:set_timer(do_reward_timer, EndTime - Now, end_season),
    util:set_timer(update_save_timer, util:rand(300, 380), update_save),
    role_group:apply(world, {arena_cluster, push_open, []}),
    ?INFO("init_season:~w", [NewInfo]),
    {noreply, State#state{status = ?arena_cluster_status_open, next_rank = 1}};  %% 从头再来

%% 结束赛季时发奖励
handle_info(end_season, State = #state{is_main = ?true, status = ?arena_cluster_status_open}) ->
    Info = env_info(),
    {StartTime, EndTime} = calc_time(),
    Now = date:unixtime(),
    season_reward(1),

    SelfId = sys_lib:srv_id(),
    RankList = case lists:member(SelfId, [<<"symlf_1">>, <<"symlf_2">>, <<"symlf_3">>, <<"symlf_4">>, <<"symlf_5">>, <<"symlf_6">>]) of
        true ->
            arena_cluster_lib:list_rank(arena_peak_champion_data:get_constant(battle_members1));
        _ ->
            arena_cluster_lib:list_rank(arena_peak_champion_data:get_constant(battle_members))
    end,
    sys_env:save(arena_peak_champione_data, RankList),

    FeatRank = [{PushId, PushRank} || #arena_cluster_role{id = PushId, rank = PushRank} <- arena_cluster_lib:list_rank(100)],
    cluster_dynamic_group:group_cast(?cluster_group_type_normal, room_feat_mgr, info, [{arena_cluster_do_feat, FeatRank}]),

    log_rank:save(?rank_arena_cluster),
    HeroHall = arena_cluster_lib:hero_hall(),
    sys_env:save(arena_cluster_hero_hall, HeroHall),   %% 更新英雄殿
    cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, ?MODULE, info, [{sync_hero_hall, HeroHall}]),

    L = ets:tab2list(arena_cluster_role),
    ets:delete_all_objects(arena_cluster_rank),
    ets:delete_all_objects(arena_cluster_role),
    dets:delete_all_objects(arena_cluster_role),
    ets:delete_all_objects(arena_cluster_update),
    ets:delete_all_objects(arena_cluster_fight_lock),
    season_reset(L),  %% 赛季重置

    case EndTime > StartTime of
        true ->
            case Info of
                #{server_type := merge} ->
                    NewInfo = Info#{season_start_time => StartTime, season_end_time => EndTime, status => ?arena_cluster_status_close},
                    save_env_info(NewInfo),
                    util:set_timer(do_init_timer, StartTime - Now, init_season);
                _ -> %% ready_cluster和cluster模式
                    case cluster_dynamic_group:is_main(?cluster_group_type_normal) of
                        true ->
                            NewInfo = Info#{season_start_time => StartTime, season_end_time => EndTime, status => ?arena_cluster_status_close, server_type => cluster, is_main => ?true},
                            save_env_info(NewInfo),
                            cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, ?MODULE, info, [{sync_cluster_info, NewInfo}]),
                            util:set_timer(do_init_timer, StartTime - Now, init_season);
                        _ ->
                            NewInfo = Info#{season_start_time => StartTime, season_end_time => EndTime, status => ?arena_cluster_status_close, server_type => cluster, is_main => ?false},
                            save_env_info(NewInfo)
                    end
            end,
            ok;
        _ ->
            ?ERR("跨服竞技场进入错误的结算时间【~w】【~w】", [StartTime, EndTime]),
            NewInfo = Info#{season_start_time => Now + ?minu_s(30), season_end_time => EndTime, status => ?arena_cluster_status_close},
            save_env_info(NewInfo),
            cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, ?MODULE, info, [{sync_cluster_info, NewInfo}]),
            util:set_timer(do_init_timer, ?minu_s(30), init_season),
            ok
    end,
    role_group:apply(world, {arena_cluster, push_open, []}),
    role_group:apply(world, {arena_cluster, push, []}),
    ?INFO("end_season:~w", [{StartTime, EndTime}]),
    {noreply, State#state{status = ?arena_cluster_status_close, next_rank = 1}};

%% 更新主服机器人数据
handle_info({update_main_robot, #arena_cluster_role{id = RoleId, lev = Lev, name = Name, power = Power, face = FaceId, gid = Gid, gname = GName, lookid = LookId, avatar_id = AvatarId, max_power = MaxPower}}, State = #state{is_main = ?true}) ->
    case ets:member(arena_cluster_role, RoleId) of
        true ->
            L = [{#arena_cluster_role.lev, Lev}, {#arena_cluster_role.name, Name}, {#arena_cluster_role.power, Power}, {#arena_cluster_role.face, FaceId}, {#arena_cluster_role.gid, Gid}, {#arena_cluster_role.gname, GName}, {#arena_cluster_role.lookid, LookId},
                {#arena_cluster_role.avatar_id, AvatarId}, {#arena_cluster_role.max_power, MaxPower}],
            ets:update_element(arena_cluster_role, RoleId, L);
        _ -> skip
    end,
    {noreply, State};

%% 首次开通的时候，上传玩家机器人数据到主服
handle_info(first_sync_robot_to_main_zone, State) ->
    LimitWorldLev = arena_cluster_data:get_const(world_lev_open),
    WorldLev = world_lev:get_world_lev(),
    case LimitWorldLev =< WorldLev of
        true ->
            ?INFO("上传机器人数据到主服"),
            L = load(),
            put(arena_cluster_sync_robot_to_main_zone, L),
            ets:insert(arena_cluster_role_bak, L),
            Info = env_info(),
            save_env_info(Info#{is_upload => ?true}),
            erlang:send_after(util:rand(1, 180), self(), sync_robot_to_main_zone);
        _ -> ok
    end,
    {noreply, State};

handle_info(clear_data, State = #state{status = ?arena_cluster_status_close}) ->
    ets:delete_all_objects(arena_cluster_rank),
    ets:delete_all_objects(arena_cluster_role),
    dets:delete_all_objects(arena_cluster_role),
    ets:delete_all_objects(arena_cluster_update),
    ets:delete_all_objects(arena_cluster_fight_lock),
    Info = env_info(),
    save_env_info(Info#{is_upload => ?false}), %% 判断为尚未上传到主服
    {noreply, State};

%% 定时保存处理
handle_info(update_save, State = #state{is_main = ?true}) ->
    ?DEBUG("跨服竞技场数据保存:~w", [ets:info(arena_cluster_update, size)]),
        catch do_save_update(ets:tab2list(arena_cluster_update)),
    ets:delete_all_objects(arena_cluster_update),
    util:set_timer(update_save_timer, util:rand(300, 380), update_save),
    {noreply, State};

handle_info(clear_data, State) ->
    ?ERR("在跨服竞技场进行期间重新分配了跨服分组"),
    {noreply, State};

%% 跨服重新分布的时候，上传玩家机器人数据到主服
handle_info(re_sync_robot_to_main_zone, State) ->
    ?INFO("开始同步跨服竞技场机器人到主服"),
    LimitWorldLev = arena_cluster_data:get_const(world_lev_open),
    WorldLev = world_lev:get_world_lev(),
    case LimitWorldLev =< WorldLev of
        true ->
            L = ets:tab2list(arena_cluster_role_bak),
            put(arena_cluster_sync_robot_to_main_zone, L),
            Info = env_info(),
            save_env_info(Info#{is_upload => ?true}),
            erlang:send_after(util:rand(1, 180), self(), sync_robot_to_main_zone);
        _ -> ok
    end,
    {noreply, State};

%% 世界等级改变导致满足上传条件的时候，上传机器人数据到主服
handle_info({change_world_lev, NewWorldLev}, State) ->
    Info = env_info(),
    IsUpLoad = maps:get(is_upload, Info, ?true),
    LimitWorldLev = arena_cluster_data:get_const(world_lev_open),
    case IsUpLoad =:= ?false andalso LimitWorldLev =< NewWorldLev of
        true ->
            ?INFO("世界等级条件满足了，所以尝试上传机器人数据到主服"),
            L = ets:tab2list(arena_cluster_role_bak),
            put(arena_cluster_sync_robot_to_main_zone, L),
            Info = env_info(),
            save_env_info(Info#{is_upload => ?true}),
            role_group:apply(world, {arena_cluster, push_open, []}),
            erlang:send_after(util:rand(1, 180), self(), sync_robot_to_main_zone);
        _ -> ok
    end,
    {noreply, State};

%% 上传玩家机器人数据
handle_info(sync_robot_to_main_zone, State) ->
    case get(arena_cluster_sync_robot_to_main_zone) of
        [PushRole = #arena_cluster_role{} | L] ->
            cluster_dynamic_group:cast_main(?cluster_group_type_normal, ?MODULE, info, [{main_zone_update_robot, PushRole}]),
            put(arena_cluster_sync_robot_to_main_zone, L),
            erlang:send_after(util:rand(100, 280), self(), sync_robot_to_main_zone);
        _ ->
            ok
    end,
    {noreply, State};

%% 主服更新数据
handle_info({main_zone_update_robot, PushRole = #arena_cluster_role{id = RoleId}}, State) ->
    case ets:member(arena_cluster_role, RoleId) of
        true ->
            ?ERR("同步数据到主服的时候，居然原本就存在有该角色ID了 ~w", [RoleId]),
            skip;
        _ ->
            update_ets(PushRole, all)
    end,
    {noreply, State};

handle_info(gm_open, State = #state{is_main = ?true}) ->
    ?INFO("GM有人输入了临时开启跨服赛"),
    Now = date:unixtime(),
    case env_info() of
        Info when is_map(Info) ->
            TempEndTime = date:unixtime({next_day, Now}),
            NewInfo = Info#{season_start_time => Now, temp_end_time => TempEndTime},
            save_env_info(NewInfo),
            util:set_timer(do_init_timer, 5, init_season),
            cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, ?MODULE, info, [{sync_cluster_info, NewInfo}]),
            {noreply, State};
        _ ->
            ?INFO("GM跨服赛已经在开启阶段"),
            {noreply, State}
    end;

handle_info(gm_close, State = #state{is_main = ?true}) ->
    ?INFO("GM有人输入了关闭跨服赛"),
    case env_info() of
        #{status := ?arena_cluster_status_open} ->
            util:set_timer(do_reward_timer, 5, end_season),
            {noreply, State};
        _ ->
            ?INFO("GM跨服已经在关闭阶段"),
            {noreply, State}
    end;

%% 通知当前的主服，本服即将进行合服，让主服把属于本服的数据迁移回本服做保存
handle_info(notice_main_merge, State) ->
    SrvId = sys_lib:srv_id(),
    SrvList = sys_lib:srv_full_id(),
    ?INFO("通知主服进行合服操作, 合服ID: ~w", [SrvList]),
    cluster_dynamic_group:cast_main(?cluster_group_type_normal, ?MODULE, info, [{main_role_move_back, SrvId, SrvList}]),
    {noreply, State};

%% 合服数据迁移回本服
handle_info({main_role_move_back, SrvId, SrvList}, State) ->
    MainSrvId = sys_lib:srv_id(),
    case MainSrvId == SrvId of
        true ->
            {MoveList, KeepList} = merge_arena_cluster_role(SrvList),
            d_ets_lib:save_d_ets(arena_cluster_role, MoveList),
            d_ets_lib:save_d_ets(arena_cluster_role, KeepList),
            ?INFO("跨服竞技原服即是主服，迁移大小 ~w ~w", [length(MoveList), length(KeepList)]),
            ets:delete_all_objects(arena_cluster_rank),
            NextRank = do_init2(),
            {noreply, State#state{next_rank = NextRank}};
        _ ->
            ?INFO("~w的数据需要迁移到~w，原大小~w", [SrvList, SrvId, ets:info(arena_cluster_role, size)]),
            {MoveList, KeepList} = merge_arena_cluster_role(SrvList),
            MoveName = list_to_atom(lists:concat(["arena_cluster_role_move_", bitstring_to_list(SrvId)])),  %% 防止该主服旗下多个服准备合服
            put(MoveName, MoveList),
            erlang:send_after(util:rand(1, 180), self(), {move_back_robot_to_local, SrvId, MoveName}),
            [d_ets_lib:clear_d_ets(arena_cluster_role, DelId)  || #arena_cluster_role{id = DelId} <- MoveList],
            ets:delete_all_objects(arena_cluster_rank),
            d_ets_lib:save_d_ets(arena_cluster_role, KeepList),
            NextRank = do_init2(),
            {noreply, State#state{next_rank = NextRank}}
    end;

%% 每100毫秒上传一部分数据到要原服中
handle_info({move_back_robot_to_local, SrvId, MoveName}, State) ->
    case get(MoveName) of
        [PushRole = #arena_cluster_role{} | L] ->
            {AddPushRole, NextL} = list_util:split(20, L),
            cluster_lib:cast(SrvId, ?MODULE, info, [{local_zone_update_robot, [PushRole | AddPushRole]}]),
            put(MoveName, NextL),
            erlang:send_after(util:rand(50, 150), self(), {move_back_robot_to_local, SrvId, MoveName});
        _ ->
            ?INFO("~w的本服数据迁移已完成", [SrvId]),
            ok
    end,
    {noreply, State};

handle_info({local_zone_update_robot, PushList = [#arena_cluster_role{} | _]}, State) ->
    Fun = fun(PushRole = #arena_cluster_role{id = RoleId}) ->
        case ets:member(arena_cluster_role, RoleId) of
            true ->
                ?INFO("跨服竞技角色居然原本就有了 ~w", [RoleId]),
                skip;
            _ ->
                d_ets_lib:save_d_ets(arena_cluster_role, PushRole)
        end
    end,
    lists:foreach(Fun, PushList),
    {noreply, State};

%% 数据迁移到新主服的地方
handle_info({move_to_new_main, NewMainSrvId}, State) ->
    SrvList = sys_lib:srv_full_id(),  %% 应该留在这个服的数据仍然保留
    {MoveList, KeepList} = merge_arena_cluster_role(SrvList),
    put(arena_cluster_role_move_new_main, KeepList),
    erlang:send_after(util:rand(1, 180), self(), {move_back_robot_to_new_main, NewMainSrvId}),
    [d_ets_lib:clear_d_ets(arena_cluster_role, DelId)  || #arena_cluster_role{id = DelId} <- KeepList],
    ets:delete_all_objects(arena_cluster_rank),
    d_ets_lib:save_d_ets(arena_cluster_role, MoveList),
    ?INFO("数据迁移到~w  大小 ~w ~w ", [NewMainSrvId, length(MoveList), length(KeepList)]),
    {noreply, State#state{status = ?arena_cluster_status_close}};

%% 每100毫秒上传一部分数据到要新主服中
handle_info({move_back_robot_to_new_main, NewMainSrvId}, State) ->
    case get(arena_cluster_role_move_new_main) of
        [PushRole = #arena_cluster_role{} | L] ->
            {AddPushRole, NextL} = list_util:split(20, L),
            cluster_lib:cast(NewMainSrvId, ?MODULE, info, [{new_main_update_robot, [PushRole | AddPushRole]}]),
            put(arena_cluster_role_move_new_main, NextL),
            erlang:send_after(util:rand(50, 150), self(), {move_back_robot_to_new_main, NewMainSrvId});
        _ ->
            ?INFO("新主服数据迁移已完成"),
            cluster_lib:cast(NewMainSrvId, ?MODULE, info, [move_to_new_main_finish]),
            ok
    end,
    {noreply, State};

handle_info({new_main_update_robot, PushList = [#arena_cluster_role{} | _]}, State) ->
    Fun = fun(PushRole = #arena_cluster_role{id = RoleId}) ->
        case ets:member(arena_cluster_role, RoleId) of
            true ->
                ?INFO("跨服竞技角色居然原本就有了 ~w", [RoleId]),
                skip;
            _ ->
                d_ets_lib:save_d_ets(arena_cluster_role, PushRole)
        end
    end,
    lists:foreach(Fun, PushList),
    {noreply, State};

%% 迁移完毕
handle_info(move_to_new_main_finish, State) ->
    Info = env_info(),
    NewInfo = Info#{is_main => ?true},
    save_env_info(NewInfo),
    Status = maps:get(status, Info, ?arena_cluster_status_close),
    NextRank = do_init2(),
    erlang:send_after(10000, ?MODULE, cluster_open), %% 在10秒后通知新主服重新定位，因为需要时间重新进行跨服数据重置，并且设置定时器
    ?INFO("跨服竞技场迁移前~w 迁移后~w", [Info, NewInfo]),
    {noreply, State#state{next_rank = NextRank, is_main = ?true, status = Status}};

%%handle_info(gm_clear, State) ->
%%
%%    L = ets:tab2list(arena_cluster_role),
%%    ets:delete_all_objects(arena_cluster_rank),
%%    ets:delete_all_objects(arena_cluster_role),
%%    dets:delete_all_objects(arena_cluster_role),
%%    ets:delete_all_objects(role_arena_cluster_log),
%%    dets:delete_all_objects(role_arena_cluster_log),
%%    ets:delete_all_objects(arena_cluster_update),
%%    ets:delete_all_objects(arena_cluster_fight_lock),
%%    season_reset(L),  %% 赛季重置
%%
%%    {noreply, State#state{next_rank = 1}};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    Info = env_info(),
    save_env_info(Info#{status => ?arena_cluster_status_close}),
    dets:insert(arena_cluster_role, ets:tab2list(arena_cluster_role)),
    dets:insert(arena_cluster_role_bak, ets:tab2list(arena_cluster_role_bak)),
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% @doc 初始化处理
do_init() ->
    d_ets_lib:load_dets_to_ets(arena_cluster_role, arena_cluster_role, undefined),
    do_init2().

do_init2() ->
    Fun = fun(#arena_cluster_role{id = RoleId, rank = Rank, score = Score}, Rank1) ->
        case Rank > 0 of
            true -> ets:insert(arena_cluster_rank, #arena_cluster_rank{rank = Rank, id = RoleId, score = Score});
            _ -> skip
        end,
        max(Rank, Rank1)
          end,
    ets:foldl(Fun, 0, arena_cluster_role) + 1.

%% @doc 更新竞技排行榜
update_rank(ArenaRole = #arena_cluster_role{id = RoleId, name = Name, score = Score, rank = 0}, ChangeScore, State = #state{next_rank = NextRank}) -> %% 原来并不在榜上
    case Score < arena_cluster_data:get_const(in_rank_min_score) of
        true -> %% 之前没有上榜 现在也上不了榜
            update_ets(ArenaRole, ets),
            {noreply, State};
        false -> %% 之前没有上榜 现在可上榜
            {ok, #arena_cluster_role{rank = NewRank}} = do_update_rank(ArenaRole#arena_cluster_role{rank = NextRank}, ChangeScore),
            role_lib:cast(by_id, RoleId, {arena_cluster, set_best_rank, [NewRank]}),
            cluster_dynamic_group:group_cast(?cluster_group_type_normal, ?MODULE, notice_first_rank, [RoleId, Name, NewRank]),
            {noreply, State#state{next_rank = NextRank + 1, last_time = date:unixtime()}}
    end;
update_rank(ArenaRole = #arena_cluster_role{id = RoleId, name = Name, rank = OldRank}, ChangeScore, State = #state{next_rank = NextRank}) -> %% 原来就在榜上
    {ok, #arena_cluster_role{rank = NewRank}} = do_update_rank(ArenaRole, ChangeScore),
    case NewRank < OldRank andalso NewRank > 0 of
        true ->
            cluster_dynamic_group:group_cast(?cluster_group_type_normal, ?MODULE, notice_first_rank, [RoleId, Name, NewRank]),
            role_lib:cast(by_id, RoleId, {arena_cluster, set_best_rank, [NewRank]});
        _ -> role_lib:cast(by_id, RoleId, {arena_cluster, push, []})
    end,
    NewNextRank = util:if_true(NewRank =:= 0, NextRank - 1, NextRank),
    {noreply, State#state{next_rank = NewNextRank, last_time = date:unixtime()}}.

do_update_rank(ArenaRole = #arena_cluster_role{rank = 1}, ChangeScore) when ChangeScore >= 0 ->
    update_ets(ArenaRole, ets),
    {ok, ArenaRole};
do_update_rank(ArenaRole = #arena_cluster_role{rank = Rank, score = Score}, ChangeScore) when ChangeScore >= 0 -> %% 加分 排名向上尝试
    case ets:lookup(arena_cluster_rank, Rank - 1) of
        [#arena_cluster_rank{id = RoleId2, score = Score2}] when Score > Score2 ->
            ets:insert(arena_cluster_rank, #arena_cluster_rank{rank = Rank, id = RoleId2, score = Score2}),
            ets:update_element(arena_cluster_role, RoleId2, {#arena_cluster_role.rank, Rank}),
            ets:insert(arena_cluster_update, {RoleId2}),
            do_update_rank(ArenaRole#arena_cluster_role{rank = Rank - 1}, ChangeScore);
        _ ->
            update_ets(ArenaRole, ets),
            {ok, ArenaRole}
    end;
do_update_rank(ArenaRole = #arena_cluster_role{rank = Rank, score = Score}, ChangeScore) -> %% 扣分 排名向下尝试
    case ets:lookup(arena_cluster_rank, Rank + 1) of
        [#arena_cluster_rank{id = RoleId2, score = Score2}] when Score < Score2 ->
            ets:insert(arena_cluster_rank, #arena_cluster_rank{rank = Rank, id = RoleId2, score = Score2}),
            ets:update_element(arena_cluster_role, RoleId2, {#arena_cluster_role.rank, Rank}),
            ets:insert(arena_cluster_update, {RoleId2}),
            do_update_rank(ArenaRole#arena_cluster_role{rank = Rank + 1}, ChangeScore);
        _ ->
            case Score >= arena_cluster_data:get_const(in_rank_min_score) of
                true ->
                    update_ets(ArenaRole, ets),
                    {ok, ArenaRole};
                false -> %% 不能继续在榜上了
                    ets:delete(arena_cluster_rank, Rank),
                    update_ets(ArenaRole#arena_cluster_role{rank = 0}, ets),
                    {ok, ArenaRole#arena_cluster_role{rank = 0}}
            end
    end.

%% @doc 赛季结算奖励
season_reward(Rank) ->
    case arena_cluster_data:rank_reward(Rank) of
        Items = [_ | _] ->
            case arena_cluster_lib:rank_role(Rank) of
                {ok, #arena_cluster_role{id = {_, <<"robot">>}}} ->
                    season_reward(Rank + 1);
                {ok, #arena_cluster_role{id = {_, <<>>}}} ->
                    season_reward(Rank + 1);
                {ok, #arena_cluster_role{id = RoleId = {_, Sid}}} ->
                    mail:send(RoleId, {?T("跨服竞技场赛季结算排名奖励"), color:msg(?T("尊敬的冒险者，您在本赛季跨服竞技场中获得~ts名的名次，获得下列的排名奖励！请再接再厉！ヾ（≧∇≦）〃"), [{green,Rank}]), items, Items, ?LS("跨服竞技场")}),
                    catch cluster_lib:cast(Sid, role_weekly_mgr, info, [{arena_cluster_rank, RoleId, Rank}]),
                    season_reward(Rank + 1);
                _ ->
                    ?ERR("跨服竞技场的奖励在[~w]名次停止发送", [Rank]),
                    ok
            end;
        _ ->
            ok
    end.

%% 划分需要迁移的服的数据
merge_arena_cluster_role(SrvList) ->
    L = ets:tab2list(arena_cluster_role),
    merge_arena_cluster_role(L, [], [], SrvList).

merge_arena_cluster_role([], MoveList, KeepList, _SrvList) ->
    KeepListT = lists:reverse(lists:keysort(#arena_cluster_role.score, KeepList)), %% 保留的数据按积分从大到小排列
    NewKeepList = merge_arena_cluster_rank(KeepListT, 1, []),   %% 重新排名
    {MoveList, NewKeepList};
merge_arena_cluster_role([R = #arena_cluster_role{id = {_, SrvId}} | Other], MoveList, KeepList, SrvList) ->
    case lists:member(SrvId, SrvList) of
        true -> %% 在迁移的范围内
            NewR = R#arena_cluster_role{rank = 0},
            NewMoveList = [NewR | MoveList],
            merge_arena_cluster_role(Other, NewMoveList, KeepList, SrvList);
        _ ->  %% 非迁移范围内，则根据前面删除的排名，重新定位新排名
            NewKeepList = [R | KeepList],
            merge_arena_cluster_role(Other, MoveList, NewKeepList, SrvList)
    end.

merge_arena_cluster_rank([], _NowRank, KeepList) ->
    KeepList;
merge_arena_cluster_rank([R = #arena_cluster_role{rank = 0} | Other], NowRank, KeepList) ->  %% 没有排名的原来也没有上榜，不需要排名
    merge_arena_cluster_rank(Other, NowRank, [R | KeepList]);
merge_arena_cluster_rank([R = #arena_cluster_role{} | Other], NowRank, KeepList) ->
    merge_arena_cluster_rank(Other, NowRank + 1, [R#arena_cluster_role{rank = NowRank} | KeepList]).

%% 根据开启状况，向不同结点发送请求
send_info(M, F, A) ->
    case env_info() of
        #{server_type := cluster} ->
            cluster_dynamic_group:cast_main(?cluster_group_type_normal, M, F, A);
        #{server_type := merge} ->
                catch apply(M, F, A);
        #{server_type := ready_cluster} ->
                catch apply(M, F, A);
        _ ->
            {false, ?T("跨服竞技场并没有开启")}
    end.
send_call(M, F, A) ->
    case env_info() of
        #{server_type := cluster} ->
            cluster_dynamic_group:call_main(?cluster_group_type_normal, M, F, A);
        #{server_type := merge} ->
                catch apply(M, F, A);
        #{server_type := ready_cluster} ->
                catch apply(M, F, A);
        _ ->
            {false, ?T("跨服竞技场并没有开启")}
    end.

%% 加载本服所有等级符合条件的玩家数据
%% @doc 加载数据
load() ->
    MinLev = arena_cluster_data:get_const(lev_limt),
    case db:get_all("select rid, srv_id, name, lev, max_power, face_id from role where lev >= ? ", [MinLev], 60000) of
        {ok, L} -> do_load(L, []);
        _ -> []
    end.
do_load([], L) -> L;
do_load([[Rid, SrvId, Name, Lev, Power, FaceId] | T], L) ->
    PartnerNum = get_partner_num({Rid, SrvId}),
    case PartnerNum > 10 of
        true ->
            LookId = util:rand_list(arena_cluster_data:get_const(robot_body)),
            R = #arena_cluster_role{id = {Rid, SrvId}, name = Name, lev = Lev, power = Power, max_power = Power, face = FaceId, lookid = LookId, score = arena_cluster_data:get_const(init_score)},
            do_load(T, [R | L]);
        _ ->
            do_load(T, L)
    end.

get_partner_num(Id) ->
    case role_robot:get_role(Id) of
        {ok, #role_robot{partners = List}} ->
            length(List);
        _ ->
            1
    end.

%% @doc 赛季重载
season_reset([]) ->
    ok;
season_reset([R = #arena_cluster_role{} | T]) ->
    NewR = R#arena_cluster_role{score = arena_cluster_data:get_const(init_score), rank = 0, cont_win = 0},
    update_ets(NewR, all),
    season_reset(T);
season_reset([_R | T]) ->
    ?ERR("未知的数据结构在跨服竞技场重置 ~w", [_R]),
    season_reset(T).

%% 连胜传闻
notice_cont_win(RoleId, Name, ContWin) ->
    case ContWin >= 5 andalso (ContWin rem 5) == 0 of
        true ->
            notice:broadcast(rumor_left_top, color:msg(?T("~ts已经在跨服竞技场中连胜~ts场，简直是战神附体！~ts"), [{kf_name,RoleId,Name},{green, ContWin}, {href, {?click_type_arena_cluster, green, [], ?T("【前往挑战】")}}]));
        _ ->
            skip
    end.

%% 第一传闻
notice_first_rank(RoleId, Name, Rank) ->
    case Rank == 1 of
        true ->
            notice:broadcast(rumor_left_top, color:msg(?T("不得了了！~ts达到了跨服竞技场的第一名！快来膜拜大神吧 ~ts"), [{kf_name,RoleId,Name}, {href, {?click_type_arena_cluster_worship, green, [], ?T("【前往围观】")}}]));
        _ ->
            skip
    end.

%% 保存变化数据
do_save_update([]) -> skip;
do_save_update([{RoleId} | T]) ->
    case arena_cluster_lib:get_role(RoleId) of
        {ok, ArenaRole = #arena_cluster_role{}} ->
            dets:insert(arena_cluster_role, ArenaRole);
        _ -> skip
    end,
    do_save_update(T).


%% 通知主服把本服相关的数据迁移回来
merge_main_role_move_back(_Args) ->
    SrvId = sys_lib:srv_id(),
    SrvList = sys_lib:srv_full_id(),
    send_info(?MODULE, info, [{main_role_move_back, SrvId, SrvList}]),
    ok.

%% 数据迁移到新主服的地方
move_to_new_main(Maps) ->
    NewMain = maps:get(new_main, Maps, undefined),
    case NewMain of
        #cluster_dynamic_srv{main_srv = NewMainSrvId} ->
            arena_cluster_mgr:info({move_to_new_main, NewMainSrvId}),
            ok;
        _ ->
            false
    end.
