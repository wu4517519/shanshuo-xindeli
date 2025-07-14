%%----------------------------------------------------
%% 竞技场管理模块
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(arena_mgr).
-behaviour(gen_server).
-export([sync_role/2, update_role/2, async_exec/3, get_rank_list_last_time/0, notice_merge_reward/1, gm_delete_rank/0]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {next_rank = 0, season_start_time = 0, season_end_time = 0, season_reward_time = 0, season_idx = 0, last_time = 0}).
-include("common.hrl").
-include("role.hrl").
-include("arena.hrl").
-include("log.hrl").
-include("guild.hrl").
-include("looks.hrl").
-include("rank.hrl").
-include("trigger.hrl").
-include("avatar.hrl").
-include("formation.hrl").

%% gm删掉排行榜
gm_delete_rank() ->
    ets:delete_all_objects(arena_rank).

%% @doc 同步信息角色
sync_role(Role = #role{id = RoleId}, Flag) ->
    case ets:member(arena_role, RoleId) of 
        true -> sync_role_(Role, Flag);
        _ -> skip 
    end,
    ok.
sync_role_(Role = #role{id = RoleId, arena_power = Power, max_power = MaxPower, arena_max_power = ArenaMaxPower}, power) ->
    ChampionPower = formation:get_sys_formation_power(Role, ?FORMATION_SYS_TYPE_ARENA_CHAMPION),
    L = [{#arena_role.power, Power}, {#arena_role.max_power, max(MaxPower, ArenaMaxPower)}, {#arena_role.champion_power, ChampionPower}],
    ets:update_element(arena_role, RoleId, L);
sync_role_(Role = #role{id = RoleId, arena_power = Power, max_power = MaxPower, arena_max_power = ArenaMaxPower, guild_bag = #guild_bag{id = Gid, name = GName}}, guild) ->
    ChampionPower = formation:get_sys_formation_power(Role, ?FORMATION_SYS_TYPE_ARENA_CHAMPION),
    L = [{#arena_role.power, Power}, {#arena_role.max_power, max(MaxPower, ArenaMaxPower)}, {#arena_role.champion_power, ChampionPower}, {#arena_role.gid, Gid}, {#arena_role.gname, GName}],
    ets:update_element(arena_role, RoleId, L);
sync_role_(Role = #role{id = RoleId, lev = Lev, name = Name, arena_power = Power, face_id = FaceId, guild_bag = #guild_bag{id = Gid, name = GName}, m_look = #m_look{use_id = LookId}, m_avatar = #m_avatar{used = AvatarId}, max_power = MaxPower, arena_max_power = ArenaMaxPower}, _Flag) ->
    ChampionPower = formation:get_sys_formation_power(Role, ?FORMATION_SYS_TYPE_ARENA_CHAMPION),
    L = [{#arena_role.lev, Lev}, {#arena_role.name, Name}, {#arena_role.power, Power}, {#arena_role.face, FaceId}, {#arena_role.gid, Gid}, {#arena_role.gname, GName}, {#arena_role.lookid, LookId}, {#arena_role.avatar_id, AvatarId}, {#arena_role.max_power, max(MaxPower, ArenaMaxPower)}, {#arena_role.champion_power, ChampionPower}],
    ets:update_element(arena_role, RoleId, L).

%% @doc 获取排行榜最后更新时间
get_rank_list_last_time() ->
    case call(get_rank_list_last_time) of
        {ok, T} -> T;
        _ -> 0
    end.

%% @doc 更新角色信息
-spec update_role(role_id() | #role{}, pos_integer()) -> ok.
update_role({_, <<>>}, _AddScore) ->  %% 机器人，踢除处理
    ok;
update_role(ArenaRole, AddScore) ->
    info({update_role, ArenaRole, AddScore}).

%% @doc 更新ets数据
update_ets(Data = #arena_role{id = RoleId, rank = Rank, score = Score}, all) ->
    ets:insert(arena_rank, #arena_rank{rank = Rank, id = RoleId, score = Score}),
    ets:insert(arena_role, Data),
    dets:insert(get_dets(RoleId), Data);
update_ets(Data = #arena_role{id = RoleId, rank = Rank, score = Score}, ets) ->
    ets:insert(arena_rank, #arena_rank{rank = Rank, id = RoleId, score = Score}),
    ets:insert(arena_role, Data),
    ets:insert(arena_update, {RoleId}).

%% 获取dets
get_dets({Rid,_}) -> get_dets(Rid);
get_dets(1) -> arena_role_1;
get_dets(2) -> arena_role_2;
get_dets(3) -> arena_role_3;
get_dets(Rid) when Rid > 3 -> get_dets(Rid rem 3 + 1);
get_dets(_) -> arena_role_1.

%% @doc 异步管理进程操作处理
-spec async_exec(atom(), atom(), list) -> ok.
async_exec(Mod, Fun, Args) ->
    info({async, Mod, Fun, Args}).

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
    dets:open_file(arena_role_1, [{file, "./dets/arena_role_1.dets"}, {keypos, #arena_role.id}, {type, set}]),
    dets:open_file(arena_role_2, [{file, "./dets/arena_role_2.dets"}, {keypos, #arena_role.id}, {type, set}]),
    dets:open_file(arena_role_3, [{file, "./dets/arena_role_3.dets"}, {keypos, #arena_role.id}, {type, set}]),
    ets:new(arena_role, [set, named_table, public, {keypos, #arena_role.id}]),
    ets:new(arena_rank, [set, named_table, public, {keypos, #arena_rank.rank}]),
    ets:new(arena_update, [set, named_table, public, {keypos, 1}]),
    NextRank = do_init(),
    ArenaInfo = sys_env:get(arena_state, #{}),
    SeasonStartTime = maps:get(season_start_time, ArenaInfo, 0),
    SeasonEndTime = maps:get(season_end_time, ArenaInfo, 0),
    SeasonRewardTime = maps:get(season_reward_time, ArenaInfo, max(0, SeasonEndTime - ?hour_s(3))),
    SeasonIdx = maps:get(season_idx, ArenaInfo, 0),
    State = #state{next_rank = NextRank, season_start_time = SeasonStartTime, season_end_time = SeasonEndTime, season_reward_time = SeasonRewardTime, season_idx = SeasonIdx},
    util:set_timer(season_end_timer, max(1, SeasonEndTime - date:unixtime()), season_end),
    util:set_timer(season_reward_timer, max(30, SeasonRewardTime - date:unixtime()), season_reward),
    util:set_timer(daily_reward_timer, max(1, date:next_diff(?arena_daily_reward_time)), daily_reward),
    util:set_timer(update_save_timer, util:rand(300, 380), update_save),
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

%% 获取排行榜最后更新时间
handle_call(get_rank_list_last_time, _From, State = #state{last_time = LastTime}) ->
    {reply, {ok, LastTime}, State};

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

%% 异常操作处理
handle_info({async, Fun, Mod, Args}, State) ->
    try
        apply(Fun, Mod, Args)
    catch
        X:T -> ?ERR("exec_fun:~w,~w, error:~w,~w", [Fun, Mod, X, T])
    end,
    {noreply, State};

%% 定时保存处理
handle_info(update_save, State) ->
    ?DEBUG("竞技场数据保存:~w", [ets:info(arena_update, size)]),
    catch do_save_update(ets:tab2list(arena_update)),
    ets:delete_all_objects(arena_update),
    util:set_timer(update_save_timer, util:rand(300, 380), update_save),
    {noreply, State};

%% @doc 更新角色信息
handle_info({update_role, ArenaRole = #arena_role{id = RoleId}, AddScore}, State) ->
    case arena_lib:get_role(RoleId) of
        {ok, #arena_role{score = NowScore, rank = OldRank}} ->
            NewScore = max(NowScore + AddScore, arena_data:get_const(min_score)),
            update_rank(ArenaRole#arena_role{score = NewScore, rank = OldRank}, NewScore - NowScore, State);
        false -> %% 之前没有登记信息 首次登记处理
            update_rank(ArenaRole, AddScore, State)
    end;
handle_info({update_role, RoleId = {_, _}, AddScore}, State) ->
    case arena_lib:get_role(RoleId) of
        {ok, ArenaRole = #arena_role{score = NowScore}} ->
            NewScore = max(NowScore + AddScore, arena_data:get_const(min_score)),
            update_rank(ArenaRole#arena_role{score = NewScore}, NewScore - NowScore, State);
        false -> %% 之前没有登记信息
            ?ERR("查找不到角色信息:~w==~w", [RoleId, AddScore]),
            {noreply, State}
    end;

%% @doc 赛季结算处理
handle_info(season_reward, State = #state{season_reward_time = SeasonRewardTime, season_start_time = SeasonStartTime, season_end_time = SeasonEndTime}) ->
    ?INFO("赛季结算处理:~w", [SeasonRewardTime]),
    {{_,M1,D1},_} = date:seconds_to_datetime(SeasonStartTime),
    {{_,M2,D2},_} = date:seconds_to_datetime(SeasonEndTime),
    Season = util:fbin("~w.~w-~w.~w", [M1,D1,M2,D2]),
    season_reward(1, Season),
    %% arena_champion_mgr:extract_join_role(),
    log_rank:save(?rank_arena),
    NewState = State#state{season_reward_time = SeasonRewardTime + ?day_s(7)},
    save_state(NewState),
    {noreply, NewState};

%% @doc 每日结算处理
handle_info(daily_reward, State) ->
    Now = date:unixtime(),
    Ret = daily_reward(1, 0, Now - ?day_s(30), Now - ?day_s(7)),
    ?INFO("竞技场每日结算奖励:~w", [Ret]),
    log_rank:save(?rank_arena),
    util:set_timer(daily_reward_timer, max(1, date:next_diff(?arena_daily_reward_time)), daily_reward),
    {noreply, State};

%% @doc 赛季结束处理
handle_info(season_end, State = #state{season_end_time = SeasonEndTime, season_idx = SeasonIdx}) ->
    ?INFO("赛季结算处理:~w merge_handle=~w", [SeasonEndTime, get(merge_handle)]),
    Now = date:unixtime(),
    L = ets:tab2list(arena_role),
    Len = length(L),
    Timeout = if
                  Len < 1000 -> 0;
                  Len > 12000 -> Now - ?day_s(60);
                  true -> Now - ?day_s(100)
              end,
    ets:delete_all_objects(arena_rank),
    ets:delete_all_objects(arena_role),
    ets:delete_all_objects(arena_update),
    dets:delete_all_objects(arena_role_1),
    dets:delete_all_objects(arena_role_2),
    dets:delete_all_objects(arena_role_3),
    L1 = util:keys_sort([{asc, #arena_role.time}, #arena_role.score], L),
    NextRank = season_reset(L1, Timeout, arena_data:get_const(reset_score), 1),
    {NextSeasonStartTime, NextSeasonEndTime, SeasonRewardTime} = calc_season_time(),
    NewState = State#state{season_start_time = NextSeasonStartTime, season_end_time = NextSeasonEndTime, season_reward_time = SeasonRewardTime, next_rank = NextRank, season_idx = SeasonIdx + 1},
    save_state(NewState),
    util:set_timer(season_end_timer, max(10, NextSeasonEndTime - date:unixtime()), season_end),
    util:set_timer(season_reward_timer, max(20, SeasonRewardTime - date:unixtime()), season_reward),
    {noreply, NewState};

%% @doc 合服赛季结算处理
handle_info(merge_reward, State) ->
    ?INFO("合服赛季结算处理"),
    Flag = util:get(merge_reward_finish, false),
    case Flag of
        true ->
            ?INFO("竞技场已经进行过合服结算了");
        _ ->
            merge_reward(1),
            log_rank:save(?rank_arena),
            put(merge_reward_finish, true)
    end,
    {noreply, State};

%% @doc 提前赛季结算
handle_info(gm_set_time, State) ->
    Now = date:unixtime(),
    {_, H, M, S}  = arena_data:get_const(season_time),
    NewSeasonEndTime = Now + date:next_diff({H, M, S}),
    NewSeasonRewardTime = NewSeasonEndTime - ?hour_s(3),
    NewState = State#state{season_end_time = NewSeasonEndTime, season_reward_time = NewSeasonRewardTime},
    save_state(NewState),
    util:set_timer(season_end_timer, max(10, NewSeasonEndTime - date:unixtime()), season_end),
    util:set_timer(season_reward_timer, max(20, NewSeasonRewardTime - date:unixtime()), season_reward),
    {noreply, NewState};

%% 重置排行榜
handle_info(reset_rank, State) ->
    L = ets:tab2list(arena_role),
    ets:delete_all_objects(arena_rank),
    ets:delete_all_objects(arena_role),
    ets:delete_all_objects(arena_update),
    dets:delete_all_objects(arena_role_1),
    dets:delete_all_objects(arena_role_2),
    dets:delete_all_objects(arena_role_3),
    L1 = util:keys_sort([{asc, #arena_role.time}, #arena_role.score], L),
    NextRank = reset_rank(L1, 1),
    ?INFO("重置排名榜:~w", [NextRank]),
    NewState = State#state{next_rank = NextRank},
    {noreply, NewState};

handle_info(_Info, State) ->
    ?ERR("接收到非法信息:~w", [_Info]),
    {noreply, State}.

terminate(_Reason, State) ->
    save_state(State),
    [dets:insert(get_dets(RoleId), R) || R = #arena_role{id = RoleId} <- ets:tab2list(arena_role)],
    ?INFO("竞技场关闭完成", []),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% 保存竞技场公共信息
save_state(#state{season_start_time = SeasonStartTime, season_end_time = SeasonEndTime, season_reward_time = SeasonRewardTime, season_idx = SeasonIdx}) ->
    sys_env:save(arena_state, #{season_start_time => SeasonStartTime, season_end_time => SeasonEndTime, season_reward_time => SeasonRewardTime, season_idx => SeasonIdx}).

%% @doc 初始化处理
do_init() ->
    d_ets_lib:load_dets_to_ets(arena_role_1, arena_role, fun(D) -> arena_role_ver(D) end),
    d_ets_lib:load_dets_to_ets(arena_role_2, arena_role, fun(D) -> arena_role_ver(D) end),
    d_ets_lib:load_dets_to_ets(arena_role_3, arena_role, fun(D) -> arena_role_ver(D) end),
    Fun = fun(#arena_role{id = RoleId, rank = Rank, score = Score}, Rank1) ->
                  case Rank > 0 of
                      true -> ets:insert(arena_rank, #arena_rank{rank = Rank, id = RoleId, score = Score});
                      _ -> skip
                  end,
                  max(Rank, Rank1)
          end,
    ets:foldl(Fun, 0, arena_role) + 1.

arena_role_ver({arena_role, Id, Name, Lev, Sex, Gid, Gname, Face, Power, MaxPower, LookId, Score, Rank, Time, AvatarId, ChampionPower}) ->
    FaceUpdateTime = 0, 
    FaceFile = <<>>,
    arena_role_ver({arena_role, Id, Name, Lev, Sex, Gid, Gname, Face, Power, MaxPower, LookId, Score, Rank, Time, AvatarId, ChampionPower, FaceUpdateTime, FaceFile});
arena_role_ver(R = #arena_role{}) ->
    {ok, R}.

%% @doc 更新竞技排行榜
update_rank(ArenaRole = #arena_role{id = RoleId, score = Score, rank = 0}, ChangeScore, State = #state{next_rank = NextRank}) -> %% 原来并不在榜上
    case Score < arena_data:get_const(in_rank_min_score) of 
        true -> %% 之前没有上榜 现在也上不了榜
            update_ets(ArenaRole, ets),
            {noreply, State};
        false -> %% 之前没有上榜 现在可上榜
            {ok, #arena_role{rank = NewRank}} = do_update_rank(ArenaRole#arena_role{rank = NextRank}, ChangeScore),
            role_lib:cast(by_id, RoleId, {arena, set_best_rank, [NewRank]}),
            {noreply, State#state{next_rank = NextRank + 1, last_time = date:unixtime()}} 
    end;
update_rank(ArenaRole = #arena_role{id = RoleId, rank = OldRank}, ChangeScore, State = #state{next_rank = NextRank}) -> %% 原来就在榜上
    {ok, #arena_role{rank = NewRank}} = do_update_rank(ArenaRole, ChangeScore),
    case NewRank < OldRank andalso NewRank > 0 of
        true -> role_lib:cast(by_id, RoleId, {arena, set_best_rank, [NewRank]});
        _ -> role_lib:cast(by_id, RoleId, {arena, push, []})
    end,
    NewNextRank = util:if_true(NewRank =:= 0, NextRank - 1, NextRank),
    {noreply, State#state{next_rank = NewNextRank, last_time = date:unixtime()}}.

do_update_rank(ArenaRole = #arena_role{rank = 1}, ChangeScore) when ChangeScore >= 0 ->
    update_ets(ArenaRole, ets),
    {ok, ArenaRole};
do_update_rank(ArenaRole = #arena_role{rank = Rank, score = Score}, ChangeScore) when ChangeScore >= 0 -> %% 加分 排名向上尝试
    case ets:lookup(arena_rank, Rank - 1) of 
        [#arena_rank{id = RoleId2, score = Score2}] when Score > Score2 ->
            ets:insert(arena_rank, #arena_rank{rank = Rank, id = RoleId2, score = Score2}),
            ets:update_element(arena_role, RoleId2, {#arena_role.rank, Rank}),
            ets:insert(arena_update, {RoleId2}),
            %% dets:update_counter(get_dets(RoleId2), RoleId2, {#arena_role.rank, 1}),
            do_update_rank(ArenaRole#arena_role{rank = Rank - 1}, ChangeScore);
        _ ->
            update_ets(ArenaRole, ets),
            {ok, ArenaRole}
    end;
do_update_rank(ArenaRole = #arena_role{rank = Rank, score = Score}, ChangeScore) -> %% 扣分 排名向下尝试
    case ets:lookup(arena_rank, Rank + 1) of 
        [#arena_rank{id = RoleId2, score = Score2}] when Score < Score2 ->
            ets:insert(arena_rank, #arena_rank{rank = Rank, id = RoleId2, score = Score2}),
            ets:update_element(arena_role, RoleId2, {#arena_role.rank, Rank}),
            ets:insert(arena_update, {RoleId2}),
            %% dets:update_counter(get_dets(RoleId2), RoleId2, {#arena_role.rank, -1}),
            do_update_rank(ArenaRole#arena_role{rank = Rank + 1}, ChangeScore);
        _ ->
            case Score >= arena_data:get_const(in_rank_min_score) of 
                true ->
                    update_ets(ArenaRole, ets),
                    {ok, ArenaRole};
                false -> %% 不能继续在榜上了
                    ets:delete(arena_rank, Rank),
                    update_ets(ArenaRole#arena_role{rank = 0}, ets),
                    {ok, ArenaRole#arena_role{rank = 0}} 
            end
    end.

%% @doc 计算赛季结束时间
calc_season_time() ->
    Now = date:unixtime(),
    StartTime = max(date:unixtime({zero, Now + 10}), game_lib:server_open_time(zero)),
    EndTime = StartTime + date:time_sec(arena_data:get_const(season_time)),
    RewardTime = StartTime + date:time_sec(arena_data:get_const(reward_time)),
    {StartTime, EndTime, RewardTime}.

%% @doc 赛季奖励发放
season_reward(Rank, Season) ->
    case arena_data:rank_reward(Rank) of 
        Items = [_ | _] ->
            case arena_lib:rank_role(Rank) of 
                {ok, #arena_role{id = RoleId, name = Name, score = Score}} ->
                    room_feat_mgr:info({arena_do_feat, RoleId, Rank}),
                    mail:send(RoleId, {?T("竞技场赛季结算"), color:msg(?T("在上期（~ts）竞技场比赛中，恭喜您获得第~ts名，现奉上结算奖励，请在下期比赛中再创佳绩！"), [{string, Season},{green,Rank}]), items, Items, ?mail_remark_arena}),
                    ?INFO("~w:~ts 积分:~w 获得赛季排名奖励:~w", [RoleId, Name, Score, Rank]),
                    season_reward(Rank + 1, Season);
                _ -> 
                    ok 
            end;
        _ -> 
            ok 
    end.

%% @doc 每日奖励
daily_reward(Rank, Num, TimeOut, TimeOut2) ->
    case arena_data:day_rank_reward(Rank) of
        Items = [_ | _] ->
            case arena_lib:rank_role(Rank) of
                {ok, #arena_role{id = RoleId, time = Time}} ->
                    case Time > TimeOut of 
                        true ->
                            case Time > TimeOut2 of 
                                true ->
                                    mail:send(RoleId, {?T("竞技场每日排名奖励"), color:msg(?T("尊敬的冒险者，今日21:00您在竞技场排行榜中获得~ts名的名次，获得下列的排名奖励！请再接再厉！ヾ（≧∇≦）〃"), [{green,Rank}]), items, Items, ?mail_remark_arena});
                                _->
                                    mail:send(RoleId, {?T("竞技场每日排名奖励"), color:msg(?T("尊敬的冒险者，今日21:00您在竞技场排行榜中获得~ts名的名次，获得下列的排名奖励！请再接再厉！ヾ（≧∇≦）〃"), [{green,Rank}]), items, Items, ?mail_remark_log}) 
                            end,
                            daily_reward(Rank + 1, Num + 1, TimeOut, TimeOut2);
                        _-> 
                            daily_reward(Rank + 1, Num, TimeOut, TimeOut2)
                    end;
                _ ->
                    {Rank, Num, TimeOut, TimeOut2}
            end;
        _ ->
            {Rank, Num, TimeOut, TimeOut2}
    end.

%% @doc 合服奖励发放
merge_reward(Rank) ->
    case arena_data:rank_reward(Rank) of
        Items = [_ | _] ->
            case arena_lib:rank_role(Rank) of
                {ok, #arena_role{id = RoleId}} ->
                    mail:send(RoleId, {?T("合服竞技场赛季提前结算"), color:msg(?T("尊敬的冒险者，由于本服即将进行合服操作，竞技场赛季在合服后将会重置，所以合服前的竞技赛赛季将提前结算。合服前您的竞技场排名为第~ts名，现奉上结算奖励，请在新的比赛中再创佳绩！"), [{green,Rank}]), items, Items, ?mail_remark_arena}),
                    merge_reward(Rank + 1);
                _ ->
                    ok
            end;
        _ ->
            ok
    end.

%% @doc 赛季重载
season_reset([], _Timeout, _ResetScore, Rank) ->
    Rank;
season_reset([R = #arena_role{time = Time, score = Score} | T], Timeout, ResetScore, Rank) when Time > Timeout ->
    NewScore = max(arena_data:get_const(init_score), round(Score * ResetScore / 1000)), 
    case NewScore >= arena_data:get_const(in_rank_min_score) of 
        true ->
            update_ets(R#arena_role{score = NewScore, rank = Rank}, all),
            season_reset(T, Timeout, ResetScore, Rank + 1);
        _ ->
            update_ets(R#arena_role{score = NewScore, rank = 0}, all),
            season_reset(T, Timeout, ResetScore, Rank)
    end;
season_reset([_ | T], Timeout, ResetScore, Rank) ->
    season_reset(T, Timeout, ResetScore, Rank).

%% 重置排行榜
reset_rank([], Rank) ->
    Rank;
reset_rank([R = #arena_role{score = Score} | T], Rank) ->
    case Score >= arena_data:get_const(in_rank_min_score) of 
        true ->
            update_ets(R#arena_role{rank = Rank}, all),
            reset_rank(T, Rank + 1);
        _ ->
            update_ets(R, all),
            reset_rank(T, Rank)
    end.

%% 保存变化数据
do_save_update([]) -> skip;
do_save_update([{RoleId} | T]) ->
    case arena_lib:get_role(RoleId) of
        {ok, ArenaRole} ->
            dets:insert(get_dets(RoleId), ArenaRole);
        _ -> skip 
    end,
    do_save_update(T).

%% 合服提前结算
notice_merge_reward(_Args) ->
    arena_mgr:info(merge_reward),
    ok.
