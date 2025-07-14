%%----------------------------------------------------
%%----------------------------------------------------
% 公会副本进程
%% 
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(guild_dun).
-behaviour(gen_server).
-export([
      add_dps/6
      ,add_dps/7
      ,close/1
%%      ,open_box/4
      ,set_type/2
%%      ,add_count/1
      ,add_buff/1
      ,assemble/2
      ,gm_ref_buff/1
      ,gm_set_f_id/2
]).
-export([info/2, cast/2, call/2, start_link/1]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-include("common.hrl").
-include("guild_dun.hrl").
-include("game_assets.hrl").
-include("guild.hrl").
-include("var.hrl").
-include("combat.hrl").
-include("role.hrl").

-spec gm_ref_buff(#role{}) -> #role{}.
gm_ref_buff(#role{guild_bag = #guild_bag{id = Gid}}) ->
    case ets:lookup(guild_dun_pids, Gid) of
        [{_,Pid}] when is_pid(Pid) ->
            info(Pid, gm_ref_buff);
        _ ->
            {error, not_pid}
    end.

%% @doc 设置联盟副本通关到指定章节
-spec gm_set_f_id(pos_integer(), pos_integer()) -> ok.
gm_set_f_id(#role{guild_bag = #guild_bag{id = Gid}}, Fid) ->
    gm_set_f_id(Gid, Fid);
gm_set_f_id(Gid, Fid) ->
    case ets:lookup(guild_dun_pids, Gid) of
        [{_,Pid}] when is_pid(Pid) ->
            info(Pid, {gm_set_f_id, Fid});
        _ ->
            {false, ?T("找不到指定联盟信息")}
    end.

%% @doc 战斗结束计算
add_dps(Gid, Dps, BossId, MonDpsList, Result, GName) ->
    case ets:lookup(guild_dun_pids, Gid) of 
        [{_,Pid}] when is_pid(Pid) ->
            call(Pid, {add_dps, Dps, BossId, MonDpsList, Result, Gid, GName});
        _ -> 
            ?ERR("无法获取公会副本进程:~w   ~w",[Gid, GName]),
            {error, not_pid}
    end.

%% @doc 战斗结束计算
add_dps(Gid, Dps, BossId, MonDpsList, Result, GName, GuildBoosRankInfo) ->
    case ets:lookup(guild_dun_pids, Gid) of
        [{_,Pid}] when is_pid(Pid) ->
            call(Pid, {add_dps, Dps, BossId, MonDpsList, Result, Gid, GName, GuildBoosRankInfo});
        _ ->
            ?ERR("无法获取公会副本进程:~w   ~w",[Gid, GName]),
            {error, not_pid}
    end.

%% @doc 加buff
add_buff(#role{guild_bag = #guild_bag{id = Gid}}) ->
    case ets:lookup(guild_dun_pids, Gid) of
        [{_,Pid}] when is_pid(Pid) ->
            call(Pid, add_buff);
        _ ->
            ?ERR("无法获取公会副本进程:~w ",[Gid]),
            {false, ?T("公会副本未启动")}
    end.

%%%% @doc 定点加次数
%%add_count(Role) ->
%%    {CombatCount, _AddTime} = var:get_var(Role, five, ?var_day_five_guild_dun_count, {guild_dun_data:const(free_time), 0}),
%%    NewRole = var:set_var(Role, five, ?var_day_five_guild_dun_count, {CombatCount+1, date:unixtime()}),
%%    role:pack_send(21310, {CombatCount+1}),
%%    {ok, NewRole}.

%% 计算怪物血量
ref_mon_hp(MonDpsList, UnitHp, BossId) ->
    case lists:keyfind(BossId, 1, UnitHp) of
        false -> UnitHp;
        {BossId, UnitHpList} ->
            NewUnitHpList = ref_mon_hp(MonDpsList, UnitHpList),
            lists:keyreplace(BossId, 1, UnitHp, {BossId, NewUnitHpList})
    end.
ref_mon_hp([], UnitHp) ->
    UnitHp;
ref_mon_hp([{MonId, Dps}|MonDpsList], UnitHp) ->
    case lists:keyfind(MonId, 1, UnitHp) of
        false ->
            ref_mon_hp(MonDpsList, UnitHp);
        {MonId, OldHp} ->
            NewHp = max(0, OldHp - Dps),
            ref_mon_hp(MonDpsList, lists:keyreplace(MonId, 1, UnitHp, {MonId, NewHp}))
    end.

%% @doc 战斗结束处理
do_combat_over(FId, MaxID, BossList, BoxAward, Dps, BossId, UnitHp, Result) ->
    case lists:keyfind(BossId, 1, BossList) of
        {_, Hp} when Hp>0 ->
            if
                Dps>=Hp orelse Result =:= ?COMBAT_RESULT_WIN ->
                    %% BOSS击杀  判断刷新
                    NewBossList = lists:keyreplace(BossId, 1, BossList, {BossId, 0}),
                    {NewFId, NewMaxID, NewUnitHp, AddBossList} =
                    case lists:filter(fun({_, HpTemp}) -> HpTemp>0 end, NewBossList) of
                        [] ->
                            UnitHpT =
                                case init_unit_hp(FId+1) of
                                    [] -> UnitHp;
                                    UnitHpT1 ->UnitHpT1
                                end,
                            AddBossList1 =
                                case guild_dun_data:get_boss_ids(FId+1) of
                                    [] -> NewBossList;
                                    AddBossListT ->AddBossListT
                                end,

                            {min(FId+1, length(lists:usort(guild_dun_data:get_all_fid()))), MaxID+1, UnitHpT, AddBossList1};
                        _ -> {FId, MaxID, UnitHp, NewBossList}
                    end,
%%                    NewBoxAward = creat_box(BossId, BoxAward),
                    {true, NewFId, NewMaxID, AddBossList, BoxAward, NewBossList, NewUnitHp};
                true ->
                    NewBossList = lists:keyreplace(BossId, 1, BossList, {BossId, Hp-Dps}),
                    {false, FId, MaxID, NewBossList, BoxAward, NewBossList, UnitHp}
            end;
        _ ->
            {false, FId, MaxID, BossList, BoxAward, BossList, UnitHp}
    end.
init_unit_hp(FId) ->
    BossList = guild_dun_data:get_boss_ids(FId),
    init_unit_hp(BossList, []).
init_unit_hp([], L) ->
    L;
init_unit_hp([{BossId, _}|BossList], L) ->
    UnitHp = case guild_dun_data:get_unit_id(BossId) of
        undefine -> 
            [];
        UnitId ->
            case unit_monster:gen_fight_objects(20,UnitId) of
                [] -> 
                    [];
                [DefendList | _] ->
                    [{MonBid, HpMax}||#fight_object{object_bid = MonBid, hp_max = HpMax}<-DefendList]
            end
    end,
    init_unit_hp(BossList, [{BossId, UnitHp}|L]).

%%%% @doc 创建宝箱
%%creat_box(BossId, BossAward) ->
%%    FId = guild_dun_data:get_f_id(BossId),
%%    case lists:keyfind(FId, 1, BossAward) of
%%        false -> [{FId, 1}|BossAward];
%%        {FId, OldNum} -> lists:keystore(FId, 1, BossAward, {FId, OldNum + 1})
%%    end.

%% @doc 结束进程
close(GId) ->
    case ets:lookup(guild_dun_pids, GId) of 
        [{_,Pid}] when is_pid(Pid) ->
            catch ets:delete(guild_dun, GId),
            case ets:lookup(guild_dun_rank_guild, GId) of
                [_|_] ->
                    ets:delete(guild_dun_rank_guild, GId),
                    dets:delete(guild_dun_rank_guild, GId);
                _ ->
                    ok
            end,
            Pid ! {stop, normal};
        _ -> 
            ?ERR("无法获取公会副本进程:~w",[GId]),
            {error, not_pid}
    end.

%%%% @doc 领取宝箱
%%open_box(GId, BossId, BoxId, Name) ->
%%    case ets:lookup(guild_dun_pids, GId) of
%%        [{_,Pid}] when is_pid(Pid) ->
%%            call(Pid, {open_box, BossId, BoxId, Name});
%%        _ ->
%%            ?ERR("无法获取公会副本进程:~w",[GId]),
%%            {error, not_pid}
%%    end.

%% @doc 设置重置规则
set_type(GId, Type) ->
    case ets:lookup(guild_dun_pids, GId) of 
        [{_,Pid}] when is_pid(Pid) ->
            info(Pid, {set_type, Type});
        _ -> 
            ?ERR("无法获取公会副本进程:~w",[GId]),
            {error, not_pid}
    end.

%% @doc 发起集结
assemble(GId, Post) ->
    case ets:lookup(guild_dun_pids, GId) of
        [{_,Pid}] when is_pid(Pid) ->
            call(Pid, {assemble, Post});
        _ ->
            ?ERR("无法获取公会副本进程:~w",[GId]),
            {error, not_pid}
    end.

%% @doc IFNO信息请求
info(Pid, Info) when is_pid(Pid) -> Pid ! Info;
info(_Pid, _Info) -> not_pid.

%% @doc CAST信息请求
cast(Pid, Info) when is_pid(Pid) -> gen_server:cast(Pid, Info);
cast(_Pid, _Info) -> not_pid.

%% @doc CALL同步调用
call(Pid, Info) when is_pid(Pid) -> ?CALL(Pid, Info);
call(_Pid, _Info) -> not_pid.

start_link(G = #guild_dun{id = {Gid,GSrvId}}) ->
    LocalName = list_to_atom(lists:concat(["guild_dun_", Gid, "_", bitstring_to_list(GSrvId)])),
    gen_server:start_link({local, LocalName}, ?MODULE, [G], []).

init([G = #guild_dun{id = Gid}]) ->
    ?INFO("[~w] 公会副本进程正在启动:...", [?MODULE]),
    process_flag(trap_exit, true),
    NewG0 = init_timer(G),
    NewG = open_next_dun(NewG0),
    ets:insert(guild_dun_pids, {Gid,self()}),
    guild_dun_mgr:update_ets(guild_dun, NewG, all),
    ?INFO("[~w] 公会副本进程启动成功:...", [?MODULE]),
    {ok, NewG}.

%% 定时清除临时数据
%%handle_info(reset, State = #guild_dun{id = GuildId, max_id = MaxId}) ->
%%    case guild_dun_data:get_award(MaxId) of
%%        {Awaerds, _, _, _} ->
%%            case guild_lib:elem(GuildId, #guild.members) of
%%                {ok, Members = [_ | _]} ->
%%                    Content = util:fbin(?T("尊敬的冒险者！您的公会在本周公会副本中最高通关了【第~w章】，获得以下奖励！为我们伟大的公会干杯！"), [MaxId]),
%%                    {Assets, Items} = format:split_assets_items(Awaerds),
%%                    Mail = {?T("公会副本周结算奖励"), Content, Assets, Items, "公会副本周结算奖励"},
%%                    [mail:send(MemId, Mail) || #guild_member{id = MemId} <- Members];
%%                _ ->
%%                    ok
%%            end;
%%        _ -> ok
%%    end,
%%    NewFId = 1,
%%    UnitHp = init_unit_hp(NewFId),
%%    BossList = guild_dun_data:get_boss_ids(NewFId),
%%    NewState = State#guild_dun{f_id = NewFId, max_id = 0, boss_list = BossList, box_award = [], rank_list = [], unit_hp = UnitHp, day_dps = 0, assemble_time = 0},
%%    guild_dun_mgr:update_ets(guild_dun, NewState, all),
%%    {noreply, NewState};

%% 定时清除临时数据
%%handle_info(day_reset, State) ->
%%    NewState = State#guild_dun{day_dps= 0},
%%    guild_dun_mgr:update_ets(guild_dun, NewState, all),
%%    {noreply, NewState};

%% gm设置副本当前章节
handle_info({gm_set_f_id, FId}, State) ->
    NewState = State#guild_dun{
        f_id = FId,
        max_id = FId,
        boss_list = guild_dun_data:get_boss_ids(FId),
        unit_hp = init_unit_hp(FId)
    },
    guild_dun_mgr:update_ets(guild_dun, NewState, all),
    {noreply, NewState};

%% buff定时器处理
handle_info(gm_ref_buff, State) ->
    NewState = State#guild_dun{buff_lev = 0, buff_end_time = 0},
    guild_dun_mgr:update_ets(guild_dun, NewState, all),
    {noreply, NewState};

%% buff定时器处理
handle_info(ref_buff, State) ->
    NewState = init_timer(State),
    guild_dun_mgr:update_ets(guild_dun, NewState, all),
    {noreply, NewState};

%% boss击杀全公会推送宝箱信息/首通信息
handle_info({push, BossId, Fid}, State = #guild_dun{id = GuildId}) ->
    case guild_lib:elem(GuildId, [#guild.members, #guild.name]) of
        {ok, [Members = [_ | _], GName]} ->
            List = guild_dun_rank:get_boss_rank(GuildId, BossId),
            Members2 = [MId || #guild_member{id = MId} <- Members],
            List2 = lists:keysort(#guild_dun_rank_role.all_dps, [Data || Data = #guild_dun_rank_role{r_id = RankRid} <- List, lists:member(RankRid, Members2)]),
            Fun = fun(GuildDunRank, {Rank, Acc}) ->
                NAcc = [GuildDunRank#guild_dun_rank_role{rank = Rank} | Acc],
                {Rank + 1, NAcc}
                  end,
            {_, List3} = lists:foldl(Fun, {1, []}, lists:reverse(List2)),
            Fun1 = fun(#guild_member{id = MemId}) ->
                case lists:keyfind(MemId, #guild_dun_rank_role.r_id, List3) of
                    #guild_dun_rank_role{rank = Rank} when Rank > 0 ->
                        SendList = var:get_role_var(MemId, other, ?var_role_var_guild_dun_mail, []),
                        DayMailNum = var:get_role_var(MemId, day, ?var_role_day_var_guild_dun_rank_mail, 0),
                        room_feat_mgr:info({guild_dun_boss_do_feat, MemId, GName, Rank, Fid}),
                        case lists:member(BossId, SendList) of
                            false ->
                                Awaerds = guild_dun_data:get_award_by_rank({BossId, Rank}),
                                Content = color:msg(?T("尊敬的冒险者！公会成员齐心协力战胜了副本第~ts章Boss，您的伤害排名第~ts，获得了如下的奖励！为我们伟大的公会干杯！"),
                                    [{string, {red, Fid}}, {string, {red, Rank}}]),
                                {Assets, Items} = format:split_assets_items(Awaerds),
                                Mail = {?T("公会副本Boss伤害排行奖励"), Content, Assets, Items, "公会副本boss伤害排行奖励"},
                                var:set_role_var(MemId, other, ?var_role_var_guild_dun_mail, [BossId | SendList]),
                                mail:send(MemId, Mail);
                            _ when DayMailNum >= 5 -> ok;
                            _ ->
                                Awaerds = guild_dun_data:get_rep_award(BossId),
                                Content = color:msg(?T("尊敬的冒险者！恭喜您所在的公会战胜了副本第~ts章Boss，您的伤害排名第~ts，获得了如下的奖励！为我们伟大的公会干杯！（此次是您冒险生涯中的非首次击杀，奖励为击杀保底奖励）"),
                                    [{string, {red, Fid}}, {string, {red, Rank}}]),
                                {Assets, Items} = format:split_assets_items(Awaerds),
                                Mail = {?T("公会副本Boss伤害排行奖励"), Content, Assets, Items, "公会副本boss伤害排行奖励"},
                                var:set_role_var(MemId, day, ?var_role_day_var_guild_dun_rank_mail, DayMailNum + 1),
                                mail:send(MemId, Mail)
                        end;
                    _ -> ok
                end
            end,
            lists:map(Fun1, Members),

            Fun2 = fun(#guild_member{pid = RolePid}) ->
                role:apply(async, RolePid, {guild_dun_lib, push, []})
                  end,
            lists:map(Fun2, Members),
            {noreply, State};
        _ ->
            {noreply, State}
    end;

%% 关闭公会
handle_info({stop, Reason}, State) ->
    ?INFO("公会副本接收到关闭信息:~w", [Reason]),
    {stop, Reason, State};

handle_info(_Info, State) ->
    {noreply, State}.

%% 增加
handle_call(add_buff, _From, State = #guild_dun{id = Gid, buff_lev = BuffLev, buff_end_time = EndTime}) ->
    MaxBuffLev = lists:max(guild_dun_data:get_max_buff_lev()),
    case BuffLev + 1 > MaxBuffLev of
        true ->
            {reply, {false, ?T("buff已满级")}, State};
        _ ->
            Time1 = guild_dun_data:get_buff_add_time(BuffLev),
            Time2 = guild_dun_data:get_buff_add_time(BuffLev + 1),
            NewEndTime = Time2 - Time1 + util:if_true(EndTime == 0, date:unixtime(), EndTime),
            NewState = State#guild_dun{buff_lev = BuffLev + 1, buff_end_time = NewEndTime},
            init_timer(NewState),
            guild_dun_mgr:update_ets(guild_dun, NewState, all),
            Msg = case BuffLev == 0 of
                      true -> ?T("成功激活Buff！");
                      _ -> ?T("成功提升Buff！")
                  end,
            case guild_lib:elem(Gid, #guild.members) of
                {ok, Members = [_ | _]} ->
                    Fun = fun(#guild_member{pid = RolePid}) ->
                        role:apply(async, RolePid, {guild_dun_lib, ref_buff, []})
                          end,
                    lists:map(Fun, Members),
                    {reply, {ok, Msg}, NewState};
                _ ->
                    {reply, {ok, Msg}, NewState}
            end
    end;

%% 战斗结束
handle_call({add_dps, Dps, BossId, MonDpsList, Result, Gid, GName}, _From,
            State = #guild_dun{f_id = FId, max_id = MaxID, boss_list = BossList, box_award = BoxAward, unit_hp = UnitHp, day_dps = DayDps}) ->
    {IsKill, NewFId,NewMaxId, NewBossList, NewBoxAward, _, NewUnitHp} = do_combat_over(FId, MaxID, BossList, BoxAward, Dps, BossId, UnitHp, Result),
    NewMonDpsList = ref_mon_hp(MonDpsList, NewUnitHp, BossId),
    NewState = State#guild_dun{f_id = NewFId, max_id = NewMaxId, boss_list = NewBossList,
                               unit_hp = NewMonDpsList, box_award = NewBoxAward, day_dps = DayDps + Dps},
    guild_dun_mgr:update_ets(guild_dun, NewState, all),
    guild_dun_rank:info({ref_day_dps, Gid, DayDps + Dps}),
    case IsKill == true of
        true ->
            guild_dun_rank:info({update, Gid, GName, NewMaxId, IsKill}),
            info(self(), {push, BossId, FId});
        _ -> ok
    end,
    {reply, IsKill, NewState};

%% 战斗结束
handle_call({add_dps, Dps, BossId, MonDpsList, Result, Gid, GName, GuildBoosRankInfo}, _From,
            State = #guild_dun{f_id = FId, max_id = MaxID, boss_list = BossList, box_award = BoxAward, unit_hp = UnitHp, day_dps = DayDps}) ->
    {IsKill, NewFId,NewMaxId, NewBossList, NewBoxAward, _, NewUnitHp} = do_combat_over(FId, MaxID, BossList, BoxAward, Dps, BossId, UnitHp, Result),
    NewMonDpsList = ref_mon_hp(MonDpsList, NewUnitHp, BossId),
    NewState = State#guild_dun{f_id = NewFId, max_id = NewMaxId, boss_list = NewBossList,
                               unit_hp = NewMonDpsList, box_award = NewBoxAward, day_dps = DayDps + Dps},
    guild_dun_mgr:update_ets(guild_dun, NewState, all),
    guild_dun_rank:info({ref_day_dps, Gid, DayDps + Dps}),
    guild_dun_rank:gui_rank_boss(GuildBoosRankInfo, Gid),
    case IsKill == true of
        true ->
            guild_dun_rank:info({update, Gid, GName, NewMaxId, IsKill}),
            info(self(), {push, BossId, FId});
        _ -> ok
    end,
    {reply, IsKill, NewState};

handle_call({assemble, Post}, _From, State = #guild_dun{assemble_time = AssembleTime}) ->
    case Post =:= ?guild_post_normal of
        true ->
            {reply, {false, ?T("只有会长、副会长可发出集结"), AssembleTime}, State};
        _ ->
            Now = date:unixtime(),
            case AssembleTime < Now  of
                false ->
                    {reply, {false, ?T("冷却时间内不可发出集结，请耐心等待时间结束"), AssembleTime}, State};
                _ ->
                    NewAssembleTime = Now + guild_dun_data:const(concentrate_cd),
                    NewState = State#guild_dun{assemble_time = NewAssembleTime},
                    guild_dun_mgr:update_ets(guild_dun, NewState, all),
                    {reply, {ok, NewAssembleTime}, NewState}
            end
    end;

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    catch ets:delete(guild_dun_pids, _State#guild_dun.id),
    ?INFO("公会副本关闭:~w", [_Reason]),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

init_timer(GuildDun = #guild_dun{buff_end_time = EndTime}) ->
    Date = date:unixtime(),
    case Date >= EndTime of
        true ->
            GuildDun#guild_dun{buff_lev = 0, buff_end_time = 0};
        _ ->
            case get(guild_dun_buff_timer) of
                undefined -> ok;
                Timer -> erlang:cancel_timer(Timer)
            end,
            put(guild_dun_buff_timer, erlang:send_after((EndTime - Date) * 1000, self(), ref_buff)),
            GuildDun
    end.

open_next_dun(GuildDun = #guild_dun{id = Gid, f_id = FId, boss_list = BossList}) ->
    case lists:filter(fun({_, HpTemp}) -> HpTemp>0 end, BossList) of
        [] ->
            case init_unit_hp(FId+1) of
                [] ->
                    GuildDun;
                NewUnitHp ->
                    case guild_dun_data:get_boss_ids(FId+1) of
                        [] ->
                            GuildDun;
                        NewBossList ->
                            ?INFO("~w已到达最大公会副本关卡~w,开启新一关", [Gid, FId]),
                            GuildDun#guild_dun{f_id = FId + 1, boss_list = NewBossList, unit_hp = NewUnitHp}
                    end
            end;
        _ ->
            GuildDun
    end.