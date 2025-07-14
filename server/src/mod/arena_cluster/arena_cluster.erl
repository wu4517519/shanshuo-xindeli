%%----------------------------------------------------
%% 跨服竞技场
%%
%% @author yzq
%%----------------------------------------------------
-module(arena_cluster).
-export([
    login/1
    ,zero_flush/1
    ,level_up/2
    ,init_refresh_list/1
    ,init/0
    ,push/1
    ,push_list/2
    ,get_target_info/2
    ,push_day_reward/1
    ,get_day_reward/2
    ,push_open/1
    ,refresh_list/1
    ,set_best_rank/2
    ,combat/3
    ,do_combat2/1
    ,combat_over/4
    ,push_turn_card/1
    ,auto_turn_card/1
    ,turn_card/2
    ,match/4
    ,get_formation_ids/1
    ,get_formation_sys_def/1
    ,set_formation_sys/3
    ,get_formation_sys/2
    ,check_open/1
    ,check_role_open/1
    ,can_skip_combat/1
    ,push_red_point/1
    ,merge_flush/1
]).
-include("common.hrl").
-include("role.hrl").
-include("arena_cluster.hrl").
-include("formation.hrl").
-include("combat.hrl").
-include("partner.hrl").
-include("gain.hrl").
-include("log.hrl").
-include("hallows.hrl").
-include("var.hrl").
-include("trigger.hrl").
-include("sprite.hrl").
-include("guild_skill.hrl").
-include_lib("stdlib/include/ms_transform.hrl").

%% 初始化
init() -> #m_arena_cluster{}.

login(Role = #role{id = RoleId}) ->
    arena_cluster_mgr:sync_role(Role),
    Role1 = auto_turn_card(Role),
    Rank = arena_cluster_lib:cluster_role_rank(RoleId),
    {ok, NRole} = set_best_rank(Role1, Rank),
    {ok, NRole}.

%% @doc 0点更新
-spec zero_flush(#role{}) -> {ok, #role{}}.
zero_flush(Role = #role{m_arena_cluster = MArenaCluster = #m_arena_cluster{season_ref_time = SeasonEndTime, season_combat_num = SeasonCombatNum}}) ->
    Now = date:unixtime(),
    NewSeasonCombatNum = util:if_true(Now >= SeasonEndTime, 0, SeasonCombatNum),
    Role1 = Role#role{m_arena_cluster = MArenaCluster#m_arena_cluster{worship = 0, worship_list = [], day_combat_num = 0, day_reward = [], season_combat_num = NewSeasonCombatNum}},
    NRole = case NewSeasonCombatNum < arena_cluster_data:get_const(arena_skip_count) of
                true -> var:set_var(Role1, acc, ?var_arena_cluster_is_auto, 0);
                _ -> Role1
            end,
    push(NRole),
    push_open(NRole),
    push_day_reward(NRole),
    push_red_point(NRole),
    {ok, NRole}.

%% @doc 角色升级
-spec level_up(#role{}, #role{}) -> {ok, #role{}}.
level_up(_, Role = #role{lev = Lev}) ->
    arena_cluster_mgr:sync_role(Role),
    case Lev == arena_cluster_data:get_const(lev_limt) of
        true ->
            push_open(Role);
        _ ->
            skip
    end,
    {ok, Role}.

%% @doc 初始刷新列表处理
-spec init_refresh_list(#role{}) -> #role{}.
init_refresh_list(Role = #role{m_arena_cluster = MArenaCluster = #m_arena_cluster{ref_list = []}}) ->
    case check_open(Role) of
        true ->
            ArenaInfo = arena_cluster_mgr:env_info(),
            SeasonEndTime = maps:get(season_end_time, ArenaInfo, 0),
            RefList = cluster_match(Role, []),
            Role#role{m_arena_cluster = MArenaCluster#m_arena_cluster{ref_list = RefList, season_ref_time = SeasonEndTime}};
        _ ->
            RefList = rand_look(),
            Role#role{m_arena_cluster = MArenaCluster#m_arena_cluster{ref_list = RefList}}
    end;
init_refresh_list(Role = #role{m_arena_cluster = MArenaCluster = #m_arena_cluster{ref_list = RefList, season_ref_time = SeasonRefTime}}) ->
    case check_open(Role) of
        true ->
            ArenaInfo = arena_cluster_mgr:env_info(),
            SeasonEndTime = maps:get(season_end_time, ArenaInfo, 0),
            Now = date:unixtime(),
            case RefList of
                [#arena_cluster_f{id = {0, <<>>}} | _] ->
                    NewRefList = cluster_match(Role, []),
                    Role#role{m_arena_cluster = MArenaCluster#m_arena_cluster{ref_list = NewRefList, season_ref_time = SeasonEndTime, season_combat_num = 0}};
                [#arena_cluster_f{} | _] when Now >= SeasonRefTime ->  %% 更换赛季，重新匹配人
                    NewRefList = cluster_match(Role, []),
                    Role#role{m_arena_cluster = MArenaCluster#m_arena_cluster{ref_list = NewRefList, season_ref_time = SeasonEndTime, season_combat_num = 0}};
                _ ->
                    Role
            end;
        _ ->
            NewRefList = case rand_look(RefList, []) of
                             [] -> RefList;
                             I -> I
                         end,
            Role#role{m_arena_cluster = MArenaCluster#m_arena_cluster{ref_list = NewRefList}}
    end.

rand_look() ->
    Looks = arena_cluster_data:get_const(robot_body),
    RandList1 = random_name_data:arena_list(1),
    RandList2 = random_name_data:arena_list(2),
    RandList3 = random_name_data:arena_list(3),
    Acc = [#arena_cluster_f{idx = Idx, look = util:rand_list(Looks), name = <<(util:rand_list(RandList1))/binary, (util:rand_list(RandList2))/binary, (util:rand_list(RandList3))/binary>>, power = util:rand(500000, 1000000)}  || Idx <- lists:seq(1, 3)],
    Acc.

rand_look([], Acc) -> Acc;
rand_look([#arena_cluster_f{id = {0, <<>>}}| _], Acc) ->
    Acc;
rand_look([#arena_cluster_f{idx = Idx} | T], Acc) ->
    Looks = arena_cluster_data:get_const(robot_body),
    Name1 = util:rand_list(random_name_data:arena_list(1)),
    Name2 = util:rand_list(random_name_data:arena_list(2)),
    Name3 = util:rand_list(random_name_data:arena_list(3)),
    Name = <<Name1/binary, Name2/binary, Name3/binary>>,
    NewSLF = #arena_cluster_f{idx = Idx, look = util:rand_list(Looks), name = Name, power = util:rand(500000, 1000000)},
    rand_look(T, [NewSLF | Acc]);
rand_look(_, _) ->
    rand_look().

%% @doc 推送基本信息
-spec push(#role{}) -> ok.
push(Role = #role{id = RoleId, m_arena_cluster = #m_arena_cluster{best_rank = BestRank, ref_time = RefTime, season_combat_num = SeasonCombatNum}}) ->
    {Rank, Score} =
        case arena_cluster_lib:cluster_get_role(RoleId) of
            {ok, #arena_cluster_role{rank = Rank0, score = Score0}} ->
                {Rank0, Score0};
            _ ->
                {0, arena_cluster_data:get_const(init_score)}
        end,
    ArenaInfo = arena_cluster_mgr:env_info(),
    SeasonStartTime = maps:get(season_start_time, ArenaInfo, 0),
    SeasonEndTime = maps:get(season_end_time, ArenaInfo, 0),
    IsAuto = var:get_var(Role, acc, ?var_arena_cluster_is_auto, 0),
    sys_conn:pack_send(25600, {Rank, BestRank, Score, 0, 0, RefTime, SeasonStartTime, SeasonEndTime, IsAuto, SeasonCombatNum}),
    ok.

%% @doc 推送挑战列表
-spec push_list(#role{}, non_neg_integer()) -> ok.
push_list(#role{m_arena_cluster = #m_arena_cluster{ref_list = RefList}}, Type) ->
    CliList = to_list_cli(RefList, []),
    sys_conn:pack_send(25601, {CliList, Type}),
    ok.
to_list_cli([], L) ->
    util:keys_sort([1], L);
to_list_cli([#arena_cluster_f{id = {Rid, SrvId}, idx = Idx, name = Name0, lev = Lev0, sex = Sex, face = Face0, look = Look0, power = Power0, ext = Ext} | T], L) ->
    Score0 = arena_cluster_lib:cluster_role_score({Rid, SrvId}),
    {FaceUpdateTime, FaceFile} = list_util:keyfind(?arena_cluster_f_ext_face, Ext, {0, <<>>}),
    Data = {Idx, Rid, SrvId, Name0, Lev0, Sex, Face0, Look0, Power0, Score0, FaceUpdateTime, FaceFile},
    to_list_cli(T, [Data | L]).

%% @doc 获取挑战玩家信息
-spec get_target_info(#role{}, role_id()) -> {ok, tuple()} | {false, binary()}.
get_target_info(#role{m_arena_cluster = #m_arena_cluster{ref_list = RefList}}, TarRoleId) ->
    case lists:keyfind(TarRoleId, #arena_cluster_f.id, RefList) of
        #arena_cluster_f{id = {Rid, SrvId}, name = Name, lev = Lev, face = Face, power = Power, sex = Sex, avatar_id = AvatarId, order_info = OrderInfo, ext = Ext} ->
            Score = arena_cluster_lib:cluster_role_score(TarRoleId),
            CliOrderL = to_order_list(1, OrderInfo, []),
            {FaceUpdateTime, FaceFile} = list_util:keyfind(?arena_cluster_f_ext_face, Ext, {0, <<>>}),
            {ok, {Rid, SrvId, Name, Lev, Face, FaceUpdateTime, FaceFile, Sex, Power, Score, AvatarId, CliOrderL}};
        _ ->
            {false, ?T("目标不在列表中")}
    end.

to_order_list(OrderId, _, L) when OrderId > 3 ->
    L;
to_order_list(OrderId, OrderInfo, L) ->
    case lists:keyfind(OrderId, #arena_cluster_f_order.order, OrderInfo) of
        #arena_cluster_f_order{is_hidden = ?true} ->
            CliOrder = {OrderId, 0, 1, []},
            to_order_list(OrderId + 1, OrderInfo, [CliOrder | L]);
        #arena_cluster_f_order{order = OrderId, power = Power, is_hidden = IsHidden, pos_info = PosInfo} ->
            PList = [{Pos, Id, Bid, Lev, Star, UseSkin, list_util:keyfind(?FIGHT_OBJECT_EXTRA_RESNATE_LEV, ExtraData, 0)} || #arena_cluster_f_pos{pos = Pos, id = Id, bid = Bid, lev = Lev, star = Star, use_skin = UseSkin, extra = ExtraData} <- PosInfo],
            CliOrder = {OrderId, Power, IsHidden, PList},
            to_order_list(OrderId + 1, OrderInfo, [CliOrder | L]);
        _ ->
            CliOrder = {OrderId, 0, 0, []},
            to_order_list(OrderId + 1, OrderInfo, [CliOrder | L])
    end.

%% @doc 推送每天挑战奖励
-spec push_day_reward(#role{}) -> ok.
push_day_reward(#role{m_arena_cluster = #m_arena_cluster{day_combat_num = DayCombatNum, day_reward = Reward}}) ->
    sys_conn:pack_send(25607, {DayCombatNum, Reward}),
    ok.

%% @doc 领取今天挑战奖励
-spec get_day_reward(#role{}, Num::pos_integer()) -> {false, binary()} | {ok, #role{}}.
get_day_reward(Role = #role{m_arena_cluster = MArenaCluster = #m_arena_cluster{day_combat_num = DayCombatNum, day_reward = DayReward}}, Num) when DayCombatNum >= Num ->
    case arena_cluster_data:day_box_reward(Num) of
        Items = [_ | _] ->
            case lists:member(Num, DayReward) of
                true ->
                    {false, ?T("该奖励已领取")};
                false ->
                    GL = format:val_to_gain(Items, arena_cluster_day_reward),
                    case role_gain:do_notice(Role, GL) of
                        {false, #gain{msg = Msg}} ->
                            {false, Msg};
                        {ok, Role1} ->
                            NRole = Role1#role{m_arena_cluster = MArenaCluster#m_arena_cluster{day_reward = [Num | DayReward]}},
                            log:log_gain(GL, Role, NRole, ?LS("跨服竞技场"), util:fbin("每日挑战次数奖励num:~w", [Num])),
                            push_day_reward(NRole),
                            push_red_point(NRole),
                            {ok, NRole}
                    end
            end;
        _ ->
            {false, ?T("该宝箱不存在哟")}
    end;
get_day_reward(_Role, _Num) ->
    {false, ?T("挑战次数未达标")}.

%% @doc 推送是否开启信息
-spec push_open(#role{}) -> ok.
push_open(_Role) ->
    IsOpen = arena_cluster_mgr:is_opening(),
    Status = util:if_true(IsOpen, ?true, ?false),
    sys_conn:pack_send(25610, {Status}),
    ok.

%% @doc 挑战指定玩家
-spec combat(#role{}, role_id(), boolean()) -> {ok, #role{}} | {false, binary()}.
combat(Role = #role{id = RoleId, m_arena_cluster = #m_arena_cluster{ref_list = RefList}}, TarRoleId, IsAuto) ->
    LossCfg = arena_cluster_data:get_const(arena_ticketcost),
    Loss = format:val_to_loss(LossCfg, arena),
    case role_gain:do(Role, Loss, #gain_loss_opts{need_notify_fail_item = true}) of
        {false, #loss{msg = Msg}} ->
            {false, Msg};
        {ok, NRole, _} ->
            case lists:keyfind(TarRoleId, #arena_cluster_f.id, RefList) of
                ArenaClusterF = #arena_cluster_f{id = TarRoleId, order_info = OrderInfo} ->
                    case check_can_combat([lev, world_lev, is_open, check_def, check_atk], NRole, #{def_id => TarRoleId, order_info => OrderInfo}) of
                        {false, Msg} ->
                            {false, Msg};
                        ok ->
                            case arena_cluster_mgr:lock_target(TarRoleId, RoleId) of
                                true ->
                                    log:log_gain(Loss, Role, NRole, ?LS("跨服竞技场"), util:fbin("挑战玩家 ~w", [TarRoleId])),
                                    NewRole = var:set_var(NRole, acc, ?var_arena_cluster_is_auto, IsAuto),
                                    do_combat(NewRole, 1, ArenaClusterF, IsAuto);
                                false ->
                                    {false, ?T("当前玩家正在被挑战，请稍后尝试")};
                                _ERR ->
                                    {false, ?T("跨服暂未开启，请稍后重试")}
                            end;
                        _ ->
                            {false, ?T("暂时无法挑战")}
                    end;
                _ ->
                    {false, ?T("目标不在列表中")}
            end
    end.

check_can_combat([lev|Other], Role = #role{lev = Lev}, Cache) ->
    OpenLev = arena_cluster_data:get_const(lev_limt),
    case Lev < OpenLev of
        true ->
            {false, ?T("等级不足")};
        _ ->
            check_can_combat(Other, Role, Cache)
    end;
check_can_combat([world_lev|Other], Role, Cache) ->
    WorldLev = world_lev:get_world_lev(),
    OpenLev = arena_cluster_data:get_const(world_lev_open),
    case WorldLev < OpenLev of
        true ->
            {false, ?T("世界等级不足")};
        _ ->
            check_can_combat(Other, Role, Cache)
    end;
check_can_combat([is_open|Other], Role, Cache) ->
    IsOpen = arena_cluster_mgr:is_opening(),
    case IsOpen  of
        false ->
            {false, ?T("当前不在挑战期")};
        _ ->
            check_can_combat(Other, Role, Cache)
    end;
check_can_combat([check_def|Other], Role, Cache = #{def_id := TarRoleId, order_info := OrderInfo}) ->
    case TarRoleId == {0, <<>>} of
        true ->
            {false, ?T("当前无法挑战，请尝试刷新")};
        _ ->
            TarEmptyNum = def_empty_num(OrderInfo, 3),
            case OrderInfo == [] orelse TarEmptyNum >= 2 of
                true ->
                    ?ERR("~w的阵容少于两个", [TarRoleId]),
                    {false, ?T("该对手无法被挑战，请挑战其他对手")};
                _ ->
                    check_can_combat(Other, Role, Cache)
            end
    end;
check_can_combat([check_atk|Other], Role, Cache) ->
    {_, _, PushFormations} = get_formation_sys(Role, ?arena_cluster_formation_type_atk),
    EmptyNum = atk_empty_num(PushFormations, 3),
    case PushFormations == [] orelse EmptyNum >= 2 of
        true ->
            ?ERR("~ts的阵容少于两个", [Role#role.name]),
            {false, ?T("请布阵两个队伍以上")};
        _ ->
            check_can_combat(Other, Role, Cache)
    end;
check_can_combat([], _Role, _Cache) ->
    ok.

def_empty_num([], Num) ->
    Num;
def_empty_num([#arena_cluster_f_order{pos_info = PosInfo} | Other], Num) ->
    case PosInfo of
        [] -> def_empty_num(Other, Num);
        _ -> def_empty_num(Other, Num - 1)
    end.

atk_empty_num([], Num) ->
    Num;
atk_empty_num([{_, _, PosInfo, _, _} | Other], Num) ->
    case PosInfo of
        [] -> atk_empty_num(Other, Num);
        _ -> atk_empty_num(Other, Num - 1)
    end.

do_combat(RoleT = #role{combat_type_list = CombatTypeList, m_arena_cluster = #m_arena_cluster{season_combat_num = SeasonCombatNum}}, Round, ArenaClusterF = #arena_cluster_f{id = TarRoleId, name = TarName}, IsAuto) ->
    CombatType = ?COMBAT_TYPE_ARENA_CLUSTER,
    Role = util:if_true(Round == 1, RoleT, RoleT#role{combat_pid = 0, combat_type_list = lists:keydelete(CombatType, 1, CombatTypeList)}),
    {BFormationType, DefendList, SpriteLev, Sprites} = gen_def_fight_objects(Role, ArenaClusterF, Round),
    {AFormationType, AtkGroup} = gen_fight_object(Role, Round),
    {Result1, Result2, Result3} = util:get(arena_cluster_combat_result, {0, 0, 0}),
    put('is_multiple_combat', ?true),


    {MySpriteLev, MySprites} = sprite_tree:get_sprite_lev(Role, ?FORMATION_SYS_TYPE_ARENA_CLUSTER_ATK, Round),
    put(arena_cluster_sprite, [{2, MySpriteLev}, {3, MySprites}, {4, SpriteLev}, {5, Sprites}]),

    case check_combat_fight_status(AtkGroup, DefendList) of
        {next, CombatResult} ->
            {OldWinCount, OldLose} = util:get(arena_cluster_win_count, {0, 0}),
            {WinCount, Lose} = case CombatResult == ?COMBAT_RESULT_WIN of
                                   true ->
                                       put(arena_cluster_win_count, {OldWinCount + 1, OldLose}),
                                       {OldWinCount + 1, OldLose};
                                   _ ->
                                       put(arena_cluster_win_count, {OldWinCount, OldLose + 1}),
                                       {OldWinCount, OldLose + 1}
                               end,

            if
                Round == 1 -> put(arena_cluster_combat_result, {CombatResult, Result2, Result3});
                Round == 2 -> put(arena_cluster_combat_result, {Result1, CombatResult, Result3});
                true -> put(arena_cluster_combat_result, {Result1, Result2, CombatResult})
            end,

            OldRoundLog = util:get(arena_cluster_round_log, []),
            RoundLog = to_round_log2(Role, CombatResult, Round, Round, TarRoleId, AFormationType, BFormationType, AtkGroup, DefendList),
            put(arena_cluster_round_log, [{Round, RoundLog} | OldRoundLog]),

            if
                WinCount >= 2 orelse Lose >= 2 ->
                    do_combat_over(Role, ArenaClusterF);
                true ->
                    do_next_combat(Role, {Round + 1, ArenaClusterF, IsAuto})
            end;
        _ ->
            {ok, CRole0} = role_convert:do(combat_role, Role),
            Num = arena_cluster_data:get_const(arena_skip_count),
            CRole = CRole0#combat_role{conn_pid = 0, group = ?COMBAT_GROUP_A, is_auto = true, is_offline = true, auto_watch_model = ?COMBAT_AUTO_WATCH_MODEL_IN_UI, watching = ?false},
            IsRobot = util:if_true(IsAuto =:= ?true andalso SeasonCombatNum >= Num, 1, 0),
            Args = #{
                on_role_combat_end => {?MODULE, combat_over, [{Round, ArenaClusterF, AFormationType, BFormationType, IsAuto}]}
                ,ext_args => [{cli_ext_args, [Round, Result1, Result2, Result3]}, {is_show_panel, false}]
                ,formation => [{?COMBAT_GROUP_A, AFormationType, 0}, {?COMBAT_GROUP_B, BFormationType, 0}]
                ,target_role_name => TarName, combat_role => CRole, is_robot => IsRobot
            },
            AtkGroup1 = combat_attr:calc(AtkGroup, CombatType, Role),
            DefendList1 = combat_attr:calc(DefendList, CombatType, ArenaClusterF),
            case combat_lib:start_combat(Role, CombatType, AtkGroup1, [DefendList1], Args) of
                {ok, _CombatPid} ->
                    ?DEBUG("do_combat==~ts====~w ~w", [Role#role.name, Round, CombatType]),
                    {ok, Role};
                {false, Err} ->
                    case Round == 1 of
                        true ->
                            arena_cluster_mgr:unlock_target(TarRoleId),
                            erase('is_multiple_combat'),
                            {false, Err};
                        _ ->
                            ?ERR("~ts在跨服竞技场第~w场战斗中进入战斗失败~w", [Role#role.name, Round, Err]),
                            do_combat_over(Role, ArenaClusterF)
                    end
            end
    end.

check_combat_fight_status(AtkList, DefList) ->
    AtkNull = check_fight_objects_null(AtkList),
    DefNull = check_fight_objects_null(DefList),
    if
        AtkNull andalso DefNull -> {next, ?COMBAT_RESULT_DRAW};
        AtkNull andalso not DefNull -> {next, ?COMBAT_RESULT_LOSE};
        DefNull andalso not AtkNull -> {next, ?COMBAT_RESULT_WIN};
        true -> fight
    end.

%% 检查战斗阵容是否为空
check_fight_objects_null([]) -> true;
check_fight_objects_null([#fight_object{object_type = ?FIGHT_TYPE_HALLOWS}]) -> true;
check_fight_objects_null([#fight_object{object_type = ?FIGHT_TYPE_SPRITE}]) -> true;
check_fight_objects_null([#fight_object{object_type = ?FIGHT_TYPE_HALLOWS}, #fight_object{object_type = ?FIGHT_TYPE_SPRITE}]) -> true;
check_fight_objects_null([#fight_object{object_type = ?FIGHT_TYPE_SPRITE}, #fight_object{object_type = ?FIGHT_TYPE_HALLOWS}]) -> true;
check_fight_objects_null(_) -> false.

do_combat2(Role) ->
    case erase(arena_cluster_do_combat_arge) of
        {Round, ArenaClusterF, IsAuto} ->
            case do_combat(Role, Round, ArenaClusterF, IsAuto) of
                {ok, NRole} ->
                    {ok, NRole};
                {ok, NRole, _} ->
                    {ok, NRole};
                _ERR ->
                    ?ERR("[~ts]进战斗失败~w", [Role#role.name, _ERR]),
                    ok
            end;
        _Err ->
            ?ERR("~ts跨服竞技场进下一场战斗失败~w", [Role#role.name, _Err]),
            ok
    end.
%% 进入下一场战斗
do_next_combat(Role = #role{pid = Pid, ui_combat_type = UiCombatType}, Arg = {Round, ArenaClusterF, IsAuto}) ->
    case UiCombatType == ?COMBAT_TYPE_ARENA_CLUSTER of
        true ->
            put(arena_cluster_do_combat_arge, Arg),
            sys_conn:pack_send(25216, {?COMBAT_TYPE_ARENA_CLUSTER, ?true}),
            role:apply(async, Pid, {arena_cluster, do_combat2, []}),
            {ok, Role};
        _ ->
            do_combat(Role, Round, ArenaClusterF, IsAuto)
    end.

combat_over(Role = #role{}, CombatResult = #combat_result{hurt_statistics = HurtStatistics, result = ResultT}, _Combat, {Round, ArenaClusterF = #arena_cluster_f{id = TarId}, FormationType, BFormationType, IsAuto}) ->
    put(arena_cluster_hurt_statistics, [{Round, HurtStatistics} | util:get(arena_cluster_hurt_statistics, [])]),

    {OldWinCount, OldLose} = util:get(arena_cluster_win_count, {0, 0}),
    {Result1, Result2, Result3} = util:get(arena_cluster_combat_result, {0, 0, 0}),
    {WinCount, Lose} = case ResultT == ?COMBAT_RESULT_WIN of
        true ->
            put(arena_cluster_win_count, {OldWinCount + 1, OldLose}),
            {OldWinCount + 1, OldLose};
        _ ->
            put(arena_cluster_win_count, {OldWinCount, OldLose + 1}),
            {OldWinCount, OldLose + 1}
    end,
    if
        Round == 1 -> put(arena_cluster_combat_result, {ResultT, Result2, Result3});
        Round == 2 -> put(arena_cluster_combat_result, {Result1, ResultT, Result3});
        true -> put(arena_cluster_combat_result, {Result1, Result2, ResultT})
    end,

    OldRoundLog = util:get(arena_cluster_round_log, []),
    RoundLog = to_round_log(Role, CombatResult, Round, Round, TarId, FormationType, BFormationType, HurtStatistics),
    put(arena_cluster_round_log, [{Round, RoundLog} | OldRoundLog]),

    if
        WinCount >= 2 orelse Lose >= 2 ->
            do_combat_over(Role, ArenaClusterF);
        true ->
            do_next_combat(Role, {Round + 1, ArenaClusterF, IsAuto})
    end.
do_combat_over(Role = #role{id = RoleId, power = Power}, AF = #arena_cluster_f{id = TarRoleId, name = TarName, lev = TarLev, face = TarFace, power = TarPower, ext = Ext}) ->
    AllHurtStatistics = util:get(arena_cluster_hurt_statistics, []),
    Day = date:day_of_the_week(),
    IsOpenDay = lists:member(Day, arena_cluster_data:get_const(season_time)),

    log:save(join, {Role, ?LS("功能玩法"), ?LS("跨服竞技场")}),
    arena_cluster_mgr:unlock_target(TarRoleId),
    sys_conn:pack_send(25216, {?COMBAT_TYPE_ARENA_CLUSTER, ?false}),
    erase('is_multiple_combat'),
    case erase(arena_cluster_win_count) of
        {WinCount, LoseCount} when WinCount > LoseCount ->
            NowScore = arena_cluster_lib:cluster_role_score(RoleId),
            TarScore = arena_cluster_lib:cluster_role_score(TarRoleId),
            GetScore = calc_get_score(win, NowScore, TarScore),
            LoseScore = calc_get_score(lose, NowScore, TarScore),
            NewScore = NowScore + GetScore,
            NewTarScore = max(TarScore + LoseScore, arena_cluster_data:get_const(min_score)),
            {ok, AR} = role_convert:do(arena_cluster_role, Role),
            NewAR = AR#arena_cluster_role{score = NewScore},
            arena_cluster_mgr:update_role(NewAR, GetScore),
            arena_cluster_mgr:update_role(TarRoleId, LoseScore),
            NewTurnCardList = [{Pos, ?turn_card_status_none, [], []} || Pos <- lists:seq(1, ?arena_cluster_turn_card)],
            NewTurnCard = [{?COMBAT_RESULT_WIN, NewScore, NewTurnCardList}],
            {TarFaceUpdateTime, TarFaceFile} = list_util:keyfind(?arena_cluster_f_ext_face, Ext, {0, <<>>}),
            sys_conn:pack_send(25611, {?COMBAT_RESULT_WIN, NewScore, GetScore, TarName, TarLev, TarFace, TarFaceUpdateTime, TarFaceFile, NewTarScore, LoseScore, AllHurtStatistics}),
            %% 自动翻牌
            Role1 = #role{m_arena_cluster = MArenaCluster = #m_arena_cluster{season_combat_num = SeasonCombatNum, day_combat_num = DayCombatNum, acc_combat_num = AccCombatNum, ref_list = RL}} = auto_turn_card(Role),
            ExcludeIds = [RoleIdT || #arena_cluster_f{id = RoleIdT} <- RL],
            NewRefList = cluster_match(Role1, ExcludeIds),
            NewDayCombatNum = util:if_true(IsOpenDay, DayCombatNum + 1, DayCombatNum),
            NRole = Role1#role{m_arena_cluster = MArenaCluster#m_arena_cluster{turn_card_reward = NewTurnCard, ref_list = NewRefList, season_combat_num = SeasonCombatNum + 1, day_combat_num = NewDayCombatNum, acc_combat_num = AccCombatNum + 1}},

            ReplayList = util:get(arena_cluster_round_log, []),
            CombatLog = #arena_cluster_log{def_id = TarId = {_, TarSrvId}} = to_combat_log(Role, AF, ReplayList, ?COMBAT_TYPE_ARENA_CLUSTER, ?COMBAT_RESULT_WIN, WinCount, LoseCount, NewScore, NewTarScore),
            arena_cluster_mgr:save_log({RoleId, Power, TarPower, CombatLog}),
            case TarSrvId of
                <<>> ->  %% 机器人不加日志
                    skip;
                _ ->
                    cluster_lib:cast(TarSrvId, var, acc_role_var, [TarRoleId, other, ?var_role_var_arena_cluster_def_lose, 0]),
                    cluster_lib:cast(TarSrvId, arena_cluster_mgr, save_log, [{TarId, CombatLog}])
            end,

            erase(arena_cluster_hurt_statistics),
            erase(arena_cluster_round_log),
            erase(arena_cluster_combat_result),
            Num = arena_cluster_data:get_const(arena_skip_count),
            NewRole = case SeasonCombatNum + 1 =:= Num of    %% 赛季挑战次数达到十次，自动勾选跳过战斗
                          true ->
                              var:set_var(NRole, acc, ?var_arena_cluster_is_auto, ?true);
                          _ ->
                              NRole
                      end,
    
            TriggerRole = role_trigger:fire([#evt_arena_cluster_win{}], NewRole),
            push(TriggerRole),
            push_list(TriggerRole, 0),
            push_day_reward(TriggerRole),
            push_red_point(TriggerRole),
            {ok, TriggerRole};
        {WinCount, LoseCount} ->
            NowScore = arena_cluster_lib:cluster_role_score(RoleId),
            TarScore = arena_cluster_lib:cluster_role_score(TarRoleId),
            NewTurnCardList = [{Pos, ?turn_card_status_none, [], []} || Pos <- lists:seq(1, ?arena_cluster_turn_card)],
            NewTurnCard = [{?COMBAT_RESULT_LOSE, NowScore, NewTurnCardList}],
            Role1 = #role{m_arena_cluster = MArenaCluster = #m_arena_cluster{season_combat_num = SeasonCombatNum, day_combat_num = DayCombatNum, acc_combat_num = AccCombatNum}} = auto_turn_card(Role),
            NewDayCombatNum = util:if_true(IsOpenDay, DayCombatNum + 1, DayCombatNum),
            NRole = Role1#role{m_arena_cluster = MArenaCluster#m_arena_cluster{turn_card_reward = NewTurnCard, season_combat_num = SeasonCombatNum + 1, day_combat_num = NewDayCombatNum, acc_combat_num = AccCombatNum + 1}},
            {TarFaceUpdateTime, TarFaceFile} = list_util:keyfind(?arena_cluster_f_ext_face, Ext, {0, <<>>}),
            sys_conn:pack_send(25611, {?COMBAT_RESULT_LOSE, NowScore, 0, TarName, TarLev, TarFace, TarFaceUpdateTime, TarFaceFile, TarScore, 0, AllHurtStatistics}),

            {ok, AR} = role_convert:do(arena_cluster_role, Role),
            NewAR = AR#arena_cluster_role{score = NowScore},
            arena_cluster_mgr:update_role(NewAR, 0),

            ReplayList = util:get(arena_cluster_round_log, []),
            CombatLog = #arena_cluster_log{def_id = TarId = {_, TarSrvId}} = to_combat_log(Role, AF, ReplayList, ?COMBAT_TYPE_ARENA_CLUSTER, ?COMBAT_RESULT_LOSE, WinCount, LoseCount, NowScore, TarScore),
            arena_cluster_mgr:save_log({RoleId, Power, TarPower, CombatLog}),
            case TarSrvId of
                <<>> ->  %% 机器人不加日志
                    skip;
                _ ->
                    cluster_lib:cast(TarSrvId, var, acc_role_var, [TarRoleId, other, ?var_role_var_arena_cluster_def_lose, 0]),
                    cluster_lib:cast(TarSrvId, arena_cluster_mgr, save_log, [{TarId, CombatLog}])
            end,

            erase(arena_cluster_hurt_statistics),
            erase(arena_cluster_round_log),
            erase(arena_cluster_combat_result),
            Num = arena_cluster_data:get_const(arena_skip_count),
            NewRole = case SeasonCombatNum + 1 =:= Num of    %% 赛季挑战次数达到十次，自动勾选跳过战斗
                          true ->
                              var:set_var(NRole, acc, ?var_arena_cluster_is_auto, ?true);
                          _ ->
                              NRole
                      end,

            push(NewRole),
            push_day_reward(NewRole),
            push_red_point(NewRole),
            {ok, NewRole};
        _ERR ->
            ?ERR("[~ts]进入错误的跨服竞技场战斗结算 ~w", [Role#role.name, _ERR]),
            {ok, Role}
    end.

%% 请求当前翻牌数据
-spec push_turn_card(#role{}) -> ok.
push_turn_card(#role{m_arena_cluster = #m_arena_cluster{turn_card_reward = TurnCardReward}}) ->
    case TurnCardReward of
        [{_CombatResult, _NewScore, TurnCardL} | _] ->
            sys_conn:pack_send(25612, {TurnCardL}),
            ok;
        _ ->
            sys_conn:pack_send(25612, {[]}),
            skip
    end.

%% 自动翻牌
-spec auto_turn_card(#role{}) -> {ok, #role{}}.
auto_turn_card(Role = #role{m_arena_cluster = MArenaCluster = #m_arena_cluster{turn_card_reward = TurnCardReward}}) ->
    case TurnCardReward of
        [{CombatResult, NewScore, TurnCardL} | _] ->
            case [1 || {_, Status, _, _} <- TurnCardL, Status == ?turn_card_status_none] of
                [_ | _] -> %% 满足自动翻牌的条件
                    {RandGroup1, _RandGroup2, _RandGroup3} = arena_cluster_data:get_turn_reward({NewScore, CombatResult}),
                    {Group1, _} = util:rand_list(RandGroup1, 2),
                    {Reward1, _, _} = util:rand_list(arena_cluster_data:turn_reward_list(Group1), 3),
                    Gain = format:val_to_gain(Reward1, arena_cluster_turn_card),
                    case role_gain:do(Role, Gain) of
                        {ok, Role1} ->
                            Role2 = Role1#role{m_arena_cluster = MArenaCluster#m_arena_cluster{turn_card_reward = []}},
                            log:log_gain(Gain, Role, Role2, ?LS("跨服竞技场"), ?T("跨服竞技场自动翻牌")),
                            Role2;
                        _ ->
                            ?ERR("~ts自动翻牌失败了", [Role#role.name]),
                            Role#role{m_arena_cluster = MArenaCluster#m_arena_cluster{turn_card_reward = []}}
                    end;
                _ -> %% 第二次翻牌就不自动翻了
                    Role#role{m_arena_cluster = MArenaCluster#m_arena_cluster{turn_card_reward = []}}
            end;
        _ ->
            Role
    end.

%% 翻牌
-spec turn_card(#role{}, pos_integer()) -> {false, bitstring()} | {ok, #role{}}.
turn_card(Role = #role{m_arena_cluster = MArenaCluster = #m_arena_cluster{turn_card_reward = TurnCardReward}}, Pos) ->
    case TurnCardReward of
        [{CombatResult, NewScore, TurnCardL} | _] ->
            case [1 || {_, Status, _, _} <- TurnCardL, Status == ?turn_card_status_none] of
                [_ | _] -> %% 代表第一次翻牌，免费并初始化所有的牌
                    {RandGroup1, RandGroup2, RandGroup3} = arena_cluster_data:get_turn_reward({NewScore, CombatResult}),
                    {Group1, _} = util:rand_list(RandGroup1, 2),
                    {Group2, _} = util:rand_list(RandGroup2, 2),
                    {Group3, _} = util:rand_list(RandGroup3, 2),
                    {Reward1, Val1, _} = util:rand_list(arena_cluster_data:turn_reward_list(Group1), 3),
                    {Reward2, Val2, _} = util:rand_list(arena_cluster_data:turn_reward_list(Group2), 3),
                    {Reward3, Val3, _} = util:rand_list(arena_cluster_data:turn_reward_list(Group3), 3),
                    Gain = format:val_to_gain(Reward1, arena_cluster_turn_card),
                    case role_gain:do_notice(Role, Gain, #gain_loss_opts{type = ?gain_notice_text}) of
                        {false, #gain{msg = Msg}} ->
                            {false, Msg};
                        {ok, Role1} ->
                            {Pos1, Pos2, Pos3} = if
                                    Pos == 1 -> {1, 2, 3};
                                    Pos == 2 -> {2, 3, 1};
                                    true -> {3, 1, 2}
                                end,
                            TurnCard1 = {Pos1, ?turn_card_status_reward, Reward1, Val1},
                            TurnCard2 = {Pos2, ?turn_card_status_open, Reward2, Val2},
                            TurnCard3 = {Pos3, ?turn_card_status_open, Reward3, Val3},
                            NewTurnCardL = [TurnCard1, TurnCard2, TurnCard3],
                            sys_conn:pack_send(25612, {NewTurnCardL}),
                            NewTurnCardReward = [{CombatResult, NewScore, NewTurnCardL}],
                            Role2 = Role1#role{m_arena_cluster = MArenaCluster#m_arena_cluster{turn_card_reward = NewTurnCardReward}},
                            log:log_gain(Gain, Role, Role2, ?LS("跨服竞技场"), util:fbin("挑战翻牌:~w", [Pos])),
                            {ok, Role2}
                    end;
                _ -> %% 第二次翻牌开始收费
                    case lists:keyfind(Pos, 1, TurnCardL) of
                        {_, ?turn_card_status_reward, _, _} ->
                            {false, ?T("已经翻开了")};
                        {_, ?turn_card_status_open, Reward, Val} ->
                            Gain = format:val_to_gain(Reward, arena_cluster_turn_card),
                            Loss = format:val_to_loss(Val, arena_cluster_turn_card),
                            GL = Gain ++ Loss,
                            case role_gain:do_notice(Role, GL, #gain_loss_opts{type = ?gain_notice_text}) of
                                {false, #gain{msg = Msg}} ->
                                    {false, Msg};
                                {false, #loss{msg = Msg}} ->
                                    {false, Msg};
                                {ok, Role1} ->
                                    NewTurnCardL = lists:keystore(Pos, 1, TurnCardL, {Pos, ?turn_card_status_reward, Reward, Val}),
                                    sys_conn:pack_send(25612, {NewTurnCardL}),
                                    NewTurnCardReward = [{CombatResult, NewScore, NewTurnCardL}],
                                    Role2 = Role1#role{m_arena_cluster = MArenaCluster#m_arena_cluster{turn_card_reward = NewTurnCardReward}},
                                    log:log_gain(GL, Role, Role2, ?LS("跨服竞技场"), util:fbin("挑战翻牌:~w", [Pos])),
                                    {ok, Role2}
                            end;
                        _ ->
                            {false, ?T("翻的牌不存在")}
                    end
            end;
        _ ->
            {false, ?T("没有可以翻的牌")}
    end.

%% @doc 计算获得积分
calc_get_score(win, Score, BScore) ->
    round(math:pow(max(0, 1000 + BScore - Score) / 100, 1.2) + 6);
calc_get_score(lose, Score, BScore) ->
    -round(math:pow(max(0, 1000 + BScore - Score) / 100, 1.2) + 1).

%% @doc 设置最佳排名
-spec set_best_rank(#role{}, Rank :: integer()) -> {ok, #role{}}.
set_best_rank(Role, Rank) when Rank =< 0 ->
    {ok, Role};
set_best_rank(Role = #role{m_arena_cluster = MArenaCluster = #m_arena_cluster{best_rank = BestRank}}, Rank) ->
    NRole = case BestRank =:= 0 orelse Rank < BestRank of
            true ->
                Role#role{m_arena_cluster = MArenaCluster#m_arena_cluster{best_rank = Rank}};
            _ ->
                Role
        end,
    push(NRole),
    {ok, NRole}.

%% @doc 转换战斗数据
-spec gen_fight_object(#role{}, pos_integer()) -> {false, binary()} | {pos_integer(), list()}.
gen_fight_object(Role, Round) ->
    {ok, _, PushFormations} = arena_cluster:get_formation_sys(Role, ?arena_cluster_formation_type_atk),
    case lists:keyfind(Round, 1, PushFormations) of
        {Round, FormationId, PosInfo, HallowsId, _} ->
            FightPos = formation_lib:gen_fight_pos(PosInfo, FormationId),
            AttackList0 = combat_lib:gen_fight_objects(Role, FightPos),
            AttackList = sprite_tree:gen_fight_object_type(Role, ?FORMATION_SYS_TYPE_ARENA_CLUSTER_ATK, Round) ++ hallows_lib:gen_fight_object(Role, HallowsId) ++ AttackList0,
            {FormationId, AttackList};
        _ ->
            {1, []}
    end.

gen_def_fight_objects(Role, #arena_cluster_f{id = TarRoleId, order_info = OrderInfo}, Round) ->
    case lists:keyfind(Round, #arena_cluster_f_order.order, OrderInfo) of
        AFO = #arena_cluster_f_order{formation_type = FormationType, pos_info = PosInfo, hallows_id = HId, hallows_lev = HLev, hallows_skill_lev = HSkillLev, hallows_look_id = HLookId,
             hallows_lucky = HLucky, hallows_seal = HSeal, hallows_all_look_ids = HAllLookIds, extra = Extra} ->
            case role_robot:get_role(TarRoleId) of
                {ok, Robot = #role_robot{}} ->
                    {SpriteLev, Sprites} = sprite_tree:get_sprite_lev(Robot, ?FORMATION_SYS_TYPE_ARENA_CLUSTER_DEF, Round),
                    {FormationType, sprite_tree:gen_fight_object_type(Robot, ?FORMATION_SYS_TYPE_ARENA_CLUSTER_DEF, Round) ++ hallows_lib:gen_fight_object(Robot, HId) ++ [gen_def_fight_object_(P, AFO, Robot, Role) || P <- PosInfo], SpriteLev, Sprites};
                _ -> %% 在三局中忽然有一局找不到角色数据时，用缓存的数据生成来打
                    HallowRefine = list_util:keyfind(?arena_cluster_f_order_hallow_refine, Extra, 0),
                    {FormationType, hallows_lib:gen_def_fight_object(HId, HLev, HSkillLev, HLookId, HAllLookIds, HLucky, HSeal, HallowRefine) ++ [gen_def_fight_object_(P, AFO, TarRoleId, Role) || P <- PosInfo], 0, []}
            end;
        _ ->
            {1, [], 0, []}
    end.
gen_def_fight_object_(#arena_cluster_f_pos{pos = Pos, id = PId, bid = Bid, lev = Lev, star = Star, break_lev = BreakLev, power = Power, set_skill = SetSkill, attr = AllAttr}, #arena_cluster_f_order{formation_type = FormationType}, Robot = #role_robot{id = RoleId, partners = Partners, name = Name}, Role) ->
    #formation_data{pos = FightPos} = formation_data:get_formation(FormationType),
    Pos1 = list_util:keyfind(Pos, FightPos),
    P = case lists:keyfind(PId, #partner.id, Partners) of
            P0 = #partner{} -> P0;
            _ ->
                ?INFO("玩家[~ts]伙伴已不存在:~w", [Name, Bid]),
                BaseData = #partner_base_data{} = partner_data:get_base(Bid),
                P0 = partner:init_partner(Role, BaseData, PId, Lev, Star),
                P1 = partner_lib:calc_attr(Role, P0#partner{break_lev = BreakLev}),
                P1#partner{all_attr = AllAttr, power = Power, set_skills = SetSkill}
        end,
    FO1 = partner_lib:gen_fight_object(Robot, 0, P, combat_lib:is_leader(Pos), RoleId, ?true),
    FO1#fight_object{pos = Pos1};
gen_def_fight_object_(#arena_cluster_f_pos{pos = Pos, id = PId, bid = Bid, lev = Lev, star = Star, break_lev = BreakLev, power = Power, set_skill = SetSkill, attr = AllAttr, use_skin = UseSkin}, #arena_cluster_f_order{formation_type = FormationType}, RoleId, Role) ->
    #formation_data{pos = FightPos} = formation_data:get_formation(FormationType),
    Pos1 = list_util:keyfind(Pos, FightPos),
    BaseData = #partner_base_data{} = partner_data:get_base(Bid),
    P0 = partner:init_partner(Role, BaseData, PId, Lev, Star),
    P1 = partner_lib:calc_attr(Role, P0#partner{break_lev = BreakLev}),
    P = P1#partner{all_attr = AllAttr, power = Power, set_skills = SetSkill, use_skin = UseSkin},
    FO1 = partner_lib:gen_fight_object(RoleId, 0, P, combat_lib:is_leader(Pos), RoleId, ?true),
    FO1#fight_object{pos = Pos1}.

%% @doc 刷新列表处理
-spec refresh_list(#role{}) -> {ok, #role{}} | {false, binary()}.
refresh_list(Role = #role{m_arena_cluster = MArenaCluster = #m_arena_cluster{ref_time = RefTime, ref_list = RL}}) ->
    Now = date:unixtime(),
    case arena_cluster_mgr:is_opening() of
        false ->
            {false, ?T("未到达开启时间"), RefTime};
        _ ->
            case Now >= RefTime of
                false ->
                    {false, ?T("刷新冷却中，请稍等"), RefTime};
                true ->
                    ExcludeIds = [RoleIdT || #arena_cluster_f{id = RoleIdT} <- RL],
                    RefList = cluster_match(Role, ExcludeIds),
                    NewRefTime = Now + arena_cluster_data:get_const(ref_time),
                    NRole = Role#role{m_arena_cluster = MArenaCluster#m_arena_cluster{ref_list = RefList, ref_time = NewRefTime}},
                    push(NRole),
                    push_list(NRole, 0),
                    {ok, NRole, NewRefTime}
            end
    end.

%% 调用跨服接口匹配信息
cluster_match(Role = #role{m_arena_cluster = #m_arena_cluster{ref_list = RefList}}, ExcludeIds) ->
    case check_open(Role) of
        true ->
            IsFirst = util:if_true(RefList == [], true, false),
            case arena_cluster_mgr:send_call(?MODULE, match, [Role#role.id, Role#role.max_power, IsFirst, ExcludeIds]) of
                {false, Msg} ->
                    ?ERR("[~ts]跨服竞技场匹配出错[~ts]", [Role#role.name, Msg]),
                    [];
                L = [_ | _] ->
                    %% 只返回匹配信息，然后在角色进程进行数据生成
                    Fun = fun({Idx, RefId, R = #arena_cluster_role{}}, Acc) ->
                        AF = gen_arena_f(Role, Idx, RefId, R),
                        [AF | Acc];
                        ({Idx, RefId, _}, Acc) ->
                            AF = gen_robot(Role, Idx, RefId),
                            [AF | Acc]
                          end,
                    L1 = lists:foldl(Fun, [], L),
                    L2 = util:keys_sort([{asc, #arena_cluster_f.power}], L1),
                    NewL = list_util:set_idx(L2, #arena_cluster_f.idx),
                    NewL;
                _ERR ->
                    ?ERR("[~ts]跨服竞技场匹配出错[~w]", [Role#role.name, _ERR]),
                    []
            end;
        _ ->
            rand_look()
    end.

%% @doc 伙伴刷新处理
-spec match(role_id(), pos_integer(), pos_integer(), list()) -> list().
match(RoleId, MaxPower, IsFirst, ExcludeIds) ->
    Score = arena_cluster_lib:role_score(RoleId),
    MyRank = arena_cluster_lib:role_rank(RoleId),
    do_match_(RoleId, MaxPower, ?arena_cluster_match_num, Score, MyRank, IsFirst, ExcludeIds, []).
do_match_(_RoleId, _, 0, _Score, _MyRank, _IsFirst, _ExcludeIds, L) ->
    L;
do_match_(RoleId, MaxPower, Idx, Score, MyRank, IsFirst, ExcludeIds, L) ->
    RefId = util:if_true(IsFirst, Idx + 10, Idx),
    ArenaF =
        case Score >= arena_cluster_data:get_const(protect_score) of
            true when IsFirst =/= true -> %% 大于保护积分 尝试匹配玩家
                match_player_new(RoleId, MaxPower, Idx, Score, MyRank, RefId, ExcludeIds, L);
            false when Idx =:= ?arena_cluster_match_num andalso IsFirst =/= true ->  %% 若低于保护分，则尝试给玩家匹配一个玩家
                match_player_new(RoleId, MaxPower, Idx, Score, MyRank, RefId, ExcludeIds, L);
            _ ->
                {Idx, RefId, 0}
        end,
    do_match_(RoleId, MaxPower, Idx - 1, Score, MyRank, IsFirst, ExcludeIds, [ArenaF | L]).

%% 匹配真实玩家算法2
match_player_new(RoleId, MaxPower, Idx, MyScore, MyRank, RefId, ExcludeIds, L) ->
    ExcludeRoleIds = [RoleId1 || {_, _, #arena_cluster_role{id = RoleId1}} <- L],
    NewExcludeIds = [RoleId | ExcludeRoleIds] ++ ExcludeIds,
    #{score_range := ScoreRange, power_range := PowerRange} = arena_cluster_data:get_ref(RefId),
    MatchPowers = [{round(MinPowerRatio * MaxPower / 1000), round(MaxPowerRatio * MaxPower / 1000)} || {MinPowerRatio, MaxPowerRatio} <- PowerRange],
    Score = MyScore * util:rand(980, 1020) / 1000,
    MatchScores = lists:concat([[{round(MinScoreRatio * Score / 1000), round(MaxScoreRatio * Score / 1000), MinPower, MaxPower2} || {MinPower, MaxPower2} <- lists:sublist(MatchPowers,N)] || {MinScoreRatio, MaxScoreRatio, N} <- ScoreRange]),
    case do_match_by_rank_score(MatchScores, MyRank, NewExcludeIds) of
        {ok, R = #arena_cluster_role{}} ->
            {Idx, RefId, R};
        _ ->
            {Idx, RefId, 0}
    end.
do_match_by_rank_score([], _MyRank, _ExcludeIds) ->
    false;
do_match_by_rank_score([{MinScore, MaxScore, MinPower, MaxPower} | T], MyRank, ExcludeIds) ->
    case do_match_by_rank_score_([{0,1},{0,-1}], util:rand(50,100), MyRank, MinScore, MaxScore, MinPower, MaxPower, ExcludeIds, null) of
        {ok, R} ->
            {ok, R};
        _ ->
            case do_match_by_score([{MinScore, MaxScore, MinPower, MaxPower}], util:rand(50, 80), ExcludeIds) of
                {ok, L1 = [_ | _]} -> %% 根据条件搜索
                    [R | _] = lists:keysort(#arena_cluster_role.power, L1),
                    {ok, R};
                _ ->
                    do_match_by_rank_score(T, MyRank, ExcludeIds)
            end
    end.
do_match_by_rank_score_([], _N, _MyRank, _MinScore, _MaxScore, _MinPower, _MaxPower, _ExcludeIds, null) ->
    false;
do_match_by_rank_score_([], _N, _MyRank, _MinScore, _MaxScore, _MinPower, _MaxPower, _ExcludeIds, R) ->
    {ok, R};
do_match_by_rank_score_(_, 0, _MyRank, _MinScore, _MaxScore, _MinPower, _MaxPower, _ExcludeIds, R) ->
    {ok, R};
do_match_by_rank_score_([{I1,I2} | T], N, MyRank, MinScore, MaxScore, MinPower, MaxPower, ExcludeIds, R) ->
    Next = I1 + I2,
    Rank = MyRank + Next,
    case ets:lookup(arena_cluster_rank, Rank) of
        [#arena_cluster_rank{id = RoleId, score = Score}] when Score >= MinScore andalso Score =< MaxScore ->
            case arena_cluster_lib:get_role(RoleId) of
                {ok, R1 = #arena_cluster_role{name = _Name, max_power = Power}} when Power >= MinPower andalso Power =< MaxPower ->
                    case lists:member(RoleId, ExcludeIds) of
                        true ->
                            do_match_by_rank_score_(T ++ [{Next, I2}], N - 1, MyRank, MinScore, MaxScore, MinPower, MaxPower, ExcludeIds, R);
                        _ ->
                            NewR = compare_arena_role(R, R1),
                            do_match_by_rank_score_(T ++ [{Next, I2}], N - 1, MyRank, MinScore, MaxScore, MinPower, MaxPower, ExcludeIds, NewR)
                    end;
                {ok, _R1} ->
                    do_match_by_rank_score_(T ++ [{Next, I2}], N, MyRank, MinScore, MaxScore, MinPower, MaxPower, ExcludeIds, R);
                _ ->
                    do_match_by_rank_score_(T, N, MyRank, MinScore, MaxScore, MinPower, MaxPower, ExcludeIds, R)
            end;
        [_R1] ->
            do_match_by_rank_score_(T ++ [{Next, I2}], N, MyRank, MinScore, MaxScore, MinPower, MaxPower, ExcludeIds, R);
        _ ->
            do_match_by_rank_score_(T, N, MyRank, MinScore, MaxScore, MinPower, MaxPower, ExcludeIds, R)
    end.
do_match_by_score([], _N, _ExcludeRoleIds) ->
    false;
do_match_by_score([{MinScore, MaxScore, MinPower, MaxPower} | T], N, ExcludeRoleIds) ->
    MS = ets:fun2ms(fun(R = #arena_cluster_role{score = Score, max_power = Power}) when Score >= MinScore andalso Score =< MaxScore andalso Power >= MinPower andalso Power =< MaxPower -> R end),
    case ets:select(arena_cluster_role, MS, N) of
        {L1, _}  -> %% 根据条件搜索
            case [I || I = #arena_cluster_role{id = RoleId} <- L1, not lists:member(RoleId, ExcludeRoleIds)] of
                L2 = [_ | _] -> {ok, L2};
                _ -> do_match_by_score(T, N, ExcludeRoleIds)
            end;
        _ -> do_match_by_score(T, N, ExcludeRoleIds)
    end.
compare_arena_role(null, R) -> R;
compare_arena_role(#arena_cluster_role{power = Power1}, R2 = #arena_cluster_role{power = Power2}) when Power1 > Power2 -> R2;
compare_arena_role(R1, _R2) -> R1.

gen_arena_f(Role, Idx, RefId, #arena_cluster_role{id = TarRoleId, name = Name, lev = Lev, sex = Sex, face = Face, lookid = LookId}) ->
    case role_robot:get_role(TarRoleId) of
        {ok, Robot = #role_robot{partners = PList, m_guild_skill = #m_guild_skill{break_groups = BreakGroups}}} ->
            {_, _, Defense} = get_formation_sys(Robot, ?arena_cluster_formation_type_def),
            EmptyNum = atk_empty_num(Defense, 3),
            case Defense == [] orelse EmptyNum >= 2 of
                true ->
                    ?DEBUG("~ts的阵容少于两队，所以不被匹配到", [Name]),
                    gen_robot(Role, Idx, RefId);
                _ ->
                    Fun = fun({Order, FormationType, PosInfo, HallowsId, IsHiddenT}, Acc) ->
                        case [P || P <- PosInfo, lists:keymember(P#formation_pos.id, #partner.id, PList)] of
                            [] -> %% 即使没有也假装有
                                NewOrder = #arena_cluster_f_order{
                                    order = Order,
                                    formation_type = FormationType,
                                    hallows_id = HallowsId,
                                    hallows_lev = 1,
                                    hallows_skill_lev = 1,
                                    pos_info = [],
                                    power = 0,
                                    is_hidden = IsHiddenT
                                },
                                [NewOrder|Acc];
                            NewPosInfo ->
                                DefenseT = [to_arena_cluster_f_pos(Pos, lists:keyfind(PartnerId, #partner.id, PList)) || #formation_pos{pos = Pos, id = PartnerId} <- NewPosInfo],
                                {HallowsIdT, HallowsLev, HallowsSkillLev, HallowsLookId, HallowsLookIds, HallowsLucky, HallowsSeal} = hallows_lib:get_hallows_info2(Robot, HallowsId),
                                AllPowerT = lists:sum([Power || #arena_cluster_f_pos{power = Power} <- DefenseT]),
                                NewOrder = #arena_cluster_f_order{
                                    order = Order,
                                    formation_type = FormationType,
                                    hallows_id = HallowsIdT,
                                    hallows_lev = HallowsLev,
                                    hallows_skill_lev = HallowsSkillLev,
                                    pos_info = DefenseT,
                                    hallows_look_id = HallowsLookId,
                                    hallows_lucky = HallowsLucky,
                                    hallows_seal = HallowsSeal,
                                    hallows_all_look_ids = HallowsLookIds,
                                    power = AllPowerT,
                                    is_hidden = IsHiddenT
                                },
                                [NewOrder|Acc]
                        end
                          end,
                    OrderList = lists:foldl(Fun, [], Defense),
                    AllPower = lists:sum([PowerT || #arena_cluster_f_order{power = PowerT, is_hidden = IsHidden} <- OrderList, IsHidden == ?false]),
                    {_, FaceFile, FaceUpdateTime} = role_face:face_info(Robot),
                    Ext = util:if_true(FaceUpdateTime > 0, [{?arena_cluster_f_ext_face, {FaceUpdateTime, FaceFile}}], []),
                    NewExt = [{?arena_cluster_f_ext_break_groups, BreakGroups} | Ext],
                    ?DEBUG("成功匹配到玩家:~ts==idx:~w power:~w", [Name, Idx, AllPower]),
                    #arena_cluster_f{id = TarRoleId, name = Name, idx = Idx, lev = Lev, sex = Sex, face = Face, look = LookId, power = AllPower, order_info = OrderList, ext = NewExt}
            end;
        _ ->
            gen_robot(Role, Idx, RefId)
    end.
to_arena_cluster_f_pos(Pos, P = #partner{all_attr = Attr, set_skills = SetSkills, resonate_lev = ResonateLev}) ->
    #arena_cluster_f_pos{
        pos = Pos
        ,id = P#partner.id
        ,bid = P#partner.bid
        ,lev = P#partner.lev
        ,star = P#partner.star
        ,break_lev = P#partner.break_lev
        ,power = P#partner.power
        ,attr = Attr
        ,set_skill = SetSkills
        ,extra = [{?FIGHT_OBJECT_EXTRA_SKIN, P#partner.use_skin}, {?FIGHT_OBJECT_EXTRA_RESNATE_LEV, ResonateLev}]
    }.

gen_robot(Role = #role{lev = RLev, partner_bag = #partner_bag{partner_list = PartnerList}, max_power = MaxPower}, Idx, RefId) ->
    #{robot := RobotIds, robot_power := Powers} = arena_cluster_data:get_ref(RefId),
    {MinRatio, MaxRatio} = util:rand_list(Powers),
    PowerRatio = util:rand(MinRatio, MaxRatio),
    Power = round(MaxPower * PowerRatio / 1000),
    RobotId = util:rand_list(RobotIds),
    Name1 = util:rand_list(random_name_data:arena_list(1)),
    Name2 = util:rand_list(random_name_data:arena_list(2)),
    Name3 = util:rand_list(random_name_data:arena_list(3)),
    Name = <<Name1/binary, Name2/binary, Name3/binary>>,
    Sex = util:rand(0, 1),
    MaxNum = min(5, length(PartnerList)),
    AvgPower = Power div MaxNum,
    RobotList = arena_cluster_data:get_robot(RobotId),
    OrderList = do_gen_robot(RobotList, [], Role, 1, AvgPower, MaxNum),
    LookId = util:rand_list(arena_cluster_data:get_const(robot_body)),
    FaceId = util:rand_list(arena_cluster_data:get_const(robot_headicon)),
    AllPower = lists:sum([PowerT || #arena_cluster_f_order{power = PowerT, is_hidden = IsHidden} <- OrderList, IsHidden == ?false]),
    #arena_cluster_f{id = {Idx, <<>>}, name = Name, idx = Idx, lev = RLev, sex = Sex, face = FaceId, look = LookId, power = AllPower, robot_id = RobotId, order_info = OrderList}.
do_gen_robot([], List, _, _, _, _) ->
    List;
do_gen_robot([RobotId | Other], List, Role, OrderId, AvgPower, MaxNum) ->
    #{partners := Partners, formation := FormationType, hallows := {HallowsId, HallowsStep, HallowsSkill}} = robot:get(Role, RobotId, #{power => AvgPower, max_num => MaxNum}),
    PosInfo = [#arena_cluster_f_pos{pos = PId, id = PId, bid = Bid, lev = PLev, star = Star, break_lev = BreakLev,  power = Power, attr = AllAttr, set_skill = SetSkills}
        || #partner{id = PId, bid = Bid, lev = PLev, star = Star, break_lev = BreakLev, power = Power, all_attr = AllAttr, set_skills = SetSkills} <- Partners],
    AllPower = lists:sum([Power || #arena_cluster_f_pos{power = Power} <- PosInfo]),
    IsHidden = util:if_true(OrderId == 3, ?true, ?false),
    Order = #arena_cluster_f_order{order = OrderId, formation_type = FormationType, hallows_id = HallowsId, hallows_lev = HallowsStep, hallows_skill_lev = HallowsSkill, pos_info = PosInfo, power = AllPower, is_hidden = IsHidden},
    NewList = [Order | List],
    do_gen_robot(Other, NewList, Role, OrderId + 1, AvgPower, MaxNum).

%% @doc 获取所有在精英段位赛的伙伴id
-spec get_formation_ids(#role{}) -> pos_integer().
get_formation_ids(Role) ->
    case check_role_open(Role) of
        false ->
            [];
        _ ->
            {_, _, Formations} = get_formation_sys_def(Role),
            PosInfos = lists:flatten([PosInfo || {_, _, PosInfo, _, _} <- Formations]),
            [PId || #formation_pos{id = PId} <- PosInfos]
    end.

%% 去除了检查隐藏的操作，用于机器人生成，避免频繁call排名
get_formation_sys_def(Role = #role{partner_bag = #partner_bag{partner_list = PartnerList}, m_hallows = #m_hallows{hallows_list = HallowsList}, m_arena_cluster = MArenaCluster = #m_arena_cluster{formations = RFormations}}) ->
    Type = ?arena_cluster_formation_type_def,
    case check_role_open(Role) of
        true ->
            case lists:keyfind(Type, 1, RFormations) of
                {_, Formations = [_ | _]} ->
                    PushFormations = [{OrderT, FormationTypeT, [FP || FP = #formation_pos{id = IdT}<- PosInfoT, partner_lib:get_partner(Role, IdT) =/= false], HallowsIdT, IsHidden}
                        || {OrderT, FormationTypeT, PosInfoT, HallowsIdT, IsHidden} <- Formations],
                    case [1 || E <- PushFormations, element(3, E) =/= []] of
                        [_ | _] ->
                            {ok, Role, PushFormations};
                        _ ->
                            #formation_lineup{pos_info = PosInfo, type = FormationType, hallows_id = HallowsId} = formation_lib:query_formation_info_without_resonate(Role),  %% 第一阵容取默认阵容
                            ExistPartnerIds = [IdT || #formation_pos{id = IdT} <- PosInfo],
                            RestPartnerLT = [P || P = #partner{id = IdT, end_time = PEndTime} <- PartnerList, not lists:member(IdT, ExistPartnerIds), PEndTime == 0],
                            RestPartnerL = util:keys_sort([#partner.power], RestPartnerLT),
                            RestHallowsL = [H || H = #hallows{id = IdT} <- HallowsList, IdT =/= HallowsId],
                            AllPartnerBid = get_partner_bid(ExistPartnerIds, PartnerList, []),
                            OtherFormations = auto_set_formations(2, RestPartnerL, RestHallowsL, [], AllPartnerBid),
                            AutoFormations = [{1, FormationType, PosInfo, HallowsId, 0} | OtherFormations],
                            NewRFormations = lists:keystore(Type, 1, RFormations, {Type, AutoFormations}),
                            NewMArenaCluster = MArenaCluster#m_arena_cluster{formations = NewRFormations},
                            PushFormations1 = [{OrderT, FormationTypeT, [FP || FP = #formation_pos{id = IdT}<- PosInfoT, partner_lib:get_partner(Role, IdT) =/= false], HallowsIdT, IsHidden}
                                || {OrderT, FormationTypeT, PosInfoT, HallowsIdT, IsHidden} <- AutoFormations],
                            {ok, Role#role{m_arena_cluster = NewMArenaCluster}, PushFormations1}
                    end;
                _ ->
                    #formation_lineup{pos_info = PosInfo, type = FormationType, hallows_id = HallowsId} = formation_lib:query_formation_info_without_resonate(Role),
                    ExistPartnerIds = [IdT || #formation_pos{id = IdT} <- PosInfo],
                    RestPartnerLT = [P || P = #partner{id = IdT, end_time = PEndTime} <- PartnerList, not lists:member(IdT, ExistPartnerIds), PEndTime == 0],
                    RestPartnerL = util:keys_sort([#partner.power], RestPartnerLT),
                    RestHallowsL = [H || H = #hallows{id = IdT} <- HallowsList, IdT =/= HallowsId],
                    AllPartnerBid = get_partner_bid(ExistPartnerIds, PartnerList, []),
                    OtherFormations = auto_set_formations(2, RestPartnerL, RestHallowsL, [], AllPartnerBid),
                    AutoFormations = [{1, FormationType, PosInfo, HallowsId, 0} | OtherFormations],
                    NewRFormations = lists:keystore(Type, 1, RFormations, {Type, AutoFormations}),
                    NewMArenaCluster = MArenaCluster#m_arena_cluster{formations = NewRFormations},
                    PushFormations1 = [{OrderT, FormationTypeT, [FP || FP = #formation_pos{id = IdT}<- PosInfoT, partner_lib:get_partner(Role, IdT) =/= false], HallowsIdT, IsHidden}
                        || {OrderT, FormationTypeT, PosInfoT, HallowsIdT, IsHidden} <- AutoFormations],
                    {ok, Role#role{m_arena_cluster = NewMArenaCluster}, PushFormations1}
            end;
        _ ->
            {ok, Role, []}
    end.

%% @doc 请求阵法类型
-spec get_formation_sys(#role{}, pos_integer()) -> {ok, #role{}, list()}.
get_formation_sys(Robot = #role_robot{id = RoleId, partners = PartnerList, m_hallows = #m_hallows{hallows_list = HallowsList}, arena_cluster_formation = Formations}, _Type) ->  %% 机器人只保存了防守阵容
    case Formations of
        [_ | _] ->
            PushFormations = [{OrderT, FormationTypeT, [FP ||FP = #formation_pos{id = IdT}<- PosInfoT, partner_lib:get_partner(Robot, IdT) =/= false], HallowsIdT, IsHidden}
                || {OrderT, FormationTypeT, PosInfoT, HallowsIdT, IsHidden} <- Formations],
            case [1 || E <- PushFormations, element(3, E) =/= []] of
                [_ | _] ->
                    HidePushFormations = check_rank_hidden(PushFormations, RoleId),
                    {ok, Robot, HidePushFormations};
                _ ->
                    #formation_lineup{pos_info = PosInfo, type = FormationType, hallows_id = HallowsId} = formation_lib:query_formation_info_without_resonate(Robot),  %% 第一阵容取默认阵容
                    ExistPartnerIds = [IdT || #formation_pos{id = IdT} <- PosInfo],
                    RestPartnerLT = [P || P = #partner{id = IdT, end_time = PEndTime} <- PartnerList, not lists:member(IdT, ExistPartnerIds), PEndTime == 0],  %% 自动布阵要去除限时英雄
                    RestPartnerL = util:keys_sort([#partner.power], RestPartnerLT),
                    RestHallowsL = [H || H = #hallows{id = IdT} <- HallowsList, IdT =/= HallowsId],
                    AllPartnerBid = get_partner_bid(ExistPartnerIds, PartnerList, []),
                    OtherFormations = auto_set_formations(2, RestPartnerL, RestHallowsL, [], AllPartnerBid),
                    AutoFormations = [{1, FormationType, PosInfo, HallowsId, 0} | OtherFormations],
                    PushFormations1 = [{OrderT, FormationTypeT, [FP || FP = #formation_pos{id = IdT}<- PosInfoT, partner_lib:get_partner(Robot, IdT) =/= false], HallowsIdT, IsHidden}
                        || {OrderT, FormationTypeT, PosInfoT, HallowsIdT, IsHidden} <- AutoFormations],
                    HidePushFormations = check_rank_hidden(PushFormations1, RoleId),
                    {ok, Robot#role_robot{arena_cluster_formation = AutoFormations}, HidePushFormations}
            end;
        _ ->
            #formation_lineup{pos_info = PosInfo, type = FormationType, hallows_id = HallowsId} = formation_lib:query_formation_info_without_resonate(Robot),
            ExistPartnerIds = [IdT || #formation_pos{id = IdT} <- PosInfo],
            RestPartnerLT = [P || P = #partner{id = IdT, end_time = PEndTime} <- PartnerList, not lists:member(IdT, ExistPartnerIds), PEndTime == 0],
            RestPartnerL = util:keys_sort([#partner.power], RestPartnerLT),
            RestHallowsL = [H || H = #hallows{id = IdT} <- HallowsList, IdT =/= HallowsId],
            AllPartnerBid = get_partner_bid(ExistPartnerIds, PartnerList, []),
            OtherFormations = auto_set_formations(2, RestPartnerL, RestHallowsL, [], AllPartnerBid),
            AutoFormations = [{1, FormationType, PosInfo, HallowsId, 0} | OtherFormations],
            PushFormations1 = [{OrderT, FormationTypeT, [FP || FP = #formation_pos{id = IdT}<- PosInfoT, partner_lib:get_partner(Robot, IdT) =/= false], HallowsIdT, IsHidden}
                || {OrderT, FormationTypeT, PosInfoT, HallowsIdT, IsHidden} <- AutoFormations],
            HidePushFormations = check_rank_hidden(PushFormations1, RoleId),
            {ok, Robot#role_robot{arena_cluster_formation = AutoFormations}, HidePushFormations}
    end;
get_formation_sys(Role = #role{id = RoleId, partner_bag = #partner_bag{partner_list = PartnerList}, m_hallows = #m_hallows{hallows_list = HallowsList}, m_arena_cluster = MArenaCluster = #m_arena_cluster{formations = RFormations}}, Type) ->
    case check_role_open(Role) of
        true ->
            case lists:keyfind(Type, 1, RFormations) of
                {_, Formations = [_ | _]} ->
                    PushFormations = [{OrderT, FormationTypeT, [FP || FP = #formation_pos{id = IdT}<- PosInfoT, partner_lib:get_partner(Role, IdT) =/= false], HallowsIdT, IsHidden}
                        || {OrderT, FormationTypeT, PosInfoT, HallowsIdT, IsHidden} <- Formations],
                    case [1 || E <- PushFormations, element(3, E) =/= []] of
                        [_ | _] ->
                            HidePushFormations = check_rank_hidden(PushFormations, RoleId),
                            {ok, Role, HidePushFormations};
                        _ ->
                            #formation_lineup{pos_info = PosInfo, type = FormationType, hallows_id = HallowsId} = formation_lib:query_formation_info_without_resonate(Role),  %% 第一阵容取默认阵容
                            ExistPartnerIds = [IdT || #formation_pos{id = IdT} <- PosInfo],
                            RestPartnerLT = [P || P = #partner{id = IdT, end_time = PEndTime} <- PartnerList, not lists:member(IdT, ExistPartnerIds), PEndTime == 0],
                            RestPartnerL = util:keys_sort([#partner.power], RestPartnerLT),
                            RestHallowsL = [H || H = #hallows{id = IdT} <- HallowsList, IdT =/= HallowsId],
                            AllPartnerBid = get_partner_bid(ExistPartnerIds, PartnerList, []),
                            OtherFormations = auto_set_formations(2, RestPartnerL, RestHallowsL, [], AllPartnerBid),
                            AutoFormations = [{1, FormationType, PosInfo, HallowsId, 0} | OtherFormations],
                            NewRFormations = lists:keystore(Type, 1, RFormations, {Type, AutoFormations}),
                            NewMArenaCluster = MArenaCluster#m_arena_cluster{formations = NewRFormations},
                            PushFormations1 = [{OrderT, FormationTypeT, [FP || FP = #formation_pos{id = IdT}<- PosInfoT, partner_lib:get_partner(Role, IdT) =/= false], HallowsIdT, IsHidden}
                                || {OrderT, FormationTypeT, PosInfoT, HallowsIdT, IsHidden} <- AutoFormations],
                            HidePushFormations = check_rank_hidden(PushFormations1, RoleId),
                            {ok, Role#role{m_arena_cluster = NewMArenaCluster}, HidePushFormations}
                    end;
                _ ->
                    #formation_lineup{pos_info = PosInfo, type = FormationType, hallows_id = HallowsId} = formation_lib:query_formation_info_without_resonate(Role),
                    ExistPartnerIds = [IdT || #formation_pos{id = IdT} <- PosInfo],
                    RestPartnerLT = [P || P = #partner{id = IdT, end_time = PEndTime} <- PartnerList, not lists:member(IdT, ExistPartnerIds), PEndTime == 0],
                    RestPartnerL = util:keys_sort([#partner.power], RestPartnerLT),
                    RestHallowsL = [H || H = #hallows{id = IdT} <- HallowsList, IdT =/= HallowsId],
                    AllPartnerBid = get_partner_bid(ExistPartnerIds, PartnerList, []),
                    OtherFormations = auto_set_formations(2, RestPartnerL, RestHallowsL, [], AllPartnerBid),
                    AutoFormations = [{1, FormationType, PosInfo, HallowsId, 0} | OtherFormations],
                    NewRFormations = lists:keystore(Type, 1, RFormations, {Type, AutoFormations}),
                    NewMArenaCluster = MArenaCluster#m_arena_cluster{formations = NewRFormations},
                    PushFormations1 = [{OrderT, FormationTypeT, [FP || FP = #formation_pos{id = IdT}<- PosInfoT, partner_lib:get_partner(Role, IdT) =/= false], HallowsIdT, IsHidden}
                        || {OrderT, FormationTypeT, PosInfoT, HallowsIdT, IsHidden} <- AutoFormations],
                    HidePushFormations = check_rank_hidden(PushFormations1, RoleId),
                    {ok, Role#role{m_arena_cluster = NewMArenaCluster}, HidePushFormations}
            end;
        _ ->
            {ok, Role, []}
    end.

get_partner_bid([], _PL, AllBid) ->
    AllBid;
get_partner_bid([Id | Other], PL, AllBid) ->
    case partner_lib:get_partner(PL, Id) of
        #partner{bid = Bid} ->
            get_partner_bid(Other, PL, [Bid | AllBid]);
        _ ->
            get_partner_bid(Other, PL, AllBid)
    end.

%%%% 自动按条件布阵
auto_set_formations(OrderId, _RestPartnerL, _RestHallowsL, L, _AllPartnerBid) when OrderId > 3-> %% 只自动布阵3队
    L;
auto_set_formations(OrderId, [], RestHallowsL, L, AllPartnerBid) -> %% 没有剩余伙伴了
    DefaultFormationType = 1,   %% 默认取1号阵容
    IsHidden = util:if_true(OrderId == 3, ?true, ?false),  %% 第三阵容默认隐藏
    NewOrder = {OrderId, DefaultFormationType, [], 0, IsHidden},
    NewL = [NewOrder | L],
    auto_set_formations(OrderId + 1, [], RestHallowsL, NewL, AllPartnerBid);
auto_set_formations(OrderId, RestPartnerL, RestHallowsL, L, AllPartnerBid) ->
    {UsePL, NextPL} = list_util:split(5, RestPartnerL),  %% 默认取5个英雄作为阵容
    {UseHL, NextHL} = list_util:split(1, RestHallowsL),  %% 取1个神器
    DefaultFormationType = 1,   %% 默认取1号阵容
    HallowsId = case UseHL of
                    [#hallows{id = HallowsIdT} | _] -> HallowsIdT;
                    _ -> 0
                end,
    {NewUsePL, NewNextPL, NewAllPartnerBid} = remove_same_partner(UsePL, [], NextPL, [], AllPartnerBid),
    {_, PosInfo} = lists:foldl(fun(#partner{id = PId}, {Idx, PosInfoT}) -> {Idx + 1, [#formation_pos{pos = Idx, id = PId} | PosInfoT]} end, {1, []}, NewUsePL),
    IsHidden = util:if_true(OrderId == 3, ?true, ?false),  %% 第三阵容默认隐藏
    NewOrder = {OrderId, DefaultFormationType, PosInfo, HallowsId, IsHidden},
    NewL = [NewOrder | L],
    auto_set_formations(OrderId + 1, NewNextPL, NextHL, NewL, NewAllPartnerBid).

%% 去除重复伙伴
remove_same_partner([], PosPartnerL, RestPartnerL, _BidL, AllPartnerBid) ->
    {PosPartnerL, RestPartnerL, AllPartnerBid};
remove_same_partner([P = #partner{bid = Bid} | Other], PosPartnerL, RestPartnerL, BidL, AllPartnerBid) ->
    Len = length([1 || BidT <- AllPartnerBid, BidT == Bid]),
    case lists:member(Bid, BidL) orelse Len >= 2 of
        true ->
            case get_other_partner(Bid, RestPartnerL, BidL, AllPartnerBid) of
                NewP = #partner{id = NewId, bid = NewBid} ->
                    RestPartnerLT = lists:keydelete(NewId, #partner.id, RestPartnerL),
                    NewRestPartnerL = [P | RestPartnerLT],
                    remove_same_partner(Other, [NewP | PosPartnerL], NewRestPartnerL, [NewBid | BidL], [NewBid | AllPartnerBid]);
                _ ->
                    NewRestPartnerL = [P | RestPartnerL],
                    remove_same_partner(Other, PosPartnerL, NewRestPartnerL, BidL, AllPartnerBid)
            end;
        _ ->
            remove_same_partner(Other, [P | PosPartnerL], RestPartnerL, [Bid | BidL], [Bid | AllPartnerBid])
    end.

%% 抽取一个不同BID的伙伴替换上阵
get_other_partner(_Bid, [], _BidL, _AllBidL) ->
    undefined;
get_other_partner(Bid, [#partner{bid = Bid} | Other], BidL, AllBidL) ->
    get_other_partner(Bid, Other, BidL, AllBidL);
get_other_partner(Bid, [P = #partner{bid = NewBid} | Other], BidL, AllBidL) ->
    case lists:member(NewBid, BidL) of
        true ->
            get_other_partner(Bid, Other, BidL, AllBidL);
        _ ->
            Len = length([1  || BidT <- AllBidL, BidT == NewBid]),
            case Len >= 2 of
                true ->
                    get_other_partner(Bid, Other, BidL, AllBidL);
                _ ->
                    P
            end
    end.

%% @doc 设置阵法类型
-spec set_formation_sys(#role{}, pos_integer(), list()) -> {ok, #role{}} | {false, binary()}.
set_formation_sys(Role = #role{m_arena_cluster = MArenaCluster = #m_arena_cluster{formations = RFormations}}, Type, Formations) ->
    SysType = util:if_true(Type == 1, ?FORMATION_SYS_TYPE_ARENA_CLUSTER_ATK, ?FORMATION_SYS_TYPE_ARENA_CLUSTER_DEF),
    case check_can_set(Role, Formations, SysType) of
        {false, Msg} ->
            {false, Msg};
        {ok, FormationsT} ->
            NewRFormations = lists:keystore(Type, 1, RFormations, {Type, FormationsT}),
            NewRole = Role#role{m_arena_cluster = MArenaCluster#m_arena_cluster{formations = NewRFormations}},
            role_robot:sync_role(NewRole),
            {ok, NewRole}
    end.

check_can_set(_, [], _) -> {false, ?T("至少需要布置一个英雄")};
check_can_set(_Role, Formations, _) when length(Formations) > 3 -> {false, ?T("最多布置3个队伍")};
check_can_set(_Role, Formations, _) when length(Formations) < 2 -> {false, ?T("至少布置2个队伍")};
check_can_set(Role, Formations, SysType) ->
    case check_formations(Role, Formations, [], SysType) of
        {false, Msg} ->
            {false, Msg};
        {ok, NFormations} ->
            {ok, NFormations}
    end.
check_formations(#role{id = RoleId}, [], L, _) ->
    NewL = [{Order, FormationType, NewPosInfo, HallowsId, IsHidden} || {Order, FormationType, NewPosInfo, HallowsId, IsHidden} <- L, NewPosInfo =/= []],
    Len = length(NewL),
    case Len < 2 of
        true -> {false, ?T("至少上阵两队英雄")};
        _ ->
            HideL = check_rank_hidden(L, RoleId),
            {ok, HideL}
    end;
check_formations(Role = #role{partner_bag = #partner_bag{partner_list = PL}}, [{Order, FormationType, PosInfo, HallowsId, IsHidden}|Formations], L, SysType) ->
    case lists:keymember(HallowsId, 4, L)  of
        true when HallowsId =/= 0 -> {false, ?T("不同队伍不能共用同一神器")};
        _ ->
            case lists:keymember(Order, 1, L) of
                true ->
                    {false, ?T("重复布阵同一队伍")};
                _ ->
                    AllPos = lists:flatten([NPosInfo || {_, _, NPosInfo, _, _} <- L]),
                    AllIds = [IdT || #formation_pos{id = IdT} <- AllPos],
                    PosIds = [IdT || {_, IdT} <- PosInfo],
                    AllBids = get_partner_bid(AllIds, PL, []),
                    PosBids = get_partner_bid(PosIds, PL, []),
                    case check_pos_info(PosInfo, AllPos) of
                        {false, Msg} -> {false, Msg};
                        _ ->
                            case check_partner_bid_num(PosBids, AllBids) of
                                {false, Msg} -> {false, Msg};
                                _ ->
                                    case formation:check_formation_pos_info(Role, FormationType, PosInfo, HallowsId, SysType) of
                                        {false, Reason} ->
                                            {false, Reason};
                                        {ok, NewPosInfo} ->
                                            check_formations(Role, Formations, [{Order, FormationType, NewPosInfo, HallowsId, IsHidden}|L], SysType)
                                    end
                            end
                    end
            end
    end.
check_pos_info([], _AllPos) -> ok;
check_pos_info([{_Pos, Id} | PosInfo], AllPos) ->
    case lists:keymember(Id, #formation_pos.id, AllPos) of
        true -> {false, ?T("同一伙伴不能在多个队伍上阵")};
        _ ->
            check_pos_info(PosInfo, AllPos)
    end.

check_partner_bid_num([], _AllBids) -> ok;
check_partner_bid_num([Bid | Other], AllBids) ->
    Len = length([1 || BidT <- AllBids, BidT == Bid]),
    case Len >= 2 of
        true ->
            {false, ?T("同一类型的伙伴最多上阵两个")};
        _ ->
            check_partner_bid_num(Other, AllBids)
    end.

%% 检查排名和隐藏的队伍是否匹配
check_rank_hidden(Formations, RoleId) ->
    Rank = arena_cluster_lib:cluster_role_rank(RoleId),
    MustHideLen = util:if_true(Rank =/= 0 andalso Rank =< arena_cluster_data:get_const(second_hide_rank), 2, 1),
    HideOrderIds = [OrderId || {OrderId, _, _, _, ?true} <- Formations],
    case length(HideOrderIds) =/= MustHideLen of
        true ->  %% 隐藏的队伍数量和要求不匹配
            NewHideOrderIds = if
                                  MustHideLen == 1 ->  %% 假如只能隐藏一队
                                      {HideOrderIdT, _} = list_util:split(1, HideOrderIds),
                                      util:if_true(HideOrderIdT == [], [3], HideOrderIdT);
                                  true -> %% 假如能隐藏二队
                                      {HideOrderIdT, _} = list_util:split(2, HideOrderIds),
                                      case HideOrderIdT of
                                          [OrderIdT] ->  %% 假如当前只隐藏了一队，则额外再隐藏一队
                                              NewOrderIdT = util:if_true(OrderIdT == 1, 2, 1),
                                              [OrderIdT, NewOrderIdT];
                                          [] ->  %% 假如一队都没有隐藏，则默认隐藏2,3队
                                              [2, 3];
                                          _ ->  %% 其他情况则可以保留
                                              HideOrderIdT
                                      end
                              end,
            auto_hide_formations(Formations, [], NewHideOrderIds);
        _ ->
            Formations
    end.

auto_hide_formations([], L, _HideOrderIds) ->
    L;
auto_hide_formations([{OrderId, FormationType, NewPosInfo, HallowsId, _} | Other], L, HideOrderIds) ->
    case lists:member(OrderId, HideOrderIds) of
        true ->
            auto_hide_formations(Other, [{OrderId, FormationType, NewPosInfo, HallowsId, ?true} | L], HideOrderIds);
        _ ->
            auto_hide_formations(Other, [{OrderId, FormationType, NewPosInfo, HallowsId, ?false} | L], HideOrderIds)
    end;
auto_hide_formations([_ERR | Other], L, HideOrderIds) ->
    ?ERR("跨服竞技场出现奇怪的布阵格式 ~w", [_ERR]),
    auto_hide_formations(Other, L, HideOrderIds).

%% @doc 检查自身是否满足条件
-spec check_role_open(#role{}) -> true | false.
check_role_open(#role{lev = Lev}) ->
    (Lev >= arena_cluster_data:get_const(lev_limt)) andalso (world_lev:get_world_lev() >= arena_cluster_data:get_const(world_lev_open)).

%% @doc 功能开放判断
-spec check_open(#role{}) -> true | false.
check_open(#role{lev = Lev}) ->
    (Lev >= arena_cluster_data:get_const(lev_limt)) andalso (world_lev:get_world_lev() >= arena_cluster_data:get_const(world_lev_open)) andalso arena_cluster_mgr:is_open().

%% 生成日志文件
to_round_log(#role{id = RoleId}, #combat_result{action_count = ActionCount, replay_id = ReplayId, a_stat_info = AStatInfo, b_stat_info = BStatInfo, result = ResultT}
    , ARound, BRound, TarId, FormationType, BFormationType, HurtStatistics) ->
    {APower, APlist, AEndHp} = to_p_list(AStatInfo),
    {BPower, BPlist, BEndHp} = to_p_list(BStatInfo),
    %% @todo 这里加个录像id引起,因为录像模块在录像id30秒内没引用会删除 lfl.2019.8.31
    combat_replay_mgr:acc_replay_reference(ReplayId),
    #arena_cluster_replay{
        id = ReplayId
        ,round = ActionCount
        ,ret = ResultT
        ,time = date:unixtime()

        ,a_id = RoleId
        ,a_power = APower
        ,a_formation_type = FormationType
        ,a_order = ARound
        ,a_end_hp = AEndHp

        ,b_id = TarId
        ,b_power = BPower
        ,b_formation_type = BFormationType
        ,b_order = BRound
        ,b_end_hp = BEndHp

        ,a_plist = APlist
        ,b_plist = BPlist
        ,ext = [{1, HurtStatistics} | util:get(arena_cluster_sprite, [])]
    }.
to_round_log2(#role{id = RoleId}, ResultT, ARound, BRound, TarId, FormationType, BFormationType, AtkGroup, DefendList) ->
    {APower, APlist, AEndHp} = to_p_list2(AtkGroup),
    {BPower, BPlist, BEndHp} = to_p_list2(DefendList),
    #arena_cluster_replay{
        id = 0
        ,round = ARound
        ,ret = ResultT
        ,time = date:unixtime()

        ,a_id = RoleId
        ,a_power = APower
        ,a_formation_type = FormationType
        ,a_order = ARound
        ,a_end_hp = AEndHp

        ,b_id = TarId
        ,b_power = BPower
        ,b_formation_type = BFormationType
        ,b_order = BRound
        ,b_end_hp = BEndHp

        ,a_plist = APlist
        ,b_plist = BPlist
        ,ext = [{1, []} | util:get(arena_cluster_sprite, [])]
    }.
to_p_list(StatInfo) ->
    Fun = fun(#{pos := Pos, extra_data:= ExtraData, star := Star, power := Power, lev := Lev, object_bid := ObjectBid, hp := Hp, hp_max := HpMax}, {Acc1, Acc2, Acc3, Acc4}) ->
        ReplayP =
            #arena_cluster_replay_partner{
                pos = combat_target:logic_pos(Pos)
                ,bid = ObjectBid
                ,lev = Lev
                ,star = Star
                ,ext = [{?FIGHT_OBJECT_EXTRA_SKIN, list_util:keyfind(?FIGHT_OBJECT_EXTRA_SKIN, ExtraData, 0)}, {?FIGHT_OBJECT_EXTRA_RESNATE_LEV, list_util:keyfind(?FIGHT_OBJECT_EXTRA_RESNATE_LEV, ExtraData, 0)}]
            },
        {Acc1+Power, [ReplayP|Acc2], Acc3+Hp, Acc4+HpMax}
          end,
    {AllPower, PList, AllHp, AllMaxHp} = lists:foldl(Fun, {0, [], 0, 0}, StatInfo),
    {AllPower, PList, util:ceil(AllHp*100/AllMaxHp)}.
to_p_list2(StatInfo) ->
    Fun = fun(#fight_object{object_type = ?FIGHT_TYPE_HALLOWS}, {Acc1, Acc2, Acc3, Acc4}) ->  {Acc1, Acc2, Acc3, Acc4};
            (#fight_object{object_type = ?FIGHT_TYPE_SPRITE}, {Acc1, Acc2, Acc3, Acc4}) ->  {Acc1, Acc2, Acc3, Acc4};
            (#fight_object{pos = Pos, extra_data = ExtraData, star = Star, power = Power, lev = Lev, object_bid = ObjectBid, hp = Hp, hp_max = HpMax}, {Acc1, Acc2, Acc3, Acc4}) ->
                ReplayP =
                    #arena_cluster_replay_partner{
                        pos = combat_target:logic_pos(Pos)
                        ,bid = ObjectBid
                        ,lev = Lev
                        ,star = Star
                        ,ext = [{?FIGHT_OBJECT_EXTRA_SKIN, list_util:keyfind(?FIGHT_OBJECT_EXTRA_SKIN, ExtraData, 0)}, {?FIGHT_OBJECT_EXTRA_RESNATE_LEV, list_util:keyfind(?FIGHT_OBJECT_EXTRA_RESNATE_LEV, ExtraData, 0)}]
                    },
                {Acc1+Power, [ReplayP|Acc2], Acc3+Hp, Acc4+HpMax}
             end,
    {AllPower, PList, _AllHp, _AllMaxHp} = lists:foldl(Fun, {0, [], 0, 0}, StatInfo),
    {AllPower, PList, util:if_true(PList == [], 0, 100)}.
to_combat_log(Role = #role{id = Id, name = Name, face_id = FaceId, lev = Lev},  #arena_cluster_f{id = Id2, name = Name2, face = FaceId2, lev = Lev2, ext = Ext},
    ReplayList, CombatType, Ret, WinCount, LoseCount, AtkScore, DefScore) ->
    {_, FaceFile, FaceUpdateTime} = role_face:face_info(Role),
    {DefFaceUpdateTime, DefFaceFile} = list_util:keyfind(?arena_cluster_f_ext_face, Ext, {0, <<>>}),
    #arena_cluster_log{
        atk_id = Id
        ,atk_name = Name
        ,atk_face = FaceId
        ,atk_lev = Lev
        ,atk_score = AtkScore
        ,atk_face_update_time = FaceUpdateTime
        ,atk_face_file = FaceFile

        ,def_id = Id2
        ,def_name = Name2
        ,def_face = FaceId2
        ,def_lev = Lev2
        ,def_score = DefScore
        ,def_face_update_time = DefFaceUpdateTime
        ,def_face_file = DefFaceFile

        ,ret = Ret
        ,win_count = WinCount
        ,lose_count = LoseCount
        ,combat_type = CombatType

        ,replay_list = ReplayList
        ,time = date:unixtime()
    }.

%% @doc 判断是否能跳过战斗
-spec can_skip_combat(#role{}) -> true | {false, binary()}.
can_skip_combat(#role{m_arena_cluster = #m_arena_cluster{season_combat_num = SeasonCombatNum}}) ->
    Num = arena_cluster_data:get_const(arena_skip_count),
    case SeasonCombatNum >= Num of
        true -> true;
        _ -> {false, util:fbin(?T("需要赛季挑战~w次后才能跳过战斗"), [Num])}
    end.

%% @doc 推送红点
-spec push_red_point(#role{}) -> ok.
push_red_point(Role = #role{id = RoleId, lev = Lev, m_arena_cluster = #m_arena_cluster{day_reward = DayReward, day_combat_num = DayCombatNum}}) ->
    case Lev >= arena_cluster_data:get_const(lev_limt) of
        true ->
            L = arena_cluster_lib:cluster_hero_hall(),
            WL = [role_misc:worship_status(Role, TarRoleId, ?role_worship_type_arena_cluster) || #arena_cluster_role{id = TarRoleId = {_, SrvId}} <- L, SrvId =/= <<"">>],
            Point1 = util:if_true(lists:member(0, WL), ?true, ?false),  %% 是否可膜拜
            AllDayBoxList = arena_cluster_data:day_box_list(),
            CanBoxList = [NumT || NumT <- AllDayBoxList, DayCombatNum >= NumT],
            RestBoxList = CanBoxList -- DayReward,
            Point2 = util:if_true(RestBoxList == [], ?false, ?true),    %% 是否可领宝箱
            N = var:get_role_var(RoleId, other, ?var_role_var_arena_cluster_def_lose, 0),
            Point3 = util:if_true(N > 0, ?true, ?false),                %% 是否有挑战记录
            sys_conn:pack_send(25618, {Point1, Point2, Point3}),
            ok;
        _ ->
            skip
    end,
    ok.

%% 合服宝箱刷新补发
merge_flush(Role = #role{m_arena_cluster = MArenaCluster}) ->
    NewRole = Role#role{m_arena_cluster = MArenaCluster#m_arena_cluster{ref_list = []}},
    {ok, NewRole}.
