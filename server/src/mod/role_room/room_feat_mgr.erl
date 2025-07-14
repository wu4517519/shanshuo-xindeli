%%----------------------------------------------------
%% 个人空间成就处理 (处理玩家不在线时成就触发)
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(room_feat_mgr).
-behaviour(gen_server).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-export([
    get_info/1
    ,del_info/1
]).
-record(state, {}).
-include("common.hrl").
-include("trigger.hrl").
-include("var.hrl").

%% @doc 获取角色任务信息
-spec get_info(role_id()) -> ok.
get_info(Id) ->
    case catch ets:lookup(room_feat_info, Id) of
        [{_, L}|_] -> L;
        _ -> []
    end.

%% @doc 获取角色任务信息
-spec del_info(role_id()) -> ok.
del_info(Id) ->
    ets:delete(room_feat_info, Id),
    dets:delete(room_feat_info, Id),
    ok.

%% 更新ets/dets信息
update_ets(Tab, Data, reset_all) ->
    ets:delete_all_objects(Tab),
    dets:delete_all_objects(Tab),
    update_ets(Tab, Data, ets),
    update_ets(Tab, Data, dets);
update_ets(Tab, Data, all) ->
    update_ets(Tab, Data, ets),
    update_ets(Tab, Data, dets);
update_ets(Tab, Data, ets) ->
    ets:insert(Tab, Data);
update_ets(Tab, Data, dets) ->
    dets:insert(Tab, Data).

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
    %% 成就数据 [{role_id, #{}}]
    dets:open_file(room_feat_info, [{file, "./dets/room_feat_info.dets"}, {keypos, 1}, {type, set}]),
    ets:new(room_feat_info, [set, named_table, public, {keypos, 1}]),
    ets:from_dets(room_feat_info, room_feat_info),
    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

%% 活动组队竞技场挑战X次
handle_info({holiday_arena_team_combat_over, Id, Result}, State) ->
    Now = date:unixtime(),
    case sys_lib:is_local(Id) of
        false -> ok;
        _ ->
            Evts = case Result of
                       1 -> [#evt_holiday_arena_team_combat_count{}, #evt_holiday_arena_team_combat_win_count{}];
                       _ -> [#evt_holiday_arena_team_combat_count{}]
                   end,
            case role_query:local_pid(by_id, Id) of
                {ok, Pid} ->
                    role:apply(async, Pid,{fun(R) ->
                        NewR = role_trigger:fire(Evts, R),
                        {ok, NewR}
                    end}),
                    ok;
                _ ->
                    L = get_info(Id),
                    update_ets(room_feat_info, {Id, L ++ Evts}, all)
            end
    end,
    {noreply, State};

%% 活动组队竞技场段位提升
handle_info({holiday_arena_team_lev_up, Id}, State) ->
    case sys_lib:is_local(Id) of
        false -> ok;
        _ ->
            Evts = [#evt_holiday_arena_team_lev_up{}],
            case role_query:local_pid(by_id, Id) of
                {ok, Pid} ->
                    role:apply(async, Pid,{fun(R) ->
                        NewR = role_trigger:fire(Evts, R),
                        {ok, NewR}
                                           end}),
                    ok;
                _ ->
                    L = get_info(Id),
                    update_ets(room_feat_info, {Id, L ++ Evts}, all)
            end
    end,
    {noreply, State};

%% 活动组队竞技场组队
handle_info({holiday_arena_team_join_team, Id}, State) ->
    case sys_lib:is_local(Id) of
        false -> ok;
        _ ->
            Evts = [#evt_holiday_arena_team_join_team{}],
            case role_query:local_pid(by_id, Id) of
                {ok, Pid} ->
                    role:apply(async, Pid,{fun(R) ->
                        NewR = role_trigger:fire(Evts, R),
                        {ok, NewR}
                    end}),
                    ok;
                _ ->
                    L = get_info(Id),
                    update_ets(room_feat_info, {Id, L ++ Evts}, all)
            end
    end,
    {noreply, State};

%% 公会战首次战绩达到前三名（结算时为准）
handle_info({guild_war_rank_do_feat, Id, GName, TarGName, Score, Rank}, State) ->
    Now = date:unixtime(),
    case sys_lib:is_local(Id) of
        false -> ok;
        _ ->
            Evts = [#r_evt_guild_war_rank{cache = #{time => Now, guild_name => GName, guild_war_enemy_name => TarGName, guild_war_score => Score, guild_war_rank => Rank}}],
            case role_query:local_pid(by_id, Id) of
                {ok, Pid} ->
                    role:apply(async, Pid,{fun(R) ->
                        NewR = role_trigger:fire(Evts, R),
                        {ok, NewR}
                                           end}),
                    ok;
                _ ->
                    L = get_info(Id),
                    update_ets(room_feat_info, {Id, L ++ Evts}, all)
            end
    end,
    {noreply, State};

%% 公会副本结算
handle_info({guild_dun_boss_do_feat, Id, GName, Rank, Fid}, State) ->
    Now = date:unixtime(),
    case sys_lib:is_local(Id) of
        false -> ok;
        _ ->
            Evts = [#r_evt_guild_dun_rank{cache = #{time => Now, guild_name => GName, guild_dun_chapter => Fid, guild_dun_rank => Rank}}],
            case role_query:local_pid(by_id, Id) of
                {ok, Pid} ->
                    role:apply(async, Pid,{fun(R) ->
                        NewR = role_trigger:fire(Evts, R),
                        {ok, NewR}
                                           end}),
                    ok;
                _ ->
                    L = get_info(Id),
                    update_ets(room_feat_info, {Id, L ++ Evts}, all)
            end
    end,
    {noreply, State};

%% 精英赛结算处理
handle_info({arena_elite_do_feat, Period, Ranks}, State) ->
    Now = date:unixtime(),
    Fun = fun({Id, Rank, ELev, Score}, Acc) ->
        case sys_lib:is_local(Id) of
            false ->
                Acc;
            _ ->
%%                Evts = [#evt_arena_elite_end_lev{lev = ELev, score = Score}, #evt_arena_elite_end_rank{rank = Rank},
%%                    #r_evt_arena_elite_end_lev{cache = #{time => Now, arena_elite_lev => ELev}}, #r_evt_arena_elite_end_levget{cache = #{time => Now, arena_elite_lev => ELev}},
%%                    #r_evt_arena_elite_end_rankget{cache = #{time => Now, arena_elite_area => Period, arena_elite_rank => Rank}}],
                Evts = [#evt_arena_elite_end_rank{rank = Rank},
                    #r_evt_arena_elite_end_rankget{cache = #{time => Now, arena_elite_area => Period, arena_elite_rank => Rank}}
                ],
                case role_query:local_pid(by_id, Id) of
                    {ok, Pid} ->
                        role:apply(async, Pid,{fun(R) ->
                            NewR = role_trigger:fire(Evts, R),
                            {ok, NewR}
                        end}),
                        Acc;
                    _ ->
                        L = get_info(Id),
                        [{Id, L ++ Evts} | Acc]
                end
        end
    end,
    List = lists:foldl(Fun, [], Ranks),
    update_ets(room_feat_info, List, all),
    {noreply, State};
%% 精英赛结算处理
handle_info({arena_elite_do_feat2, Ranks}, State) ->
    Now = date:unixtime(),
    Fun = fun({Id, ELev, Score}, Acc) ->
        case sys_lib:is_local(Id) of
            false ->
                Acc;
            _ ->
                Evts = [#evt_arena_elite_end_lev{lev = ELev, score = Score},
                    #r_evt_arena_elite_end_lev{cache = #{time => Now, arena_elite_lev => ELev}},
                    #r_evt_arena_elite_end_levget{cache = #{time => Now, arena_elite_lev => ELev}}
                ],
                case role_query:local_pid(by_id, Id) of
                    {ok, Pid} ->
                        role:apply(async, Pid,{fun(R) ->
                            NewR = role_trigger:fire(Evts, R),
                            {ok, NewR}
                        end}),
                        Acc;
                    _ ->
                        L = get_info(Id),
                        [{Id, L ++ Evts} | Acc]
                end
        end
    end,
    List = lists:foldl(Fun, [], Ranks),
    update_ets(room_feat_info, List, all),
    {noreply, State};

%% 跨服竞技场结算处理
handle_info({arena_cluster_do_feat, Ranks}, State) ->
    Now = date:unixtime(),
    Fun = fun({Id, Rank}, Acc) ->
        case sys_lib:is_local(Id) of
            false -> Acc;
            _ ->
                Evts = [#evt_arena_cluster_end_rank{rank = Rank}, #r_evt_arena_cluster_rank{cache = #{time => Now, arena_cluster_rank => Rank}},
                    #r_evt_arena_cluster_rankget{cache = #{time => Now, arena_cluster_rank => Rank}}],
                case role_query:local_pid(by_id, Id) of
                    {ok, Pid} ->
                        role:apply(async, Pid,{fun(R) ->
                            NewR = role_trigger:fire(Evts, R),
                            {ok, NewR}
                        end}),
                        Acc;
                    _ ->
                        L = get_info(Id),
                        [{Id, L ++ Evts} | Acc]
                end
        end
    end,
    List = lists:foldl(Fun, [], Ranks),
    update_ets(room_feat_info, List, all),
    {noreply, State};

%% 冠军赛结算处理
handle_info({arena_champion_do_feat, Id, Rank}, State) ->
    Now = date:unixtime(),
    case sys_lib:is_local(Id) of
        false -> ok;
        _ ->
            Evts = [#evt_championships_end_rank{rank = Rank},  #evt_championships_bet_cont_win_day{count = 0},
                #r_evt_championships_end_rank{cache = #{time => Now, arena_champion_rank => Rank}}],
            case role_query:local_pid(by_id, Id) of
                {ok, Pid} ->
                    role:apply(async, Pid,{fun(R) ->
                        NewR = role_trigger:fire(Evts, R),
                        {ok, NewR}
                    end}),
                    ok;
                _ ->
                    L = get_info(Id),
                    update_ets(room_feat_info, {Id, L ++ Evts}, all)
            end
    end,
    {noreply, State};

%% 冠军赛赛季竞猜处理处理
handle_info({arena_champion_guess_win_count, Id, GuessWinCount}, State) ->
    case sys_lib:is_local(Id) of
        false -> ok;
        _ ->
            Evts = [#evt_championships_bet_cont_win_day{count = GuessWinCount}],
            case role_query:local_pid(by_id, Id) of
                {ok, Pid} ->
                    role:apply(async, Pid,{fun(R) ->
                        NewR = role_trigger:fire(Evts, R),
                        {ok, NewR}
                    end}),
                    ok;
                _ ->
                    L = get_info(Id),
                    update_ets(room_feat_info, {Id, L ++ Evts}, all)
            end
    end,
    {noreply, State};

%% 周冠军赛结算处理
handle_info({arena_cluster_champion_do_feat, Id, Rank}, State) ->
    case sys_lib:is_local(Id) of
        false -> ok;
        _ ->
            Evts = [#evt_cluster_championships_end_rank{rank = Rank},  #evt_cluster_championships_bet_cont_win_day{count = 0},
                #evt_cluster_championships_takepartin{}],
            case role_query:local_pid(by_id, Id) of
                {ok, Pid} ->
                    role:apply(async, Pid,{fun(R) ->
                        NewR = role_trigger:fire(Evts, R),
                        {ok, NewR}
                                           end}),
                    ok;
                _ ->
                    L = get_info(Id),
                    update_ets(room_feat_info, {Id, L ++ Evts}, all)
            end
    end,
    {noreply, State};

%% 周冠军赛赛季竞猜处理处理
handle_info({evt_cluster_championships_bet_cont_win_day, Id, GuessWinCount}, State) ->
    case sys_lib:is_local(Id) of
        false -> ok;
        _ ->
            Evts = [#evt_cluster_championships_bet_cont_win_day{count = GuessWinCount}],
            case role_query:local_pid(by_id, Id) of
                {ok, Pid} ->
                    role:apply(async, Pid,{fun(R) ->
                        NewR = role_trigger:fire(Evts, R),
                        {ok, NewR}
                    end}),
                    ok;
                _ ->
                    L = get_info(Id),
                    update_ets(room_feat_info, {Id, L ++ Evts}, all)
            end
    end,
    {noreply, State};

%% 巅峰冠军同一赛季竞猜成功X次
handle_info({evt_peak_championships_bet_cont_win_season, Id, GuessWinCount}, State) ->
    case sys_lib:is_local(Id) of
        false -> ok;
        _ ->
            Evts = [#evt_peak_championships_bet_cont_win_season{count = GuessWinCount}],
            case role_query:local_pid(by_id, Id) of
                {ok, Pid} ->
                    role:apply(async, Pid,{fun(R) ->
                        NewR = role_trigger:fire(Evts, R),
                        {ok, NewR}
                    end}),
                    ok;
                _ ->
                    L = get_info(Id),
                    update_ets(room_feat_info, {Id, L ++ Evts}, all)
            end
    end,
    {noreply, State};

%% 巅峰冠军赛结算处理
handle_info({arena_peak_champion_do_feat, Id, Rank}, State) ->
    case sys_lib:is_local(Id) of
        false -> ok;
        _ ->
            Evts = [#evt_peak_championships_end_rank{rank = Rank},  #evt_peak_championships_bet_cont_win_season{count = 0},
                    #evt_peak_championships_takepartin{}],
            case role_query:local_pid(by_id, Id) of
                {ok, Pid} ->
                    role:apply(async, Pid,{fun(R) ->
                        NewR = role_trigger:fire(Evts, R),
                        {ok, NewR}
                    end}),
                    ok;
                _ ->
                    L = get_info(Id),
                    update_ets(room_feat_info, {Id, L ++ Evts}, all)
            end
    end,
    {noreply, State};

%% 天梯结算处理
handle_info({sky_ladder_do_feat, Id, Rank}, State) ->
    Now = date:unixtime(),
    case sys_lib:is_local(Id) of
        false ->
            ok;
        _ ->
            Evts = [#evt_sky_ladder_end_rank{rank = Rank}, #r_evt_sky_ladder_end_rank{cache = #{time => Now, sky_ladder_rank => Rank}}],
            case role_query:local_pid(by_id, Id) of
                {ok, Pid} ->
                    role:apply(async, Pid,{fun(R) ->
                        NewR = role_trigger:fire(Evts, R),
                        {ok, NewR}
                    end}),
                    ok;
                _ ->
                    L = get_info(Id),
                    update_ets(room_feat_info, {Id, L ++ Evts}, all)
            end
    end,
    {noreply, State};

%% 元素神殿结算处理
handle_info({element_temple_do_feat, Id, Rank}, State) ->
    case sys_lib:is_local(Id) of
        false -> ok;
        _ ->
            Evts = [#evt_element_temple_end_rank{rank = Rank}],
            case role_query:local_pid(by_id, Id) of
                {ok, Pid} ->
                    role:apply(async, Pid,{fun(R) ->
                        NewR = role_trigger:fire(Evts, R),
                        {ok, NewR}
                    end}),
                    ok;
                _ ->
                    L = get_info(Id),
                    update_ets(room_feat_info, {Id, L ++ Evts}, all)
            end
    end,
    {noreply, State};

%% 竞技场结算处理
handle_info({arena_do_feat, Id, Rank}, State) ->
    Now = date:unixtime(),
    case sys_lib:is_local(Id) of
        false -> ok;
        _ ->
            Evts = [#r_evt_arena_firstrank_end{cache = #{time => Now, arena_rank => Rank}}],
            case role_query:local_pid(by_id, Id) of
                {ok, Pid} ->
                    role:apply(async, Pid,{fun(R) ->
                        NewR = role_trigger:fire(Evts, R),
                        {ok, NewR}
                    end}),
                    ok;
                _ ->
                    L = get_info(Id),
                    update_ets(room_feat_info, {Id, L ++ Evts}, all)
            end
    end,
    {noreply, State};

%% 竞技场结算处理
handle_info({arena_worship_do_feat, Id, RoleName, _LikeNumT}, State) ->
    Now = date:unixtime(),
    case sys_lib:is_local(Id) of
        false -> ok;
        _ ->
            LikeNum = var:get_role_var(Id, other, ?var_role_var_worship, 0),
            Evts = [#r_evt_arena_like_number{cache = #{time => Now, arena_like_role_name => RoleName, arena_like_number => LikeNum}}],
            case role_query:local_pid(by_id, Id) of
                {ok, Pid} ->
                    role:apply(async, Pid,{fun(R) ->
                        NewR = role_trigger:fire(Evts, R),
                        {ok, NewR}
                    end}),
                    ok;
                _ ->
                    L = get_info(Id),
                    update_ets(room_feat_info, {Id, L ++ Evts}, all)
            end
    end,
    {noreply, State};

%% 竞技场结算处理
handle_info({role_room_fans_do_feat, Id, TarRoleName, NFanseNum}, State) ->
    Now = date:unixtime(),
    case sys_lib:is_local(Id) of
        false -> ok;
        _ ->
            Evts = [#r_evt_room_liked{cache = #{time => Now, room_like_role_name => TarRoleName, room_like_role_number => NFanseNum}}],
            case role_query:local_pid(by_id, Id) of
                {ok, Pid} ->
                    role:apply(async, Pid,{fun(R) ->
                        NewR = role_trigger:fire(Evts, R),
                        {ok, NewR}
                    end}),
                    ok;
                _ ->
                    L = get_info(Id),
                    update_ets(room_feat_info, {Id, L ++ Evts}, all)
            end
    end,
    {noreply, State};

%% 联盟战结算处理
handle_info({guild_war_do_feat, Ids}, State) ->
    Fun = fun(Id, Acc) ->
        case sys_lib:is_local(Id) of
            false -> Acc;
            _ ->
                Evts = [#evt_guild_war_join_and_win{}],
                case role_query:local_pid(by_id, Id) of
                    {ok, Pid} ->
                        role:apply(async, Pid,{fun(R) ->
                            NewR = role_trigger:fire(Evts, R),
                            {ok, NewR}
                        end}),
                        Acc;
                    _ ->
                        L = get_info(Id),
                        [{Id, L ++ Evts} | Acc]
                end
        end
    end,
    List = lists:foldl(Fun, [], Ids),
    update_ets(room_feat_info, List, all),
    {noreply, State};

%% 联盟红包手气最佳处理
handle_info({guild_mem_red_do_feat, Id}, State) ->
    case sys_lib:is_local(Id) of
        false -> ok;
        _ ->
            Evts = [#evt_guild_redpacket_best{}],
            case role_query:local_pid(by_id, Id) of
                {ok, Pid} ->
                    role:apply(async, Pid,{fun(R) ->
                        NewR = role_trigger:fire(Evts, R),
                        {ok, NewR}
                    end}),
                    ok;
                _ ->
                    L = get_info(Id),
                    update_ets(room_feat_info, {Id, L ++ Evts}, all)
            end
    end,
    {noreply, State};

%% 组队竞技场处理(被挑战方)
handle_info({arena_team_do_feat_def, Id, Maps}, State) ->
    case sys_lib:is_local(Id) of
        false -> ok;
        _ ->
            IsWin = maps:get(is_win, Maps),
            Evts = case IsWin =:= ?true of
                       true ->
                           [#evt_arena_team_defense_success{}];
                       _ ->
                           []
                   end,
            case role_query:local_pid(by_id, Id) of
                {ok, Pid} ->
                    role:apply(async, Pid,{fun(R) ->
                        NewR = role_trigger:fire(Evts, R),
                        {ok, NewR}
                                           end}),
                    ok;
                _ ->
                    L = get_info(Id),
                    update_ets(room_feat_info, {Id, L ++ Evts}, all)
            end
    end,
    {noreply, State};

%% 组队竞技场处理
handle_info({arena_team_do_feat, Id, Maps}, State) ->
    case sys_lib:is_local(Id) of
        false -> ok;
        _ ->
            Evts = get_evts([evt_arena_team_join, evt_arena_team_win, evt_arena_team_two_win,
                evt_arena_team_first, evt_arena_team_last, evt_arena_team_double_kill], Id, Maps, []),
            case role_query:local_pid(by_id, Id) of
                {ok, Pid} ->
                    role:apply(async, Pid,{fun(R) ->
                        NewR = role_trigger:fire(Evts, R),
                        {ok, NewR}
                                           end}),
                    ok;
                _ ->
                    L = get_info(Id),
                    update_ets(room_feat_info, {Id, L ++ Evts}, all)
            end
    end,
    {noreply, State};

%% 组队竞技场处理(结算)
handle_info({arena_team_do_feat_rank, Id, Rank}, State) ->
    case sys_lib:is_local(Id) of
        false -> ok;
        _ ->
            Evts = case Rank =< 5 of
                       true when Rank =< 1 ->
                           [#evt_arena_team_season_five{}, #evt_arena_team_season_one{}];
                       true ->
                           [#evt_arena_team_season_five{}];
                       _ ->
                           []
                   end,
            case role_query:local_pid(by_id, Id) of
                {ok, Pid} ->
                    role:apply(async, Pid,{fun(R) ->
                        NewR = role_trigger:fire(Evts, R),
                        {ok, NewR}
                                           end}),
                    ok;
                _ ->
                    L = get_info(Id),
                    update_ets(room_feat_info, {Id, L ++ Evts}, all)
            end
    end,
    {noreply, State};

%% 奇境BOSS击杀处理
handle_info({monopoly_dungeons_kill, Ids}, State) ->
    Fun = fun(Id, Acc) ->
        case sys_lib:is_local(Id) of
            false -> Acc;
            _ ->
                Evts = [#evt_monopoly_kill_boss{}],
                case role_query:local_pid(by_id, Id) of
                    {ok, Pid} ->
                        role:apply(async, Pid,{fun(R) ->
                            NewR = role_trigger:fire(Evts, R),
                            {ok, NewR}
                                               end}),
                        Acc;
                    _ ->
                        L = get_info(Id),
                        [{Id, L ++ Evts} | Acc]
                end
        end
          end,
    List = lists:foldl(Fun, [], Ids),
    update_ets(room_feat_info, List, all),
    {noreply, State};

handle_info(_Info, State) ->
    ?DEBUG("被成就进程忽略的消息:~w", [_Info]),
    {noreply, State}.

get_evts([], _Id, _Maps, NewEvts) ->
    NewEvts;
get_evts([evt_arena_team_join | T], Id, Maps, NewEvts) ->
    get_evts(T, Id, Maps, [#evt_arena_team_join{} | NewEvts]);
get_evts([evt_arena_team_win | T], Id, Maps, NewEvts) ->
    IsWin = maps:get(is_win, Maps),
    case IsWin =:= ?true of
        true ->
            get_evts(T, Id, Maps, [#evt_arena_team_win{} | NewEvts]);
        _ ->
            get_evts(T, Id, Maps, NewEvts)
    end;
get_evts([evt_arena_team_two_win | T], Id, Maps, NewEvts) ->
    IsWin = maps:get(is_win, Maps),
    APos = maps:get(a_pos, Maps),
    case IsWin =:= ?true andalso APos =< 2 of
        true ->
            get_evts(T, Id, Maps, [#evt_arena_team_two_win{} | NewEvts]);
        _ ->
            get_evts(T, Id, Maps, NewEvts)
    end;
get_evts([evt_arena_team_first | T], Id, Maps, NewEvts) ->
    IsWin = maps:get(is_win, Maps),
    AtkPos = maps:get(atk_pos, Maps),
    {_, FirstId} = lists:keyfind(1, 1, AtkPos),
    case IsWin =:= ?true andalso FirstId =:= Id of
        true ->
            get_evts(T, Id, Maps, [#evt_arena_team_first{} | NewEvts]);
        _ ->
            get_evts(T, Id, Maps, NewEvts)
    end;
get_evts([evt_arena_team_last | T], Id, Maps, NewEvts) ->
    IsWin = maps:get(is_win, Maps),
    AtkPos = maps:get(atk_pos, Maps),
    {_, LastId} = lists:keyfind(length(AtkPos), 1, AtkPos),
    case IsWin =:= ?true andalso LastId =:= Id of
        true ->
            get_evts(T, Id, Maps, [#evt_arena_team_last{} | NewEvts]);
        _ ->
            get_evts(T, Id, Maps, NewEvts)
    end;
get_evts([evt_arena_team_double_kill | T], Id, Maps, NewEvts) ->
    WinCount = maps:get(win_count, Maps, 0),
    case WinCount >= 2 of
        true ->
            get_evts(T, Id, Maps, [#evt_arena_team_double_kill{} | NewEvts]);
        _ ->
            get_evts(T, Id, Maps, NewEvts)
    end.

terminate(_Reason, _State) ->
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.
