%%----------------------------------------------------
%% 战场管理进程 本服每个公会都有一个进程管理公会战战斗
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(guild_war_zone).
-behaviour(gen_server).
-export([info/1, info/2, cast/1, call/1, start_link/2]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {}).
-include("common.hrl").
-include("guild_war.hrl").
-include("combat.hrl").

%% @doc IFNO信息请求
info(Gid, Info) ->
    case ets:lookup(guild_war_zone, Gid) of
        [{_, Pid}] ->
            Pid ! Info;
        _ ->
            ok
    end,
    ok.
info(Info) -> ?MODULE ! Info.

%% @doc CAST信息请求
cast(Info) -> gen_server:cast(?MODULE, Info).

%% @doc CALL同步调用
call(Info) ->
    ?CALL(?MODULE, Info).

start_link(G1 = #guild_war_sign{gid = {Id1, Sid1}}, G2 = #guild_war_sign{gid = {Id2, Sid2}}) ->
    %% ?INFO("[~w] 正在启动... ~w", [?MODULE, {Id1, Id2}]),
    LocalName = list_to_atom(lists:concat(["guild_war_", Id1,"_", binary_to_list(Sid1), "_", Id2, "_", binary_to_list(Sid2)])),
    %% ?INFO("[~w] 正在启动... ~w", [?MODULE, LocalName]),
    gen_server:start_link({local, LocalName}, ?MODULE, [G1, G2], []).

init([G1 = #guild_war_sign{gid = Gid1 = {_, SId1}, defense = Def1}, G2 = #guild_war_sign{gid = Gid2 = {_, SId2}, defense = Def2}]) ->
    ?INFO("[~w] 正在启动... ~w", [?MODULE, {Gid1, Gid2}]),
    process_flag(trap_exit, true),
    SId = sys_env:get(server_id),
    Num1 = length(Def1),
    Num2 = length(Def2),

    Flag1 = sys_lib:is_local(SId1),
    Flag2 = sys_lib:is_local(SId2),

    if
%%        SId == SId1, Num1 < 15, SId == SId2, Num2 < 15 ->
%%            guild_war:do_add(G1, 15 - Num1, Gid2),
%%            guild_war:do_add(G2, 15 - Num2, Gid1);
%%        SId == SId1, Num1 < 15 ->
%%            guild_war:do_add(G1, 15 - Num1, Gid2);
        Flag1, Num1 < Num2 ->
            guild_war:do_add(G1, Num2 - Num1, Gid2);
%%        SId == SId2, Num2 < 15 ->
%%            guild_war:do_add(G2, 15 - Num2, Gid1);
        Flag2, Num2 < Num1 ->
            guild_war:do_add(G2, Num1 - Num2, Gid1);
        true ->
            ok
    end,
    guild_war_db:update_ets(guild_war_zone, [{Gid1, self()}, {Gid2, self()}], ets),
    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

%% 判断能否进战斗
handle_call({can_combat, Pos, Gid, Hp, Flag}, _From, State) ->
    Reply =
    case guild_war_db:get_match_info(Gid) of
        undefined ->
            {false, util:fbin(?T("公会活跃人数不足~w人，本轮公会战不参与"), [guild_war_data:get_const(active_member_num)])};
        Gid2 ->
            case guild_war_db:get_sign(Gid2) of
                {ok, G = #guild_war_sign{defense = Def, gname = GName, hp = AllHp}} ->
                    case lists:keyfind(Pos, #guild_war_role.pos, Def) of
                        #guild_war_role{hp = 0} when Flag == ?false ->
                            {false, ?T("该据点已被摧毁")};
                        #guild_war_role{hp = HpT} when HpT < Hp ->
                            {false, ?T("根据剩余可获星数，不能挑战该难度")};
                        #guild_war_role{status = 1} ->
                            {false, ?T("该据点正在被攻打")};
                        WarRole = #guild_war_role{status = 0, power = Power, hp = 0, relic_def_count = RelicCount} when Flag == ?true andalso Hp == 0 ->
                            case RelicCount < guild_war_data:get_const(ruins_challange_limit) of
                                true ->
                                    guild_war_db:update_ets(guild_war_sign, G#guild_war_sign{defense = lists:keyreplace(Pos, #guild_war_role.pos, Def, WarRole#guild_war_role{status = 1})}),
                                    {ok, Gid2, Power, GName, AllHp};
                                _ ->
                                    {false, ?T("该据点废墟已被攻破 不能继续挑战")}
                            end;
                        WarRole = #guild_war_role{status = 0, power = Power} when Flag == ?false ->
                            guild_war_db:update_ets(guild_war_sign, G#guild_war_sign{defense = lists:keyreplace(Pos, #guild_war_role.pos, Def, WarRole#guild_war_role{status = 1})}),
                            {ok, Gid2, Power, GName, AllHp};
                        _ ->
                            ?ERR("联盟战进战斗数据匹配异常:~w", [{Pos, Gid, Hp, Flag}]),
                            {false, ?T("参数错误, 找不到该防守阵容")}
                    end;
                _ ->
                    {false, ?T("本轮公会战未匹配到对手")}
            end
    end,
    {reply, Reply, State};

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

%% 战斗结算 刷新战绩值 同步本服日志  同步跨服日志
handle_info({combat_over, Flag, Gid, Id = {_, Sid1}, Result, Gid2 = {_, Sid2}, Pos, Hp, ReplayInfo, Power, LogData, WarLog1 = #guild_war_log{int_args = Arg1}, WarLog2}, State) ->
    AddHp = util:if_true(Result == ?COMBAT_RESULT_WIN, Hp, 0),
    AddScore =
    if
        Result == ?COMBAT_RESULT_WIN, Flag == ?false ->
            WarScores = guild_war_data:get_warscores(Pos),
            list_util:keyfind(Hp, WarScores, 0);
        Result == ?COMBAT_RESULT_WIN, Flag == ?true ->
            guild_war_data:get_const(win_ruins_record);
        true ->
            util:if_true(Flag == ?false, guild_war_data:get_const(lose_guard_record), guild_war_data:get_const(lose_ruins_record))
    end,
    {NewHp, LogBuffLev} =
    case guild_war_db:get_sign(Gid) of
        {ok, G = #guild_war_sign{hp = NowHp, defense = Def, buff_lev = BuffLev}} ->
            case lists:keyfind(Id, #guild_war_role.id, Def) of
                WarRole = #guild_war_role{star = Star, war_score = Score} ->
                    NewBuffLev = util:if_true(BuffLev < lists:max(guild_war_data:get_buff_list()) andalso Result==?COMBAT_RESULT_WIN andalso Flag == ?true , BuffLev+1, BuffLev),
                    NewWarRole = WarRole#guild_war_role{star = Star+AddHp, war_score = Score + AddScore},
                    NewG =
                        case AddHp > 0 of
                            true ->
                                G#guild_war_sign{buff_lev = NewBuffLev, hp = NowHp + AddHp, star_time = date:unixtime(), defense = lists:keyreplace(Id, #guild_war_role.id, Def, NewWarRole)};
                            _ ->
                                G#guild_war_sign{buff_lev = NewBuffLev, hp = NowHp + AddHp, defense = lists:keyreplace(Id, #guild_war_role.id, Def, NewWarRole)}
                        end,
                    guild_war_db:update_ets(guild_war_sign, NewG),
                    guild:apply(async, Gid, {guild_war, push_ref_hp, []}),
                    {NowHp + AddHp, NewBuffLev};
                _ -> {NowHp, BuffLev}
            end;
        _ -> {0, 0}
    end,
    Args = [{1, AddHp}, {2, AddScore}, {4, LogBuffLev}, {5, Result}, {6, NewHp}],
    DoAddWarLog1 = WarLog1#guild_war_log{int_args = Arg1 ++ Args},
%%    case Result == ?COMBAT_RESULT_WIN of
%%        true -> self() ! {add_log2, Gid, DoAddWarLog1};
%%        _ -> ok
%%    end,
    self() ! {add_log2, Gid, DoAddWarLog1},

    DoAddWarLog2 = WarLog2#guild_war_log{int_args = [{3, NewHp}, {5, Result} | Args]},
    ReplayId1 = list_util:keyfind(Sid1, ReplayInfo, 0),
    self() ! {add_log, Gid, Gid2, Pos, LogData#guild_war_role_log{repaly_id = ReplayId1}, AddHp, Flag},
    case sys_lib:is_local(Sid2) of
        true ->
%%            case Result == ?COMBAT_RESULT_WIN of
%%                true ->
%%                    cluster_lib:cast(Sid2, guild_war_zone, info, [Gid2, {add_log2, Gid2, DoAddWarLog2}]);
%%                _ -> ok
%%            end,
            cluster_lib:cast(Sid2, guild_war_zone, info, [Gid2, {add_log2, Gid2, DoAddWarLog2}]),
            guild:apply(async, Gid2, {guild_war, push_ref_hp, []});
        _ ->
            ReplayId2 = list_util:keyfind(Sid2, ReplayInfo, 0),
            cluster_lib:cast(Sid2, guild_war_zone, info, [Gid2, {add_log, Gid2, Gid2, Pos, LogData#guild_war_role_log{repaly_id = ReplayId2}, AddHp, Flag}]),
            cluster_lib:cast(Sid2, guild_war_zone, info, [Gid2, {add_log2, Gid2, DoAddWarLog2}]),
            case Result == ?COMBAT_RESULT_WIN of
                true ->
%%                    cluster_lib:cast(Sid2, guild_war_zone, info, [Gid2, {add_log2, Gid2, DoAddWarLog2}]),
                    cluster_lib:cast(Sid2, guild_war_zone, info, [Gid2, {add_hp, Gid2, Gid, Id, AddHp, AddScore}]);
                _ ->
                    ok
            end
    end,
    {noreply, State};
%% 挑战npc
handle_info({combat_over, Gid = {_, Sid}, Result, Id, WarLog1, WarLog2}, State) ->
    AddScore =
    case Result of
        ?COMBAT_RESULT_WIN ->
            guild_war_data:get_const(win_strongholds_record);
        _ ->
            guild_war_data:get_const(lose_strongholds_record)
    end,
    NewBuffLev2 =
    case guild_war_db:get_sign(Gid) of
        {ok, G = #guild_war_sign{buff_lev = BuffLev, defense = Def}} ->
            case lists:keyfind(Id, #guild_war_role.id, Def) of
                WarRole = #guild_war_role{war_score = Score} ->
                    NewBuffLev = util:if_true(BuffLev < lists:max(guild_war_data:get_buff_list()) andalso Result==?COMBAT_RESULT_WIN , BuffLev+1, BuffLev),
                    NewG = G#guild_war_sign{buff_lev = NewBuffLev, defense = lists:keyreplace(Id, #guild_war_role.id, Def, WarRole#guild_war_role{war_score = Score + AddScore})},
                    guild_war_db:update_ets(guild_war_sign, NewG),
                    guild:apply(async, Gid, {guild_war, push_ref_hp, []}),
                    NewBuffLev;
                _ -> BuffLev
            end;
        _ -> 0
    end,
    case Result == ?COMBAT_RESULT_WIN of
        true ->
            Args = [{2, AddScore}, {4, NewBuffLev2}],
            DoAddWarLog1 = WarLog1#guild_war_log{int_args = Args},
            self() ! {add_log2, Gid, DoAddWarLog1},
            DoAddWarLog2 = WarLog2#guild_war_log{int_args = Args},
            case guild_war_db:get_match_info(Gid) of
                Gid2 = {_, Sid} ->
                    case sys_lib:is_local(Sid) of
                        true -> ok;
                        _ -> cluster_lib:cast(Sid, guild_war_zone, info, [Gid2, {add_hp, Gid2, Gid, Id, 0, AddScore}])
                    end,
                    cluster_lib:cast(Sid, guild_war_zone, info, [Gid2, {add_log2, Gid2, DoAddWarLog2}]);
                _ -> ok
            end;
        _ ->
            ok
    end,
    {noreply, State};

%% 同步日志信息
handle_info({add_log, PushGid, Gid = {_, Sid2}, Pos, LogData, DelHp, CombatFlag}, State) ->
    case guild_war_db:get_sign(Gid) of
        {ok, G = #guild_war_sign{defense = Def}} ->
            case lists:keyfind(Pos, #guild_war_role.pos, Def) of
                WarRole = #guild_war_role{def_log = DefLog, hp = Hp, def_count = DefCount, relic_def_count = OldRelicCount} ->
                    combat_replay_mgr:acc_replay_reference(LogData#guild_war_role_log.repaly_id),
                    {NewLogs, DelLogs} = list_util:split(20, [LogData | DefLog]),
                    [combat_replay_mgr:dec_replay_reference(ReplayId) || #guild_war_role_log{repaly_id = ReplayId} <- DelLogs],

                    NewRelicCount = util:if_true(CombatFlag==?false, OldRelicCount, OldRelicCount+1),

                    NewDefCount = util:if_true(LogData#guild_war_role_log.result == ?COMBAT_RESULT_WIN, DefCount +1, DefCount),
                    NewWarRole = WarRole#guild_war_role{status = 0, hp = max(0, Hp - DelHp), relic_def_count = NewRelicCount, def_log = NewLogs, def_count = NewDefCount},

                    NewG = G#guild_war_sign{defense = lists:keyreplace(Pos, #guild_war_role.pos, Def, NewWarRole)},
                    Flag = sys_lib:is_local(Sid2),
                    if
                        PushGid == Gid -> guild:apply(async, PushGid, {guild_war, push_ref_status, [?true, [NewWarRole]]});
                        Flag ->
                            guild:apply(async, Gid, {guild_war, push_ref_status, [?true, [NewWarRole]]}),
                            guild:apply(async, PushGid, {guild_war, push_ref_status, [?false, [NewWarRole]]});
                        true ->
                            guild:apply(async, PushGid, {guild_war, push_ref_status, [?false, [NewWarRole]]})
                    end,
                    guild_war_db:update_ets(guild_war_sign, NewG);
                _ -> ok
            end;
        _ -> ok
    end,
    {noreply, State};

%% 同步日志
handle_info({add_log2, Gid, DoAddWarLog2}, State) ->
    case guild_war_db:get_sign(Gid) of
        {ok, G = #guild_war_sign{war_log = OldLog}} ->
            NewG2 = G#guild_war_sign{war_log = [DoAddWarLog2|OldLog]},
            guild:apply(async, Gid, {guild_war, push_add_log, []}),
            guild_war_db:update_ets(guild_war_sign, NewG2);
        _ ->
            ok
    end,
    {noreply, State};

%% 同步战绩
handle_info({add_hp, PushGid,  Gid, Id, AddHp, AddScore}, State) ->
    case guild_war_db:get_sign(Gid) of
        {ok, G = #guild_war_sign{hp = NowHp, defense = Defs}} ->
            NewDefs =
            case lists:keyfind(Id, #guild_war_role.id, Defs) of
                GRole = #guild_war_role{star = Star, war_score = Score} ->
                    lists:keyreplace(Id, #guild_war_role.id, Defs, GRole#guild_war_role{star = Star+AddHp, war_score = Score + AddScore});
                _ -> Defs
            end,
            NewG = G#guild_war_sign{hp = NowHp + AddHp, defense = NewDefs},
            guild_war_db:update_ets(guild_war_sign, NewG);
        _ -> ok
    end,
    guild:apply(async, PushGid, {guild_war, push_ref_hp, []}),
    {noreply, State};

%% 进入战斗失败 重置防御塔状态
handle_info({not_combat, Pos, Gid}, State) ->
    case guild_war_db:get_sign(Gid) of
        {ok, G = #guild_war_sign{defense = Def}} ->
            case lists:keyfind(Pos, #guild_war_role.pos, Def) of
                WarRole = #guild_war_role{} ->
                    guild_war_db:update_ets(guild_war_sign, G#guild_war_sign{defense = lists:keyreplace(Pos, #guild_war_role.pos, Def, WarRole#guild_war_role{status = 0})});
                _ -> ok
            end;
        _ -> ok
    end,
    {noreply, State};

%% 进入战斗 保存次数
handle_info({join_combat, Id, Gid}, State) ->
    case guild_war_db:get_sign(Gid) of
        {ok, G = #guild_war_sign{defense = Def}} ->
            case lists:keyfind(Id, #guild_war_role.id, Def) of
                WarRole = #guild_war_role{count = Count} ->
                    guild_war_db:update_ets(guild_war_sign, G#guild_war_sign{defense = lists:keyreplace(Id, #guild_war_role.id, Def, WarRole#guild_war_role{count = Count+1})}),
                    true;
                _ -> ok
            end;
        _ ->
            ok
    end,
    {noreply, State};

handle_info({stop, Reason}, State) ->
    {stop, Reason, State};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%%get_rio(1) -> guild_war_data:get_const(easy_difficulty);
%%get_rio(2) -> guild_war_data:get_const(normal_difficulty);
%%get_rio(_) -> guild_war_data:get_const(hard_difficulty).
