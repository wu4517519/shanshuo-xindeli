%%----------------------------------------------------
%  战斗结束相关处理
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(combat_end).
-export([
    save_combat_replay/2
    ,combat_end_notify/4
    ,combat_result/2
    ,gen_cli_items/2
]).
-export([send_combat_end_with_no_window/2]).
-include("common.hrl").
-include("role.hrl").
-include("combat.hrl").
-include("link.hrl").
-include("unit.hrl").
-include("formation.hrl").
-include("trigger.hrl").
-include("assets.hrl").
-include("replay_hall.hrl").
-include("combat_replay.hrl").

%% @doc 战斗录像保存
save_combat_replay(Combat = #combat{type = CombatType, ext_args = ExtArgs, combat_roles = CombatRoles}, Winner) ->
    SaveReplay = list_util:keyfind(save_replay, ExtArgs, false),
    NewExtArgs = [{combat_winner, Winner} | ExtArgs],
    save_combat_replay_dev(sys_env:get(platform), Combat),

    case need_to_save_replay(CombatType, SaveReplay, Winner) of
        true ->
            case combat_dict:combat_replay() of
                [] -> [];
                Replay0 ->
                    Ret = combat_result(CombatType, 0, Winner, ?COMBAT_GROUP_A),
                    NCombat = replay_hall:calc_replay_info(Combat#combat{ext_args = NewExtArgs}, Ret),
                    Replay = compress_replay(Replay0),
                    OtherRoleIds = list_util:keyfind(save_replay_other_role_ids, ExtArgs, []),
                    RoleIds = [RoleId || #combat_role{id = RoleId} <- CombatRoles],
                    AllRoleIds = OtherRoleIds ++ RoleIds,
                    lists:foldl(fun({_, SrvId}, ReplayInfo) ->
                                    case lists:keyfind(SrvId, 1, ReplayInfo) of
                                        false ->
                                            ReplayId = cluster_lib:call(SrvId, combat_replay_cache_mgr, save_replay,
                                                [NCombat, Replay]),
                                            [{SrvId, ReplayId} | ReplayInfo];
                                        {SrvId, _} ->
                                            ReplayInfo
                                    end
                                end, [], AllRoleIds)
            end;
        false ->
            case need_to_save_replay_to_share(CombatType, Winner) of 
                true ->
                    save_combat_to_chare(Combat);
                _ -> []
            end
    end.

save_combat_to_chare(#combat{type = CombatType, combat_roles = [#combat_role{id = {Rid, SrvId}}]}) when Rid > 0 andalso SrvId =/= <<>> ->
    case combat_dict:combat_replay() of
        [] -> [];
        Replay0 ->
            Replay = compress_replay(Replay0),
            CombatReplay = #combat_replay{combat_type = CombatType, combat_plays = Replay},
            ReplayId = combat_replay_cache_mgr:get_replay_id(),
            role_lib:cast(by_id, {Rid, SrvId}, {fun(#role{loop_counter = C}) -> 
                ?DEBUG("save_combat_to_chare=~w:~s===========+~w", [Rid, SrvId, ReplayId]),
                 case put({last_combat_replay, CombatType}, {ReplayId, C}) of 
                     {OldReplayId, _} -> erase({combat_replay, OldReplayId}); %% 删除上一个录像信息
                     _ -> skip 
                 end,
                 put({combat_replay, ReplayId}, CombatReplay),
                 ok 
            end}),
            [{SrvId, ReplayId}]
    end;
save_combat_to_chare(_Combat) -> 
    ?DEBUG("============+~w", [_Combat#combat.combat_roles]),
    ok.

%% 发布服最后一场录像存档，以便查问题测试用
save_combat_replay_dev(P, #combat{type = CombatType, combat_roles = [#combat_role{pid = RPid}]}) when is_pid(RPid) andalso (P =:= "local" orelse P =:= "dev" orelse P =:= "release") ->
    case combat_dict:combat_replay() of
        [] -> pass;
        Replay0 ->
            Replay = compress_replay(Replay0),
            role:apply(async, RPid, {fun(_R) -> put(last_combat_replay, {CombatType, Replay}), ok end})
    end;
save_combat_replay_dev(_P, _Combat) -> ok.

compress_replay(Replay0) ->
    Replay1 = lists:reverse(Replay0),
    CodeBin = proto_lib:pack_code_mate([20000, 20002, 20004, 20020, 20027]),
    zlib:compress([<<(byte_size(CodeBin)):32, CodeBin/binary>> | Replay1]).

need_to_save_replay(?COMBAT_TYPE_PK, _SaveReplay, _Winner) -> true;
need_to_save_replay(?COMBAT_TYPE_TOWER, _SaveReplay, _Winner) -> true;
need_to_save_replay(?COMBAT_TYPE_ADVENTURE, true, _Winner) -> true;
need_to_save_replay(?COMBAT_TYPE_ARENA_CHAMPION, true, _Winner) -> true;
need_to_save_replay(?COMBAT_TYPE_ARENA_CLUSTER_CHAMPION, true, _Winner) -> true;
need_to_save_replay(?COMBAT_TYPE_ARENA_PEAK_CHAMPION, true, _Winner) -> true;
need_to_save_replay(?COMBAT_TYPE_HOLIDAY_BOSS, _SaveReplay, a_win) -> true;
need_to_save_replay(?COMBAT_TYPE_ARENA, _SaveReplay, _Winner) -> true;
need_to_save_replay(?COMBAT_TYPE_ESCORT, _SaveReplay, _Winner) -> true;
need_to_save_replay(?COMBAT_TYPE_GUILD_WAR, _SaveReplay, _Winner) -> true;
need_to_save_replay(?COMBAT_TYPE_PRIMUS, _SaveReplay, a_win) -> true;
need_to_save_replay(?COMBAT_TYPE_SKY_LADDER, _SaveReplay, _Winner) -> true;
need_to_save_replay(?COMBAT_TYPE_ARENA_ELITE, _SaveReplay, _Winner) -> true;
need_to_save_replay(?COMBAT_TYPE_ARENA_ELITE_KING, _SaveReplay, _Winner) -> true;
need_to_save_replay(?COMBAT_TYPE_CHAPTER, _SaveReplay, _Winner) -> true;
need_to_save_replay(?COMBAT_TYPE_ARENA_CLUSTER, _SaveReplay, _Winner) -> true;
need_to_save_replay(?COMBAT_TYPE_HOLIDAY_ARENA_TEAM, _SaveReplay, _Winner) -> true;
need_to_save_replay(?COMBAT_TYPE_EXPEDITION, _SaveReplay, _Winner) -> true;
need_to_save_replay(?COMBAT_TYPE_ADVENTURE_MINE, _SaveReplay, _Winner) -> true;
need_to_save_replay(?COMBAT_TYPE_ARENA_TEAM, _SaveReplay, _Winner) -> true;
need_to_save_replay(?COMBAT_TYPE_PRACTISE_TOWER, _SaveReplay, _Winner) -> true;
need_to_save_replay(_CombatType, _SaveReplay, _Winner) -> false.

%% 需要保存录像播放、分享
need_to_save_replay_to_share(?COMBAT_TYPE_PLANES, _) -> true;
need_to_save_replay_to_share(_CombatType, _Winner) -> false.

%%%%%%%%%%%%%%%%%%%
%% @doc 这个是在combat进程中执行
%% 需要特殊处理的战斗结算,根据战斗类型在这个地方特殊处理


combat_end_notify(Combat = #combat{type = Type = ?COMBAT_TYPE_ARENA_CHAMPION, on_role_combat_end = {M, F, A}}, Result, ReplayInfo, _EndType) ->
     CombatResult = #combat_result{
         result = combat_result(Type, 0, Result, ?COMBAT_GROUP_A)
         ,dead_partner = combat_statistics:dead_partner_when_end()
         ,replay_info = ReplayInfo
         ,end_type = Result
         ,a_stat_info = combat_statistics:get_stat_info(?COMBAT_GROUP_A)
         ,b_stat_info = combat_statistics:get_stat_info(?COMBAT_GROUP_B)
         ,hurt_statistics = combat_statistics:get_all_partner_statistics()
         ,hurt_statistics_a = combat_statistics:get_partner_hurt_statistics(?COMBAT_GROUP_A)

         ,a_control_info = []
         ,a_halo_dizzy_num = combat_dict:get_a_halo_dizzy_num()
         ,a_max_num_def = combat_dict:get_a_max_num_def()
         ,a_kill_info = combat_dict:get_a_kill_info()
         ,a_continue_hurt = combat_dict:get_a_continue_hurt()
         ,a_revive_info = combat_dict:get_a_revive_count()
         ,curt_statistics_a = combat_statistics:get_partner_curt_statistics(?COMBAT_GROUP_A)
         ,a_dodge_count = combat_dict:get_a_dodge_count()
         ,a_anti_kill_count = combat_dict:get_anti_kill_count()
         ,a_halo_kill_count = combat_dict:get_halo_kill_count()
         ,a_fire_buff_num = combat_dict:get_a_fire_buff_num()

         ,b_control_info = []
         ,b_halo_dizzy_num = combat_dict:get_b_halo_dizzy_num()
         ,b_max_num_def = combat_dict:get_b_max_num_def()
         ,b_kill_info = combat_dict:get_b_kill_info()
         ,b_continue_hurt = combat_dict:get_b_continue_hurt()
         ,b_revive_info = combat_dict:get_b_revive_count()
         ,curt_statistics_b = combat_statistics:get_partner_curt_statistics(?COMBAT_GROUP_B)
         ,hurt_statistics_b = combat_statistics:get_partner_hurt_statistics(?COMBAT_GROUP_B)
         ,b_dodge_count = combat_dict:get_b_dodge_count()
         ,b_anti_kill_count = combat_dict:get_b_anti_kill_count()
         ,b_halo_kill_count = combat_dict:get_b_halo_kill_count()
         ,b_fire_buff_num = combat_dict:get_b_fire_buff_num()

         ,is_balance = combat_statistics:is_balance()
     },
     arena_champion_mgr:apply({M, F, [Combat, CombatResult | A]});
combat_end_notify(Combat = #combat{type = Type = ?COMBAT_TYPE_ARENA_CLUSTER_CHAMPION, on_role_combat_end = {M, F, A}}, Result, ReplayInfo, _EndType) ->
     CombatResult = #combat_result{
         result = combat_result(Type, 0, Result, ?COMBAT_GROUP_A)
         ,dead_partner = combat_statistics:dead_partner_when_end()
         ,replay_info = ReplayInfo
         ,end_type = Result
         ,a_stat_info = combat_statistics:get_stat_info(?COMBAT_GROUP_A)
         ,b_stat_info = combat_statistics:get_stat_info(?COMBAT_GROUP_B)
         ,hurt_statistics = combat_statistics:get_all_partner_statistics()
         ,hurt_statistics_a = combat_statistics:get_partner_hurt_statistics(?COMBAT_GROUP_A)

         ,a_control_info = []
         ,a_halo_dizzy_num = combat_dict:get_a_halo_dizzy_num()
         ,a_max_num_def = combat_dict:get_a_max_num_def()
         ,a_kill_info = combat_dict:get_a_kill_info()
         ,a_continue_hurt = combat_dict:get_a_continue_hurt()
         ,a_revive_info = combat_dict:get_a_revive_count()
         ,curt_statistics_a = combat_statistics:get_partner_curt_statistics(?COMBAT_GROUP_A)
         ,a_dodge_count = combat_dict:get_a_dodge_count()
         ,a_anti_kill_count = combat_dict:get_anti_kill_count()
         ,a_halo_kill_count = combat_dict:get_halo_kill_count()
         ,a_fire_buff_num = combat_dict:get_a_fire_buff_num()

         ,b_control_info = []
         ,b_halo_dizzy_num = combat_dict:get_b_halo_dizzy_num()
         ,b_max_num_def = combat_dict:get_b_max_num_def()
         ,b_kill_info = combat_dict:get_b_kill_info()
         ,b_continue_hurt = combat_dict:get_b_continue_hurt()
         ,b_revive_info = combat_dict:get_b_revive_count()
         ,curt_statistics_b = combat_statistics:get_partner_curt_statistics(?COMBAT_GROUP_B)
         ,hurt_statistics_b = combat_statistics:get_partner_hurt_statistics(?COMBAT_GROUP_B)
         ,b_dodge_count = combat_dict:get_b_dodge_count()
         ,b_anti_kill_count = combat_dict:get_b_anti_kill_count()
         ,b_halo_kill_count = combat_dict:get_b_halo_kill_count()
         ,b_fire_buff_num = combat_dict:get_b_fire_buff_num()

         ,is_balance = combat_statistics:is_balance()
     },
     arena_cluster_champion_mgr:apply({M, F, [Combat, CombatResult | A]});
combat_end_notify(Combat = #combat{type = Type = ?COMBAT_TYPE_ARENA_PEAK_CHAMPION, on_role_combat_end = {M, F, A}, round = Round}, Result, ReplayInfo, _EndType) ->
     CombatResult = #combat_result{
         result = combat_result(Type, 0, Result, ?COMBAT_GROUP_A)
         ,dead_partner = combat_statistics:dead_partner_when_end()
         ,replay_info = ReplayInfo
         ,end_type = Result
         ,a_stat_info = combat_statistics:get_stat_info(?COMBAT_GROUP_A)
         ,b_stat_info = combat_statistics:get_stat_info(?COMBAT_GROUP_B)
         ,hurt_statistics = combat_statistics:get_all_partner_statistics()
         ,hurt_statistics_a = combat_statistics:get_partner_hurt_statistics(?COMBAT_GROUP_A)

         ,action_count = Round

         ,a_control_info = []
         ,a_halo_dizzy_num = combat_dict:get_a_halo_dizzy_num()
         ,a_max_num_def = combat_dict:get_a_max_num_def()
         ,a_kill_info = combat_dict:get_a_kill_info()
         ,a_continue_hurt = combat_dict:get_a_continue_hurt()
         ,a_revive_info = combat_dict:get_a_revive_count()
         ,curt_statistics_a = combat_statistics:get_partner_curt_statistics(?COMBAT_GROUP_A)
         ,a_dodge_count = combat_dict:get_a_dodge_count()
         ,a_anti_kill_count = combat_dict:get_anti_kill_count()
         ,a_halo_kill_count = combat_dict:get_halo_kill_count()
         ,a_fire_buff_num = combat_dict:get_a_fire_buff_num()

         ,b_control_info = []
         ,b_halo_dizzy_num = combat_dict:get_b_halo_dizzy_num()
         ,b_max_num_def = combat_dict:get_b_max_num_def()
         ,b_kill_info = combat_dict:get_b_kill_info()
         ,b_continue_hurt = combat_dict:get_b_continue_hurt()
         ,b_revive_info = combat_dict:get_b_revive_count()
         ,curt_statistics_b = combat_statistics:get_partner_curt_statistics(?COMBAT_GROUP_B)
         ,hurt_statistics_b = combat_statistics:get_partner_hurt_statistics(?COMBAT_GROUP_B)
         ,b_dodge_count = combat_dict:get_b_dodge_count()
         ,b_anti_kill_count = combat_dict:get_b_anti_kill_count()
         ,b_halo_kill_count = combat_dict:get_b_halo_kill_count()
         ,b_fire_buff_num = combat_dict:get_b_fire_buff_num()

         ,is_balance = combat_statistics:is_balance()
     },
     arena_peak_champion_mgr:apply({M, F, [Combat, CombatResult | A]});
combat_end_notify(#combat{type = Type = ?COMBAT_TYPE_ZS_WAR, on_role_combat_end = {M, F, A}}, Result, ReplayInfo, _EndType) ->
     CombatResult = #combat_result{
         result = combat_result(Type, 0, Result, ?COMBAT_GROUP_A)
         ,dead_partner = combat_statistics:dead_partner_when_end()
         ,replay_info = ReplayInfo
         ,end_type = Result
         ,a_stat_info = combat_statistics:get_stat_info(?COMBAT_GROUP_A)
         ,b_stat_info = combat_statistics:get_stat_info(?COMBAT_GROUP_B)
         ,hurt_statistics = combat_statistics:get_all_partner_statistics()

         ,a_control_info = []
         ,a_halo_dizzy_num = combat_dict:get_a_halo_dizzy_num()
         ,a_max_num_def = combat_dict:get_a_max_num_def()
         ,a_kill_info = combat_dict:get_a_kill_info()
         ,a_continue_hurt = combat_dict:get_a_continue_hurt()
         ,a_revive_info = combat_dict:get_a_revive_count()
         ,curt_statistics_a = combat_statistics:get_partner_curt_statistics(?COMBAT_GROUP_A)
         ,a_dodge_count = combat_dict:get_a_dodge_count()
         ,a_anti_kill_count = combat_dict:get_anti_kill_count()
         ,a_halo_kill_count = combat_dict:get_halo_kill_count()
         ,a_fire_buff_num = combat_dict:get_a_fire_buff_num()

         ,is_balance = combat_statistics:is_balance()
     },
     erlang:apply(M, F, [CombatResult | A]);
combat_end_notify(Combat = #combat{type = CombatType, combat_roles = Roles, wave = WaveNum, round = Round}, Result, ReplayInfo, EndType) ->
    ?COMBAT_INFO("combat end ~w===type:~w",[Result, CombatType]),

    Msg = case Result of
              %% draw -> util:format_ex(?T("战斗超时，请双方来日再战"),[]);
              _ -> <<>>
          end,

    DeadMonsterNum = length(combat_dict:get_dead_monsters()),
    CombatPid = self(),

    [begin
         CombatResult = #combat_result{
            result = combat_result(CombatType, WaveNum, Result, R#combat_role.group)
            ,dead_monster_num = DeadMonsterNum
            ,wave_num = util:if_true(Result =:= a_win, WaveNum, WaveNum - 1)
            ,dead_partner = combat_statistics:dead_partner_when_end()
            ,replay_id = list_util:keyfind(SrvId, ReplayInfo, 0)
            ,end_type = EndType
            ,a_stat_info = combat_statistics:get_stat_info(?COMBAT_GROUP_A)
            ,b_stat_info = combat_statistics:get_stat_info(?COMBAT_GROUP_B)
            ,total_hurt = combat_dict:a_group_hurt()
            ,action_count = Round
            ,group_a_num = length(combat_dict:all_a())
            ,replay_info = ReplayInfo
            ,hurt_statistics = combat_statistics:get_all_partner_statistics()
            ,hurt_statistics_a = combat_statistics:get_partner_hurt_statistics(?COMBAT_GROUP_A)

            ,a_control_info = []
            ,a_halo_dizzy_num = combat_dict:get_a_halo_dizzy_num()
            ,a_max_num_def = combat_dict:get_a_max_num_def()
            ,a_kill_info = combat_dict:get_a_kill_info()
            ,a_continue_hurt = combat_dict:get_a_continue_hurt()
             ,a_revive_info = combat_dict:get_a_revive_count()
             ,curt_statistics_a = combat_statistics:get_partner_curt_statistics(?COMBAT_GROUP_A)
            ,a_dodge_count = combat_dict:get_a_dodge_count()
            ,a_anti_kill_count = combat_dict:get_anti_kill_count()
             ,a_halo_kill_count = combat_dict:get_halo_kill_count()
             ,a_fire_buff_num = combat_dict:get_a_fire_buff_num()

             ,b_control_info = []
             ,b_halo_dizzy_num = combat_dict:get_b_halo_dizzy_num()
             ,b_max_num_def = combat_dict:get_b_max_num_def()
             ,b_kill_info = combat_dict:get_b_kill_info()
             ,b_continue_hurt = combat_dict:get_b_continue_hurt()
             ,b_revive_info = combat_dict:get_b_revive_count()
             ,curt_statistics_b = combat_statistics:get_partner_curt_statistics(?COMBAT_GROUP_B)
             ,hurt_statistics_b = combat_statistics:get_partner_hurt_statistics(?COMBAT_GROUP_B)
             ,b_dodge_count = combat_dict:get_b_dodge_count()
             ,b_anti_kill_count = combat_dict:get_b_anti_kill_count()
             ,b_halo_kill_count = combat_dict:get_b_halo_kill_count()
             ,b_fire_buff_num = combat_dict:get_b_fire_buff_num()

             ,is_balance = combat_statistics:is_balance()
             ,a_sprite_kill_count = combat_dict:get_a_sprite_kill_count()
         },
         role:apply(async, R#combat_role.pid, {fun do_combat_end/6, [Combat, CombatResult, [], Msg, CombatPid]})
    end || R = #combat_role{id = {_, SrvId}} <- Roles].

%% 战斗结果处理
combat_result(?COMBAT_TYPE_ARENA_CHAMPION, _Wave, draw, Group) ->
    case combat_statistics:get_total_hurt(?COMBAT_GROUP_A) >= combat_statistics:get_total_hurt(?COMBAT_GROUP_B) of 
        true -> combat_result(a_win, Group);
        false -> combat_result(b_win, Group) 
    end;
combat_result(?COMBAT_TYPE_ARENA_CLUSTER_CHAMPION, _Wave, draw, Group) ->
    case combat_statistics:get_total_hurt(?COMBAT_GROUP_A) >= combat_statistics:get_total_hurt(?COMBAT_GROUP_B) of
        true -> combat_result(a_win, Group);
        false -> combat_result(b_win, Group)
    end;
combat_result(?COMBAT_TYPE_ARENA_PEAK_CHAMPION, _Wave, draw, Group) ->
    case combat_statistics:get_total_hurt(?COMBAT_GROUP_A) >= combat_statistics:get_total_hurt(?COMBAT_GROUP_B) of
        true -> combat_result(a_win, Group);
        false -> combat_result(b_win, Group)
    end;
combat_result(?COMBAT_TYPE_ARENA_ELITE, _Wave, draw, Group) ->
    case combat_statistics:get_total_hurt(?COMBAT_GROUP_A) >= combat_statistics:get_total_hurt(?COMBAT_GROUP_B) of
        true -> combat_result(a_win, Group);
        false -> combat_result(b_win, Group)
    end;
combat_result(?COMBAT_TYPE_ARENA_ELITE_KING, _Wave, draw, Group) ->
    case combat_statistics:get_total_hurt(?COMBAT_GROUP_A) >= combat_statistics:get_total_hurt(?COMBAT_GROUP_B) of
        true -> combat_result(a_win, Group);
        false -> combat_result(b_win, Group)
    end;
combat_result(?COMBAT_TYPE_ARENA_TEAM, _Wave, draw, Group) ->
    case combat_statistics:get_total_hurt(?COMBAT_GROUP_A) >= combat_statistics:get_total_hurt(?COMBAT_GROUP_B) of
        true -> combat_result(a_win, Group);
        false -> combat_result(b_win, Group)
    end;
combat_result(?COMBAT_TYPE_ARENA_CLUSTER, _Wave, draw, Group) ->
    case combat_statistics:get_total_hurt(?COMBAT_GROUP_A) >= combat_statistics:get_total_hurt(?COMBAT_GROUP_B) of
        true -> combat_result(a_win, Group);
        false -> combat_result(b_win, Group)
    end;
combat_result(?COMBAT_TYPE_HOLIDAY_ARENA_TEAM, _Wave, draw, Group) ->
    case combat_statistics:get_total_hurt(?COMBAT_GROUP_A) >= combat_statistics:get_total_hurt(?COMBAT_GROUP_B) of
        true -> combat_result(a_win, Group);
        false -> combat_result(b_win, Group)
    end;
combat_result(_Type, _Wave, Result, Group) ->
    combat_result(Result, Group).

combat_result(a_win, ?COMBAT_GROUP_A) -> ?COMBAT_RESULT_WIN;
combat_result(b_win, ?COMBAT_GROUP_B) -> ?COMBAT_RESULT_WIN;
combat_result(_, _) -> ?COMBAT_RESULT_LOSE.

%% @doc 在role进程执行，战斗结束,计算战斗奖励
do_combat_end(Role, #combat{type = ?COMBAT_TYPE_TEST}, _CombatResult, _, _Msg, _CombatPid) ->
    send_combat_end_with_no_window(Role, ?COMBAT_TYPE_TEST),
    ok;
do_combat_end(Role = #role{link = #link{conn_pid = ConnPid}, combat_pid = NowCombatPid}, Combat = #combat{other_arge = OtherArge, target_role_name = TargetName, round = _Round, on_role_combat_end = OnRoleCombatEnd, ext_args = ExtArg, type = CombatType}, CombatResult = #combat_result{a_stat_info = AStatInfo, hurt_statistics = HurtStatistics}, _Statistics, Msg, CombatPid) ->
    ?COMBAT_INFO("~ts===type:~w result:~w round:~w", [Role#role.name, CombatType, CombatResult#combat_result.result, _Round]),
    PartnerInFight = [],
    put(partner_in_fight, PartnerInFight),

    {ok, Role2, RetMap} = on_role_combat_end(Role, CombatResult, Combat, OnRoleCombatEnd),
    RewardItems = maps:get(rewards, RetMap, []),
    NowTime = maps:get(time, RetMap, 0),
    IsNextCombat = maps:get(is_next_combat, RetMap, false),
    %% 加好友亲密度
    Role3 = friend:add_intimacy_list(Role2, Combat, CombatResult),
    WinOrLose = CombatResult#combat_result.result,
    AllEndHp = lists:sum([Hp || #{hp := Hp} <- AStatInfo]),
    AllEndMaxHp = lists:sum([HpMax || #{hp_max := HpMax} <- AStatInfo]),
    HpRio = round(AllEndHp / AllEndMaxHp * 1000),
    AdvRoomId = list_util:keyfind(room_id, OtherArge, 0),
    AdvExtList = list_util:keyfind(ext_list, OtherArge, []),
    case is_show_panel(CombatType, ExtArg, RetMap) of
        2 -> skip;
        ?true ->
            %% 生成客户端需要的奖励数据
            ?COMBAT_INFO("combat reward ~w, ~w",[WinOrLose, RewardItems]),
            ShowPanelType = util:if_true(IsNextCombat, 2, ?true),
            combat:pack_send(CombatType, Role3, 20006, {WinOrLose, gen_cli_items(RewardItems, []), ShowPanelType, NowTime, 0, CombatType, TargetName, HurtStatistics, HpRio, AdvRoomId, AdvExtList});
        ?false ->
            case CombatType == ?COMBAT_TYPE_ARENA_ELITE
                orelse CombatType == ?COMBAT_TYPE_ARENA_ELITE_KING
                orelse CombatType == ?COMBAT_TYPE_ARENA_CLUSTER
                orelse CombatType == ?COMBAT_TYPE_HOLIDAY_ARENA_TEAM
                orelse CombatType == ?COMBAT_TYPE_ARENA_TEAM
            of
                true ->
                    ShowPanelType = util:if_true(IsNextCombat, 2, ?false),
                    role:pack_send(ConnPid, 20006, {WinOrLose, [], ShowPanelType, 0, 0, CombatType, <<>>, [], 0, AdvRoomId, AdvExtList});
                _ ->
                    send_combat_end_with_no_window(ConnPid, CombatType)
            end,
            NewGL = format:val_to_gain(RewardItems, combat_reward),
            notice:alert(format:gain_text(NewGL, Role))
    end,

    NewRole = case CombatPid of 
        NowCombatPid -> Role3#role{combat_pid = 0, status = ?status_normal};
        _ -> Role3 
    end,
    NewRole1 = role_weekly:combat_over_fire(NewRole, CombatResult),
    LastRole = trigger_combat_evt(NewRole1, Combat, CombatResult),
    notice:alert(Msg),

    case combat_type_data:get_is_save_partner_log(CombatType) of
        ?true ->
            log_http_json:save(LastRole, CombatResult, CombatType);
%%            Info = <<>>,
%%            log_http_json:save(LastRole, Combat, CombatResult, Info);
        _ ->
            skip
    end,

    erase(partner_in_fight),
    {ok, LastRole}.

%% @doc 每个玩家的战斗结算, 在玩家进程执行

-spec on_role_combat_end(#role{}, #combat_result{}, #combat{}, none | {M::atom(), F::atom(), A::[any()]}) ->
    {ok, #role{}, #{}}.

on_role_combat_end(Role, _, _, undefined) -> {ok, Role, #{}};
on_role_combat_end(Role, CombatResult, Combat, {M, F, A}) ->
    try apply(M, F, [Role, CombatResult, Combat | A]) of
        ok ->
            {ok, Role, #{}};
        {ok, NewR} when is_record(NewR, role) ->
            {ok, NewR, #{}};
        {ok, NewR, RetMap = #{}} when is_record(NewR, role) ->
            {ok, NewR, RetMap};
        {ok, NewR, Rewards} when is_record(NewR, role) ->
            {ok, NewR, #{rewards => Rewards}};
        {ok, NewR, Rewards, NowTime} when is_record(NewR, role) ->
            {ok, NewR, #{rewards => Rewards, time => NowTime}};
        _Other ->
            ?ERR("on role combat end other result ~w,",[erlang:get_stacktrace()]),
            {ok, Role, #{}}
    catch T:E ->
        ?ERR("on role combat end error ~w,~w,~w",[T, E, erlang:get_stacktrace()]),
        {ok, Role, #{}}
    end;
on_role_combat_end(Role, _, _, _) -> {ok, Role, #{}}.

is_show_panel(_CombatType, _ExtArg, #{is_show_panel := Type}) -> Type;
is_show_panel(?COMBAT_TYPE_PK, _, _RetMap) -> 2;
is_show_panel(_CombatType, ExtArg, _RetMap) ->
    case lists:keyfind(unit,1, ExtArg) of
        false ->
            case lists:keyfind(is_show_panel, 1, ExtArg) of
                {is_show_panel, true} -> ?true;
                {is_show_panel, false} -> ?false;
                _ -> ?true
            end;
        {unit, {_, _, BaseId}} ->
            #unit_data{reward_panel_type = Type} = unit_data:get(BaseId),
            ?DEBUG("unit_show_panel_type==~w==~w", [BaseId, Type]),
            Type
    end.

%% 不用弹奖励界面
send_combat_end_with_no_window(_Role = #role{link = #link{conn_pid = ConnPid}}, CombatType) ->
    send_combat_end_with_no_window(ConnPid, CombatType);
send_combat_end_with_no_window(ConnPid, CombatType) ->
    role:pack_send(ConnPid, 20006, {?true, [], ?false, 0, 0, CombatType, <<>>, [], 0, 0, []}).

%% @doc 战斗结束后触发事件
trigger_combat_evt(
    Role = #role{id = RoleId},
    Combat = #combat{type = CombatType, combat_roles = CombatRoles, ext_args = ExtArgs},
    CombatResult = #combat_result{result = Result}
   ) ->
    Evt = util:if_true(Result =:= ?COMBAT_RESULT_WIN, #evt_combat_win{type = CombatType}, #evt_combat_lose{type = CombatType}),
    Role1_0 = role_trigger:fire(Evt, Role),
    Role1 =
    case CombatType == ?COMBAT_TYPE_PK of
        true ->
            feat_combat:combat_over_fire_pk(Role1_0, a, Combat, CombatResult);
%%            Role1_0;
        _ -> feat_combat:combat_over_fire(Role1_0, a, Combat, CombatResult)
    end,
    case lists:keyfind(RoleId, #combat_role.id, CombatRoles) of
        #combat_role{group = ?COMBAT_GROUP_A} ->
            case lists:keyfind(unit, 1, ExtArgs) of
                {unit, {_UnitId, _UnitPid, HostBaseId}} ->
                    KillEvts = case CombatResult of
                                   #combat_result{result = ?COMBAT_RESULT_WIN} ->
                                       [#evt_kill_npc{host_base_id = HostBaseId, num = 1}];
                                   #combat_result{result = ?COMBAT_RESULT_LOSE} ->
                                       [#evt_kill_npc_lose{host_base_id = HostBaseId, num = 1}];
                                   _ ->
                                       ?DEBUG("[~ts]未匹配的战斗结果[Result:~w]", [Role#role.name, CombatResult]),
                                       []
                               end,
                    FightEvt = #evt_fight_unit{host_base_id = HostBaseId, num = 1},
                    Evts = [FightEvt | KillEvts],
                    ?DEBUG("[~ts]战斗结束后触发事件[Evt:~w]", [Role#role.name, Evts]),
                    role_trigger:fire(Evts, Role1);
                _ ->
                    Role1
            end;
        #combat_role{} ->
            Role1;
        _ ->
            ?ERR("[~ts] 战斗结束后触发事件失败，无法找到所属组", [Role#role.name]),
            Role1
    end.

%% @doc 生成20006协议道具格式
gen_cli_items([], Acc) -> Acc;
gen_cli_items([{Bid, Num} | Rest], Acc) ->
    gen_cli_items(Rest, [{Bid, 0, Num, 0} | Acc]);
gen_cli_items([{Bid, Bind, Num} | Rest], Acc) ->
    gen_cli_items(Rest, [{Bid, Bind, Num, 0} | Acc]);
gen_cli_items([{Bid, Bind, Num, Id, _MoveTo} | Rest], Acc) ->
    gen_cli_items(Rest, [{Bid, Bind, Num, Id} | Acc]);
gen_cli_items([I | Rest], Acc) ->
    gen_cli_items(Rest, [I | Acc]).
    
