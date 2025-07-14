%%----------------------------------------------------
%%
%%
%% @author 
%%----------------------------------------------------
-module(sky_ladder).
-export([
    gm/2,
    login/1,
    ready/1,
    zero_flush/1,
    apply_worship_refresh/1,
    init/0,
    combat/2,
    refresh_list/1,
    combat_over/4,
    init_refresh_list/1,
    do_update_list/1,
    match/1,
    do_match/1,
    do_match/2,
    get_target_info/2,
    buy_combat_num/1,
    buy_combat_time/1,
    auto_combat/1,
    push/1,
    push_open/1,
    push_list/2,
    push_list/3,
    push_def_lose/1,
    push_combat_num/1,
    push_can_worship/1,
    role_rank/1,
    get_log/1,
    set_formation/2,
    list_rank/1,
    hero_hall/0,
    calc_best_rank_reward/2,
    find_partner/3,
    is_match_range/2,
    check_open/1
]).
-include("common.hrl").
-include("role.hrl").
-include("sky_ladder.hrl").
-include("combat.hrl").
-include("formation.hrl").
-include("partner.hrl").
-include("unit.hrl").
-include("avatar.hrl").
-include("log.hrl").
-include("vip.hrl").
-include("assets.hrl").
-include("gain.hrl").
-include("timer.hrl").
-include("guild.hrl").
-include("var.hrl").
-include("trigger.hrl").
-include("replay_hall.hrl").
-include("sprite.hrl").

%% @doc gm命令
gm(Role = #role{m_sky_ladder = MSkyLadder}, {reset_time}) ->
    NRole = Role#role{m_sky_ladder = MSkyLadder#m_sky_ladder{ref_time = 0, combat_time = 0}},
    push(NRole),
    {ok, NRole};
gm(_Role, {info, Id}) ->
    if
        Id =:= 1 -> sky_ladder_mgr:info(add_highlight);
        Id =:= 2 -> sky_ladder_mgr:info(gm_reset_robot);
        Id =:= 3 ->
            Env = sys_env:get(sky_ladder_cluster_info_env),
            NewEnv = Env#{server_type => cluster},
            sys_env:save(sky_ladder_cluster_info_env, NewEnv);
        Id =:= 4 ->
            Env = sys_env:get(sky_ladder_cluster_info_env),
            NewEnv = Env#{server_type => merge},
            sys_env:save(sky_ladder_cluster_info_env, NewEnv);
        true -> skip
    end;
gm(Role, {reset_worship}) ->
    NRole = role_timer:set(#timer{id = sky_ladder_worship_timer, m = ?MODULE, f = apply_worship_refresh, timeout = 10 * 1000}, Role),
    {ok, NRole};
gm(_Role, {open, Status}) ->
    case Status =:= 1 of
        true ->
            sky_ladder_mgr:send_info(sky_ladder_mgr, info, [gm_open]);
        _ ->
            sky_ladder_mgr:send_info(sky_ladder_mgr, info, [gm_close])
    end,
    ok.

%% @doc 初始化
-spec init() -> #m_sky_ladder{}.
init() -> #m_sky_ladder{}.

%% 登陆处理
-spec login(#role{}) -> {ok, #role{}}.
login(Role = #role{}) ->
    {ok, Role}.

%% 断线重连推红点
ready(Role) ->
    push_combat_num(Role),
    ok.

%% @doc 5点更新
-spec zero_flush(#role{}) -> {ok, #role{}}.
zero_flush(Role = #role{m_sky_ladder = MSkyLadder}) ->
    NRole = Role#role{m_sky_ladder = MSkyLadder#m_sky_ladder{can_combat_num = sky_ladder_data:get_const(join_times), buy_combat_num = 0, worship = 0, worship_list = []}},
    push(NRole),
    push_can_worship(NRole),
    {ok, NRole}.

%% @doc 设置点赞数清零时间
%%-spec set_worship_timer(#role{}) -> #role{}.
%%set_worship_timer(Role = #role{m_sky_ladder = #m_sky_ladder{next_reset_nine = NextResetNine}}) ->
%%    Now = date:unixtime(),
%%    role_timer:set(#timer{id = sky_ladder_worship_timer, m = ?MODULE, f = apply_worship_refresh, timeout = max(1, NextResetNine - Now) * 1000}, Role);
%%set_worship_timer(Role) ->
%%    Role.

%% @doc 九点点赞数清零操作
-spec apply_worship_refresh(#role{}) -> {ok, #role{}} | ok.
apply_worship_refresh(Role = #role{m_sky_ladder = MSkyLadder = #m_sky_ladder{next_reset_nine = ResetNine}}) ->
    Now = date:unixtime(),
    case Now >= ResetNine of
        true ->
            NextNine = date:next_diff(21, 0, 30),
            NewMSkyLadder = MSkyLadder#m_sky_ladder{worship = 0, worship_list = [], next_reset_nine = Now + NextNine},
            Role1 = Role#role{m_sky_ladder = NewMSkyLadder},
            NewRole = role_timer:set(#timer{id = sky_ladder_worship_timer, m = ?MODULE, f = apply_worship_refresh, timeout = max(1, NextNine) * 1000}, Role1),
            sys_conn:pack_send(24313, {1}),
            {ok, NewRole};
        _ ->
            ok
    end.

%% @doc 挑战指定玩家
-spec combat(#role{}, role_id()) -> {ok, #role{}} | {false, bitstring()} | {false, bitstring(), #role{}}.
combat(#role{m_sky_ladder = #m_sky_ladder{can_combat_num = 0}}, _TarRoleId) ->
    {false, ?T("挑战次数不足")};
combat(#role{id = RoleId}, RoleId) ->
    {false, ?T("未想到还能遇上自己吧!")};
combat(Role = #role{id = RoleId, m_sky_ladder = MSkyLadder = #m_sky_ladder{ref_list = RefList}}, TarRoleId) ->
    Now = date:unixtime(),
    case check_can_combat([is_open, lev, cooltime, combat_type, arena], Role, #{now => Now}) of
        ok ->
            case lists:keyfind(TarRoleId, #sky_ladder_f.id, RefList) of
                F = #sky_ladder_f{idx = Idx, rank = Rank0, name = TarName, formation_type = BFormationType, formation_lev = BFormationLev} ->
                    case sky_ladder_mgr:fight_begin(Role, Rank0, TarRoleId) of
                        {ok, Rank} ->  %% 有可能对手的排名产生变化
                            {AFormationType, AFormationLev, FightPos, FormationArgs} = formation_lib:combat_formation_info(Role),
                            AtkGroup0 = combat_lib:gen_fight_objects(Role, FightPos),
                            AtkGroup1 = sprite_tree:gen_fight_object_type(Role, ?FORMATION_SYS_TYPE_SKY_LADDER) ++ hallows_lib:gen_fight_object(Role, maps:get(hallows_id, FormationArgs, 0)) ++ AtkGroup0,
                            case gen_def_fight_objects(Role, F) of
                                {false, Reason} ->
                                    sky_ladder_mgr:del_combat(RoleId, Rank),
                                    {false, Reason};
                                {false, Reason, NewPList} ->
                                    sky_ladder_mgr:del_combat(RoleId, Rank),
                                    NewF = F#sky_ladder_f{pos_info = NewPList},
                                    NewRefList = lists:keyreplace(TarRoleId, #sky_ladder_f.id, RefList, NewF),
                                    NewRole = Role#role{m_sky_ladder = MSkyLadder#m_sky_ladder{ref_list = NewRefList}},
                                    push_list(NewRole, 1, TarRoleId),
                                    {false, Reason, NewRole};
                                {ok, DefGroup, SpriteLev, Sprites} ->
                                    AtkGroup = combat_attr:calc(AtkGroup1, ?COMBAT_TYPE_SKY_LADDER, Role),
                                    MyRank = sky_ladder:role_rank(RoleId),
                                    ReplayInfo0 = replay_hall:convert(#replay_info{}, a, Role, #{formation_type => AFormationType, rank=>MyRank, type => ?FORMATION_SYS_TYPE_SKY_LADDER}),
                                    ReplayInfo = replay_hall:convert(ReplayInfo0, b, F, #{formation_type=>BFormationType, rank=>Rank, sprite_lev => SpriteLev, sprites => Sprites}),
                                    Args = #{on_role_combat_end => {?MODULE, combat_over, [{F, Now}]}, replay_info => ReplayInfo, formation => [{?COMBAT_GROUP_A, AFormationType, AFormationLev}, {?COMBAT_GROUP_B, BFormationType, BFormationLev}], ext_args => [{is_show_panel, false}, {save_replay, true}], target_role_name => TarName},
                                    case combat_lib:start_combat(Role, ?COMBAT_TYPE_SKY_LADDER, AtkGroup, [DefGroup], Args) of
                                        {false, Reason} ->
                                            sky_ladder_mgr:del_combat(RoleId, Rank),
                                            {false, Reason};
                                        {ok, ComPid} ->
                                            sky_ladder_mgr:set_combat_pid(RoleId, Rank, ComPid),
                                            NewRole = Role#role{m_sky_ladder = MSkyLadder#m_sky_ladder{combat_time = Now + sky_ladder_data:get_const(battle_cd)}},
                                            NewRole2 = role_trigger:fire([#evt_cross_server_ladder{}], NewRole),
                                            {ok, NewRole2}
                                    end
                            end;
                        skip ->
                            role:redirect(Role#role.pid, 24301, {}),
                            {false, ?T("本赛季天梯已结束")};
                        {false, Msg, all} ->
                            NewRefList = match(Role),
                            NewRidRank = sky_ladder_lib:role_rank(RoleId),
                            NRole = Role#role{m_sky_ladder = MSkyLadder#m_sky_ladder{ref_list = NewRefList, merge_index = NewRidRank}},
                            push_list(NRole, 0),
                            {false, Msg, NRole};
                        {false , Msg, one} ->
                            NewOne = match_one(Role, Idx),
                            RefListT = lists:keydelete(Idx, #sky_ladder_f.idx, RefList),
                            NewRefList = NewOne ++ RefListT,
                            NRole = Role#role{m_sky_ladder = MSkyLadder#m_sky_ladder{ref_list = NewRefList}},
                            push_list(NRole, 0),
                            {false, Msg, NRole};
                        {false , Msg, _NewRank} ->
                            role:redirect(Role#role.pid, 24301, {}),
                            {false, Msg};
                        {false, Msg} ->
                            {false, Msg};
                        _ERR ->
                            ?ERR("【~ts】跨服天梯请求挑战状态时返回异常【~w】", [Role#role.name, _ERR]),
                            {false, ?T("暂时无法挑战，请稍候重试")}
                    end;
                _ ->
                    {false, ?T("目标不在列表中")}
            end;
        {false, Msg} ->
            {false, Msg}
    end.

check_can_combat([lev|Other], Role = #role{lev = Lev}, Cache) ->
    OpenLev = sky_ladder_data:get_const(join_min_lev),
    case Lev < OpenLev of
        true ->
            {false, ?T("等级不足")};
        _ ->
            check_can_combat(Other, Role, Cache)
    end;
check_can_combat([cooltime|Other], Role = #role{m_sky_ladder = #m_sky_ladder{combat_time = NextTime}}, Cache = #{now := Now}) ->
    case Now < NextTime of
        true ->
            {false, ?T("挑战冷却中")};
        _ ->
            check_can_combat(Other, Role, Cache)
    end;
check_can_combat([combat_type|Other], Role, Cache) ->
    case combat_lib:in_type_combat(Role, ?COMBAT_TYPE_SKY_LADDER) of
        true ->
            {false, ?T("挑战正在进行中")};
        _ ->
            check_can_combat(Other, Role, Cache)
    end;
check_can_combat([arena|Other], Role = #role{id = RoleId}, Cache) ->
    ArenaRank = arena_lib:role_rank(RoleId),
    LimitRank = sky_ladder_data:get_const(arena_rank),
    case ArenaRank =/= 0 andalso ArenaRank =< LimitRank of
        false ->
            {false, util:fbin(?T("需要竞技场排名达~w名"), [LimitRank])};
        _ ->
            check_can_combat(Other, Role, Cache)
    end;
check_can_combat([is_open|Other], Role, Cache) ->
    case sky_ladder_mgr:is_open() of
        false ->
            {false, ?T("每周六00:00开启天梯争霸")};
        _ ->
            check_can_combat(Other, Role, Cache)
    end;
check_can_combat([], _Role, _Cache) ->
    ok.

gen_def_fight_objects(Role, #sky_ladder_f{id = TarRoleId, robot_id = RobotId}) when RobotId > 0 ->
    case robot:gen_fight_objects(Role, RobotId, #{}, TarRoleId) of
        [] ->
            ?ERR("~w跨服天梯场景怪配置出错", [RobotId]),
            {false, ?T("获取对方数据失败")};
        DefendList = [_ | _] ->
            {ok, DefendList, 0, []}
    end;
gen_def_fight_objects(Role, AF = #sky_ladder_f{id = TarRoleId, pos_info = PosInfo}) ->
    case role_robot:get_role(TarRoleId) of
        {ok, Robot = #role_robot{partners = Partners}} ->
            {SpriteLev, Sprites} = sprite_tree:get_sprite_lev(Robot, ?FORMATION_SYS_TYPE_SKY_LADDER),
            #formation_sys{pos_info = NewPosInfo, hallows_id = HallowsId} = formation:get_sys_formation(Robot, ?FORMATION_SYS_TYPE_SKY_LADDER),
            OldP = [Id || #sky_ladder_f_pos{id = Id} <- PosInfo],
            NewP = [Id || #formation_pos{id = Id} <- NewPosInfo],
            case NewP -- OldP =:= [] andalso OldP -- NewP =:= [] of
                true ->
                    FOList1 = sprite_tree:gen_fight_object_type(Robot, ?FORMATION_SYS_TYPE_SKY_LADDER) ++ hallows_lib:gen_fight_object(Robot, HallowsId) ++ [gen_fight_object_(P, AF, Robot, Role) || P <- PosInfo],
                    FOList = combat_attr:calc(FOList1, ?COMBAT_TYPE_SKY_LADDER, Robot),
                    {ok, FOList, SpriteLev, Sprites};
                _ ->
                    NewPList = gen_sky_ladder_f_pos(NewPosInfo, Partners),
                    {false, ?T("对方阵容已改变"), NewPList}
            end;
        _ ->
            {false, ?T("获取对方数据失败")}
    end.
gen_fight_object_(#sky_ladder_f_pos{pos = Pos, id = PId, bid = Bid, lev = Lev, star = Star, use_skin = UseSkin, speed = Speed, atk = Atk, def = Def, hp = Hp, break_lev = BreakLev}, #sky_ladder_f{formation_type = FormationType}, Robot = #role_robot{id = RoleId, partners = Partners, name = Name}, Role) ->
    #formation_data{pos = FightPos} = formation_data:get_formation(FormationType),
    Pos1 = list_util:keyfind(Pos, FightPos),
    P = #partner{all_attr = AllAttr} =
        case lists:keyfind(PId, #partner.id, Partners) of
            P0 = #partner{} -> P0;
            _ ->
                ?INFO("玩家[~ts]伙伴已不存在:~w", [Name, Bid]),
                BaseData = #partner_base_data{} = partner_data:get_base(Bid),
                P0 = partner:init_partner(Role, BaseData, PId),
                partner_lib:calc_attr(Role, P0#partner{lev = Lev, star = Star, use_skin = UseSkin, break_lev = BreakLev})
        end,
    P1 = P#partner{all_attr = AllAttr#attr{speed = Speed, atk = Atk, def = Def, hp = Hp, hp_max = Hp}, lev = Lev, star = Star, use_skin = UseSkin, break_lev = BreakLev},
    FO1 = partner_lib:gen_fight_object(Robot, 0, P1, combat_lib:is_leader(Pos), RoleId, ?true),
    FO1#fight_object{pos = Pos1}.

combat_over(Role = #role{id = RoleId, name = RoleName, guild_bag = #guild_bag{name = GuildName}, m_sky_ladder = MSkyLadder = #m_sky_ladder{can_combat_num = CanCombatNum, acc_combat_num = AccCombatNum, best_rank = OldBestRank}}, CombatResult = #combat_result{replay_id = ReplayId, result = Result, hurt_statistics = HurtStatistics}, #combat{target_role_name = TargetName}, {F = #sky_ladder_f{id = DefRid}, FightTime}) ->
    ?DEBUG("[~w,~ts]=====~w ret-=~w", [RoleId, RoleName, F, Result]),
    {ok, AtkSKR} = role_convert:do(sky_ladder_role, Role),
    case sky_ladder_mgr:fight_end({AtkSKR, DefRid, CombatResult, OldBestRank, FightTime}) of
        {ok, FightResult = #sky_ladder_result{is_change_best_rank = IsChangeBestRank, atk_old_rank = AtkOldRank, atk_rank = NewAtkRank}} ->
            BestReward = case IsChangeBestRank of
                ?true -> calc_best_rank_reward(NewAtkRank, OldBestRank);
                _ -> []
            end,
            CommonReward = case Result of
                ?COMBAT_RESULT_WIN -> ?sky_ladder_win_reward;
                _ -> ?sky_ladder_lose_reward
            end,
            AllRewards = item_lib:merge(BestReward, CommonReward),
            GL = format:val_to_gain(AllRewards, sky_ladder_combat),
            Role1 = case role_gain:do(Role, GL) of
                    {false, _} -> Role;
                    {ok, RoleT} -> RoleT
                end,
            RefList = match(Role1),
            NewMSkyLadder = MSkyLadder#m_sky_ladder{ref_list = RefList, best_rank = util:if_true(IsChangeBestRank =:= ?true, NewAtkRank, OldBestRank), can_combat_num = max(0, CanCombatNum - 1), acc_combat_num = AccCombatNum + 1, merge_index = NewAtkRank},
            Role2 = Role1#role{m_sky_ladder = NewMSkyLadder},
            NewRole =
                case Result of
                    ?COMBAT_RESULT_WIN ->
                        role_trigger:fire([#evt_sky_ladder_rank{rank = NewAtkRank}, #evt_sky_ladder_win{}] ,Role2);
                    _ ->
                        role_trigger:fire(#evt_sky_ladder_rank{rank = NewAtkRank} ,Role2)
                end,
            log:save(join, {NewRole, ?LS("功能玩法"), ?LS("跨服天梯")}),
            log:log_gain(GL, Role, NewRole, ?log_sky_ladder, util:fbin("排名【~w】到【~w】奖励, 胜负情况【~w】", [AtkOldRank, NewAtkRank, Result])),
            NewFightResult = FightResult#sky_ladder_result{reward = AllRewards},
            case Result of
                ?COMBAT_RESULT_WIN ->
                    notice_msg(RoleId, GuildName, RoleName, FightResult),
                    notice_mail(RoleId, GuildName, RoleName, FightResult);
                _ -> skip
            end,
            sys_conn:pack_send(24307, {NewFightResult, TargetName, HurtStatistics, ReplayId}),
            log(NewRole, CombatResult, F, NewFightResult),
            push(NewRole),
            push_list(NewRole, 0),
            push_combat_num(NewRole),
            {ok, NewRole};
        skip ->
            CommonReward = case Result of
                               ?COMBAT_RESULT_WIN -> ?sky_ladder_win_reward;
                               _ -> ?sky_ladder_lose_reward
                           end,
            GL = format:val_to_gain(CommonReward, sky_ladder_combat),
            Role1 = case role_gain:do_notice(Role, GL) of
                        {false, _} -> Role;
                        {ok, RoleT} -> RoleT
                    end,
            RefList = match(Role1),
            NewRole = Role1#role{m_sky_ladder = MSkyLadder#m_sky_ladder{ref_list = RefList, merge_index = 0}},
            log:save(join, {NewRole, ?LS("功能玩法"), ?LS("跨服天梯")}),
            log:log_gain(GL, Role, NewRole, ?log_sky_ladder, util:fbin("挑战过程中结束了天梯，胜负情况~w", [Result])),
            notice:alert(?T("本赛季天梯已结束")),
            push(NewRole),
            push_list(NewRole, 0),
            push_combat_num(NewRole),
            {ok, NewRole};
        Err ->
            ?ERR("[~ts]战斗结束，上报战斗结果错误[Err:~w]", [Role#role.name, Err]),
            {ok, Role}
    end.

log(Role = #role{id = RoleId = {_, ReplaySrvId}, name = Name, lev = Lev, sex = Sex, face_id = Face, m_avatar = #m_avatar{used = AvatarId}, power = Power},
        #combat_result{replay_id = ReplayId, result = Result},
        #sky_ladder_f{robot_id = RobotId, id = BRoleId = {_, BSrvId}, name = BName, lev = BLev, sex = BSex, face = BFace, avatar_id = BAvatarId, power = BPower, face_update_time = BFaceUpdateTime, face_file = BFaceFile},
        #sky_ladder_result{atk_rank = AtkRank, def_rank = DefRank, atk_change_rank = AtkChangeRank, def_old_rank = DefOldRank, atk_old_rank = AtkOldRank}) ->
    Now = date:unixtime(),
    Ret = util:if_true(Result =:= ?COMBAT_RESULT_WIN, 1, 2),
    AtkRankType = util:if_true(AtkChangeRank > 0, 1, 0),
    ALog = #sky_ladder_pk_log{rid = BRoleId, name = BName, lev = BLev, sex = BSex, face = BFace, avatar_id = BAvatarId, power = BPower, ret = Ret, replay_id = ReplayId, rank_type = AtkRankType, rank = AtkRank, time = Now, old_rank = AtkOldRank, enemy_old_rank = DefOldRank, face_update_time = BFaceUpdateTime, face_file = BFaceFile},
    {_, FaceFile, FaceUpdateTime} = role_face:face_info(Role),
    sky_ladder_mgr:send_info(sky_ladder_mgr, info, [{add_log, RoleId, Name, Face, ALog, ReplaySrvId, FaceUpdateTime, FaceFile}]),
    case RobotId of
        0 ->
            BRet = util:if_true(Result =:= ?COMBAT_RESULT_WIN, 2, 1),
            DefRankType = util:if_true(AtkRankType =:= 1, 2, 0),
            BLog = #sky_ladder_pk_log{rid = RoleId, name = Name, lev = Lev, sex = Sex, face = Face, avatar_id = AvatarId, power = Power, type = 2, ret = BRet, replay_id = ReplayId, rank_type = DefRankType, rank = DefRank, time = Now, old_rank = DefOldRank, enemy_old_rank = AtkOldRank, face_update_time = FaceUpdateTime, face_file = FaceFile},
            cluster_lib:cast(BSrvId, var, acc_role_var, [BRoleId, other, ?var_role_var_sky_ladder_def_lose, 0]),
            role:pack_send(BRoleId, 24314, {1}),
            sky_ladder_mgr:send_info(sky_ladder_mgr, info, [{add_log, BRoleId, BName, BFace, BLog, ReplaySrvId, FaceUpdateTime, FaceFile}]);
        _ -> skip
    end;
log(_Role, _CombatResult, _SkyLadderF, _FightResult) ->
    ?ERR("角色[~ts]写日志失败 get_fight=~w", [_Role#role.name, _SkyLadderF]).

%% 一键挑战
-spec auto_combat(#role{}) -> {ok, #role{}} | {false, binary()}.
auto_combat(#role{m_sky_ladder = #m_sky_ladder{can_combat_num = 0}}) ->
    {false, ?T("挑战次数不足")};
auto_combat(Role = #role{m_sky_ladder = MSkyLadder = #m_sky_ladder{can_combat_num = CanCombatNum, acc_combat_num = AccCombatNum}}) ->
    Now = date:unixtime(),
    case check_can_combat([is_open, lev, combat_type, arena], Role, #{now => Now}) of
        ok ->
            Rewards = sky_ladder_data:get_const(swap_times),
            GL = format:val_to_gain(Rewards, sky_ladder_combat),
            case role_gain:do_notice(Role, GL) of
                {false, #gain{msg = Msg}} ->
                    {false, Msg};
                {ok, Role1} ->
                    NRole = Role1#role{m_sky_ladder = MSkyLadder#m_sky_ladder{can_combat_num = CanCombatNum - 1, acc_combat_num = AccCombatNum + 1}},
                    log:log_gain(GL, Role, NRole, ?log_sky_ladder, ?T("跨服天梯一键挑战")),
                    push(NRole),
                    push_combat_num(NRole),
                    NewRole2 = role_trigger:fire([#evt_cross_server_ladder{}, #evt_sky_ladder_win{}], NRole),
                    {ok, NewRole2}
            end;
        {false, Msg} ->
            {false, Msg}
    end.

%% @doc 计算最佳排名奖励，第一次到达最佳的排名时，
calc_best_rank_reward(BestRank, 0) ->   %% 排名外的
    MaxRank = ?sky_ladder_best_rank_max,
    do_calc_best_rank_reward(BestRank, MaxRank + 1, []);
calc_best_rank_reward(BestRank, OldBestRank) ->
    do_calc_best_rank_reward(BestRank, OldBestRank, []).
do_calc_best_rank_reward(BestRank, OldBestRank, L) when BestRank >= OldBestRank -> L;
do_calc_best_rank_reward(BestRank, OldBestRank, L) ->
    case sky_ladder_data:best_rank_reward(BestRank) of
        {_MinRank, MaxRank, Reward} ->
            case OldBestRank > MaxRank of
                true ->
                    RewardCount = MaxRank - BestRank + 1,
                    NewReward = [{IdT, NumT * RewardCount} || {IdT, NumT} <- Reward],
                    NewL = item_lib:merge(NewReward, L),
                    do_calc_best_rank_reward(MaxRank + 1, OldBestRank, NewL);
                _ ->
                    RewardCount = OldBestRank - BestRank,
                    NewReward = [{IdT, NumT * RewardCount} || {IdT, NumT} <- Reward],
                    NewL = item_lib:merge(NewReward, L),
                    NewL
            end;
        _ ->
            L
    end.

%% @doc 功能开放判断
-spec check_open(#role{}) -> true | false.
check_open(#role{lev = Lev}) ->
    Lev >= sky_ladder_data:get_const(join_min_lev) andalso sky_ladder_mgr:is_open().

%% @doc 初始刷新列表处理
-spec init_refresh_list(#role{}) -> #role{}.
init_refresh_list(Role = #role{m_sky_ladder = MSkyLadder = #m_sky_ladder{ref_list = []}}) ->
    case check_open(Role) of
        true ->
            EndTime = sky_ladder_mgr:end_time(),
            RefList = match(Role),
            Role#role{m_sky_ladder = MSkyLadder#m_sky_ladder{ref_list = RefList, season_idx = EndTime, merge_index = 0}};
        _ ->
            NewRefList = rand_look(),
            Role#role{m_sky_ladder = MSkyLadder#m_sky_ladder{ref_list = NewRefList, merge_index = 0}}
    end;
init_refresh_list(Role = #role{m_sky_ladder = MSkyLadder = #m_sky_ladder{ref_list = RefList, season_idx = OldEndTime}}) ->  %% 更新排名阵容数据
    case check_open(Role) of
        true ->
            EndTime = sky_ladder_mgr:end_time(),
            Now = date:unixtime(),
            case RefList of
                [#sky_ladder_f{id = {0, <<>>}} | _] ->
                    NewRefList = match(Role),
                    Role#role{m_sky_ladder = MSkyLadder#m_sky_ladder{ref_list = NewRefList, season_idx = EndTime, merge_index = 0}};
                [#sky_ladder_f{} | _] when Now > OldEndTime ->  %% 赛季更换，重头再来
                    NewRefList = match(Role),
                    Role#role{m_sky_ladder = MSkyLadder#m_sky_ladder{ref_list = NewRefList, season_idx = EndTime, merge_index = 0}};
                [#sky_ladder_f{} | _] ->
                    NewRefList = update_list(Role, RefList),
                    Role#role{m_sky_ladder = MSkyLadder#m_sky_ladder{ref_list = NewRefList}};
                _ ->
                    NewRefList = match(Role),
                    Role#role{m_sky_ladder = MSkyLadder#m_sky_ladder{ref_list = NewRefList, season_idx = EndTime}}
            end;
        _ ->
            NewRefList = case rand_look(RefList, []) of
                             [] -> RefList;
                             I -> I
                         end,
            Role#role{m_sky_ladder = MSkyLadder#m_sky_ladder{ref_list = NewRefList, merge_index = 0}}
    end.

%% @doc 更新排名
update_list(Role, RefList) ->
    case sky_ladder_mgr:send_call(?MODULE, do_update_list, [RefList]) of
        {false, Msg} ->
            ?ERR("更新天梯数据列表失败[~ts][~w]", [Msg, RefList]),
            RefList;
        L = [_ | _] ->
            Fun = fun(SLF = #sky_ladder_f{robot_id = RobotId}, Acc) when RobotId > 0 ->
                #{partners := PL, formation := FormationType, hallows := {HallowsId, _, _}} = robot:get(Role, RobotId, #{max_num => 5}),
                {PosInfo, AllPower} = enemy_partner_robot_info(PL, [], 0),
                NewSLF = SLF#sky_ladder_f{pos_info = PosInfo, formation_type = FormationType, hallows_id = HallowsId, power = AllPower},
                [NewSLF | Acc];
                (SLF = #sky_ladder_f{}, Acc) ->
                    [SLF | Acc]
                  end,
            NewL = lists:foldl(Fun, [], L),
            NewL
    end.

%% @doc 更新列表
-spec do_update_list(list()) -> list().
do_update_list(RefList) ->
    do_update_list(RefList, []).
do_update_list([], NewL) ->
    NewL;
do_update_list([F = #sky_ladder_f{} | Rest], L) ->
    NewF = do_update_list(F, L),
    do_update_list(Rest, [NewF | L]);
do_update_list(F = #sky_ladder_f{idx = Idx, id = Id}, _) ->
    case sky_ladder_lib:get_role(Id) of
        {ok, R} ->
            case gen_sky_ladder_f(Idx, R) of
                NewF = #sky_ladder_f{} ->
                    NewF;
                _ -> F
            end;
        _ -> F
    end.

%% @doc 刷新列表处理
-spec refresh_list(#role{}) -> {ok, #role{}} | {false, binary()}.
refresh_list(Role = #role{id = RoleId, m_sky_ladder = MSkyLadder = #m_sky_ladder{ref_time = RefTime}}) ->
    Now = date:unixtime(),
    case sky_ladder_mgr:is_open() of
        false ->
            {false, ?T("每周六00:00开启天梯争霸")};
        _ ->
            case Now >= RefTime of
                false ->
                    {false, ?T("刷新冷却中，请稍等")};
                true ->
                    NewRank = sky_ladder:role_rank(RoleId),
                    RefList = match(Role),
                    NewRefTime = Now + sky_ladder_data:get_const(refresh_time),
                    NRole = Role#role{m_sky_ladder = MSkyLadder#m_sky_ladder{ref_list = RefList, ref_time = NewRefTime, merge_index = NewRank}},
                    push(NRole),
                    push_list(NRole, 0),
                    {ok, NRole}
            end
    end.

rand_look() ->
    Looks = sky_ladder_data:get_const(robot_body),
    Acc = [#sky_ladder_f{idx = Idx, look = util:rand_list(Looks)}  || Idx <- lists:seq(1, 5)],
    Acc.

rand_look([], Acc) -> Acc;
rand_look([#sky_ladder_f{id = {0, <<>>}}| _], Acc) ->
    Acc;
rand_look([#sky_ladder_f{idx = Idx} | T], Acc) ->
    Looks = sky_ladder_data:get_const(robot_body),
    NewSLF = #sky_ladder_f{idx = Idx, look = util:rand_list(Looks)},
    rand_look(T, [NewSLF | Acc]);
rand_look(_, _) ->
    rand_look().

match(Role) ->
    case check_open(Role) of
        true ->
            case sky_ladder_mgr:send_call(?MODULE, do_match, [Role#role.id]) of
                {false, Msg} ->
                    ?ERR("[~ts]跨服天梯匹配出错[~ts]", [Role#role.name, Msg]),
                    [];
                L = [_ | _] ->
                    Fun = fun(SLF = #sky_ladder_f{robot_id = RobotId}, Acc) when RobotId > 0 ->
                        #{partners := PL, formation := FormationType, hallows := {HallowsId, _, _}} = robot:get(Role, RobotId, #{max_num => 5}),
                        {PosInfo, AllPower} = enemy_partner_robot_info(PL, [], 0),
                        NewSLF = SLF#sky_ladder_f{pos_info = PosInfo, formation_type = FormationType, hallows_id = HallowsId, power = AllPower},
                        [NewSLF | Acc];
                        (SLF = #sky_ladder_f{}, Acc) ->
                            [SLF | Acc]
                          end,
                    NewL = lists:foldl(Fun, [], L),
                    NewL;
                _ERR ->
                    ?ERR("[~ts]跨服天梯匹配出错[~w]", [Role#role.name, _ERR]),
                    []
            end;
        _ ->
            rand_look()
    end.

match_one(Role, Idx) ->
    case check_open(Role) of
        true ->
            case sky_ladder_mgr:send_call(?MODULE, do_match, [Role#role.id, Idx]) of
                {false, Msg} ->
                    ?ERR("[~ts]跨服天梯匹配出错[~ts]", [Role#role.name, Msg]),
                    [];
                L = [_ | _] ->
                    Fun = fun(SLF = #sky_ladder_f{robot_id = RobotId}, Acc) when RobotId > 0 ->
                            #{partners := PL, formation := FormationType, hallows := {HallowsId, _, _}} = robot:get(Role, RobotId, #{max_num => 5}),
                            {PosInfo, AllPower} = enemy_partner_robot_info(PL, [], 0),
                            NewSLF = SLF#sky_ladder_f{pos_info = PosInfo, formation_type = FormationType, hallows_id = HallowsId, power = AllPower},
                            [NewSLF | Acc];
                        (SLF = #sky_ladder_f{}, Acc) ->
                            [SLF | Acc]
                    end,
                    NewL = lists:foldl(Fun, [], L),
                    NewL;
                _ERR ->
                    ?ERR("[~ts]跨服天梯匹配出错[~ts]", [Role#role.name, _ERR]),
                    []
            end;
        _ ->
            rand_look()
    end.

%% 跨服执行匹配操作
-spec do_match(role_id()) -> list().
do_match(RoleId) ->
    Rank = sky_ladder_lib:role_rank(RoleId),
    RankRangL = sky_ladder_data:match_rank(Rank),
    do_match_(5, Rank, RankRangL, []).

%% 只匹配一个变化的伙伴
do_match(RoleId, Idx) ->
    Rank = sky_ladder_lib:role_rank(RoleId),
    RankRangL = sky_ladder_data:match_rank(Rank),
    {MaxRank, MinRank} = lists:nth(Idx, RankRangL),
    ORank = util:rand(MinRank, MaxRank),
    ERank = util:if_true(ORank =:= Rank, ORank + 1, ORank),
    case sky_ladder_lib:rank_role(ERank) of
        {ok, SkyRole = #sky_ladder_role{}}->
            case gen_sky_ladder_f(Idx, SkyRole) of
                F = #sky_ladder_f{} ->
                    [F];
                _ ->
                    []
            end;
        _ ->
            []
    end.

do_match_(0, _, _, L) ->
    L;
do_match_(Idx, Rank, RankRangL, L) ->
    {MaxRank, MinRank} = lists:nth(Idx, RankRangL),
    ORank = util:rand(MinRank, MaxRank),
    ERank = util:if_true(ORank =:= Rank, ORank + 1, ORank),
    case sky_ladder_lib:rank_role(ERank) of
        {ok, SkyRole = #sky_ladder_role{}}->
            case gen_sky_ladder_f(Idx, SkyRole) of
                F = #sky_ladder_f{} ->
                    do_match_(Idx - 1, Rank, RankRangL, [F | L]);
                _ ->
                    do_match_(Idx - 1, Rank, RankRangL, L)
            end;
        _ ->
            do_match_(Idx - 1, Rank, RankRangL, L)
    end.

gen_sky_ladder_f(Idx, #sky_ladder_role{id = TarRoleId, name = Name, lev = Lev, sex = Sex, face = Face, power = Power, rank = Rank, robot_unit = RobotId, lookid = LookId}) when RobotId > 0 ->
    #sky_ladder_f{idx = Idx, id = TarRoleId, name = Name, lev = Lev, sex = Sex, face = Face, look = LookId, power = Power, rank = Rank, robot_id = RobotId};
gen_sky_ladder_f(Idx, #sky_ladder_role{vip = VipLev, id = TarRoleId, name = Name, gname = GName, lev = Lev, sex = Sex, face = Face, rank = Rank, lookid = Look, avatar_id = AvatarId}) ->
    case role_robot:get_role(TarRoleId) of
        {ok, Robot = #role_robot{partners = Partners, face_file = FaceFile, face_update_time = FaceUpdateTime}} ->
            #formation_sys{type = FormationType, pos_info = PosInfo} = formation:get_sys_formation(Robot, ?FORMATION_SYS_TYPE_SKY_LADDER),
            FormationLev = formation_lib:get_formation_lev(Robot, FormationType),
            PList = gen_sky_ladder_f_pos(PosInfo, Partners),
            NewPower = lists:sum([PtnPower || #sky_ladder_f_pos{power = PtnPower} <- PList]),
            ?DEBUG("成功匹配到玩家:~ts==idx:~w power:~w rank:~w pos_info:~w", [Name, Idx, NewPower, Rank, PosInfo]),
            #sky_ladder_f{id = TarRoleId, name = Name, gname = GName, idx = Idx, lev = Lev, vip_lev = VipLev, sex = Sex, face = Face, avatar_id = AvatarId, look = Look, power = NewPower, rank = Rank, formation_type = FormationType, formation_lev = FormationLev, pos_info = PList, face_file = FaceFile, face_update_time = FaceUpdateTime};
        _ ->
            false
    end.

gen_sky_ladder_f_pos(PosInfo, Partners) ->
    Fun = fun(#formation_pos{pos = Pos, id = PId}) ->
        #partner{bid = Bid, lev = PLev, break_lev = BreakLev, use_skin = UseSkin, star = Star, power = PtnPower, all_attr = #attr{speed = Speed, atk = Atk, def = Def, hp_max = HpMax}} = lists:keyfind(PId, #partner.id, Partners),
        #sky_ladder_f_pos{pos = Pos, id = PId, bid = Bid, break_lev = BreakLev, lev = PLev, use_skin = UseSkin, star = Star, power = PtnPower, speed = Speed, atk = Atk, def = Def, hp = HpMax}
          end,
    [Fun(I) || I <- PosInfo].

%% 获取挑战对象信息
-spec get_target_info(#role{}, role_id()) ->  {ok, tuple()} | {false, binary()}.
get_target_info(#role{m_sky_ladder = #m_sky_ladder{ref_list = RefList}}, TarRoleId) ->
    case lists:keyfind(TarRoleId, #sky_ladder_f.id, RefList) of
        #sky_ladder_f{id = {Rid, SrvId}, name = Name, gname = GName, lev = Lev, vip_lev = VipLev, face = Face, avatar_id = AvatarId, sex = Sex, power = Power, formation_type = FormationType, formation_lev = FormationLev, rank = Rank, pos_info = PosInfo, face_update_time = FaceUpdateTime, face_file = FaceFile} ->
            PList = [{Pos, Id, Bid, PLev, UseSkin, Star, IsRobot} || #sky_ladder_f_pos{id = Id, pos = Pos, bid = Bid, lev = PLev, use_skin = UseSkin, star = Star, is_robot = IsRobot} <- PosInfo],
            {ok, {Rid, SrvId, Name, Lev, VipLev, Face, Sex, Power, Rank, GName, AvatarId, FormationType, FormationLev, PList, FaceUpdateTime, FaceFile}};
        _ ->
            {false, ?T("目标不在列表中")}
    end.

%% @doc 购买挑战次数
-spec buy_combat_num(#role{}) -> {ok, #role{}} | {false, binary()}.
buy_combat_num(Role = #role{m_sky_ladder = MSkyLadder = #m_sky_ladder{buy_combat_num = BuyCombatNum, can_combat_num = CanCombatNum}, m_vip = #m_vip{lev = VipLev}}) ->
    case sky_ladder_mgr:is_open() of
        false ->
            {false, ?T("每周六00:00开启天梯争霸")};
        _ ->
            case sky_ladder_data:buy_num(BuyCombatNum + 1) of
                #{vip := NeedVipLev} when NeedVipLev > VipLev ->
                    {false, ?T("VIP等级不足")};
                #{cost := Cost} ->
                    GL = format:val_to_loss([{?assets_gold, Cost}], sky_ladder),
                    case role_gain:do(Role, GL) of
                        {false, #loss{msg = Msg}} ->
                            {false, Msg};
                        {ok, Role1} ->
                            NRole = Role1#role{m_sky_ladder = MSkyLadder#m_sky_ladder{buy_combat_num = BuyCombatNum + 1, can_combat_num = CanCombatNum + 1}},
                            log:log_gain(GL, Role, NRole, ?log_sky_ladder, util:fbin("购买次数num:~w", [BuyCombatNum + 1])),
                            push(NRole),
                            push_combat_num(NRole),
                            {ok, NRole}
                    end;
                _ ->
                    {false, ?T("今天购买次数已用完")}
            end
    end.

%% @doc 去除冷却时间
-spec buy_combat_time(#role{}) -> {ok, #role{}} | {false, binary()}.
buy_combat_time(Role = #role{m_sky_ladder = MSkyLadder = #m_sky_ladder{combat_time = CombatTime}}) ->
    Now = date:unixtime(),
    case Now >= CombatTime of
        true ->
            {false, ?T("无冷却时间")};
        _ ->
            Loss = sky_ladder_data:get_const(battle_offcd),
            GL = format:val_to_loss(Loss, sky_ladder),
            case role_gain:do(Role, GL) of
                {false, #loss{msg = Msg}} ->
                    {false, Msg};
                {ok, Role1} ->
                    NRole = Role1#role{m_sky_ladder = MSkyLadder#m_sky_ladder{combat_time = 0}},
                    log:log_gain(GL, Role, NRole, ?log_sky_ladder, ?T("冷却时间购买")),
                    push(NRole),
                    {ok, NRole}
            end
    end.

%% @doc 机器人防卫者的防守阵容
enemy_partner_robot_info([], Acc, Power) -> {Acc, Power};
enemy_partner_robot_info([#partner{id = PId, bid = Bid, lev = PLev,  star = Star, power = Power, break_lev = BreakLev} | Rest], Acc, AllPower) ->
    Data = #sky_ladder_f_pos{pos = PId, id = PId, bid = Bid, lev = PLev, is_robot = ?true, star = Star, power = Power, break_lev = BreakLev},
    NewAcc = [Data | Acc],
    enemy_partner_robot_info(Rest, NewAcc, AllPower + Power).

%% @doc 推送基本信息
-spec push(#role{}) -> ok.
push(#role{id = RoleId, m_sky_ladder = #m_sky_ladder{best_rank = BestRank, can_combat_num = CanCombatNum, buy_combat_num = BuyCombatNum, ref_time = RefTime}}) ->
    Rank = sky_ladder:role_rank(RoleId),
    EndTime = sky_ladder_mgr:end_time(),
    sys_conn:pack_send(24300, {Rank, BestRank, CanCombatNum, BuyCombatNum, RefTime, EndTime}),
    ok.

%% @doc 推送是否开启信息
-spec push_open(#role{}) -> ok.
push_open(_Role) ->
    IsOpen = sky_ladder_mgr:is_open(),
    sys_conn:pack_send(24312, {util:if_true(IsOpen, ?true, ?false)}),
    ok.

%% 推送是否挑战次数红点
-spec push_combat_num(#role{}) -> ok.
push_combat_num(Role = #role{m_sky_ladder = #m_sky_ladder{can_combat_num = CanCombatNum}}) ->
    case check_can_combat([is_open, lev, arena], Role, #{}) of
        ok ->
            case CanCombatNum > 0 of
                true -> sys_conn:pack_send(24317, {?true});
                _ -> sys_conn:pack_send(24317, {?false})
            end;
        _ ->
            sys_conn:pack_send(24317, {?false})
    end,
    ok.

%% 推送是否可膜拜
-spec push_can_worship(#role{}) -> ok.
push_can_worship(Role = #role{lev = Lev}) ->
    case Lev >= sky_ladder_data:get_const(join_min_lev) of
        true ->
            L = sky_ladder:hero_hall(),
            WL = [role_misc:worship_status(Role, TarRoleId, ?role_worship_type_sky_ladder) || #sky_ladder_role{id = TarRoleId = {_, SrvId}} <- L, SrvId =/= <<"robot">>],
            case lists:member(0, WL) of
                true -> sys_conn:pack_send(24313, {?true});
                _ -> sys_conn:pack_send(24313, {?false})
            end;
        _ ->
            skip
    end,
    ok.

%% @doc 推送挑战列表
-spec push_list(#role{}, non_neg_integer()) -> ok.
push_list(#role{m_sky_ladder = #m_sky_ladder{ref_list = RefList}}, Type) ->
    sys_conn:pack_send(24301, {RefList, Type}),
    ok.

push_list(#role{m_sky_ladder = #m_sky_ladder{ref_list = RefList}}, Type, TarRoleId) ->
    case lists:keyfind(TarRoleId, #sky_ladder_f.id ,RefList) of
        false -> skip;
        NewF -> sys_conn:pack_send(24301, {[NewF], Type})
    end,
    ok.

%% @doc 推送防守失败信息
-spec push_def_lose(#role{}) -> ok.
push_def_lose(#role{id =RoleId}) ->
    N = var:get_role_var(RoleId, other, ?var_role_var_sky_ladder_def_lose, 0),
    Flag = util:if_true(N > 0, 1, 0),
    sys_conn:pack_send(24314, {Flag}),
    ok.

%% @doc 跨服获取排名
-spec get_log(role_id() | pos_integer()) -> #sky_ladder_role_log{}.
get_log(RoleId) ->
    case sky_ladder_mgr:send_call(sky_ladder_lib, get_log, [RoleId]) of
        {false, Msg} ->
            ?ERR("跨服天梯获取[~w]日志出错[~ts]", [RoleId, Msg]),
            #sky_ladder_role_log{};
        L = #sky_ladder_role_log{} ->
            L;
        _ ->
            #sky_ladder_role_log{}
    end.

%% @doc 跨服获取排名
-spec role_rank(role_id()) -> Rank::non_neg_integer().
role_rank(RoleId) ->
    case sky_ladder_mgr:send_call(sky_ladder_lib, role_rank, [RoleId]) of
        {false, Msg} ->
            ?INFO("跨服天梯获取[~w]排名出错[~ts]", [RoleId, Msg]),
            0;
        Rank when is_integer(Rank) ->
            Rank;
        _ ->
            0
    end.

%% @doc 跨服获取排行榜
-spec list_rank(Num::pos_integer()) -> [#sky_ladder_role{}].
list_rank(Num) ->
    case sky_ladder_mgr:send_call(sky_ladder_lib, list_rank, [Num]) of
        {false, Msg} ->
            ?ERR("跨服天梯获取排行榜出错[~ts]", [Msg]),
            [];
        L when is_list(L)-> L;
        _ -> []
    end.

%% @doc 跨服获取英雄榜
-spec hero_hall() -> [#sky_ladder_role{}].
hero_hall() ->
    HistoryHall = sys_env:get(sky_ladder_hero_hall, []),
    case sky_ladder_mgr:is_open() orelse HistoryHall =:= [] of
        true ->
            case sky_ladder_mgr:send_call(sky_ladder_lib, hero_hall, []) of
                {false, Msg} ->
                    ?ERR("跨服天梯获取英雄榜出错[~ts]", [Msg]),
                    [];
                L when is_list(L)-> L;
                _ -> []
            end;
        _ ->
            sky_ladder_mgr:role_ver(HistoryHall)
    end.

%% @doc 设置阵法
-spec set_formation(#role{}, #formation_sys{}) -> {false, binary()} | {ok, #role{}}.
set_formation(Role, FormationSys) ->
    {ok, NRole} = formation:save_sys_formation(Role, FormationSys),
    sky_ladder_mgr:sync_role(NRole, all),
    role_robot:sync_role(NRole),
    {ok, NRole}.

%% 传闻处理
notice_msg(RoleId, GuildName, Name, #sky_ladder_result{id = DefId, def_name = DefName, atk_old_rank = AtkOldRank, def_old_rank = DefOldRank, atk_cont_win = ContWin}) ->
    case DefOldRank =/= 0 andalso DefOldRank =< 3 andalso AtkOldRank > DefOldRank of
        true ->
            case GuildName of
                <<>> ->
                    notice:broadcast(rumor_left_top, color:msg(?T("~ts在跨服天梯中击败排名第~ts的~ts ，新的强者诞生了！~ts"), [{kf_name,RoleId,Name}, {green, DefOldRank}, {name,DefId,DefName}, {href, {?click_type_sky_ladder, green, [], ?T("【我要挑战】")}}]));
                _ ->
                    notice:broadcast(rumor_left_top, color:msg(?T("来自~ts的~ts在跨服天梯中击败排名第~ts的~ts ，新的强者诞生了！~ts"), [{kf_name,RoleId,GuildName}, {name,RoleId,Name}, {green, DefOldRank}, {name,DefId,DefName}, {href, {?click_type_sky_ladder, green, [], ?T("【我要挑战】")}}]))
            end;
        _ ->
            case ContWin >= 5 andalso (ContWin rem 5) =:= 0 of
                true ->
                    case GuildName of
                        <<>> ->
                            notice:broadcast(rumor_left_top, color:msg(?T("~ts在跨服天梯中已连胜~ts场，已经没人能阻挡他的步伐了！~ts"), [{kf_name,RoleId,Name},{green, ContWin}, {href, {?click_type_sky_ladder, green, [], ?T("【我要挑战】")}}]));
                        _ ->
                            notice:broadcast(rumor_left_top, color:msg(?T("来自~ts的~ts在跨服天梯中已连胜~ts场，已经没人能阻挡他的步伐了！~ts"), [{kf_name,RoleId,GuildName}, {name,RoleId,Name},{green, ContWin}, {href, {?click_type_sky_ladder, green, [], ?T("【我要挑战】")}}]))
                    end;
                _ ->
                    case DefOldRank =/= 0 andalso DefOldRank =< 10 andalso AtkOldRank > DefOldRank of
                        true ->
                            case GuildName of
                                <<>> ->
                                    notice:broadcast(rumor_left_top, color:msg(?T("登峰造极境，~ts在跨服天梯中成功达到第~ts名！~ts"), [{kf_name,RoleId,Name},{green, DefOldRank}, {href, {?click_type_sky_ladder, green, [], ?T("【我要挑战】")}}]));
                                _ ->
                                    notice:broadcast(rumor_left_top, color:msg(?T("登峰造极境，来自~ts的~ts在跨服天梯中成功达到第~ts名！~ts"), [{kf_name,RoleId,GuildName}, {name,RoleId,Name},{green, DefOldRank}, {href, {?click_type_sky_ladder, green, [], ?T("【我要挑战】")}}]))
                            end;
                        _ ->
                            skip
                    end
            end
    end.

notice_mail(RoleId, GuildName, Name, #sky_ladder_result{id = DefId, def_old_rank = DefOldRank, def_rank = DefRank}) ->
    case DefOldRank =/= 0 andalso DefOldRank =< 20 andalso DefRank > DefOldRank of
        true ->
            case DefId of
                {_, <<"robot">>} ->
                    skip;
                _ ->
                    case GuildName of
                        <<>> ->
                            mail:send(DefId, {?T("天梯名次变更通知"), color:msg(?T("亲爱的冒险者大人：\n     你受到~ts的挑战，排名下降至~ts名。让我们重整旗鼓，继续前进吧。"), [{kf_name,RoleId,Name}, {green, DefRank}]), [], [], ?mail_remark_sky_ladder});
                        _ ->
                            mail:send(DefId, {?T("天梯名次变更通知"), color:msg(?T("亲爱的冒险者大人：\n     你受到来自~ts的~ts的挑战，排名下降至~ts名。让我们重整旗鼓，继续前进吧。"), [{kf_name,RoleId,GuildName}, {name,RoleId,Name}, {green, DefRank}]), [], [], ?mail_remark_sky_ladder})
                    end,
                    ok
            end;
        _ ->
            skip
    end,
    ok.

%% @doc 获取挑战玩家英雄信息
-spec find_partner(#role{}, role_id(), pos_integer()) -> ok | {false, binary()}.
find_partner(Role = #role{m_sky_ladder = #m_sky_ladder{ref_list = RefList}}, TarRoleId, Pos) ->
    case lists:keyfind(TarRoleId, #sky_ladder_f.id, RefList) of
        #sky_ladder_f{robot_id = RobotId, pos_info = PosInfo} when RobotId > 0 ->
            case lists:keyfind(Pos, #sky_ladder_f_pos.pos, PosInfo) of
                #sky_ladder_f_pos{id = Id} ->
                    case robot:find(Role, RobotId, Id, #{}) of
                        P = #partner{} ->
                            sys_conn:pack_send(11061, partner_share:to_share_data(Role, P)),
                            ok;
                        _ ->
                            {false, ?T("英雄不存在了")}
                    end;
                _ ->
                    {false, ?T("英雄不存在了")}
            end;
        #sky_ladder_f{pos_info = PosInfo} ->
            case lists:keyfind(Pos, #sky_ladder_f_pos.pos, PosInfo) of
                #sky_ladder_f_pos{id = PId} ->
                    case role_robot:get_role(TarRoleId) of
                        {ok, #role_robot{partners = Partners}} ->
                            case lists:keyfind(PId, #partner.id, Partners) of
                                P = #partner{} ->
                                    sys_conn:pack_send(11061, partner_share:to_share_data(Role, P)),
                                    ok;
                                _ ->
                                    {false, ?T("获取对方数据失败")}
                            end;
                        _ ->
                            {false, ?T("获取对方数据失败")}
                    end;
                _ ->
                    {false, ?T("英雄不存在了")}
            end;
        _ ->
            {false, ?T("目标不在列表中")}
    end.

%% 双方排名是否在可挑战范围内
-spec is_match_range(pos_integer(), pos_integer()) -> boolean().
is_match_range(MyRank, TarRank) ->
    MatchList = sky_ladder_data:match_rank(MyRank),
    Fun = fun({MaxRank, MinRank}) ->
            TarRank >= MinRank andalso TarRank =< MaxRank
          end,
    lists:any(Fun, MatchList).
