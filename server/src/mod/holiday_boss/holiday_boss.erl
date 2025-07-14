%%----------------------------------------------------
%% 活动boss
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(holiday_boss).
-export([
    init/0
    ,login/1
    ,zero_flush/1
    ,get_h_info/1
    ,get_info/1
    ,buy_count/1
    ,get_award/1
    ,combat/1
    ,combat_over/4
]).
-export([
    gm_ref/1
    ,gm_calc_data/0
    ,gm_ref_data/1
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday.hrl").
-include("holiday_boss.hrl").
-include("rank.hrl").
-include("gain.hrl").
-include("log.hrl").
-include("formation.hrl").
-include("unit.hrl").
-include("combat.hrl").
-include("trigger.hrl").

%% @doc gm命令:活动boss重置
-spec gm_ref(#role{}) -> #role{}.
gm_ref(Role = #role{m_holiday_boss = #m_holiday_boss{camp_id = CampId}}) ->
    HB = #m_holiday_boss{camp_id = CampId, count = holiday_boss_data:get_const(start_fight_count)},
    Role#role{m_holiday_boss = HB}.

%% @doc 修复外服数据(2019/5/1 部分玩家0点的时候没有0点刷新，下次登陆才刷新，导致0点的时候挑战了，下次登陆的时候次数重置继续挑战)
gm_calc_data() ->
    #rank{list = L} = rank_mgr:lookup(?rank_holiday_boss),
    [Rank||Rank = #rank_rc{val1 = Val1} <- L, Val1 >4000].
gm_ref_data(Role = #role{power = Power, m_holiday_boss = HB}) ->
    NewHB = HB#m_holiday_boss{order_id = 11, boss_score = 0, boss_hp = [], score = 4000},
    NewRole = Role#role{m_holiday_boss = NewHB},
    rank_listener:handle(holiday_boss, NewRole, #{score => 4000, time => 1556640000, power => Power}),
    {ok, NewRole}.

%% @doc 初始化
-spec init() -> #m_holiday_boss{}.
init() -> #m_holiday_boss{count = holiday_boss_data:get_const(start_fight_count)}.

%% @doc 登录（登陆/活动重载会调用这里）
-spec login(#role{}) -> {ok, #role{}}.
login(Role = #role{m_holiday_boss = HB = #m_holiday_boss{camp_id = CampId}}) ->
    case holiday_lib:get_open_holiday(Role, [?hd_7006_func_boss, ?hd_97006_func_boss, ?hd_997006_func_boss]) of
        #holiday{camp_id = CampId} -> %% 同一个活动
            {ok, Role};
        #holiday{camp_id = NCampId} -> %% 开启新一轮活动
            OldInfo = util:if_true(CampId == 0, [], [HB]),
            NewHB = #m_holiday_boss{camp_id = NCampId, count = holiday_boss_data:get_const(start_fight_count), old_info = OldInfo},
            {ok, Role#role{m_holiday_boss = NewHB}};
        _ -> %% 当前活动已结束, 保存历史数据
            OldInfo = util:if_true(CampId == 0, [], [HB]),
            NewHB = #m_holiday_boss{old_info = OldInfo, count = holiday_boss_data:get_const(start_fight_count)},
            {ok, Role#role{m_holiday_boss = NewHB}}
    end.

%% @doc 0点更新（初始化次数处理, var 0点更新调用这里重置次数）
-spec zero_flush(#role{}) -> {ok, #role{}}.
zero_flush(Role = #role{m_holiday_boss = HB}) ->
    NewHB = HB#m_holiday_boss{count = holiday_boss_data:get_const(start_fight_count), buy_count = 0},
    {ok, Role#role{m_holiday_boss = NewHB}}.

%% @doc 请求活动基本信息
-spec get_h_info(#role{}) -> ok.
get_h_info(Role = #role{m_holiday_boss = #m_holiday_boss{camp_id = CampId, order_id = OrderId, count = Count, score = Score}}) ->
    case holiday_lib:get_open_holiday(Role, [?hd_7006_func_boss, ?hd_97006_func_boss, ?hd_997006_func_boss]) of
        #holiday{camp_id = CampId} ->
            Rank = get_rank(Role),
            sys_conn:pack_send(25400, {OrderId - 1, Score, Rank, Count});
        _ ->
            notice:alert(?T("活动已结束")),
            ok
    end.

%% @doc 请求活动boss基本信息
-spec get_info(#role{}) -> ok.
get_info(Role = #role{m_holiday_boss = #m_holiday_boss{camp_id = CampId, awards = AwardInfo, order_id = OrderId, count = Count, buy_count = BuyCount, score = Score, boss_hp = BossHp}}) ->
    case holiday_lib:get_open_holiday(Role, [?hd_7006_func_boss, ?hd_97006_func_boss, ?hd_997006_func_boss]) of
        #holiday{camp_id = CampId} ->
            Rank = get_rank(Role),
            HpPer = get_hp_per(BossHp),
            case OrderId > holiday_boss_data:max_order() of
                true ->
                    sys_conn:pack_send(25401, {holiday_boss_data:max_order(), Score, Rank, Count, BuyCount,  0, AwardInfo});
                _ ->
                    sys_conn:pack_send(25401, {OrderId, Score, Rank, Count, BuyCount,  HpPer, AwardInfo})
            end;
        _ ->
            notice:alert(?T("活动已结束")),
            ok
    end.

%% @doc 购买挑战次数
-spec buy_count(#role{}) -> {ok, #role{}, pos_integer(), pos_integer()} | {false, binary(), pos_integer(), pos_integer()}.
buy_count(Role = #role{m_holiday_boss = #m_holiday_boss{buy_count = BuyCount, count = Count}}) ->
    NewBuyCount = BuyCount + 1,
    case check_holiday_time(Role) of
        ok ->
            case holiday_boss_data:buy_count(BuyCount) of
                Expend = [_|_] when BuyCount < 5 ->
                    Loss = format:val_to_loss(Expend, holiday_boss_buy_count),
                    case role_gain:do(Role, Loss) of
                        {ok, NRole = #role{m_holiday_boss = HB}} ->
                            NewCount = Count + 1,
                            log:log_gain(Loss, Role, NRole, ?LS("运营活动_活动boss"), util:fbin("次数购买，购买前次数:~w，第~w次购买", [Count, NewBuyCount])),
                            NewHB = HB#m_holiday_boss{buy_count = NewBuyCount, count = NewCount},
                            NewRole = NRole#role{m_holiday_boss = NewHB},
                            holiday:push_bid_can_reward(NewRole, ?hd_97006_func_boss),
                            {ok, NewRole, NewCount, NewBuyCount};
                        {false, #loss{msg = Msg}} ->
                            {false, Msg, Count, BuyCount}
                    end;
                _ ->
                    {false, ?T("购买次数已达上限"), Count, BuyCount}
            end;
        {false, Msg} ->
            {false, Msg, Count, BuyCount}
    end.

%% @doc 领取奖励
-spec get_award(#role{}) -> {ok, #role{}, pos_integer(), pos_integer()} | {false, binary(), pos_integer(), pos_integer()}.
get_award(Role = #role{m_holiday_boss = #m_holiday_boss{score = Score, awards = AwardList}}) ->
    AllList = holiday_boss_data:award_list(),
    Fun = fun(Id, {Acc1, Acc2}) ->
        case lists:member(Id, AwardList) of
            true -> {Acc1, Acc2};
            _ ->
                case holiday_boss_data:get_award_info(Id) of
                    {NeedScore, Award} when Score >= NeedScore ->
                        {[Id|Acc1], item_lib:merge(Acc2, Award)};
                    _ ->
                        {Acc1, Acc2}
                end
        end
    end,
    {DoList, Awards} = lists:foldl(Fun, {[], []}, AllList),
    case Awards of
        [] -> {false, ?T("没有可领取的奖励"), AwardList};
        _ ->
            Gain = format:val_to_gain(Awards, holiday_boss_buy_count),
            case role_gain:do_notice(Role, Gain) of
                {ok, NRole = #role{m_holiday_boss = HB}} ->
                    log:log_gain(Gain, Role, NRole, ?LS("运营活动_活动boss"), util:fbin("领取奖励:~w", [DoList])),
                    NewAwardList = DoList ++ AwardList,
                    NewHB = HB#m_holiday_boss{awards = NewAwardList},
                    NewRole = NRole#role{m_holiday_boss = NewHB},
                    {ok, NewRole, NewAwardList};
                {false, #loss{msg = Msg}} ->
                    {false, Msg, AwardList}
            end
    end.
%%get_award(Role = #role{m_holiday_boss = #m_holiday_boss{score = Score, awards = AwardList}}, AwardId) ->
%%    case lists:member(AwardId, AwardList) of
%%        true -> {false, ?T("该奖励已领取"), AwardList};
%%        _ ->
%%            case holiday_boss_data:get_award_info(AwardId) of
%%                {NeedScore, Award} when Score >= NeedScore ->
%%                    Gain = format:val_to_gain(Award, holiday_boss_buy_count),
%%                    case role_gain:do_notice(Role, Gain) of
%%                        {ok, NRole = #role{m_holiday_boss = HB}} ->
%%                            log:log_gain(Gain, Role, NRole, ?LS("运营活动_活动boss"), util:fbin("领取奖励:~w", [AwardId])),
%%                            NewAwardList = [AwardId | AwardList],
%%                            NewHB = HB#m_holiday_boss{awards = NewAwardList},
%%                            NewRole = NRole#role{m_holiday_boss = NewHB},
%%                            {ok, NewRole, NewAwardList};
%%                        {false, #loss{msg = Msg}} ->
%%                            {false, Msg, AwardList}
%%                    end;
%%                {_NeedScore, _Award} ->
%%                    {false, ?T("积分不足"), AwardList};
%%                _ ->
%%                    {false, ?T("没有该奖励"), AwardList}
%%            end
%%    end.

%% 挑战活动boss
-spec combat(#role{}) -> {ok, #role{}} | {false, binary()}.
combat(#role{m_holiday_boss = #m_holiday_boss{count = Count}}) when Count =< 0 ->
    {false, ?T("挑战次数不足")};
combat(Role = #role{m_holiday_boss = #m_holiday_boss{order_id = OrderId}}) ->
    Now = date:unixtime(),
    case holiday_lib:get_open_holiday(Role, [?hd_7006_func_boss, ?hd_97006_func_boss, ?hd_997006_func_boss]) of
        #holiday{end_time = EndTime} when Now =< EndTime - ?hour_s ->
            MaxOrder = holiday_boss_data:max_order(),
            case OrderId > MaxOrder of
                true -> {false, ?T("已通关最大关卡")};
                _ ->
                    do_combat(Role)
            end;
        #holiday{} ->
            {false, ?T("活动排行结算中, 不能进行战斗")};
        _ ->
            {false, ?T("活动已结束")}
    end.
do_combat(Role = #role{lev = Lev, m_holiday_boss = HB = #m_holiday_boss{order_id = OrderId, boss_hp = BossHp, count = Count}}) ->
    #formation_sys{type = FormationType, pos_info = PosInfo, hallows_id = HallowsId} = formation:get_sys_formation(Role, ?FORMATION_SYS_TYPE_HOLIDAY_BOSS),
    FormationLev = formation_lib:get_formation_lev(Role, FormationType),
    FightPos = formation_lib:gen_fight_pos(PosInfo, FormationType),
    AtkGroup1 = combat_lib:gen_fight_objects(Role, FightPos),
    AddSkillInfo = holiday_boss_data:get_add_skills(OrderId),
    AtkGroup2 = [add_camp_skill(FO, AddSkillInfo)  || FO <- AtkGroup1],
    AtkGroup = sprite_tree:gen_fight_object_type(Role, ?FORMATION_SYS_TYPE_HOLIDAY_BOSS) ++ hallows_lib:gen_fight_object(Role, HallowsId) ++ AtkGroup2,

    UnitId = holiday_boss_data:get_unit_id(OrderId),
    case unit_data:get(UnitId) of
        #unit_data{formation = {BFormationType, BFormationLev}, name = TarName} ->
            case unit_monster:gen_fight_objects(Lev, UnitId) of
                [DefendListT | _] ->
                    DefendList = [to_ref_hp(FO, BossHp)  || FO <- DefendListT],
                    CombatMap = unit_data:get_combat_map(UnitId),
                    Args = #{on_role_combat_end => {?MODULE, combat_over, [{OrderId}]},
                        ext_args => [{cli_ext_args, [OrderId]}, {is_show_panel, false}, {save_replay, false}],
                        formation => [{?COMBAT_GROUP_A, FormationType, FormationLev}, {?COMBAT_GROUP_B, BFormationType, BFormationLev}],
                        target_role_name => TarName,combat_map => CombatMap},
                    case combat_lib:start_combat(Role, ?COMBAT_TYPE_HOLIDAY_BOSS, AtkGroup, [DefendList], Args) of
                        {false, Reason} ->
                            {false, Reason};
                        {ok, _ComPid} ->
                            log:save(join, {Role, ?LS("功能玩法"), ?LS("活动boss")}),
                            NRole = Role#role{m_holiday_boss = HB#m_holiday_boss{count = Count - 1}},
                            NewRole = role_trigger:fire(#evt_fight_holiday_boss{}, NRole),
                            holiday:push_bid_can_reward(NewRole, ?hd_97006_func_boss),
                            {ok, NewRole}
                    end;
                _ ->
                    {false, ?T("怪物配置有问题")}
            end;
        _ ->
            {false, ?T("怪物不存在")}
    end.

%% @doc 战斗结算
-spec combat_over(#role{}, #combat_result{}, #combat{}, tuple()) -> {ok, #role{}}.
combat_over(Role = #role{power = Power, m_holiday_boss = HB = #m_holiday_boss{order_id = OrderId, boss_score = BossScore, score = Score}},
    #combat_result{hurt_statistics_a = PartnerDpsList, result = ?COMBAT_RESULT_WIN, hurt_statistics = HurtStatistics}, #combat{target_role_name = TargetName}, {OrderId}) ->
    NewOrderId = OrderId + 1,

    Dps = lists:sum([DpsTemp||{_, DpsTemp}<-PartnerDpsList]),
    BestPartnerId = case lists:reverse(lists:keysort(2, PartnerDpsList)) of
                        [{BestPartnerIdTemp, _}|_] -> BestPartnerIdTemp;
                        _ -> 0
                    end,

    {AllDpsScore, KillScore} = holiday_boss_data:get_score(OrderId),
    DpsScore = max(0, AllDpsScore - BossScore),
    NewScore = Score + KillScore + DpsScore,

    sys_conn:pack_send(25405, {?COMBAT_RESULT_WIN, DpsScore, KillScore, Dps, BestPartnerId, TargetName, HurtStatistics}),

    NewHB = HB#m_holiday_boss{order_id = NewOrderId, boss_score = 0, boss_hp = [], score = NewScore},
    NRole = Role#role{m_holiday_boss = NewHB},
    NewRole = role_trigger:fire([#evt_pass_holiday_boss{id = OrderId}, #evt_holiday_boss_get_score{}], NRole),
    get_info(NewRole),
    rank_listener:handle(holiday_boss, NewRole, #{score => NewScore, time => date:unixtime(), power => Power}),
    holiday:push_bid_can_reward(NewRole, ?hd_97006_func_boss),
    {ok, NewRole};
combat_over(Role = #role{power = Power, m_holiday_boss = HB = #m_holiday_boss{order_id = OrderId, boss_hp = BossHp, boss_score = BossScore, score = Score}},
    #combat_result{hurt_statistics_a = PartnerDpsList, b_stat_info = StatInfo, hurt_statistics = HurtStatistics}, #combat{target_role_name = TargetName}, {OrderId}) ->
    NewBossHp = [{Bid, Hp, HpMax}|| #{object_bid := Bid, hp := Hp, hp_max := HpMax} <- StatInfo],
    OldHpPer = get_hp_per(BossHp),
    NewHpPer = get_hp_per(NewBossHp),
    {AllDpsScore, _} = holiday_boss_data:get_score(OrderId),
    DpsScore = min(max(AllDpsScore - BossScore, 0), max(0, util:floor(AllDpsScore * (OldHpPer - NewHpPer) / 1000 / 100))),
    NewScore = Score + DpsScore,
    ?DEBUG("活动boss伤害前的血量百分比:~w 伤害后的血量百分比:~w, 当前已获得积分:~w, 本次获得积分:~w", [OldHpPer, NewHpPer, BossScore, DpsScore]),

    Dps = lists:sum([DpsTemp||{_, DpsTemp}<-PartnerDpsList]),
    BestPartnerId = case lists:reverse(lists:keysort(2, PartnerDpsList)) of
                        [{BestPartnerIdTemp, _}|_] -> BestPartnerIdTemp;
                        _ -> 0
                    end,
    sys_conn:pack_send(25405, {?COMBAT_RESULT_WIN, DpsScore, 0, Dps, BestPartnerId, TargetName, HurtStatistics}),

    NewHB = HB#m_holiday_boss{boss_score = BossScore + DpsScore, boss_hp = NewBossHp, score = NewScore},
    NRole = Role#role{m_holiday_boss = NewHB},
    NewRole = role_trigger:fire(#evt_holiday_boss_get_score{}, NRole),
    rank_listener:handle(holiday_boss, NewRole, #{score => NewScore, time => date:unixtime(), power => Power}),
    get_info(NewRole),
    {ok, NewRole};
combat_over(Role, #combat_result{hurt_statistics = HurtStatistics}, #combat{target_role_name = TargetName}, {_}) ->
    sys_conn:pack_send(25405, {1, 0, 0, 0, 0, TargetName, HurtStatistics}),
    get_info(Role),
    {ok, Role}.

%% 按阵容加成被动技能
add_camp_skill(FO = #fight_object{camp_type = CampType, passive_skills = PassiveSkills}, AllAddSkills) ->
    SkillLists = [SkillId || {CampTypeT, SkillId} <- AllAddSkills, CampTypeT == CampType orelse CampTypeT == 0],
    AddPassiveSkills = [skill_data:get_skill(AddSkillId)|| AddSkillId<- SkillLists],
    ?DEBUG("活动boss加技能:~w", [AddPassiveSkills]),
    FO#fight_object{passive_skills = PassiveSkills ++ AddPassiveSkills}.
%% 同步boss血量
to_ref_hp(FO = #fight_object{object_bid = Bid, hp_max = HpMax}, BossHp) ->
    case lists:keyfind(Bid, 1, BossHp) of
        {_, Hp1, HpMax1} ->
            NewHp = max(1, util:ceil(Hp1/HpMax1 * HpMax)),
            FO#fight_object{hp = NewHp};
        _ ->
            FO
    end.

%% 获取自身排行
get_rank(#role{id = Rid}) ->
    #rank{list = L} = rank_mgr:lookup(43),
    case lists:keyfind(Rid, #rank_rc.id, L) of
        false -> 0;
        #rank_rc{idx = Rank} -> Rank
    end.

%% 计算血量百分比
get_hp_per([]) -> 100 * 1000;
get_hp_per(BossHp) ->
    Fun = fun({_, Hp, HpMax}, {AllHp, AllHpMax}) ->
        {AllHp + Hp, AllHpMax + HpMax}
          end,
    {AllHpT, AllHpMaxT} = lists:foldl(Fun, {0, 0}, BossHp),
    util:floor(AllHpT / AllHpMaxT * 100 * 1000).

%% 判断部分操作能否执行
check_holiday_time(Role) ->
    Now = date:unixtime(),
    case holiday_lib:get_open_holiday(Role, [?hd_7006_func_boss, ?hd_97006_func_boss, ?hd_997006_func_boss]) of
        #holiday{end_time = EndTime} when Now =< EndTime - ?hour_s ->
            ok;
        #holiday{} ->
            {false, ?T("活动排行结算中, 不能进行战斗")};
        _ ->
            {false, ?T("活动已结束")}
    end.
