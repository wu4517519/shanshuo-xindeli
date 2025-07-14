%%----------------------------------------------------
%% 矿战
%%
%% @author 
%%----------------------------------------------------
-module(adventure_mine).
-export([
    ready/1
    ,combat/4
    ,combat_over/4
    ,push_floor/3
    ,push_room/3
    ,save_formation/6
    ,push_round_reward/1
    ,get_round_reward/2
    ,push_log/1
    ,push_log/3
    ,give_up/3
    ,push_my_owned/1
    ,buy_miner/4
    ,buy_count/1
    ,push_back_atk/2
    ,mail_round_reward/1
]).
-include("common.hrl").
-include("role.hrl").
-include("adventure.hrl").
-include("adventure_mine.hrl").
-include("formation.hrl").
-include("partner.hrl").
-include("combat.hrl").
-include("log.hrl").
-include("gain.hrl").
-include("vip.hrl").
-include("assets.hrl").
-include("trigger.hrl").
-include("var.hrl").
-include("link.hrl").

%% 离线灯泡
ready(#role{id = RoleId, link = #link{conn_pid = ConnPid}}) ->
    case var:get_role_var(RoleId, other, ?var_role_var_adventure_mine_def, 0) of
        N when N > 0 ->
            notice_below:send(ConnPid, mine_defeat);
        _ ->
            skip
    end,
    ok.

%% 挑战
-spec combat(#role{}, pos_integer(), pos_integer(), pos_integer()) -> {false, bitstring()} | {ok, #role{}}.
combat(Role = #role{id = RoleId}, Floor, RoomId, IsSkip) ->
    case check_can_combat([lev, combat_num, floor], Role, #{floor => Floor}) of
        ok ->
            Pid = adventure_mine_lib:cluster_get_zone_pid(RoleId),
            case adventure_mine_zone:call(Pid, {can_combat, RoleId, Floor, RoomId}) of
                {ok, MineHole = #adventure_mine_hole{role_id = BRoleId, name = TarName, mine_id = MIneId, formation_type = BFormationType}} ->
                    #formation_sys{type = FormationType, pos_info = PosInfo, hallows_id = HallowsId} = formation:get_sys_formation(Role, ?FORMATION_SYS_TYPE_ADVENTURE_MINE_ATK),
                    FightPos = formation_lib:gen_fight_pos(PosInfo, FormationType),
                    AtkGroup0 = combat_lib:gen_fight_objects(Role, FightPos),
                    AtkGroup = sprite_tree:gen_fight_object(Role) ++ hallows_lib:gen_fight_object(Role, HallowsId) ++ AtkGroup0,
                    case gen_def_fight_objects(Role, MineHole) of
                        {ok, DefGroup} ->
                            {ok, CombatRole0} = role_convert:do(combat_role, Role),
                            {CombatRole, IsRobot} =
                                case IsSkip == ?true of
                                    true->
                                        {CombatRole0#combat_role{is_offline = true, watching = 0}, 1};
                                    _ ->
                                        {CombatRole0, 0}
                                end,
                            Args = #{
                                on_role_combat_end => {?MODULE, combat_over, [{Floor, RoomId, BRoleId, TarName, MIneId}]}
                                ,ext_args => [{save_replay, true}, {is_show_panel, false}]
                                ,formation => [{?COMBAT_GROUP_A, FormationType, 0}, {?COMBAT_GROUP_B, BFormationType, 0}]
                                ,target_role_name => TarName, combat_role => CombatRole, is_robot => IsRobot
                            },
                            case combat_lib:start_combat(Role, ?COMBAT_TYPE_ADVENTURE_MINE, AtkGroup, [DefGroup], Args) of
                                {false, Reason} ->
                                    adventure_mine_zone:info(Pid, {unlock_mine, Floor, RoomId}),
                                    {false, Reason};
                                {ok, _ComPid} ->
                                    NRole = role_trigger:fire(#evt_mine_combat{}, Role),
                                    log:save(join, {NRole, ?LS("功能玩法"), ?LS("矿战玩法")}),
                                    {ok, NRole}
                            end;
                        {false, Msg} ->
                            adventure_mine_zone:info(Pid, {unlock_mine, Floor, RoomId}),
                            {false, Msg}
                    end;
                {false, Msg} ->
                    {false, Msg};
                _ ->
                    ?ERR("~ts挑战~w ~w矿战延时", [Role#role.name, Floor, RoomId]),
                    adventure_mine_zone:info(Pid, {unlock_mine, Floor, RoomId}),
                    {false, ?T("网络繁忙，请稍后重试")}
            end;
        {false, Msg} ->
            {false, Msg}
    end.

check_can_combat([lev|Other], Role = #role{lev = Lev}, Cache) ->
    OpenLev = adventure_data:get_const(open_lev),
    case Lev < OpenLev of
        true ->
            {false, ?T("等级不足")};
        _ ->
            check_can_combat(Other, Role, Cache)
    end;
check_can_combat([combat_num|Other], Role = #role{m_adventure = #m_adventure{mine_combat_num = MineCombatNum}}, Cache) ->
    case MineCombatNum =< 0 of
        true ->
            {false, ?T("挑战次数不足")};
        _ ->
            check_can_combat(Other, Role, Cache)
    end;
check_can_combat([floor|Other], Role = #role{m_adventure = #m_adventure{pass_id = MaxId}}, Cache = #{floor := Floor}) ->
    case MaxId < Floor of
        true ->
            {false, ?T("无法挑战尚未探索到的楼层")};
        _ ->
            check_can_combat(Other, Role, Cache)
    end;
check_can_combat([], _Role, _Cache) ->
    ok.

gen_def_fight_objects(Role, #adventure_mine_hole{role_id = TarRoleId = {0, <<>>}, robot_id = RobotId}) -> %% 机器人
    case robot:gen_fight_objects(Role, RobotId, #{}, TarRoleId) of
        [] ->
            ?ERR("~w矿战场景怪配置出错", [RobotId]),
            {false, ?T("获取对方数据失败")};
        DefendList = [_ | _] ->
            {ok, DefendList}
    end;
gen_def_fight_objects(Role, #adventure_mine_hole{role_id = TarRoleId, hallows_id = HallowsId, formation_type = FormationType, defense = PosInfo}) ->
    case role_robot:get_role(TarRoleId) of
        {ok, Robot} ->
            {ok, sprite_tree:gen_fight_object(Robot) ++ hallows_lib:gen_fight_object(Robot, HallowsId) ++ [gen_def_fight_object_(P, FormationType, Robot, Role) || P <- PosInfo]};
        _ ->
            {false, ?T("获取对方数据失败")}
    end.
gen_def_fight_object_(#adventure_mine_pos{pos = Pos, id = PId, bid = Bid, lev = Lev, star = Star, break_lev = BreakLev, power = Power, set_skill = SetSkill, attr = AllAttr, use_skin = UseSkin}, FormationType, Robot = #role_robot{id = RoleId, partners = Partners, name = Name}, Role) ->
    #formation_data{pos = FightPos} = formation_data:get_formation(FormationType),
    Pos1 = list_util:keyfind(Pos, FightPos),
    P = case lists:keyfind(PId, #partner.id, Partners) of
            P0 = #partner{} -> P0;
            _ ->
                ?INFO("玩家[~ts]伙伴已不存在:~w", [Name, Bid]),
                BaseData = #partner_base_data{} = partner_data:get_base(Bid),
                P0 = partner:init_partner(Role, BaseData, PId, Lev, Star),
                P1 = partner_lib:calc_attr(Role, P0#partner{break_lev = BreakLev}),
                P1#partner{all_attr = AllAttr, power = Power, set_skills = SetSkill, use_skin = UseSkin, lev = Lev, star = Star, break_lev = BreakLev}
        end,
    FO1 = partner_lib:gen_fight_object(Robot, 0, P, combat_lib:is_leader(Pos), RoleId, ?true),
    FO1#fight_object{pos = Pos1}.

%% 战斗结束处理
combat_over(Role = #role{id = RoleId, m_adventure = MAdventure = #m_adventure{mine_combat_num = MineCombatNum, mine_round_combat = MineRoundCombat}}, CombatResult = #combat_result{result = Result = ?COMBAT_RESULT_WIN, replay_id = ReplayId, hurt_statistics = HurtStatistics},
        Combat = #combat{target_role_name = TargetName}, {Floor, RoomId, BRoleId, BName, MineId}) ->
    Pid = adventure_mine_lib:cluster_get_zone_pid(RoleId),
    adventure_mine_zone:info(Pid, {unlock_mine_delayed, Floor, RoomId}),
    case adventure_mine_zone:call(Pid, {combat_win, RoleId, Floor, RoomId, ReplayId}) of
        {ok, PlunderItems} ->
            Role1 = Role#role{m_adventure = MAdventure#m_adventure{mine_combat_num = MineCombatNum - 1, mine_round_combat = MineRoundCombat + 1}},
            {ok, NRole, _RewardItems} = drop_lib:gain_combat_drop(Role1, Combat, ?COMBAT_RESULT_WIN, PlunderItems, ?LS("冒险矿战"), util:fbin("挑战层数房间[~w][~w]", [Floor, RoomId])),
            log(NRole, CombatResult, BRoleId, BName, MineId, Floor, RoomId, PlunderItems),
            EndTime = date:unixtime() + adventure_mine_data:get_const(count_down),
            sys_conn:pack_send(20649, {Result, Floor, RoomId, MineCombatNum - 1, PlunderItems, TargetName, HurtStatistics, EndTime}),
            {ok, NRole};
        Err ->
            ?ERR("[~ts]战斗结束，上报战斗结果错误[Err:~w]", [Role#role.name, Err]),
            {ok, Role}
    end;
combat_over(Role = #role{id = RoleId, m_adventure = MAdventure = #m_adventure{mine_combat_num = MineCombatNum, mine_round_combat = MineRoundCombat}}, CombatResult = #combat_result{result = Result, hurt_statistics = HurtStatistics},
        #combat{target_role_name = TargetName}, {Floor, RoomId, BRoleId, BName, MineId}) ->

    Pid = adventure_mine_lib:cluster_get_zone_pid(RoleId),
    adventure_mine_zone:info(Pid, {unlock_mine, Floor, RoomId}),
    NRole = Role#role{m_adventure = MAdventure#m_adventure{mine_combat_num = MineCombatNum - 1, mine_round_combat = MineRoundCombat + 1}},
    log(NRole, CombatResult, BRoleId, BName, MineId, Floor, RoomId, []),
    EndTime = date:unixtime() + adventure_mine_data:get_const(count_down),
    sys_conn:pack_send(20649, {Result, Floor, RoomId, MineCombatNum - 1, [], TargetName, HurtStatistics, EndTime}),
    {ok, NRole}.


%% 战斗记录，只记录防守信息
log(#role{id = RoleId, name = Name, lev = Lev, face_id = Face, arena_power = Power}, #combat_result{replay_id = ReplayId, result = Result},
        BRoleId = {_, BSrvId}, _BName, MineId, Floor, RoomId, LossItems) ->
    Now = date:unixtime(),
%%    Ret = util:if_true(Result =:= ?COMBAT_RESULT_WIN, 1, 2),
%%    ALog = #adventure_mine_log{rid = BRoleId, name = BName, lev = BLev, face = BFace, power = BPower, floor = Floor, room_id = RoomId, ret = Ret, replay_id = ReplayId, loss = LossItems, time = Now},
%%    adventure_mine_mgr:info({add_log, RoleId, ALog}),
    case BSrvId of
        <<>> ->
            skip;
        _ ->
            BRet = util:if_true(Result =:= ?COMBAT_RESULT_WIN, 2, 1),
            BLog = #adventure_mine_log{rid = RoleId, name = Name, lev = Lev, face = Face, power = Power, floor = Floor, room_id = RoomId, mine_id = MineId, type = 2, ret = BRet, replay_id = ReplayId, loss = LossItems, time = Now},
            cluster_lib:cast(BSrvId, adventure_mine_mgr, info, [{add_log, BRoleId, BLog}])
    end.

%% 每层数据
-spec push_floor(#role{}, pos_integer(), pos_integer()) -> ok.
push_floor(Role = #role{id = RoleId, m_adventure = MAdventure = #m_adventure{mine_combat_num = MineCombatNum, mine_buy_count = MineBuyCount}}, Floor, IsNotice) ->
    GroupId = adventure_mine_lib:cluster_get_group_id(RoleId),
    case adventure_mine_lib:cluster_get_adventure_mine_floor_cli(GroupId, Floor) of
        {ok, CliL} ->
            MineNum = adventure_mine_lib:cluster_get_mine_owned_num(RoleId),
            sys_conn:pack_send(20640, {Floor, MineCombatNum, MineNum, CliL, MineBuyCount}),
            Role1 = Role#role{m_adventure = MAdventure#m_adventure{current_id = Floor}},
            Role2 = role_trigger:fire(#evt_enter_adventure_mine{}, Role1),
            NRole = var:set_var(Role2, day, ?var_day_first_adventure_mine, ?false),
            {ok, NRole};
        _ ->
            case IsNotice == 1 of
                true ->
                    notice:alert(?T("冒险家请稍等，新一轮矿战将于几分钟后开启哦"));
                _ ->
                    skip
            end,
            skip
    end.

%% 获取具体矿脉信息
-spec push_room(#role{}, pos_integer(), pos_integer()) -> ok.
push_room(#role{id = RoleId}, Floor, RoomId) ->
    GroupId = adventure_mine_lib:cluster_get_group_id(RoleId),
    case adventure_mine_lib:cluster_get_adventure_mine_hole(GroupId, Floor, RoomId) of
        {ok, MineHole = #adventure_mine_hole{room_id = RoomId, mine_id = MineId, role_id = TRoleId = {TRid, TSrvId}, name = Name, lev = Lev, face = Face, power = Power,
            occupy_time = OccupyTime, formation_type = FormationType, hallows_id = HallowsId}} ->
            #adventure_mine_hook{acc_hook_items = AccHookItems, plunder_count = PlunderCount} = adventure_mine_lib:cluster_get_mine_hook_group(GroupId, Floor, RoomId),
            CliDefense = cli_defense(MineHole),
            CliPlunderCount = util:if_true(RoleId == TRoleId, PlunderCount, max(0, adventure_mine_data:get_const(rob_number) - PlunderCount)),
            MaxFloor = adventure_mine_lib:get_max_floor(RoleId),
            RewardRate = adventure_mine_data:get_plunder_reward(max(0, MaxFloor - Floor)),
            CliAccHookItemsT = if
                                  TRoleId == {0, <<>>} -> adventure_mine_data:get_hole_base_items(MineId);
                                  RoleId == TRoleId -> AccHookItems;
                                  CliPlunderCount > 0 -> [{ItemIdT, util:round(NumT * RewardRate / 1000)} || {ItemIdT, NumT} <- AccHookItems];
                                  true -> []
                              end,
            CliAccHookItems = [{ItemIdT, NumT} || {ItemIdT, NumT} <- CliAccHookItemsT, NumT =/= 0],
            sys_conn:pack_send(20641, {Floor, MineId, TRid, TSrvId, Name, Lev, Face, Power, CliPlunderCount, OccupyTime, CliDefense, CliAccHookItems, FormationType, HallowsId}),
            ok;
        _ ->
            skip
    end.
cli_defense(#adventure_mine_hole{role_id = {0, <<>>}, defense = Defense}) ->
    [{Pos, PId, PBid, PLev, PStar, UseSkin} || #adventure_mine_pos{pos = Pos, id = PId, bid = PBid, lev = PLev, star = PStar, use_skin = UseSkin} <- Defense];
cli_defense(#adventure_mine_hole{role_id = RoleId, defense = Defense}) ->
    case role_robot:get_role(RoleId) of
        {ok, #role_robot{partners = Partners}} ->
            do_cli_defense(Defense, Partners, []);
        _ ->
            [{Pos, PId, PBid, PLev, PStar, UseSkin} || #adventure_mine_pos{pos = Pos, id = PId, bid = PBid, lev = PLev, star = PStar, use_skin = UseSkin} <- Defense] 
    end.
do_cli_defense([], _, CliL) ->
    CliL;
do_cli_defense([#adventure_mine_pos{pos = Pos, id = PId, bid = PBid, lev = PLev, star = PStar, use_skin = UseSkin} | T], Partners, CliL) ->
    case lists:keyfind(PId, #partner.id, Partners) of 
        #partner{lev = Lev, star = Star, use_skin = UseSkin1} ->
            do_cli_defense(T, Partners, [{Pos, PId, PBid, Lev, Star, UseSkin1} | CliL]);
        _ ->
            do_cli_defense(T, Partners, [{Pos, PId, PBid, PLev, PStar, UseSkin} | CliL]) 
    end.

%% 当前的布阵数据
save_formation(Role = #role{id = RoleId, name = RoleName, lev = RLev, face_id = RFace}, Floor, RoomId, FormationType, PosInfo, HallowsId) ->
    CanOwnedNum = get_owned_count(Role),
    UsedHallowsData = adventure_mine_lib:cluster_get_used_hallows(RoleId),
    UsedHallowsIds = lists:flatten([HallowsIdT || {FloorT, RoomIdT, HallowsIdT} <- UsedHallowsData, {FloorT, RoomIdT} =/= {Floor, RoomId}, HallowsIdT =/= 0]),
    case formation:check_formation_pos_info(Role, FormationType, PosInfo, HallowsId) of
        {false, Reason} ->
            {false, Reason};
        {ok, NewPosInfo} ->
            LockIds = adventure_mine_lib:cluster_get_lock_partner_ids_except(RoleId, Floor, RoomId),
            PIds = [PId || #formation_pos{id = PId} <- NewPosInfo],
            case lists:any(fun(PId) -> lists:member(PId, LockIds) end, PIds) of
                true ->
                    {false, ?T("存在已派出防守的英雄")};
                _ ->
                    case lists:member(HallowsId, UsedHallowsIds) of
                        false ->
                            Power = partner_lib:get_power(Role, PIds),
                            Defense = [#adventure_mine_pos{pos = Pos, id = PIdT, bid = PBid, lev = PLev, star = PStar, break_lev = BreakLev, power = PowerT, use_skin = UseSkin, set_skill = SetSkill, attr = AllAttr}  ||
                                {Pos, #partner{id = PIdT, bid = PBid, lev = PLev, star = PStar, break_lev = BreakLev, power = PowerT, use_skin = UseSkin, set_skills = SetSkill, all_attr = AllAttr}} <- [{Pos, partner_lib:get_partner(Role, PId)} || #formation_pos{pos = Pos, id = PId} <- NewPosInfo]],

                            Pid = adventure_mine_lib:cluster_get_zone_pid(RoleId),
                            case adventure_mine_zone:call(Pid, {save_defense, RoleId, RoleName, RLev, RFace, Power, Floor, RoomId, FormationType, Defense, HallowsId, CanOwnedNum}) of
                                ok ->
                                    ok;
                                {false, Msg} ->
                                    {false, Msg};
                                _ERR ->
                                    ?ERR("[~ts]在防守布阵的时候报错了[Err:~w]", [Role#role.name, _ERR]),
                                    {false, ?T("网络繁忙，请重新打开界面")}
                            end;
                        _ ->
                            {false, ?T("该神器已被其他队伍装备中")}
                    end
            end
    end.

mail_round_reward(Role = #role{m_adventure = #m_adventure{mine_round_combat = RoundCombat, mine_round_reward = Reward}}) when RoundCombat >= 3 ->
    case var:get_var(Role, other, ?var_other_adventure_mine_mail, 0) of 
        0 ->
            case item_lib:merge(lists:concat([adventure_mine_data:get_box_reward(Num) || Num <- [3,5,8,12], RoundCombat >= Num, not lists:member(Num, Reward)]), []) of 
                [] ->
                    Role;
                Items ->
                    {ok, NRole} = mail:add(Role, {?T("矿战宝箱补发"), ?T("亲爱的冒险家您好，冒险矿战由于体验不佳，暂时关闭，系统自动返还您在本轮矿战中未领取的宝箱奖励。以下是返还的奖励："), [], Items, ?LS("矿战宝箱补发"), ?day_s(7) + date:unixtime()}),
                    var:set_var(NRole, other, ?var_other_adventure_mine_mail, 1)
            end;
        _ ->
            Role 
    end;
mail_round_reward(Role) ->
    Role.

%% @doc 推送每天挑战奖励
-spec push_round_reward(#role{}) -> ok.
push_round_reward(#role{m_adventure = #m_adventure{mine_round_combat = RoundCombat, mine_round_reward = Reward, mine_combat_num = MineCombatNum}}) ->
    sys_conn:pack_send(20647, {RoundCombat, Reward, MineCombatNum}),
    ok.

%% @doc 领取今天挑战奖励
-spec get_round_reward(#role{}, Num::pos_integer()) -> {false, binary()} | {ok, #role{}}.
get_round_reward(Role = #role{m_adventure = MAdventure = #m_adventure{mine_round_combat = RoundCombat, mine_round_reward = Reward}}, Num) when RoundCombat >= Num ->
    case adventure_mine_data:get_box_reward(Num) of
        Items = [_ | _] ->
            case lists:member(Num, Reward) of
                true ->
                    {false, ?T("该奖励已领取")};
                false ->
                    GL = format:val_to_gain(Items, adventure_mine_reward),
                    case role_gain:do_notice(Role, GL) of
                        {false, #gain{msg = Msg}} ->
                            {false, Msg};
                        {ok, Role1} ->
                            NRole = Role1#role{m_adventure = MAdventure#m_adventure{mine_round_reward = [Num | Reward]}},
                            log:log_gain(GL, Role, NRole, ?LS("矿战玩法"), util:fbin("矿战挑战次数奖励num:~w", [Num])),
                            {ok, NRole}
                    end
            end;
        _ ->
            {false, ?T("该宝箱不存在哟")}
    end;
get_round_reward(_Role, _Num) ->
    {false, ?T("挑战次数未达标")}.

%% 推送角色日志
-spec push_log(#role{}) -> ok.
push_log(#role{id = RoleId}) ->
    #adventure_mine_role_log{logs = L} = adventure_mine_lib:get_log(RoleId),
    sys_conn:pack_send(20644, {L}),
    ok.

%% 推送指定矿脉的日志
-spec push_log(#role{}, pos_integer(), pos_integer()) -> ok.
push_log(#role{id = RoleId}, Floor, RoomId) ->
    #adventure_mine_role_log{logs = L} = adventure_mine_lib:get_log(RoleId),
    CliL = [Log || Log = #adventure_mine_log{floor = FloorT, room_id = RoomIdT} <- L, FloorT == Floor, RoomIdT == RoomId],
    sys_conn:pack_send(20645, {CliL}),
    ok.

%% 放弃矿脉
-spec give_up(#role{}, pos_integer(), pos_integer()) -> ok | {false, bitstring()}.
give_up(Role = #role{id = RoleId}, Floor, RoomId) ->
    Pid = adventure_mine_lib:cluster_get_zone_pid(RoleId),
    case adventure_mine_zone:call(Pid, {give_up, RoleId, Floor, RoomId}) of
        ok ->
            ok;
        {false, Msg} ->
            {false, Msg};
        _ERR ->
            ?ERR("[~ts]在放弃矿脉的时候报错了[Err:~w]", [Role#role.name, _ERR]),
            {false, ?T("网络繁忙，请稍后重试")}
    end.

%% 获取我的矿脉信息
push_my_owned(#role{id = RoleId}) ->
    GroupId = adventure_mine_lib:cluster_get_group_id(RoleId),
    #adventure_mine_owned{list = OwnedList} = adventure_mine_lib:cluster_get_mine_owned(RoleId),
    CliL = case OwnedList =/= [] of
               true ->
                   #adventure_mine_group_hook{list = HookList} = adventure_mine_lib:cluster_get_mine_hook_group(GroupId),
                   to_cli_owned(OwnedList, RoleId, HookList, []);
               _ -> []
           end,
    sys_conn:pack_send(20652, {CliL}),
    ok.

to_cli_owned([], _RoleId, _HookList, CliL) ->
    CliL;
to_cli_owned([#adventure_mine_owned_data{id = Id = {Floor, RoomId}} | Other], RoleId, HookList, CliL) ->
    case lists:keyfind(Id, #adventure_mine_hook.id, HookList) of
        #adventure_mine_hook{role_id = RoleId, mine_id = MineId, occupy_time = OccupyTime, primary_count = PrimaryCount, senior_count = SeniorCount, acc_hook_items = AccHookItems} ->
            Cli = {Floor, RoomId, MineId, OccupyTime, PrimaryCount, SeniorCount, AccHookItems},
            to_cli_owned(Other, RoleId, HookList, [Cli | CliL]);
        _ ->
            ?ERR("居然找不到~w的矿脉收益~w层~w位置", [RoleId, Floor, RoomId]),
            to_cli_owned(Other, RoleId, HookList, CliL)
    end.

%% 购买矿工
-spec buy_miner(#role{}, pos_integer(), pos_integer(), pos_integer()) -> {ok, #role{}} | {false, bitstring()}.
buy_miner(Role = #role{id = RoleId}, Floor, RoomId, Type) ->
    GroupId = adventure_mine_lib:cluster_get_group_id(RoleId),
    case adventure_mine_lib:cluster_get_adventure_mine_hole(GroupId, Floor, RoomId) of
        {ok, #adventure_mine_hole{mine_id = MineId, role_id = RoleId}} ->
            LossCfg = util:if_true(Type == 1, adventure_mine_data:get_primary_loss(MineId), adventure_mine_data:get_senior_loss(MineId)),
            Loss = format:val_to_loss(LossCfg, buy_miner),
            case role_gain:do(Role, Loss) of
                {false, #loss{msg = Msg}} ->
                    {false, Msg};
                {ok, NRole} ->
                    Pid = adventure_mine_lib:cluster_get_zone_pid(RoleId),
                    case adventure_mine_zone:call(Pid, {buy_miner, RoleId, Floor, RoomId, Type, MineId}) of
                        ok ->
                            log:log_gain(Loss, Role, NRole, ?LS("矿战玩法"), util:fbin("购买矿工 ~w ~w ~w", [Floor, RoomId, Type])),
                            NewRole = role_trigger:fire(#evt_mine_buy_miner{}, NRole),
                            {ok, NewRole};
                        {false, Msg} ->
                            {false, Msg};
                        _ERR ->
                            log:log_gain(Loss, Role, NRole, ?LS("矿战玩法"), util:fbin("购买矿工超时了 ~w ~w ~w", [Floor, RoomId, Type])),
                            ?ERR("~ts购买矿工请求超时了~w ~w ~w", [Role#role.name, Floor, RoomId, Type]),
                            {ok, NRole}
                    end
            end;
        _ ->
            {false, ?T("尚未占领该矿脉")}
    end.

%% 获取可占领次数
get_owned_count(Role) ->
    OpenCond = adventure_mine_data:floor_cond(),
    check_owned_count(OpenCond, Role, 0).

check_owned_count([], _Role, Num) ->
    Num;
check_owned_count([{_, Cond}| Other], Role = #role{lev = Lev, m_vip = #m_vip{lev = VipLev}}, Num) ->
    case Cond of
        [] ->
            check_owned_count(Other, Role, Num + 1);
        [{lev, LevLimit}] when Lev >= LevLimit ->
            check_owned_count(Other, Role, Num + 1);
        [{vip, VipLevLimit}] when VipLev >= VipLevLimit ->
            check_owned_count(Other, Role, Num + 1);
        _ ->
            check_owned_count(Other, Role, Num)
    end.

%% 购买次数
-spec buy_count(#role{}) -> {ok, #role{}, pos_integer(), pos_integer()} | {false, bitstring(), pos_integer(), pos_integer()}.
buy_count(Role = #role{m_adventure = MAdventure = #m_adventure{mine_buy_count = MineBuyCount, mine_combat_num = MineCombatNum}}) ->
    case adventure_mine_data:get_const(diamond_attack) > MineBuyCount of
        true ->
            Loss = format:val_to_loss([{?assets_gold, adventure_mine_data:get_const(diamond_cost)}], buy_mine_count),
            case role_gain:do(Role, Loss) of
                {false, #loss{msg = Msg}} ->
                    {false, Msg, MineCombatNum, MineBuyCount};
                {ok, Role1} ->
                    log:log_gain(Loss, Role, Role1, ?LS("矿战玩法"), util:fbin("购买矿战次数，当前已买~w次", [MineCombatNum + 1])),
                    NRole = Role1#role{m_adventure = MAdventure#m_adventure{mine_buy_count = MineBuyCount + 1, mine_combat_num = MineCombatNum + 1}},
                    {ok, NRole, MineCombatNum + 1, MineBuyCount + 1}
            end;
        _ ->
            {false, ?T("已达到可购买次数上限"), MineCombatNum, MineBuyCount}
    end.

%% 推送反击数据
-spec push_back_atk(#role{}, role_id()) -> ok.
push_back_atk(#role{m_adventure = #m_adventure{pass_id = MaxId}, id = RoleId},TarRoleId) ->
    #adventure_mine_owned{list = List} = adventure_mine_lib:cluster_get_mine_owned(TarRoleId),
    CliL = [D || D = #adventure_mine_owned_data{id = {Floor, _}} <- List, MaxId >= Floor],
    case CliL of
        [_ | _] ->
            GroupId = adventure_mine_lib:cluster_get_group_id(RoleId),
            Now = date:unixtime(),
            Fun = fun(#adventure_mine_owned_data{id = {FloorT, RoomIdT}}, Acc) ->
                case adventure_mine_lib:cluster_get_adventure_mine_hole(GroupId, FloorT, RoomIdT) of
                    {ok, #adventure_mine_hole{cool_time = CoolTime}} when Now >= CoolTime ->
                        [{FloorT, RoomIdT} | Acc];
                    _ ->
                        Acc
                end
            end,
            CliL2 = lists:foldl(Fun, [], CliL),
            case CliL2 of
                [{Floor, RoomId} | _] ->
                    sys_conn:pack_send(20656, {Floor, RoomId});
                _ ->
                    sys_conn:pack_send(20656, {0, 0})
            end;
        _ ->
            sys_conn:pack_send(20656, {0, 0})
    end,
    ok.
