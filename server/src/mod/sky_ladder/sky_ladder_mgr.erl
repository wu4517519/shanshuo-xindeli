%%----------------------------------------------------
%% 天梯管理进程
%%
%% @author 
%%----------------------------------------------------
-module(sky_ladder_mgr).
-behaviour(gen_server).
-export([send_info/3, send_call/3, srv_id/0, sync_role/2, fight_begin/3, fight_end/1, del_combat/2, set_combat_pid/3,
    is_open/0, end_time/0, do_reload/0, check_open/0, check_open/1, notice_new_main/1]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-export([role_ver/1]).
-record(state, {status = 0, is_main = 0}).
-include("common.hrl").
-include("role.hrl").
-include("sky_ladder.hrl").
-include("log.hrl").
-include("combat.hrl").
-include("activity.hrl").
-include("formation.hrl").
-include("guild.hrl").
-include("looks.hrl").
-include("avatar.hrl").
-include("rank.hrl").
-include("vip.hrl").
-include("partner.hrl").
-include("mail.hrl").
-include("cluster_dynamic_group.hrl").

role_ver(List) ->
    do_role_ver(List, []).
do_role_ver([], List) ->
    lists:reverse(List);
do_role_ver([I | T], List) ->
    {ok, NewI} = ver(I),
    do_role_ver(T, [NewI | List]).

%% 跨服缓存变量
-define(sky_ladder_cluster_info_env, sky_ladder_cluster_info).
-define(sky_ladder_cluster_info_env_def_val, #{is_main => ?false, start_time => 0, end_time => 0, status => close, server_type => none}).

%% @doc 天梯是否未开启
check_open(#role{lev = Lev}) ->
    Lev >= arena_cluster_champion_data:get_const(guess_lev_limit) andalso check_open().
check_open() ->
    case env_info() of
        #{server_type := none} -> false;
        _ -> true
    end.

%% @doc 同步信息角色
sync_role(Role = #role{id = RoleId}, Flag) ->
    case ets:member(sky_ladder_role, RoleId) of
        true -> sync_role_(Role, Flag);
        _ -> skip
    end,
    ok.
sync_role_(Role = #role{id = RoleId}, power) ->
    Power = formation:get_sys_formation_power(Role, ?FORMATION_SYS_TYPE_SKY_LADDER),
    L = [{#sky_ladder_role.power, Power}],
    ets:update_element(sky_ladder_role, RoleId, L);
sync_role_(Role = #role{id = RoleId, guild_bag = #guild_bag{id = Gid, name = GName}}, guild) ->
    Power = formation:get_sys_formation_power(Role, ?FORMATION_SYS_TYPE_SKY_LADDER),
    L = [{#sky_ladder_role.power, Power}, {#sky_ladder_role.gid, Gid}, {#sky_ladder_role.gname, GName}],
    ets:update_element(sky_ladder_role, RoleId, L);
sync_role_(Role = #role{id = RoleId, lev = Lev, m_vip = #m_vip{lev = VipLev}, name = Name, face_id = FaceId, guild_bag = #guild_bag{id = Gid, name = GName}, m_look = #m_look{use_id = LookId}, m_avatar = #m_avatar{used = AvatarId}}, _Flag) ->
    Power = formation:get_sys_formation_power(Role, ?FORMATION_SYS_TYPE_SKY_LADDER),
    L = [{#sky_ladder_role.lev, Lev}, {#sky_ladder_role.vip, VipLev}, {#sky_ladder_role.name, Name}, {#sky_ladder_role.power, Power}, {#sky_ladder_role.face, FaceId}, {#sky_ladder_role.gid, Gid}, {#sky_ladder_role.gname, GName}, {#sky_ladder_role.lookid, LookId}, {#sky_ladder_role.avatar_id, AvatarId}],
    ets:update_element(sky_ladder_role, RoleId, L).

%% 计算开始结束时间
calc_time() ->
    StartTime = date:unixtime() + date:week_next_diff([6], {0, 0, 0}),   %% 开启时间周六0点
    EndTime = date:unixtime() + date:week_next_diff([7], {23, 0, 0}),    %% 结束时间周日23点
    {StartTime, EndTime}.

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
    dets:open_file(sky_ladder_role, [{file, "./dets/sky_ladder_role.dets"}, {keypos, #sky_ladder_role.id}, {type, set}]),
    ets:new(sky_ladder_role, [set, named_table, public, {keypos, #sky_ladder_role.id}]),
    ets:new(sky_ladder_rank, [set, named_table, public, {keypos, #sky_ladder_rank.rank}]),
    d_ets_lib:new_d_ets(sky_ladder_role_log, "dets/sky_ladder_role_log.dets", #sky_ladder_role_log.id, set),
    do_ver(),
    info(init_local),
    ?INFO("[~w] 启动完成", [?MODULE]),
    case sys_env:get(platform) of 
        "verifyios" ->
            NewInfo = #{start_time => 0, end_time => date:unixtime() + ?day_s(30), status => open, is_main => ?true, server_type => cluster},
            save_env_info(NewInfo),
            {ok, #state{status = ?true, is_main = ?true}};
        _ ->
            {ok, #state{}}
    end.

%% 版本转换
do_ver() ->
    Fun = fun(SkyLadderRole, Acc) ->
        case is_record(SkyLadderRole, sky_ladder_role) of
            true ->
                [SkyLadderRole|Acc];
            _ ->
                {ok, NewSkyLadderRole} = ver(SkyLadderRole),
                [NewSkyLadderRole | Acc]
        end
    end,
    List = dets:foldl(Fun, [], sky_ladder_role),
    ets:insert(sky_ladder_role, List),
    dets:insert(sky_ladder_role, List).

ver({sky_ladder_role, Id, Name, Vip, Lev, Sex, Gid, GName, Face, Power, MaxPower, LookId, Rank, BestRank, Time, AvatarId, RobotUnit}) ->
    ver({sky_ladder_role, Id, Name, Vip, Lev, Sex, Gid, GName, Face, Power, MaxPower, LookId, Rank, BestRank, Time, AvatarId, RobotUnit, 0});
ver({sky_ladder_role, Id, Name, Vip, Lev, Sex, Gid, GName, Face, Power, MaxPower, LookId, Rank, BestRank, Time, AvatarId, RobotUnit, ContWin}) ->
    FaceUpdateTime = 0,
    FaceFile = <<>>,
    ver({sky_ladder_role, Id, Name, Vip, Lev, Sex, Gid, GName, Face, Power, MaxPower, LookId, Rank, BestRank, Time, AvatarId, RobotUnit, ContWin, FaceUpdateTime, FaceFile});
ver(SLR = #sky_ladder_role{}) ->
    {ok, SLR}.

handle_call({fight_begin, Rid, Rank, DefId, OldRidRank}, _From, State = #state{status = ?true}) ->
    Reply = call_fight_begin(Rid, Rank, DefId, OldRidRank),
    {reply, Reply, State};

%% 战斗结束
handle_call({fight_end, Data}, _From, State = #state{status = ?true}) ->
    Reply = call_fight_end(Data),
    {reply, Reply, State};

handle_call({fight_begin, _Rid, _Rank, _DefId, _OldRidRank}, _From, State) ->
    {reply, skip, State};

%% 战斗结束
handle_call({fight_end, _Data}, _From, State) ->
    {reply, skip, State};

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

%% 重新开启赛季时初始化状态
handle_info(init_season, State = #state{is_main = ?true, status = ?false}) ->
    do_init(),
    Info = #{end_time := EndTime, server_type := ServerType} = env_info(),
    NewInfo = Info#{status => open},
    save_env_info(NewInfo),
    case ServerType of
        cluster ->
            cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, ?MODULE, info, [{sync_cluster_info, NewInfo}]);
        _ ->
            skip
    end,
    Now = date:unixtime(),
    util:unset_timer(do_init_timer),
    util:set_timer(do_reward_timer, EndTime - Now, end_season),
    util:set_timer(add_highlight_timer, ?minu_s(?sky_ladder_watch_time), add_highlight),
    role_group:apply(world, {sky_ladder, push_open, []}),
    role_group:apply(world, {sky_ladder, push_combat_num, []}),
    {{_Y, _Month, Day}, {_Hour, _Minu, _}} = date:seconds_to_datetime(EndTime),
    mail:global_send(#gmail{id = {sky_ladder,Day}, end_time = EndTime, subject = ?T("跨服天梯开启通知"), content = ?T("亲爱的冒险者大人，跨服天梯玩法现已开启，参与可获稀有称号、橙色装备、符文精华等珍贵奖励，快来参加吧"), conds = [{minlev,sky_ladder_data:get_const(join_min_lev)}]}),
    ?INFO("init_season == ~w", [EndTime]),
    {noreply, State#state{status = ?true}};

%% 赛季开始阶段重启，则初始化当前数据
handle_info(reload_season, State = #state{is_main = ?true, status = ?false}) ->
    do_reload(),
    Info = env_info(),
    NewInfo = Info#{status => open},
    save_env_info(NewInfo),
    cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, ?MODULE, info, [{sync_cluster_info, NewInfo}]),
    ?INFO("reload_season == ~w", [NewInfo]),
    {noreply, State#state{status = ?true}};

%% 结束赛季时发奖励
handle_info(end_season, State = #state{is_main = ?true, status = ?true}) ->
    Info = env_info(),
    {StartTime, EndTime} = calc_time(),
    Now = date:unixtime(),
    season_reward(1),
    log_rank:save(?rank_sky_ladder),
    HeroHall = sky_ladder_lib:list_rank(3),
    sys_env:save(sky_ladder_hero_hall, HeroHall),   %% 更新英雄殿
    cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, ?MODULE, info, [{sync_hero_hall, HeroHall}]),
    case EndTime > StartTime of
        true ->
            case Info of
                #{server_type := local} ->
                    NewInfo = Info#{start_time => StartTime, end_time => EndTime, status => close},
                    save_env_info(NewInfo),
                    util:set_timer(do_init_timer, StartTime - Now, init_season);
                _ ->  %% ready_cluster和cluster模式
                    case cluster_dynamic_group:is_main(?cluster_group_type_normal) of
                        true ->
                            NewInfo = Info#{start_time => StartTime, end_time => EndTime, status => close, server_type => cluster, is_main => ?true},
                            save_env_info(NewInfo),
                            cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, ?MODULE, info, [{sync_cluster_info, NewInfo}]),
                            util:set_timer(do_init_timer, StartTime - Now, init_season);
                        _ ->
                            NewInfo = Info#{start_time => StartTime, end_time => EndTime, status => close, server_type => cluster, is_main => ?false},
                            save_env_info(NewInfo)
                    end
            end,
            role_group:apply(world, {sky_ladder, push_open, []}),
            role_group:apply(world, {sky_ladder, push_combat_num, []}),
            ok;
        _ ->
            ?ERR("跨服天梯进入错误的结算时间【~w】【~w】", [StartTime, EndTime]),
            skip
    end,
    Msg = color:msg(?T("本次天梯争霸已结束，恭喜~ts获得前三名！~ts"), [{list, [{kf_name,Rid,Name}||#sky_ladder_role{id=Rid= {_, SrvId},name=Name}<-sky_ladder_lib:list_rank(3), SrvId =/= <<"robot">>]}, {href, {?click_type_sky_ladder_hero_hall, green, [], ?T("【前往查看】")}}]),
    cluster_dynamic_group:group_cast(?cluster_group_type_normal, notice, broadcast, [rumor_left_top, Msg]),
    util:unset_timer(do_reward_timer),
    util:unset_timer(add_highlight_timer),
    IsMain = case Info of
                 #{server_type := local} -> ?true;
                 _ -> util:if_true(cluster_dynamic_group:is_main(?cluster_group_type_normal), ?true, ?false)
             end,
    ?INFO("end_season == ~w", [{StartTime, EndTime, IsMain, Info}]),
    {noreply, State#state{status = ?false, is_main = IsMain}};

%% 增加日志
handle_info({add_log, Id, Name, Face, LogData = #sky_ladder_pk_log{replay_id = NReplayId}, ReplaySrvId, FaceUpdateTime, FaceFile}, State = #state{is_main = ?true}) ->
    ?DEBUG("【~w】【~ts】玩家增加天梯录像", [Id, Name]),
    #sky_ladder_role_log{logs = Logs} = sky_ladder_lib:get_log(Id),
    LogId = case Logs of
                [#sky_ladder_pk_log{id = LogId1} | _] when LogId1 < 100 -> LogId1 + 1;
                _ -> 1
            end,
    cluster_lib:cast(ReplaySrvId, combat_replay_mgr, acc_replay_reference, [NReplayId]),
    {NewLogs, DelLogs} = list_util:split(10, [LogData#sky_ladder_pk_log{id = LogId} | Logs]),
    [cluster_lib:cast(ReplaySrvId, combat_replay_mgr, dec_cluster_replay_reference, [{ReplayId, ReplaySrvId}]) || #sky_ladder_pk_log{replay_id = ReplayId} <- DelLogs],
    OK = ets:update_element(sky_ladder_role_log, Id, [{#sky_ladder_role_log.logs, NewLogs}, {#sky_ladder_role_log.name, Name}, {#sky_ladder_role_log.face, Face}, {#sky_ladder_role_log.face_update_time, FaceUpdateTime}, {#sky_ladder_role_log.face_file, FaceFile}]),
    ?DEBUG("【~ts】玩家增加日志结果【~w】", [Name, OK]),
    {noreply, State};

handle_info(add_highlight, State = #state{is_main = ?true, status = ?true}) ->
    ?DEBUG("跨服天梯新增亮眼表现"),
    #sky_ladder_role_log{logs = Logs} = sky_ladder_lib:get_log(0),
    NLogs = match_highlight(),
    {NewLogs, DelLogs} = list_util:split(20, NLogs ++ Logs),
    [cluster_lib:cast(SrvId, combat_replay_mgr, acc_replay_reference, [ReplayId]) || #sky_ladder_highlight{atk_id = {_, SrvId}, replay_id = ReplayId} <- NLogs],
    [cluster_lib:cast(SrvId, combat_replay_mgr, dec_cluster_replay_reference, [{ReplayId, SrvId}]) || #sky_ladder_highlight{atk_id = {_, SrvId}, replay_id = ReplayId} <- DelLogs],
    ets:update_element(sky_ladder_role_log, 0, [{#sky_ladder_role_log.logs, NewLogs}]),
    util:set_timer(add_highlight_timer, ?minu_s(?sky_ladder_watch_time), add_highlight),
    {noreply, State};

handle_info({set_combat_pid, Rid, Rank, ComPid}, State = #state{is_main = ?true}) ->
    case ets:lookup(sky_ladder_rank, Rank) of
        [#sky_ladder_rank{fight_rid = Rid, is_fight = ?true}] ->
            ets:update_element(sky_ladder_rank, Rank, [{#sky_ladder_rank.fight_pid, ComPid}]);
        _Err ->
            ?ERR("更新战斗状态异常 rid=~w rank=~w err=~w", [Rid, Rank, _Err])
    end,
    {noreply, State};

handle_info({del_combat, _Rid, Rank}, State = #state{is_main = ?true}) ->
    ets:update_element(sky_ladder_rank, Rank, [{#sky_ladder_rank.is_fight, ?false}, {#sky_ladder_rank.fight_rid, {0,<<>>}}, {#sky_ladder_rank.fight_pid, 0}]),
    {noreply, State};

handle_info(cluster_open, State) ->
    Now = date:unixtime(),
    case env_info() of
        Info = #{server_type := local, status := close, start_time := StartTime} ->
            case cluster_dynamic_group:is_main(?cluster_group_type_normal) of
                true ->
                    ?INFO("跨服天梯由本地转换为跨服模式, 本服为主服"),
                    NewInfo = Info#{is_main => ?true, server_type => cluster},
                    save_env_info(NewInfo),
                    util:set_timer(do_init_timer, StartTime - Now, init_season),
                    {noreply, State#state{is_main = ?true}};
                _ ->
                    ?INFO("跨服天梯由本地转换为跨服模式, 本服非主服"),
                    NewInfo = Info#{is_main => ?false, server_type => cluster},
                    save_env_info(NewInfo),
                    util:unset_timer(add_highlight_timer),
                    util:unset_timer(do_init_timer),
                    util:unset_timer(do_reward_timer),
                    {noreply, State#state{is_main = ?false}}
            end;
        Info = #{server_type := local, status := open} ->  %% 假如正在开启中，则本赛季依旧沿用本地版本，下赛季启用跨服版本
            ?INFO("跨服天梯由本地转换为待跨服模式"),
            NewInfo = Info#{server_type => ready_cluster},
            save_env_info(NewInfo),
            {noreply, State};
        #{server_type := ready_cluster} ->
            ?INFO("跨服天梯待跨服模式时收到通知，不做处理"),
            {noreply, State};
        _ ->
            ?INFO("跨服天梯跨服模式开启"),
            case cluster_dynamic_group:is_main(?cluster_group_type_normal) of
                true ->
                    {StartTime, EndTime} = calc_time(),
                    case env_info() of
                        Info = #{start_time := 0} ->
                            case StartTime > EndTime of
                                true -> %% 已经在活动开启时间段了
                                    NewInfo = Info#{start_time => Now, end_time => EndTime, status => open, is_main => ?true, server_type => cluster},
                                    save_env_info(NewInfo),
                                    do_init(),
                                    util:set_timer(do_reward_timer, EndTime - Now, end_season),
                                    cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, ?MODULE, info, [{sync_cluster_info, NewInfo}]),
                                    ?INFO("跨服天梯跨服模式开启:~w", [{StartTime, EndTime}]),
                                    {noreply, State#state{is_main = ?true, status = ?true}};
                                _ -> %% 活动尚未开启
                                    NewInfo = Info#{start_time => StartTime, end_time => EndTime, status => close, is_main => ?true, server_type => cluster},
                                    save_env_info(NewInfo),
                                    util:set_timer(do_init_timer, StartTime - Now, init_season),
                                    cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, ?MODULE, info, [{sync_cluster_info, NewInfo}]),
                                    ?INFO("跨服天梯跨服模式开启:~w", [{StartTime, EndTime}]),
                                    {noreply, State#state{is_main = ?true}}
                            end;
                        Info = #{start_time := OldStartTime, end_time := OldEndTime}->
                            case Now >= OldStartTime andalso OldEndTime > Now of
                                true ->  %% 在活动期间
                                    NewInfo = Info#{status => open, is_main => ?true, server_type => cluster},
                                    save_env_info(NewInfo),
                                    do_reload(),
                                    util:set_timer(do_reward_timer, OldEndTime - Now, end_season),
                                    cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, ?MODULE, info, [{sync_cluster_info, NewInfo}]),
                                    ?INFO("跨服天梯跨服模式开启:~w", [{StartTime, EndTime}]),
                                    {noreply, State#state{is_main = ?true, status = ?true}};
                                _ ->
                                    NewInfo = Info#{status => close, is_main => ?true, server_type => cluster},
                                    save_env_info(NewInfo),
                                    do_reload(),
                                    util:set_timer(do_init_timer, OldStartTime - Now, init_season),
                                    cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, ?MODULE, info, [{sync_cluster_info, NewInfo}]),
                                    ?INFO("跨服天梯跨服模式开启:~w", [{StartTime, EndTime}]),
                                    {noreply, State#state{is_main = ?true}}
                            end
                    end;
                _ ->
                    {noreply, State}
            end
    end;

%% 开启本地版本
handle_info(init_local, State) ->
    Now = date:unixtime(),
    {StartTime, EndTime} = calc_time(),
    ?INFO("init_local==~w", [{StartTime, EndTime}]),
    case env_info() of
        Info = #{start_time := 0} ->  %% 从没有初始化过的话就先开启本地模式
            case StartTime > EndTime of
                true -> %% 已经在活动开启时间段了
                    NewInfo = Info#{start_time => Now, end_time => EndTime, status => open, is_main => ?true, server_type => local},
                    save_env_info(NewInfo),
                    do_init(),
                    util:set_timer(do_reward_timer, EndTime - Now, end_season),
                    {noreply, State#state{is_main = ?true, status = ?true}};
                _ -> %% 活动尚未开启
                    NewInfo = Info#{start_time => StartTime, end_time => EndTime, status => close, is_main => ?true, server_type => local},
                    save_env_info(NewInfo),
                    util:set_timer(do_init_timer, StartTime - Now, init_season),
                    {noreply, State#state{is_main = ?true}}
            end;
        Info = #{start_time := OldStartTime, end_time := OldEndTime, server_type := ServerType} when ServerType == local orelse ServerType == ready_cluster ->  %% 若是在本服状态下，才需要做定时器操作
            case Now >= OldStartTime andalso OldEndTime > Now of
                true ->  %% 在活动期间
                    NewInfo = Info#{status => open, is_main => ?true},
                    save_env_info(NewInfo),
                    do_reload(),
                    util:set_timer(do_reward_timer, OldEndTime - Now, end_season),
                    {noreply, State#state{is_main = ?true, status = ?true}};
                _ ->
                    NewInfo = Info#{status => close, is_main => ?true},
                    save_env_info(NewInfo),
                    do_reload(),
                    util:set_timer(do_init_timer, OldStartTime - Now, init_season),
                    {noreply, State#state{is_main = ?true}}
            end;
        _Info ->
            {noreply, State}
    end;

handle_info({sync_cluster_info, Info}, State) when is_map(Info)->
    ?INFO("天梯同步状态 ~w",[Info]),
    case env_info() of
        #{server_type := ServerType} when ServerType == local orelse ServerType == ready_cluster ->
            ?INFO("天梯同步状态时不满足状态 ~w", [ServerType]),
            {noreply, State};
        _ ->
            case cluster_dynamic_group:is_main(?cluster_group_type_normal) of
                false ->
                    util:unset_timer(add_highlight_timer),
                    util:unset_timer(do_init_timer),
                    util:unset_timer(do_reward_timer),
                    save_env_info(Info#{is_main => ?false, server_type => cluster}),
                    role_group:apply(world, {sky_ladder, push_open, []}),
                    role_group:apply(world, {sky_ladder, push_combat_num, []}),
                    case Info of
                        #{status := open, end_time := EndTime} ->
                            {{_Y, _Month, Day}, {_Hour, _Minu, _}} = date:seconds_to_datetime(EndTime),
                            mail:global_send(#gmail{id = {sky_ladder,Day}, end_time = EndTime, subject = ?T("跨服天梯开启通知"), content = ?T("亲爱的冒险者大人，跨服天梯玩法现已开启，参与可获稀有称号、橙色装备、符文精华等珍贵奖励，快来参加吧"), conds = [{minlev,sky_ladder_data:get_const(join_min_lev)}]});
                        _ -> skip
                    end,
                    {noreply, State#state{is_main = ?false}};
                _ ->
                    {noreply, State}
            end
    end;

handle_info({sync_hero_hall, HeroHall}, State)->
    case cluster_dynamic_group:is_main(?cluster_group_type_normal) of
        false ->
            sys_env:save(sky_ladder_hero_hall, HeroHall),
            {noreply, State};
        _ ->
            {noreply, State}
    end;

handle_info(clear_data, State = #state{status = ?false}) ->
    ?INFO("clear_data"),
    ets:delete_all_objects(sky_ladder_rank),
    ets:delete_all_objects(sky_ladder_role),
    dets:delete_all_objects(sky_ladder_role),
    erlang:send_after((date:next_diff(2, 30, 0) + util:rand(300, 3000)) * 1000, ?MODULE, del_overdue_log),
    {noreply, State};

handle_info(clear_data, State) ->
    ?ERR("在天梯赛进行期间重新分配了跨服分组"),
    {noreply, State};

handle_info(del_overdue_log, State) ->
    ?INFO("开始录像删除， 大小 ~w", [dets:info(sky_ladder_role_log, size)]),
    try
        Fun = fun(Log, Acc) when is_tuple(Log) andalso element(1, Log) =:= sky_ladder_role_log ->
                #sky_ladder_role_log{logs = Logs, id = RoleId} = sky_ladder_lib:log_ver(Log),
                case ets:lookup(sky_ladder_role_log, RoleId) of
                    [#sky_ladder_role_log{logs = Logs0}] ->
                        [del_log(Temp, RoleId) || Temp <- Logs0];
                    _ ->
                        [del_log(Temp, RoleId) || Temp <- Logs]
                end,
                Acc;
            (_, Acc) ->
                Acc
        end,
        dets:foldl(Fun, [], sky_ladder_role_log),
        dets:delete_all_objects(sky_ladder_role_log),
        ets:delete_all_objects(sky_ladder_role_log)
    catch
        _TryC:_TryE ->
            ?ERR("出错啦:~w : ~w error:~w", [_TryC, _TryE, erlang:get_stacktrace()])
    end,
    ?INFO("录像删除完毕"),
    {noreply, State};

handle_info(gm_open, State = #state{is_main = ?true}) ->
    ?INFO("GM有人输入了临时开启天梯赛"),
    Now = date:unixtime(),
    case env_info() of
        Info = #{start_time := StartTime} when StartTime > Now orelse StartTime =:= 0 ->
            NewEndTime = Now + date:next_diff(23, 0, 0),
            NewInfo = Info#{start_time => Now, end_time => NewEndTime},
            save_env_info(NewInfo),
            util:set_timer(do_init_timer, 5, init_season),
            cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, ?MODULE, info, [{sync_cluster_info, NewInfo}]),
            {noreply, State};
        _ ->
            ?INFO("GM天梯赛已经在开启阶段"),
            {noreply, State}
    end;

handle_info(gm_close, State = #state{is_main = ?true}) ->
    ?INFO("GM有人输入了关闭天梯赛"),
    case env_info() of
        #{status := open} ->
            util:set_timer(do_reward_timer, 5, end_season),
            {noreply, State};
        _ ->
            ?INFO("GM天梯赛已经在关闭阶段"),
            {noreply, State}
    end;

handle_info(gm_reset_robot, State) ->
    ?INFO("正在重新替换天梯机器人数据"),
    ets:delete_all_objects(sky_ladder_rank),
    Fun = fun(#sky_ladder_role{id = RoleId = {_, SrvId}, rank = Rank}, OK) ->
        case SrvId =/= <<"robot">> of
            true -> ets:insert(sky_ladder_rank, #sky_ladder_rank{rank = Rank, id = RoleId});
            _ -> skip
        end,
        OK
    end,
    ets:foldl(Fun, ok, sky_ladder_role),
    init_robot(?sky_ladder_init_robot_num, []),
    {noreply, State};

handle_info(_Info, State) ->
    ?ERR("error_info==~w ~w", [_Info, State]),
    {noreply, State}.

terminate(_Reason, _State) ->
    Info = env_info(),
    save_env_info(Info#{status => close}),
    dets:insert(sky_ladder_role, ets:tab2list(sky_ladder_role)),
    dets:insert(sky_ladder_role_log, [Log || Log = #sky_ladder_role_log{logs = Logs} <- ets:tab2list(sky_ladder_role_log), Logs =/= []]),
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% @doc 赛季重新开始初始化处理
do_init() ->
    log_rank:save(?rank_sky_ladder),
    ets:delete_all_objects(sky_ladder_rank),
    ets:delete_all_objects(sky_ladder_role),
    dets:delete_all_objects(sky_ladder_role),
    init_robot(?sky_ladder_init_robot_num, []),
    ok.

%% @doc 排名初始化处理
do_reload() ->
    dets:to_ets(sky_ladder_role, sky_ladder_role),
    Fun = fun(#sky_ladder_role{id = RoleId, rank = Rank}, Rank1) ->
        case Rank > 0 of
            true -> ets:insert(sky_ladder_rank, #sky_ladder_rank{rank = Rank, id = RoleId});
            _ -> skip
        end,
        max(Rank, Rank1)
    end,
    ets:foldl(Fun, 0, sky_ladder_role),
    init_robot(?sky_ladder_init_robot_num, []),
    util:set_timer(add_highlight_timer, ?minu_s(?sky_ladder_watch_time), add_highlight),
    ok.

%% 状态
env_info() ->
    sys_env:get(?sky_ladder_cluster_info_env, ?sky_ladder_cluster_info_env_def_val).

%% @doc 保存七天排行信息
save_env_info(Val) ->
    sys_env:save(?sky_ladder_cluster_info_env, Val).

%% @doc 赛季结算奖励
season_reward(Rank) ->
    case sky_ladder_data:day_rank_reward(Rank) of
        Items = [_ | _] ->
            case sky_ladder_lib:rank_role(Rank) of
                {ok, #sky_ladder_role{id = {_, <<"robot">>}}} ->
                    season_reward(Rank + 1);
                {ok, #sky_ladder_role{id = RoleId = {_, Sid}}} ->
                    mail:send(RoleId, {?T("跨服天梯赛季结算排名奖励"), color:msg(?T("尊敬的冒险者，您在本赛季天梯排行榜中获得~ts名的名次，获得下列的排名奖励！请再接再厉！ヾ（≧∇≦）〃"), [{green,Rank}]), items, Items, ?mail_remark_sky_ladder}),
                    catch cluster_lib:cast(Sid, room_feat_mgr, info, [{sky_ladder_do_feat, RoleId, Rank}]),
                    catch cluster_lib:cast(Sid, role_weekly_mgr, info, [{sky_ladder_rank, RoleId, Rank}]),
                    season_reward(Rank + 1);
                _ ->
                    ?ERR("跨服天梯的奖励在[~w]名次停止发送", [Rank]),
                    ok
            end;
        _ ->
            ok
    end.

%% @doc 战斗开始检查
-spec fight_begin(Role :: #role{}, Rank :: non_neg_integer(), DefId :: tuple()) -> ok | {false, binary() | #sky_ladder_rank{}}.
fight_begin(#role{id = Rid, m_sky_ladder = #m_sky_ladder{merge_index = OldRidRank}}, Rank, DefId) ->
    sky_ladder_mgr:send_call(?MODULE, call, [{fight_begin, Rid, Rank, DefId, OldRidRank}]).

%% @doc 战斗结束检查
-spec fight_end({AtkRid, DefRid, Result, FightTime}) -> {ok, FightRet} | {false, Msg} when
    AtkRid :: tuple(), DefRid :: tuple(),
    Result :: #combat_result{}, FightTime :: integer(),
    FightRet :: #sky_ladder_result{},
    Msg :: binary().
fight_end(Data) ->
    sky_ladder_mgr:send_call(?MODULE, call, [{fight_end, Data}]).

%% @doc 删除战斗状态
del_combat(Rid, Rank) ->
    sky_ladder_mgr:send_info(?MODULE, info, [{del_combat, Rid, Rank}]).

%% @doc 设置战斗状态
set_combat_pid(Rid, Rank, ComPid) ->
    sky_ladder_mgr:send_info(?MODULE, info, [{set_combat_pid, Rid, Rank, ComPid}]).

call_fight_begin(Rid, Rank, DefId, OldRidRank) ->
    NewRidRank = sky_ladder_lib:role_rank(Rid),
    IsChange = sky_ladder_data:match_rank(OldRidRank) =/= sky_ladder_data:match_rank(NewRidRank),
    Now = date:unixtime(),
    case ets:lookup(sky_ladder_rank, Rank) of
        [#sky_ladder_rank{id = DefId, is_fight = ?true, fight_pid = FightTime}] when is_integer(FightTime) ->
            case Now - FightTime > 10 of 
                true ->
                    ets:update_element(sky_ladder_rank, Rank, [{#sky_ladder_rank.is_fight, ?false}, {#sky_ladder_rank.fight_rid, {0,<<>>}}, {#sky_ladder_rank.fight_pid, 0}]),
                    {ok, Rank};
                _ ->
                    {false, ?T("该排名玩家正在被挑战，请稍后挑战")} 
            end;
        [#sky_ladder_rank{id = DefId, is_fight = ?true, fight_pid = ComPid}] ->
            case util:is_process_alive(ComPid) of 
                true -> pass;
                _ ->
                    ?ERR("天梯战斗状态异常rank=~w, id=~w, combat_pid=~w", [Rank, DefId, ComPid]),
                    ets:update_element(sky_ladder_rank, Rank, [{#sky_ladder_rank.is_fight, ?false}, {#sky_ladder_rank.fight_rid, {0,<<>>}}, {#sky_ladder_rank.fight_pid, 0}])
            end,
            {false, ?T("该排名玩家正在被挑战，请稍后挑战")};
        [#sky_ladder_rank{id = DefId, is_fight = ?false}] ->
            case sky_ladder:is_match_range(NewRidRank, Rank) of
                true ->  %% 变化后仍在可挑战范围内，则继续挑战
                    ets:update_element(sky_ladder_rank, Rank, [{#sky_ladder_rank.is_fight, ?true}, {#sky_ladder_rank.fight_rid, Rid}, {#sky_ladder_rank.fight_pid, Now}]),
                    {ok, Rank};
                _ ->
                    case IsChange  of
                        true ->   %% 自己排名发生了变化
                            {false, ?T("您的排名已发生较大变动， 已为您重新匹配对手"), all};
                        _ ->
                            {false, ?T("该玩家排名发生较大变动，已为您重新匹配对手"), one}
                    end
            end;
        [#sky_ladder_rank{}] -> %% 对方排名发生了变化
            NewRank = sky_ladder_lib:role_rank(DefId),
            case sky_ladder:is_match_range(NewRidRank, NewRank) of
                true ->
                    ets:update_element(sky_ladder_rank, NewRank, [{#sky_ladder_rank.is_fight, ?true}, {#sky_ladder_rank.fight_rid, Rid}, {#sky_ladder_rank.fight_pid, Now}]),
                    {ok, NewRank};
                _ ->
                    case NewRidRank =/= 0 andalso NewRidRank < NewRank of
                        true -> %% 虽然不在匹配范围，但自己排名比对手排名大，可以重新挑战
                            {false, ?T("该排名玩家已经被刷新，请重新挑战"), NewRank};
                        _ ->
                            case IsChange  of
                                true ->   %% 自己排名发生了变化
                                    {false, ?T("您的排名已发生较大变动， 已为您重新匹配对手"), all};
                                _ ->
                                    {false, ?T("该玩家排名发生较大变动，已为您重新匹配对手"), one}
                            end
                    end
            end;
        _ ->
            {false, ?T("该玩家已经掉出排名，请挑战其他玩家")}
    end.

call_fight_end({AtkSKR = #sky_ladder_role{id = AtkRid}, DefRid, CombatResult, OldBestRank, FightTime}) ->
    case sky_ladder_lib:get_role(AtkRid) of
        {ok, #sky_ladder_role{rank = Rank, cont_win = ContWin}} ->
            case sky_ladder_lib:get_role(DefRid) of
                {ok, DefSKR = #sky_ladder_role{}} ->
                    handle_combat_over(AtkSKR#sky_ladder_role{rank = Rank, best_rank = OldBestRank, cont_win = ContWin}, DefSKR, CombatResult, FightTime);
                _ ->
                    ?ERR("无法获取防守方竞技角色信息[ToRid:~w]", [DefRid]),
                    {false, ?T("竞技场战斗结束无法更新排名")}
            end;
        _ ->
            case sky_ladder_lib:get_role( DefRid) of
                {ok, DefSKR = #sky_ladder_role{}} ->
                    handle_combat_over(AtkSKR#sky_ladder_role{best_rank = OldBestRank}, DefSKR, CombatResult, FightTime);
                _ ->
                    ?ERR("无法获取防守方竞技角色信息[ToRid:~w]", [DefRid]),
                    {false, ?T("竞技场战斗结束无法更新排名")}
            end
    end;
call_fight_end(Data) ->
    ?ERR("未知的战斗结束结果Data:~w", [Data]),
    {false, ?T("竞技场战斗结束无法更新排名")}.

%% @doc 创建初始的机器人
init_robot(Num, Acc) when Num =< 0 ->
    lists:foldl(fun init_rank/2, ok, Acc),
    ets:insert(sky_ladder_role, Acc),
    dets:insert(sky_ladder_role, Acc),
    ok;
init_robot(Num, Acc) ->
    NewAcc =
        case catch ets:member(sky_ladder_rank, Num) of
            false ->
                case sky_ladder_robot(Num) of
                    {ok, SkyLadderRole} ->
                        [SkyLadderRole | Acc];
                    _ ->
                        Acc
                end;
            true ->
                Acc;
            _ERR ->
                ?ERR("天梯机器人初始化第【~w】名时出错 ~w", [Num, _ERR]),
                Acc
        end,
    init_robot(Num - 1, NewAcc).

sky_ladder_robot(Rank) ->
    case sky_ladder_data:robot(Rank) of
        {List, {_Min, _Max}, _Lev0} ->
            RobotId = util:rand_list(List),
            NamePrefix = util:rand_list(random_name_data:arena_list(1)),
            NameMiddle = util:rand_list(random_name_data:arena_list(2)),
            NameSuffix = util:rand_list(random_name_data:arena_list(3)),
            Name = <<NamePrefix/binary, NameMiddle/binary, NameSuffix/binary>>,
            LookId = util:rand_list(sky_ladder_data:get_const(robot_body)),
            FaceId = util:rand_list(sky_ladder_data:get_const(robot_head)),
            Sex = util:rand_list([0, 1]),
            Role0 = role_data:first_init(#role{id = {1, sys_env:get(server_id)}, type = robot}),
            LevWave = util:rand(0, 10),
            Lev = 55 + LevWave,
            Role = Role0#role{lev = Lev},
            #{partners := Partners} = robot:get(Role, RobotId, #{}),
            AllPower = lists:sum([Power ||#partner{power = Power} <- Partners]),
            SkyLadderRole = #sky_ladder_role{id = {Rank, <<"robot">>}, name = Name, sex = Sex, lev = Lev,
                rank = Rank, robot_unit = RobotId, lookid = LookId, face = FaceId, power = AllPower
            },
            {ok, SkyLadderRole};
        Err ->
            ?ERR("排名[Rank:~w]对应的机器人数据有误[Err:~w]", [Rank, Err]),
            false
    end.
init_rank(#sky_ladder_role{id = Id, rank = Rank}, OK) when Rank > 0 ->
    SkyLadderRank = #sky_ladder_rank{rank = Rank, id = Id},
    ets:insert(sky_ladder_rank, SkyLadderRank),
    OK;
init_rank(_, OK) -> OK.

handle_combat_over(
    AtkR = #sky_ladder_role{id = AtkId, rank = AtkRank, best_rank = BestRank, cont_win = ContWin},
    DefR = #sky_ladder_role{id = DefId, name = DefName, lev = DefLev, face = Face, rank = DefRank, face_update_time = DefFaceUpdateTime, face_file = DefFaceFile},
    #combat_result{result = Result = ?COMBAT_RESULT_WIN},
    FightTime
) when DefRank =/= 0 andalso (AtkRank > DefRank orelse AtkRank =:= 0) ->   %% 需要交换排名
    {NewBestRank, IsChangeBestRank} = case BestRank > 0 of
                                          true ->
                                              case BestRank =< DefRank of
                                                  true -> {BestRank, ?false};
                                                  false -> {DefRank, ?true}
                                              end;
                                          _ -> {DefRank, ?true}
                                      end,
    NewAtkR = AtkR#sky_ladder_role{best_rank = NewBestRank, rank = DefRank, time = FightTime, cont_win = ContWin + 1},
    NewDefR = DefR#sky_ladder_role{rank = AtkRank, cont_win = 0},
    AtkSkyRank = sky_ladder_lib:get_rank(AtkRank),
    DefSkyRank = sky_ladder_lib:get_rank(DefRank),
    update_rank(AtkSkyRank#sky_ladder_rank{rank = DefRank, id = AtkId}),
    update_rank(DefSkyRank#sky_ladder_rank{rank = AtkRank, is_fight = ?false, fight_rid = {0, <<>>}, fight_pid = 0}),
    sky_ladder_lib:update_ets(sky_ladder_role, NewAtkR, all),
    sky_ladder_lib:update_ets(sky_ladder_role, NewDefR, all),
    DefChangeRank = util:if_true(AtkRank =:= 0, 0, (DefRank - AtkRank)),
    AtkChangeRank = util:if_true(AtkRank =:= 0, DefRank, AtkRank - DefRank),
    CombatResult = #sky_ladder_result{result = Result, id = DefId, def_name = DefName, def_lev = DefLev, def_face = Face, def_rank = AtkRank, def_old_rank = DefRank, def_face_update_time = DefFaceUpdateTime, def_face_file = DefFaceFile,
        def_change_rank = DefChangeRank, is_change_best_rank = IsChangeBestRank, atk_change_rank = AtkChangeRank, atk_rank = DefRank, atk_old_rank = AtkRank, atk_cont_win = ContWin + 1},
    ?DEBUG("11 rank=~w tar_rank=~w tar_name=~ts", [AtkRank, DefRank, DefName]),
    {ok, CombatResult};
handle_combat_over(
    AtkR = #sky_ladder_role{rank = AtkRank},
    #sky_ladder_role{id = DefId, name = DefName, lev = DefLev, face = Face, rank = DefRank, face_update_time = DefFaceUpdateTime, face_file = DefFaceFile},
    #combat_result{result = Result},
    FightTime
) ->   %% 不需要交换排名
    ?DEBUG("22 rank=~w tar_rank=~w tar_name=~ts", [AtkRank, DefRank, DefName]),
    NewAtkR = AtkR#sky_ladder_role{time = FightTime, cont_win = 0},
    DefSkyRank = sky_ladder_lib:get_rank(DefRank),
    update_rank(DefSkyRank#sky_ladder_rank{is_fight = ?false, fight_rid = {0, <<>>}, fight_pid = 0}),
    sky_ladder_lib:update_ets(sky_ladder_role, NewAtkR, all),
    CombatResult = #sky_ladder_result{result = Result, id = DefId, def_name = DefName, def_lev = DefLev, def_face = Face, def_rank = DefRank, atk_rank = AtkRank, atk_old_rank = AtkRank, def_old_rank = DefRank, def_face_update_time = DefFaceUpdateTime, def_face_file = DefFaceFile},
    {ok, CombatResult}.

update_rank(#sky_ladder_rank{rank = 0}) ->
    skip;
update_rank(SkyRank = #sky_ladder_rank{}) ->
    ets:insert(sky_ladder_rank, SkyRank).

%% 抽取大神亮眼表现
match_highlight() ->
    BeforeTime = date:unixtime() - ?minu_s(?sky_ladder_watch_time),
    L = do_match_highlight(?sky_ladder_watch_rank, BeforeTime, []),
    lists:sublist(L, ?sky_ladder_watch_num).
do_match_highlight(0, _, L) ->
    L;
do_match_highlight(Rank, BeforeTime, L) ->
    case sky_ladder_lib:rank_log(Rank) of
        false ->
            do_match_highlight(Rank - 1, BeforeTime, L);
        #sky_ladder_role_log{id = AtkId, name = Name, face = Face, face_update_time = FaceUpdateTime, face_file = FaceFile, logs = Logs = [_ | _]} ->
            L1 = [{abs(AtkPower - DefPower), Log} || Log = #sky_ladder_pk_log{rid = {_, SrvId}, time = Time, atk_power = AtkPower, power = DefPower, type = 1, ret = 1, old_rank = OldRank, enemy_old_rank = EnemyOldRank} <- Logs,
                Time > BeforeTime, SrvId =/= <<"robot">>, (OldRank =/= 0 andalso OldRank =< ?sky_ladder_watch_rank) orelse (EnemyOldRank =/= 0 andalso EnemyOldRank =< ?sky_ladder_watch_rank)],
            case lists:keysort(1, L1) of
                [{_, NLog} | _] ->
                    HighLight = convert_highlight(NLog, AtkId, Name, Face, FaceUpdateTime, FaceFile),
                    do_match_highlight(Rank - 1, BeforeTime, [HighLight | L]);
                _ ->
                    do_match_highlight(Rank - 1 , BeforeTime, L)
            end;
        _ ->
            do_match_highlight(Rank - 1, BeforeTime, L)
    end.
convert_highlight(#sky_ladder_pk_log{rid = DefId, name = DefName, face = DefFace, old_rank = AtkRank, enemy_old_rank = DefRank, ret = Ret, replay_id = ReplayId, time = Time, face_update_time = DefFaceUpdateTime, face_file = DefFaceFile}, AtkId, AtkName, AtkFace, AtkFaceUpdateTime, AtkFaceFile) ->
    #sky_ladder_highlight{
        atk_id = AtkId,
        atk_name = AtkName,
        atk_face = AtkFace,
        atk_rank = AtkRank,
        def_id = DefId,
        def_name = DefName,
        def_face = DefFace,
        def_rank = DefRank,
        ret = Ret,
        replay_id = ReplayId,
        time = Time,
        atk_face_update_time = AtkFaceUpdateTime,
        atk_face_file = AtkFaceFile,
        def_face_update_time = DefFaceUpdateTime,
        def_face_file = DefFaceFile
    }.

%% @doc 是否开启信息
-spec is_open() -> true | false.
is_open() ->
    case env_info() of
        #{status := open} -> true;
        _ -> false
    end.

%% @doc 本赛季结束时间
-spec end_time() -> pos_integer().
end_time() ->
    case env_info() of
        #{end_time := EndTime} -> EndTime;
        _ -> 0
    end.

%% 根据天梯开启状况，向不同结点发送请求
send_info(M, F, A) ->
    case env_info() of
        #{server_type := cluster} ->
            cluster_dynamic_group:cast_main(?cluster_group_type_normal, M, F, A);
        #{server_type := merge} ->
                catch apply(M, F, A);
        #{server_type := local} ->
                catch apply(M, F, A);
        #{server_type := ready_cluster} ->
                catch apply(M, F, A);
        _ ->
            {false, ?T("天梯并没有开启")}
    end.
send_call(M, F, A) ->
    case env_info() of
        #{server_type := cluster} ->
            cluster_dynamic_group:call_main(?cluster_group_type_normal, M, F, A);
        #{server_type := merge} ->
                catch apply(M, F, A);
        #{server_type := local} ->
                catch apply(M, F, A);
        #{server_type := ready_cluster} ->
                catch apply(M, F, A);
        _ ->
            {false, ?T("天梯并没有开启")}
    end.
srv_id() ->
    case env_info() of
        #{server_type := cluster} ->
            cluster_dynamic_group:group_main_srvid(?cluster_group_type_normal);
        _ ->
            sys_env:get(server_id)
    end.

del_log(#sky_ladder_pk_log{type = 2, rid = {_, ReplaySrvId}, replay_id = ReplayId}, _) -> %% 若是防守类型，则取进攻方的srv_id
    cluster_lib:cast(ReplaySrvId, combat_replay_mgr, dec_cluster_replay_reference, [{ReplayId, ReplaySrvId}]);
del_log(#sky_ladder_pk_log{replay_id = ReplayId}, {_, ReplaySrvId}) ->  %% 若是进攻类型，则取角色的srv_id
    cluster_lib:cast(ReplaySrvId, combat_replay_mgr, dec_cluster_replay_reference, [{ReplayId, ReplaySrvId}]);
del_log(#sky_ladder_highlight{replay_id = ReplayId, atk_id = {_, ReplaySrvId}}, _) -> %% 若是亮眼表现，则取进攻方的srv_id
    cluster_lib:cast(ReplaySrvId, combat_replay_mgr, dec_cluster_replay_reference, [{ReplayId, ReplaySrvId}]);
del_log(_, _) ->
    skip.

notice_new_main(_Maps) ->
    ?INFO("通知新主服开启跨服天梯"),
    erlang:send_after(10000, ?MODULE, cluster_open), %% 在10秒后通知新主服开启天梯，因为需要时间重新进行跨服数据重置
    ok.
