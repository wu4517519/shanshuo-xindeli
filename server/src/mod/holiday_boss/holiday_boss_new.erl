%%----------------------------------------------------
%% 新版活动BOSS
%%
%% @author yzq
%%----------------------------------------------------
-module(holiday_boss_new).
-export([
    gm_set_round/4
    ,init/0
    ,login/1
    ,zero_flush/1
    ,push/1
    ,push_partner/1
    ,mail_reward/1
    ,combat/1
    ,combat_over/4
    ,buy_count/1
    ,do_ref_round/2
    ,set_formation/2
    ,get_formation/2
    ,take_reward/1
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday.hrl").
-include("holiday_boss_new.hrl").
-include("formation.hrl").
-include("combat.hrl").
-include("log.hrl").
-include("unit.hrl").
-include("gain.hrl").
-include("partner.hrl").
-include("assets.hrl").
-include("trigger.hrl").
-include("var.hrl").

%% 设置难度轮次
gm_set_round(Role, Round, Difficulty, OrderId) ->
    case holiday_lib:get_open_holiday(Role, [?hd_7007_func_boss_new, ?hd_97007_func_boss_new, ?hd_997007_func_boss_new]) of
        #holiday{camp_id = CampId} ->
            NewMHolidayBossNew = #m_holiday_boss_new{camp_id = CampId, count = holiday_boss_new_data:get_const(start_fight_count), difficulty = Difficulty, round = Round, round_endtime = 0, order_id = OrderId},
            NRole = Role#role{m_holiday_boss_new = NewMHolidayBossNew},
            push(NRole),
            {ok, NRole};
        _ ->
            {ok, Role}
    end.

%% @doc 初始化
-spec init() -> #m_holiday_boss_new{}.
init() -> #m_holiday_boss_new{count = holiday_boss_new_data:get_const(start_fight_count)}.

-spec login(#role{}) -> {ok, #role{}}.
login(Role = #role{m_holiday_boss_new = MHolidayBossNew = #m_holiday_boss_new{}}) ->
    Ver = var:get_var(Role, other, ?var_other_holiday_boss_new_ver, 0),
    case Ver == 0 of
        true ->  %% 更改次数时统一了次数
            Role1 = Role#role{m_holiday_boss_new = MHolidayBossNew#m_holiday_boss_new{count = holiday_boss_new_data:get_const(start_fight_count)}},
            NRole = var:set_var(Role1, other, ?var_other_holiday_boss_new_ver, 1),
            {ok, NRole};
        _ ->
            {ok, Role}
    end.

-spec zero_flush(#role{}) -> {ok, #role{}}.
zero_flush(Role = #role{m_holiday_boss_new = #m_holiday_boss_new{round_endtime = RoundEndTime}}) ->
    Now = date:unixtime(),
    Role1 = #role{m_holiday_boss_new = MHolidayBossNew} =
        case Now >= RoundEndTime of  %% 假如超出本轮的最大期间，则尝试进行轮次结算
            true ->
                mail_reward(Role);
            _ ->
                Role
        end,
    NRole = Role1#role{m_holiday_boss_new = MHolidayBossNew#m_holiday_boss_new{count = holiday_boss_new_data:get_const(start_fight_count), buy_count = 0}},
    {ok, NRole}.

%% 推送基础信息
-spec push(#role{}) -> ok.
push(#role{m_holiday_boss_new = #m_holiday_boss_new{round = Round, difficulty = Difficulty, order_id = OrderId, round_combat = RoundCombat, round_boss = RoundBoss, count = Count, buy_count = BuyCount,
    round_endtime = RoundEndTime, boss_hp = BossHp, round_reward_status = Status}}) ->
    HpPer = get_hp_per(BossHp),
    OrderType =
        case OrderId > ?holiday_boss_new_every_order_num of
            true -> 3;
            _ ->
                UnitRound = holiday_boss_new_data:get_unit_round(Round),
                holiday_boss_new_data:get_order_type({UnitRound, Difficulty, OrderId})
        end,
    sys_conn:pack_send(25410, {Round, Difficulty, OrderId, OrderType, RoundCombat, RoundBoss, Count, BuyCount, RoundEndTime, HpPer, Status}),
    ok.

%% 推送伙伴基础使用信息
-spec push_partner(#role{}) -> ok.
push_partner(#role{m_holiday_boss_new = #m_holiday_boss_new{partner_used = PartnerUsed}}) ->
    sys_conn:pack_send(25414, {PartnerUsed}),
    ok.

%% 周期更替的时候调用该方法，补发奖励
-spec mail_reward(#role{}) -> #role{}.
mail_reward(Role = #role{m_holiday_boss_new = MHolidayBossNew = #m_holiday_boss_new{round = Round, difficulty = Difficulty, order_id = OrderId, round_reward_status = RoundRewardStatus}}) ->
    case RoundRewardStatus == ?holiday_boss_new_reward_take of
        true ->  %% 已经领过了
            Role;
        _ ->
            RoundReward = holiday_boss_new_data:get_round_reward({Difficulty, OrderId}),
            {ok, NRole} = case RoundReward of
                              [_ | _] ->
                                  {Assets, Items} = format:split_assets_items(RoundReward),
                                  mail:add(Role, {?T("试炼之境结算奖励"), ?T("亲爱的冒险者大人，您在上一轮的试炼之境中结算奖励如下，请查收！"), Assets, Items, util:fbin("~w轮试炼之境结算奖励", [Round]), ?day_s + date:unixtime()});
                              _ ->
                                  {ok, Role}
                          end,
            NewRole = NRole#role{m_holiday_boss_new = MHolidayBossNew#m_holiday_boss_new{round_reward_status = ?holiday_boss_new_reward_take}},
            NewRole
    end.

%% 挑战活动boss
-spec combat(#role{}) -> {ok, #role{}} | {false, binary()}.
combat(#role{m_holiday_boss_new = #m_holiday_boss_new{count = Count}}) when Count =< 0 ->
    {false, ?T("挑战次数不足")};
combat(Role = #role{m_holiday_boss_new = #m_holiday_boss_new{order_id = OrderId}}) ->
    Now = date:unixtime(),
    case holiday_lib:get_open_holiday(Role, [?hd_7007_func_boss_new, ?hd_97007_func_boss_new, ?hd_997007_func_boss_new]) of
        #holiday{end_time = EndTime} when Now =< EndTime ->
            case OrderId > ?holiday_boss_new_every_order_num of
                true -> {false, ?T("已通关最大关卡")};
                _ ->
                    do_combat(Role)
            end;
        _ ->
            {false, ?T("活动已结束")}
    end.
do_combat(Role = #role{lev = Lev, m_holiday_boss_new = HB = #m_holiday_boss_new{round = Round, difficulty = Difficulty, order_id = OrderId, boss_hp = BossHp, count = Count}}) ->
    #formation_sys{type = FormationType, pos_info = PosInfo, hallows_id = HallowsId} = formation:get_sys_formation(Role, ?FORMATION_SYS_TYPE_HOLIDAY_BOSS_NEW),
    case length(PosInfo) >= 5 of
        true ->
            case check_pos_used(PosInfo, Role) of
                true ->
                    UnitRound = holiday_boss_new_data:get_unit_round(Round),
                    FormationLev = formation_lib:get_formation_lev(Role, FormationType),
                    FightPos = formation_lib:gen_fight_pos(PosInfo, FormationType),
                    AtkGroup1 = combat_lib:gen_fight_objects(Role, FightPos),
                    AddSkillInfo = holiday_boss_new_data:get_add_skills({UnitRound, Difficulty, OrderId}),
                    AtkGroup2 = [add_camp_skill(FO, AddSkillInfo)  || FO <- AtkGroup1],
                    AtkGroup = sprite_tree:gen_fight_object_type(Role, ?FORMATION_SYS_TYPE_HOLIDAY_BOSS_NEW) ++ hallows_lib:gen_fight_object(Role, HallowsId) ++ AtkGroup2,
                    OrderType =
                        case OrderId > ?holiday_boss_new_every_order_num of
                            true -> 3;
                            _ ->
                                holiday_boss_new_data:get_order_type({UnitRound, Difficulty, OrderId})
                        end,

                    UnitId = holiday_boss_new_data:get_unit_id({UnitRound, Difficulty, OrderId}),
                    case unit_data:get(UnitId) of
                        #unit_data{formation = {BFormationType, BFormationLev}, name = TarName} ->
                            case unit_monster:gen_fight_objects(Lev, UnitId) of
                                [DefendListT | _] ->
                                    Fun = fun(FO = #fight_object{object_bid = Bid, hp_max = HpMax}, Acc) ->
                                            case lists:keyfind(Bid, 1, BossHp) of
                                                {_, 0, _} ->
                                                    Acc;
                                                {_, Hp1, HpMax1} ->
                                                    NewHp = max(1, util:ceil(Hp1/HpMax1 * HpMax)),
                                                    [FO#fight_object{hp = NewHp} | Acc];
                                                _ ->
                                                    [FO | Acc]
                                            end
                                        end,
                                    DefendList = lists:foldl(Fun, [], DefendListT),
                                    CombatMap = unit_data:get_combat_map(UnitId),
                                    Args = #{on_role_combat_end => {?MODULE, combat_over, [{Round, Difficulty, OrderId}]},
                                        ext_args => [{cli_ext_args, [UnitRound, Difficulty, OrderType, OrderId]}, {save_replay, false}],
                                        formation => [{?COMBAT_GROUP_A, FormationType, FormationLev}, {?COMBAT_GROUP_B, BFormationType, BFormationLev}],
                                        target_role_name => TarName,combat_map => CombatMap},
                                    case combat_lib:start_combat(Role, ?COMBAT_TYPE_HOLIDAY_BOSS_NEW, AtkGroup, [DefendList], Args) of
                                        {false, Reason} ->
                                            {false, Reason};
                                        {ok, _ComPid} ->
                                            log:save(join, {Role, ?LS("功能玩法"), ?LS("试炼之境")}),
                                            NRole = Role#role{m_holiday_boss_new = HB#m_holiday_boss_new{count = Count - 1}},
                                            NewRole = role_trigger:fire(#evt_fight_holiday_boss_new{}, NRole),
                                            holiday:push_bid_can_reward(NewRole, ?hd_97007_func_boss_new),
                                            {ok, NewRole}
                                    end;
                                _ ->
                                    {false, ?T("怪物配置有问题")}
                            end;
                        _ ->
                            {false, ?T("怪物不存在")}
                    end;
                _ ->
                    {false, ?T("上阵的英雄超出使用次数")}
            end;
        _ ->
            {false, ?T("上阵英雄不足5个")}
    end.

%% @doc 战斗结算
-spec combat_over(#role{}, #combat_result{}, #combat{}, tuple()) -> {ok, #role{}}.
combat_over(Role = #role{m_holiday_boss_new = HB = #m_holiday_boss_new{boss_hp = OldBossHp, round = Round, difficulty = Difficulty, order_id = OrderId, partner_used = PartnerUsed, round_combat = RoundCombat, round_boss = RoundBoss, round_reward_status = RoundRewardStatus}},
        #combat_result{a_stat_info = AStatInfo, b_stat_info = StatInfo, result = Result}, Combat, {Round, Difficulty, OrderId}) -> %% 正常时间打的
    BossHpT = [{Bid, Hp, HpMax}|| #{object_bid := Bid, hp := Hp, hp_max := HpMax} <- StatInfo],
    NewBossHp = merge_boss_hp(BossHpT, OldBossHp),
    NewPartnerUsed = merge_partner_used(AStatInfo, PartnerUsed),
    case Result == ?COMBAT_RESULT_WIN orelse check_is_all_dead(NewBossHp) of
        true ->
            NewOrderId = OrderId + 1,
            UnitRound = holiday_boss_new_data:get_unit_round(Round),
            DropIds = holiday_boss_new_data:get_drop_ids({UnitRound, Difficulty, OrderId}),
            {DropItems, _NoticeItems, _NoticeMsg} = drop_lib:common_drop_items(Role, DropIds),
            NewRoundRewardStatus = util:if_true(NewOrderId > ?holiday_boss_new_every_order_num andalso RoundRewardStatus == ?holiday_boss_new_reward_not, ?holiday_boss_new_reward_act, RoundRewardStatus),
            NewHB = HB#m_holiday_boss_new{order_id = NewOrderId, boss_hp = [], partner_used = NewPartnerUsed, round_combat = RoundCombat + 1, round_boss = RoundBoss + 1, round_reward_status = NewRoundRewardStatus},
            Role1 = Role#role{m_holiday_boss_new = NewHB},
            {ok, Role2, RewardItems} = drop_lib:gain_combat_drop(Role1, Combat, ?COMBAT_RESULT_WIN, DropItems, ?LS("运营活动_试炼之境"), util:fbin("通关难度Id[~w][~w][~w] ", [Round, Difficulty, OrderId])),
            NRole = role_trigger:fire(#evt_pass_holiday_boss_new{id = OrderId, difficulty = Difficulty}, Role2),
            push(NRole),
            push_partner(NRole),
            holiday:push_bid_can_reward(NRole, ?hd_97007_func_boss_new),
            {ok, NRole, RewardItems};
        _ ->
            NewHB = HB#m_holiday_boss_new{boss_hp = NewBossHp, partner_used = NewPartnerUsed, round_combat = RoundCombat + 1},
            NRole = Role#role{m_holiday_boss_new = NewHB},
            push(NRole),
            push_partner(NRole),
            {ok, NRole}
    end;
combat_over(Role, #combat_result{result = ?COMBAT_RESULT_WIN}, Combat, {Round, Difficulty, OrderId}) -> %% 重置期间结算
    UnitRound = holiday_boss_new_data:get_unit_round(Round),
    DropIds = holiday_boss_new_data:get_drop_ids({UnitRound, Difficulty, OrderId}),
    {DropItems, _NoticeItems, _NoticeMsg} = drop_lib:common_drop_items(Role, DropIds),
    {ok, NRole, RewardItems} = drop_lib:gain_combat_drop(Role, Combat, ?COMBAT_RESULT_WIN, DropItems, ?LS("运营活动_试炼之境"), util:fbin("重置后通关难度Id[~w][~w][~w] ", [Round, Difficulty, OrderId])),
    {ok, NRole, RewardItems};
combat_over(Role, #combat_result{}, #combat{}, _) -> %% 重置期间结算
    {ok, Role}.

%% 按阵容加成被动技能
add_camp_skill(FO = #fight_object{camp_type = CampType, passive_skills = PassiveSkills, hp_max = HpMax}, AllAddSkills) ->
    SkillLists = [SkillId || {CampTypeT, SkillId} <- AllAddSkills, CampTypeT == CampType orelse CampTypeT == 0],
    AddPassiveSkills = [skill_data:get_skill(AddSkillId)|| AddSkillId<- SkillLists],
    ?DEBUG("活动boss加技能:~w", [AddPassiveSkills]),
    case lists:keyfind(dot_hp, 1, AllAddSkills) of
        {_, DotHp} ->
            FO#fight_object{passive_skills = PassiveSkills ++ AddPassiveSkills, hp = round(DotHp * HpMax / 100)};
        _ ->
            FO#fight_object{passive_skills = PassiveSkills ++ AddPassiveSkills}
    end.

%% 同步boss血量
%%to_ref_hp(FO = #fight_object{object_bid = Bid, hp_max = HpMax}, BossHp) ->
%%    case lists:keyfind(Bid, 1, BossHp) of
%%        {_, Hp1, HpMax1} ->
%%            NewHp = max(1, util:ceil(Hp1/HpMax1 * HpMax)),
%%            FO#fight_object{hp = NewHp};
%%        _ ->
%%            FO
%%    end.

%% @doc 购买挑战次数
-spec buy_count(#role{}) -> {ok, #role{}, pos_integer(), pos_integer()} | {false, binary(), pos_integer(), pos_integer()}.
buy_count(Role = #role{m_holiday_boss_new = HB = #m_holiday_boss_new{buy_count = BuyCount, count = Count}}) ->
    case holiday_lib:get_open_holiday(Role, [?hd_7007_func_boss_new, ?hd_97007_func_boss_new, ?hd_997007_func_boss_new]) of
        #holiday{} ->
            case holiday_boss_new_data:get_const(fight_buy_max_count) >= BuyCount of
                true ->
                    Expend = [{?assets_gold, holiday_boss_new_data:get_const(action_num_espensive)}],
                    Loss = format:val_to_loss(Expend, holiday_boss_buy_count),
                    case role_gain:do(Role, Loss) of
                        {ok, NRole} ->
                            NewBuyCount = BuyCount + 1,
                            NewCount = Count + 1,
                            log:log_gain(Loss, Role, NRole, ?LS("运营活动_试炼之境"), util:fbin("次数购买，购买前次数:~w，第~w次购买", [Count, NewBuyCount])),
                            NewHB = HB#m_holiday_boss_new{buy_count = NewBuyCount, count = NewCount},
                            NewRole = NRole#role{m_holiday_boss_new = NewHB},
                            holiday:push_bid_can_reward(NewRole, ?hd_97007_func_boss_new),
                            {ok, NewRole, NewCount, NewBuyCount};
                        {false, #loss{msg = Msg}} ->
                            {false, Msg, Count, BuyCount}
                    end;
                _ ->
                    {false, ?T("超出每日购买次数"), Count, BuyCount}
            end;
        _ ->
            {false, ?T("当前时期不可购买"), Count, BuyCount}
    end.

%% @doc 设置阵法
-spec set_formation(#role{}, #formation_sys{}) -> {false, binary()} | {ok, #role{}}.
set_formation(Role, FormationSys = #formation_sys{pos_info = PosInfo}) ->
    case check_pos_used(PosInfo, Role) of
        true ->
            {ok, NRole} = formation:save_sys_formation(Role, FormationSys),
            {ok, NRole};
        _ ->
            {false, ?T("英雄超出了使用次数")}
    end.

%% @doc 获取阵法信息
-spec get_formation(#role{}, pos_integer()) -> tuple().
get_formation(Role, SysType) ->
    #formation_sys{type = FormationType, pos_info = PosInfo, hallows_id = HallowsId} = formation:get_sys_formation(Role, SysType),
    NewPosInfo = [I || I <- PosInfo, check_pos_used([I], Role) == true],
    {FormationType, NewPosInfo, HallowsId}.

%% 检查上阵伙伴是否满足条件(屏蔽了)
check_pos_used(_, _) ->
    true.
%%check_pos_used([], _) ->
%%    true;
%%check_pos_used([#formation_pos{id = PId} | Other], Role = #role{m_holiday_boss_new = #m_holiday_boss_new{round = Round, partner_used = PartnerUsed}}) ->
%%    UpHero = holiday_boss_new_data:get_up_hero(Round),
%%    case partner_lib:get_partner(Role, PId) of
%%        #partner{bid = PBid} ->
%%            CountLimit = util:if_true(lists:member(PBid, UpHero), holiday_boss_new_data:get_const(partner_num_up), holiday_boss_new_data:get_const(partner_num)),
%%            case lists:keyfind(PId, 1, PartnerUsed) of
%%                {_, Count} when Count >= CountLimit->
%%                    false;
%%                _ ->
%%                    check_pos_used(Other, Role)
%%            end;
%%        _ -> false
%%    end.

%% 检查是否都死了
check_is_all_dead(BossHp) ->
    Fun = fun({_Bid, 0, _HpMax}) -> true;
              (_) -> false
    end,
    lists:all(Fun, BossHp).

%% @doc 合并伙伴使用次数
merge_partner_used([], PUsed) ->
    PUsed;
merge_partner_used([#{object_id := PId} | T], PUsed) ->
    OldCount = list_util:keyfind(PId, PUsed, 0),
    merge_partner_used(T, lists:keystore(PId, 1, PUsed, {PId, OldCount + 1})).

%% 合并血量
merge_boss_hp([], BossHp) ->
    BossHp;
merge_boss_hp([{Bid, Hp, HpMax} | Other], BossHp) ->
    NewBossHp = lists:keystore(Bid, 1, BossHp, {Bid, Hp, HpMax}),
    merge_boss_hp(Other, NewBossHp).

%% 计算血量百分比
get_hp_per([]) -> 100 * 1000;
get_hp_per(BossHp) ->
    Fun = fun({_, Hp, HpMax}, {AllHp, AllHpMax}) ->
        {AllHp + Hp, AllHpMax + HpMax}
    end,
    {AllHpT, AllHpMaxT} = lists:foldl(Fun, {0, 0}, BossHp),
    util:floor(AllHpT / AllHpMaxT * 100 * 1000).

%% 轮次更替
-spec do_ref_round(#role{}, #holiday{}) -> #role{}.
do_ref_round(Role = #role{max_power = Power, m_holiday_boss_new = #m_holiday_boss_new{camp_id = OldCampId, round = OldRound, last_rest_round = LastRestRound, difficulty = OldDifficulty, order_id = OldOrderId, round_combat = RoundCombat, old_info = OldInfo}}, #holiday{camp_id = CampId}) ->
    Now = date:unixtime(),
    OpenTime = holiday_boss_new_data:round_list(),
    {Round, _StartTime, EndTime} = case is_open_time(OpenTime, Now, Role) of
                                       {true, RoundT, StartTimeT, EndTimeT} ->
                                           {RoundT, StartTimeT, EndTimeT};
                                       _ ->
                                           {0, 0, 0}
                                   end,

    case OldCampId =/= CampId of
        true ->
            NewDifficulty = holiday_boss_new_data:match_difficulty(Power),
            NewOldInfo = [{OldCampId, OldRound, OldDifficulty, OldOrderId} | OldInfo],
            %% 直接重新初始化数据
            NewMHolidayBossNew = #m_holiday_boss_new{camp_id = CampId, count = holiday_boss_new_data:get_const(start_fight_count), difficulty = NewDifficulty, round = Round, round_endtime = EndTime, order_id = 1, old_info = NewOldInfo},
            NRole = Role#role{m_holiday_boss_new = NewMHolidayBossNew},
            NRole;
        _ -> %% 在同一期活动内
            case OldRound =/= Round of
               true ->  %% 需要进行轮次更替
                   OrderType =
                       case OldOrderId > ?holiday_boss_new_every_order_num of
                           true -> 3;
                           _ ->
                               OldUnitRound = holiday_boss_new_data:get_unit_round(OldRound),
                               holiday_boss_new_data:get_order_type({OldUnitRound, OldDifficulty, OldOrderId})
                       end,
                   NewDifficulty = if
                                       OldOrderId > ?holiday_boss_new_every_order_num -> min(OldDifficulty + 1, holiday_boss_new_data:max_difficulty());  %% 升级区，则进阶难度
                                       OrderType == 3 -> OldDifficulty;  %% 保级区，难度不变
                                       RoundCombat == 0 andalso Round - LastRestRound > 1 -> OldDifficulty;  %% 本轮并没有打过，则难度不变
                                       true -> max(OldDifficulty - 1, 1)  %% 进入降级区，难度下降
                                   end,
                   NewLastRestRound = util:if_true(RoundCombat == 0, LastRestRound, Round),
                   NewOldInfo = [{OldCampId, OldRound, OldDifficulty, OldOrderId} | OldInfo],
                   Role1 = mail_reward(Role),
                   %% 直接初始化数据
                   NewMHolidayBossNew = #m_holiday_boss_new{camp_id = CampId, count = holiday_boss_new_data:get_const(start_fight_count), difficulty = NewDifficulty, round = Round, round_endtime = EndTime, order_id = 1, last_rest_round = NewLastRestRound, old_info = NewOldInfo},
                   NRole = Role1#role{m_holiday_boss_new = NewMHolidayBossNew},
                   NRole;
                _ ->
                    Role
            end
    end.

%% 判断是否为开启时间
is_open_time([], _Now, _Role) ->
    false;
is_open_time([{Round, StartTime, EndTime} | Other], Now, Role) ->
    Time1 = holiday_role:parse_time(StartTime, Role),
    Time2 = holiday_role:parse_time(EndTime, Role),
    case Now >= Time1 andalso Now =< Time2  of
        true -> {true, Round, Time1, Time2};
        _ ->
            is_open_time(Other, Now, Role)
    end.

%% 手动领取活动奖励
-spec take_reward(#role{}) -> {false, bitstring()} | {ok, #role{}}.
take_reward(Role = #role{m_holiday_boss_new = MHolidayBossNew = #m_holiday_boss_new{round_reward_status = ?holiday_boss_new_reward_act, round = Round, difficulty = Difficulty, order_id = OrderId}}) ->
    Reward = holiday_boss_new_data:get_round_reward({Difficulty, OrderId}),
    Gain = format:val_to_gain(Reward, holiday_boss_new_round_reward),
    case role_gain:do_notice(Role, Gain) of
        {false, #gain{msg = Msg}} ->
            {false, Msg};
        {ok, Role1} ->
            Role2 = Role1#role{m_holiday_boss_new = MHolidayBossNew#m_holiday_boss_new{round_reward_status = ?holiday_boss_new_reward_take}},
            log:log_gain(Gain, Role, Role1, ?LS("运营活动_试炼之境"), util:fbin("领取每轮难度奖励[~w][~w][~w] ", [Round, Difficulty, OrderId])),
            {ok, Role2}
    end;
take_reward(#role{m_holiday_boss_new = #m_holiday_boss_new{round_reward_status = ?holiday_boss_new_reward_take}}) ->
    {false, ?T("每轮奖励已领取")};
take_reward(_) ->
    {false, ?T("未达到领取条件")}.
